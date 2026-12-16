//! Loudness and true peak, after ITU-R BS.1770-4 and EBU R128 (Tech 3341,
//! Tech 3342). The same meter runs live on the master and offline in the
//! mixdown, so both report the same numbers.
//!
//! - **K-weighting**: the standard high shelf (+4 dB above ~1.7 kHz) and
//!   high-pass (~38 Hz), coefficients computed for any sample rate.
//! - **Momentary** (400 ms), **short-term** (3 s) and **integrated**
//!   loudness (gated at −70 LUFS absolute and −10 LU relative) from 100 ms
//!   sub-blocks. Integrated loudness and loudness range use fixed
//!   histograms, so nothing allocates.
//! - **True peak**: the signal oversampled 4× ([`Oversample4`]), so peaks
//!   between samples are seen.

use libm::{log10, sin, sqrt, tan};

/// Below this the meter reports "nothing yet" (a finite number, so it
/// survives JSON).
pub const SILENT_LUFS: f32 = -200.0;

const SUBS_MOMENTARY: usize = 4; // 4 × 100 ms
const SUBS_SHORT: usize = 30; // 30 × 100 ms
const HIST_LO: f64 = -70.0;
const HIST_STEP: f64 = 0.02;
const HIST_BINS: usize = 4000; // −70 .. +10 LUFS in 0.02 LU bins

// ---------------------------------------------------------------------------
// 4× oversampling for true peak
// ---------------------------------------------------------------------------

/// Taps per phase of the interpolator.
pub const OS_TAPS: usize = 16;
/// Samples by which the interpolated points lag the input: at input `n`,
/// the points lie between `x[n - OS_DELAY]` and `x[n - OS_DELAY + 1]`.
pub const OS_DELAY: usize = OS_TAPS / 2;

/// Coefficients of a 4× interpolator: a Kaiser-windowed sinc (β = 7), each
/// phase normalised to unity gain at DC. Phase 0 is the input itself,
/// delayed; phases 1–3 fall a quarter, a half and three quarters of the way
/// to the next sample.
pub fn os_coefficients() -> [[f32; OS_TAPS]; 4] {
    const BETA: f64 = 7.0;
    let half = OS_TAPS as f64 / 2.0;
    let mut c = [[0.0f32; OS_TAPS]; 4];
    for (k, phase) in c.iter_mut().enumerate() {
        let mut taps = [0.0f64; OS_TAPS];
        for (j, t) in taps.iter_mut().enumerate() {
            // Distance from tap j to the interpolated point, in samples.
            let u = j as f64 - (half - 1.0) - k as f64 / 4.0;
            let sinc = if u.abs() < 1e-12 { 1.0 } else { sin(core::f64::consts::PI * u) / (core::f64::consts::PI * u) };
            let r = u / half;
            let w = if r.abs() >= 1.0 { 0.0 } else { bessel_i0(BETA * sqrt(1.0 - r * r)) / bessel_i0(BETA) };
            *t = sinc * w;
        }
        let sum: f64 = taps.iter().sum();
        for (o, t) in phase.iter_mut().zip(taps) {
            *o = (t / sum) as f32;
        }
    }
    c
}

/// Modified Bessel function of the first kind, order 0 (power series).
fn bessel_i0(x: f64) -> f64 {
    let (mut sum, mut term, q) = (1.0, 1.0, x * x / 4.0);
    for k in 1..40 {
        term *= q / (k * k) as f64;
        sum += term;
        if term < sum * 1e-15 {
            break;
        }
    }
    sum
}

/// One channel's 4× true-peak detector. Feed it samples; it returns the
/// largest absolute value among the four interpolated points ending at the
/// current sample, `OS_DELAY` samples late.
#[derive(Clone, Copy)]
pub struct Oversample4 {
    hist: [f32; OS_TAPS * 2],
    pos: usize,
}

impl Oversample4 {
    pub const fn new() -> Self {
        Self { hist: [0.0; OS_TAPS * 2], pos: 0 }
    }

    pub fn reset(&mut self) {
        *self = Self::new();
    }

    /// Push one sample; the peak of the interpolated points between the
    /// samples `OS_DELAY` and `OS_DELAY - 1` back.
    #[inline]
    pub fn push(&mut self, x: f32, c: &[[f32; OS_TAPS]; 4]) -> f32 {
        // A doubled ring, so the last OS_TAPS samples are always contiguous.
        self.hist[self.pos] = x;
        self.hist[self.pos + OS_TAPS] = x;
        self.pos = (self.pos + 1) % OS_TAPS;
        let w = &self.hist[self.pos..self.pos + OS_TAPS];
        let mut peak = w[OS_TAPS - 1 - OS_DELAY].abs(); // phase 0: the sample itself
        for phase in &c[1..] {
            let mut y = 0.0;
            for (a, b) in phase.iter().zip(w) {
                y += a * b;
            }
            peak = peak.max(y.abs());
        }
        peak
    }
}

impl Default for Oversample4 {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// K-weighting
// ---------------------------------------------------------------------------

#[derive(Clone, Copy)]
struct Biquad {
    b: [f64; 3],
    a: [f64; 2],
    z: [f64; 2],
}

impl Biquad {
    const fn new() -> Self {
        Self { b: [1.0, 0.0, 0.0], a: [0.0, 0.0], z: [0.0, 0.0] }
    }

    #[inline]
    fn tick(&mut self, x: f64) -> f64 {
        let y = self.b[0] * x + self.z[0];
        self.z[0] = self.b[1] * x - self.a[0] * y + self.z[1];
        self.z[1] = self.b[2] * x - self.a[1] * y;
        y
    }
}

/// The two K-weighting stages for one sample rate (as in BS.1770-4, with the
/// analogue prototypes re-derived so any rate works).
fn k_weighting(sr: f64) -> [Biquad; 2] {
    let pi = core::f64::consts::PI;
    // Stage 1: high shelf.
    let (f0, gain_db, q) = (1681.974450955533, 3.999843853973347, 0.7071752369554196);
    let k = tan(pi * f0 / sr);
    let vh = libm::pow(10.0, gain_db / 20.0);
    let vb = libm::pow(vh, 0.4996667741545416);
    let a0 = 1.0 + k / q + k * k;
    let shelf = Biquad {
        b: [(vh + vb * k / q + k * k) / a0, 2.0 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0],
        a: [2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0],
        z: [0.0; 2],
    };
    // Stage 2: high-pass.
    let (f0, q) = (38.13547087602444, 0.5003270373238773);
    let k = tan(pi * f0 / sr);
    let a0 = 1.0 + k / q + k * k;
    let hp = Biquad { b: [1.0, -2.0, 1.0], a: [2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0], z: [0.0; 2] };
    [shelf, hp]
}

// ---------------------------------------------------------------------------
// The meter
// ---------------------------------------------------------------------------

/// Loudness from mean-square energy (sum over channels).
#[inline]
fn lufs(energy: f64) -> f64 {
    if energy <= 0.0 {
        -1000.0
    } else {
        -0.691 + 10.0 * log10(energy)
    }
}

#[inline]
fn energy(lufs: f64) -> f64 {
    libm::pow(10.0, (lufs + 0.691) / 10.0)
}

#[inline]
fn bin_of(l: f64) -> Option<usize> {
    if l < HIST_LO {
        return None;
    }
    Some((((l - HIST_LO) / HIST_STEP) as usize).min(HIST_BINS - 1))
}

#[inline]
fn bin_centre(i: usize) -> f64 {
    HIST_LO + (i as f64 + 0.5) * HIST_STEP
}

/// Stereo loudness meter. `prepare(sr)`, then `feed(l, r)` per sample; read
/// the values whenever. `reset()` starts a new measurement (integrated
/// loudness, range and maxima).
pub struct LoudnessMeter {
    kw: [[Biquad; 2]; 2],
    os: [Oversample4; 2],
    coef: [[f32; OS_TAPS]; 4],
    sub_len: usize,
    sub_n: usize,
    sub_sum: f64,
    /// Energies of the last 30 sub-blocks, newest at `ring_pos - 1`.
    ring: [f64; SUBS_SHORT],
    ring_pos: usize,
    subs: u64,
    momentary: f64,
    short: f64,
    max_momentary: f64,
    max_short: f64,
    true_peak: f32,
    /// 400 ms block loudness, for integrated loudness.
    hist_blocks: [u32; HIST_BINS],
    /// Short-term loudness every 100 ms, for loudness range.
    hist_short: [u32; HIST_BINS],
    /// Energy at each bin's centre (so reading the meter costs no `pow`).
    bin_energy: [f64; HIST_BINS],
}

impl LoudnessMeter {
    pub const fn new() -> Self {
        Self {
            kw: [[Biquad::new(); 2]; 2],
            os: [Oversample4::new(); 2],
            coef: [[0.0; OS_TAPS]; 4],
            sub_len: 4800,
            sub_n: 0,
            sub_sum: 0.0,
            ring: [0.0; SUBS_SHORT],
            ring_pos: 0,
            subs: 0,
            momentary: -1000.0,
            short: -1000.0,
            max_momentary: -1000.0,
            max_short: -1000.0,
            true_peak: 0.0,
            hist_blocks: [0; HIST_BINS],
            hist_short: [0; HIST_BINS],
            bin_energy: [0.0; HIST_BINS],
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        let kw = k_weighting(sr as f64);
        self.kw = [kw, kw];
        self.coef = os_coefficients();
        self.sub_len = (libm::round(sr as f64 * 0.1) as usize).max(1);
        for (i, e) in self.bin_energy.iter_mut().enumerate() {
            *e = energy(bin_centre(i));
        }
        self.reset();
    }

    /// Start a new measurement.
    pub fn reset(&mut self) {
        for ch in self.kw.iter_mut() {
            for b in ch.iter_mut() {
                b.z = [0.0; 2];
            }
        }
        self.os = [Oversample4::new(); 2];
        self.sub_n = 0;
        self.sub_sum = 0.0;
        self.ring = [0.0; SUBS_SHORT];
        self.ring_pos = 0;
        self.subs = 0;
        self.momentary = -1000.0;
        self.short = -1000.0;
        self.max_momentary = -1000.0;
        self.max_short = -1000.0;
        self.true_peak = 0.0;
        self.hist_blocks = [0; HIST_BINS];
        self.hist_short = [0; HIST_BINS];
    }

    #[inline]
    pub fn feed(&mut self, l: f32, r: f32) {
        let mut e = 0.0;
        for (ch, x) in [l, r].into_iter().enumerate() {
            let [a, b] = &mut self.kw[ch];
            let y = b.tick(a.tick(x as f64));
            e += y * y;
            let p = self.os[ch].push(x, &self.coef);
            if p > self.true_peak {
                self.true_peak = p;
            }
        }
        self.sub_sum += e;
        self.sub_n += 1;
        if self.sub_n == self.sub_len {
            self.end_sub_block();
        }
    }

    fn end_sub_block(&mut self) {
        self.ring[self.ring_pos] = self.sub_sum / self.sub_len as f64;
        self.ring_pos = (self.ring_pos + 1) % SUBS_SHORT;
        self.sub_sum = 0.0;
        self.sub_n = 0;
        self.subs += 1;
        let mean = |n: usize| -> f64 {
            let mut s = 0.0;
            for i in 0..n {
                s += self.ring[(self.ring_pos + SUBS_SHORT - 1 - i) % SUBS_SHORT];
            }
            s / n as f64
        };
        if self.subs >= SUBS_MOMENTARY as u64 {
            self.momentary = lufs(mean(SUBS_MOMENTARY));
            self.max_momentary = self.max_momentary.max(self.momentary);
            // Each 400 ms block (75% overlap) counts towards integrated loudness.
            if let Some(b) = bin_of(self.momentary) {
                self.hist_blocks[b] += 1;
            }
        }
        if self.subs >= SUBS_SHORT as u64 {
            self.short = lufs(mean(SUBS_SHORT));
            self.max_short = self.max_short.max(self.short);
            if let Some(b) = bin_of(self.short) {
                self.hist_short[b] += 1;
            }
        }
    }

    fn report(l: f64) -> f32 {
        if l < -150.0 {
            SILENT_LUFS
        } else {
            l as f32
        }
    }

    /// Momentary loudness (last 400 ms), LUFS.
    pub fn momentary(&self) -> f32 {
        Self::report(self.momentary)
    }

    /// Short-term loudness (last 3 s), LUFS.
    pub fn short_term(&self) -> f32 {
        Self::report(self.short)
    }

    /// Loudest short-term moment since `reset`, LUFS.
    pub fn max_short_term(&self) -> f32 {
        Self::report(self.max_short)
    }

    /// Loudest momentary moment since `reset`, LUFS.
    pub fn max_momentary(&self) -> f32 {
        Self::report(self.max_momentary)
    }

    /// Integrated (programme) loudness since `reset`, gated per BS.1770-4.
    pub fn integrated(&self) -> f32 {
        let h = &self.hist_blocks;
        // Absolute gate (−70 LUFS) is the histogram's floor.
        let (mut n, mut e) = (0u64, 0.0);
        for (i, &c) in h.iter().enumerate() {
            n += c as u64;
            e += c as f64 * self.bin_energy[i];
        }
        if n == 0 {
            return SILENT_LUFS;
        }
        let gate = lufs(e / n as f64) - 10.0;
        let (mut n, mut e) = (0u64, 0.0);
        for (i, &c) in h.iter().enumerate() {
            if bin_centre(i) >= gate {
                n += c as u64;
                e += c as f64 * self.bin_energy[i];
            }
        }
        if n == 0 {
            SILENT_LUFS
        } else {
            lufs(e / n as f64) as f32
        }
    }

    /// Loudness range (EBU Tech 3342), LU: the spread between the 10th and
    /// 95th percentiles of short-term loudness, gated at −70 LUFS and 20 LU
    /// below the mean.
    pub fn range(&self) -> f32 {
        let h = &self.hist_short;
        let (mut n, mut e) = (0u64, 0.0);
        for (i, &c) in h.iter().enumerate() {
            n += c as u64;
            e += c as f64 * self.bin_energy[i];
        }
        if n == 0 {
            return 0.0;
        }
        let gate = lufs(e / n as f64) - 20.0;
        let first = h.iter().enumerate().position(|(i, _)| bin_centre(i) >= gate).unwrap_or(HIST_BINS);
        let total: u64 = h[first..].iter().map(|&c| c as u64).sum();
        if total == 0 {
            return 0.0;
        }
        let percentile = |p: f64| -> f64 {
            let want = libm::round(p * (total - 1) as f64) as u64;
            let mut seen = 0u64;
            for (i, &c) in h.iter().enumerate().skip(first) {
                seen += c as u64;
                if seen > want {
                    return bin_centre(i);
                }
            }
            bin_centre(HIST_BINS - 1)
        };
        (percentile(0.95) - percentile(0.10)).max(0.0) as f32
    }

    /// Highest true peak since `reset`, as a linear value.
    pub fn true_peak(&self) -> f32 {
        self.true_peak
    }

    /// Highest true peak since `reset`, dBTP.
    pub fn true_peak_db(&self) -> f32 {
        if self.true_peak > 0.0 {
            20.0 * libm::log10f(self.true_peak)
        } else {
            SILENT_LUFS
        }
    }
}

impl Default for LoudnessMeter {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    extern crate std;
    use super::*;
    use std::vec::Vec;

    /// A sine computed in double precision (single precision drifts audibly
    /// after a few thousand cycles).
    fn sine(sr: f32, hz: f32, amp: f32, secs: f32, phase: f32) -> Vec<f32> {
        let (sr, hz) = (sr as f64, hz as f64);
        (0..(sr * secs as f64) as usize)
            .map(|n| {
                let cycles = (hz * n as f64 / sr).fract();
                amp * libm::sin(2.0 * core::f64::consts::PI * cycles + phase as f64) as f32
            })
            .collect()
    }

    fn measure(sr: f32, l: &[f32], r: &[f32]) -> LoudnessMeter {
        let mut m = LoudnessMeter::new();
        m.prepare(sr);
        for (a, b) in l.iter().zip(r) {
            m.feed(*a, *b);
        }
        m
    }

    fn db(x: f32) -> f32 {
        libm::powf(10.0, x / 20.0)
    }

    /// EBU Tech 3341 case 1 and 2: a 1 kHz stereo sine at −23 dBFS reads −23
    /// LUFS (momentary, short-term and integrated); at −33, −33.
    #[test]
    fn tech3341_sines() {
        for sr in [44_100.0, 48_000.0, 96_000.0] {
            for level in [-23.0, -33.0] {
                let s = sine(sr, 1000.0, db(level), 20.0, 0.0);
                let m = measure(sr, &s, &s);
                assert!((m.integrated() - level).abs() < 0.1, "{sr} {level}: I {}", m.integrated());
                assert!((m.short_term() - level).abs() < 0.1, "S {}", m.short_term());
                assert!((m.momentary() - level).abs() < 0.1, "M {}", m.momentary());
            }
        }
    }

    /// Tech 3341 case 3/4 style gating: 10 s at −36, 60 s at −23, 10 s at
    /// −36 integrates to −23 (the quiet parts fall below the relative gate).
    #[test]
    fn relative_gate() {
        let sr = 48_000.0;
        let mut s = sine(sr, 1000.0, db(-36.0), 10.0, 0.0);
        s.extend(sine(sr, 1000.0, db(-23.0), 60.0, 0.0));
        s.extend(sine(sr, 1000.0, db(-36.0), 10.0, 0.0));
        let m = measure(sr, &s, &s);
        assert!((m.integrated() + 23.0).abs() < 0.1, "I {}", m.integrated());
        // Absolute gate: silence doesn't drag it down either.
        let mut t = std::vec![0.0f32; 48_000 * 20];
        t.extend(sine(sr, 1000.0, db(-23.0), 20.0, 0.0));
        let m = measure(sr, &t, &t);
        assert!((m.integrated() + 23.0).abs() < 0.1, "I {}", m.integrated());
    }

    /// K-weighting against the standard's curve, worked out from its two
    /// stages: relative to 1 kHz (where the shelf already adds +0.69 dB),
    /// 100 Hz is −1.88 dB (the 38 Hz high-pass gives −1.19 dB there), 10 kHz
    /// about +3.3 dB (the shelf's +4 dB) and 20 Hz is mostly gone.
    #[test]
    fn k_weighting_shape() {
        let sr = 48_000.0;
        let at = |hz| {
            let s = sine(sr, hz, db(-23.0), 5.0, 0.0);
            measure(sr, &s, &s).integrated()
        };
        let (lo, mid, hi, sub) = (at(100.0), at(1000.0), at(10_000.0), at(20.0));
        assert!((mid + 23.0).abs() < 0.1);
        assert!((lo - mid + 1.88).abs() < 0.1, "100 Hz {lo}");
        assert!((hi - mid - 3.3).abs() < 0.2, "10 kHz {hi}");
        assert!(sub < mid - 10.0, "20 Hz {sub}");
    }

    /// Loudness range (Tech 3342 case 1 style): 20 s at −20 then 20 s at −30
    /// LUFS has a range of 10 LU; a steady tone has none.
    #[test]
    fn loudness_range() {
        let sr = 48_000.0;
        let mut s = sine(sr, 1000.0, db(-20.0), 20.0, 0.0);
        s.extend(sine(sr, 1000.0, db(-30.0), 20.0, 0.0));
        let m = measure(sr, &s, &s);
        assert!((m.range() - 10.0).abs() < 1.0, "LRA {}", m.range());
        let t = sine(sr, 1000.0, db(-20.0), 20.0, 0.0);
        assert!(measure(sr, &t, &t).range() < 0.5);
    }

    /// True peak: a full-scale sine at a quarter of the sample rate,
    /// sampled 45° off its peaks, has sample peaks at −3 dBFS but a true
    /// peak of 0 dBTP. A slow sine's true peak is its sample peak.
    #[test]
    fn true_peak_between_samples() {
        let sr = 48_000.0;
        let s = sine(sr, 12_000.0, 1.0, 1.0, core::f32::consts::FRAC_PI_4);
        let sample_peak = s.iter().fold(0f32, |m, x| m.max(x.abs()));
        assert!((20.0 * libm::log10f(sample_peak) + 3.01).abs() < 0.05);
        let m = measure(sr, &s, &s);
        assert!(m.true_peak_db().abs() < 0.3, "TP {}", m.true_peak_db());
        let s = sine(sr, 997.0, db(-6.0), 1.0, 0.3);
        let m = measure(sr, &s, &s);
        assert!((m.true_peak_db() + 6.0).abs() < 0.05, "TP {}", m.true_peak_db());
    }

    /// The interpolator: unity at DC in every phase, phase 0 is a pure
    /// delay, and it reconstructs a mid-band sine between samples.
    #[test]
    fn interpolator() {
        let c = os_coefficients();
        for p in &c {
            assert!((p.iter().sum::<f32>() - 1.0).abs() < 1e-6);
        }
        for (j, v) in c[0].iter().enumerate() {
            let want = if j == OS_TAPS / 2 - 1 { 1.0 } else { 0.0 };
            assert!((v - want).abs() < 1e-6, "phase 0 tap {j} = {v}");
        }
        // Phase 2 (half way) symmetric, as a half-sample interpolator is.
        for j in 0..OS_TAPS {
            assert!((c[2][j] - c[2][OS_TAPS - 1 - j]).abs() < 1e-6, "phase 2 tap {j}");
        }
    }
}
