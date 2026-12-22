//! Mixer and pedal effects: EQ, tape echo, hall reverb, bus compressor,
//! limiter and meters. All stereo-capable, allocation-free and sized for
//! sample rates up to 96 kHz.

use crate::math::{clamp, expf, one_pole_coef, powf, tanf, tanhf, PI};
use libm::{cosf, log10f, sinf, sqrtf};

use crate::smooth::Smoothed;
use crate::loudness::{os_coefficients, Oversample4, OS_DELAY, OS_TAPS};

#[inline]
pub fn db_to_gain(db: f32) -> f32 {
    powf(10.0, db / 20.0)
}

#[inline]
pub fn gain_to_db(g: f32) -> f32 {
    20.0 * log10f(g.max(1e-6))
}

// ---------------------------------------------------------------------------
// Biquad (RBJ cookbook) and a three-band EQ
// ---------------------------------------------------------------------------

#[derive(Clone, Copy)]
pub struct Biquad {
    b0: f32,
    b1: f32,
    b2: f32,
    a1: f32,
    a2: f32,
    z1: [f32; 2],
    z2: [f32; 2],
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Shape {
    LowShelf,
    Peak,
    HighShelf,
}

impl Biquad {
    pub const fn new() -> Self {
        Self { b0: 1.0, b1: 0.0, b2: 0.0, a1: 0.0, a2: 0.0, z1: [0.0; 2], z2: [0.0; 2] }
    }

    pub fn set(&mut self, shape: Shape, freq: f32, q: f32, gain_db: f32, sr: f32) {
        let a = powf(10.0, gain_db / 40.0);
        let w = 2.0 * PI * clamp(freq, 10.0, sr * 0.45) / sr;
        let (cw, sw) = (cosf(w), sinf(w));
        let (b0, b1, b2, a0, a1, a2) = match shape {
            Shape::Peak => {
                let alpha = sw / (2.0 * q);
                (1.0 + alpha * a, -2.0 * cw, 1.0 - alpha * a, 1.0 + alpha / a, -2.0 * cw, 1.0 - alpha / a)
            }
            Shape::LowShelf | Shape::HighShelf => {
                let alpha = sw / 2.0 * sqrtf(2.0);
                let sa = 2.0 * sqrtf(a) * alpha;
                if shape == Shape::LowShelf {
                    (
                        a * ((a + 1.0) - (a - 1.0) * cw + sa),
                        2.0 * a * ((a - 1.0) - (a + 1.0) * cw),
                        a * ((a + 1.0) - (a - 1.0) * cw - sa),
                        (a + 1.0) + (a - 1.0) * cw + sa,
                        -2.0 * ((a - 1.0) + (a + 1.0) * cw),
                        (a + 1.0) + (a - 1.0) * cw - sa,
                    )
                } else {
                    (
                        a * ((a + 1.0) + (a - 1.0) * cw + sa),
                        -2.0 * a * ((a - 1.0) + (a + 1.0) * cw),
                        a * ((a + 1.0) + (a - 1.0) * cw - sa),
                        (a + 1.0) - (a - 1.0) * cw + sa,
                        2.0 * ((a - 1.0) - (a + 1.0) * cw),
                        (a + 1.0) - (a - 1.0) * cw - sa,
                    )
                }
            }
        };
        self.b0 = b0 / a0;
        self.b1 = b1 / a0;
        self.b2 = b2 / a0;
        self.a1 = a1 / a0;
        self.a2 = a2 / a0;
    }

    /// Process channel `c` (0 or 1).
    #[inline]
    pub fn tick(&mut self, x: f32, c: usize) -> f32 {
        let y = self.b0 * x + self.z1[c];
        self.z1[c] = self.b1 * x - self.a1 * y + self.z2[c];
        self.z2[c] = self.b2 * x - self.a2 * y;
        y
    }
}

impl Default for Biquad {
    fn default() -> Self {
        Self::new()
    }
}

/// Low shelf at 120 Hz, mid peak at 1 kHz, high shelf at 8 kHz; ±12 dB each.
pub struct Eq3 {
    bands: [Biquad; 3],
    gains: [f32; 3],
    flat: bool,
    sr: f32,
}

impl Eq3 {
    pub const fn new() -> Self {
        Self { bands: [Biquad::new(); 3], gains: [0.0; 3], flat: true, sr: 48_000.0 }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.update();
    }

    /// `band` 0 low, 1 mid, 2 high; gain in dB.
    pub fn set_gain(&mut self, band: usize, db: f32) {
        if band < 3 {
            self.gains[band] = clamp(db, -12.0, 12.0);
            self.update();
        }
    }

    fn update(&mut self) {
        self.bands[0].set(Shape::LowShelf, 120.0, 0.7, self.gains[0], self.sr);
        self.bands[1].set(Shape::Peak, 1000.0, 0.7, self.gains[1], self.sr);
        self.bands[2].set(Shape::HighShelf, 8000.0, 0.7, self.gains[2], self.sr);
        let flat = self.gains.iter().all(|g| g.abs() < 0.05);
        if flat && !self.flat {
            for band in &mut self.bands {
                band.z1 = [0.; 2];
                band.z2 = [0.; 2];
            }
        }
        self.flat = flat;
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        if self.flat {
            return (l, r);
        }
        let (mut l, mut r) = (l, r);
        for b in self.bands.iter_mut() {
            l = b.tick(l, 0);
            r = b.tick(r, 1);
        }
        (l, r)
    }
}

impl Default for Eq3 {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// Tape echo
// ---------------------------------------------------------------------------

const RIGHT_STRETCH: f32 = 1.012;
const WOW_SECONDS: f32 = 0.0025;
const FLUTTER: f32 = 0.15;
const DELAY_LEN: usize = 1 << 18; // ~2.7 s at 96 kHz

/// A Space Echo-style tape delay: one long delay line read with wow and
/// flutter, feedback through tape-like filtering and saturation. Changing the
/// time glides like a tape motor changing speed.
pub struct TapeEcho {
    buf: [f32; DELAY_LEN],
    w: usize,
    sr: f32,
    time: f32,
    time_target: f32,
    time_coef: f32,
    pub feedback: f32,
    tone_coef: f32,
    lp: f32,
    hp: f32,
    hp_coef: f32,
    wow: f32,
    wow_phase: f32,
    flutter_phase: f32,
}

impl TapeEcho {
    pub const fn new() -> Self {
        Self {
            buf: [0.0; DELAY_LEN],
            w: 0,
            sr: 48_000.0,
            time: 12_000.0,
            time_target: 12_000.0,
            time_coef: 0.0,
            feedback: 0.45,
            tone_coef: 0.3,
            lp: 0.0,
            hp: 0.0,
            hp_coef: 0.02,
            wow: 0.3,
            wow_phase: 0.0,
            flutter_phase: 0.0,
        }
    }

    /// Initialise in place, for a large static that mustn't be built on the
    /// stack or stored as literal zeros in a binary.
    ///
    /// # Safety
    /// `p` must be valid for writes and properly aligned.
    pub unsafe fn init_at(p: *mut Self) {
        // Every field is plain numbers, so all-zero is a valid value.
        core::ptr::write_bytes(p, 0, 1);
        let e = &mut *p;
        e.sr = 48_000.0;
        e.time = 12_000.0;
        e.time_target = 12_000.0;
        e.feedback = 0.45;
        e.tone_coef = 0.3;
        e.hp_coef = 0.02;
        e.wow = 0.3;
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.buf.fill(0.0);
        self.w = 0;
        self.time_coef = one_pole_coef(0.25, sr); // tape-speed glide
        self.hp_coef = 1.0 - expf(-2.0 * PI * 120.0 / sr);
        self.set_tone(0.5);
    }

    /// Delay time in seconds.
    pub fn set_time(&mut self, seconds: f32) {
        // Reserve both modulation peaks even if wow is turned up later.
        let margin = self.sr * WOW_SECONDS * (1. + FLUTTER);
        let max = ((DELAY_LEN - 2) as f32 - margin) / RIGHT_STRETCH;
        self.time_target = clamp(seconds * self.sr, 16., max);
    }

    /// Jump straight to the target time (no tape-speed glide), e.g. at start.
    pub fn snap_time(&mut self) {
        self.time = self.time_target;
    }

    /// 0 dark (worn tape) .. 1 bright.
    pub fn set_tone(&mut self, t: f32) {
        let fc = 1200.0 * powf(2.0, clamp(t, 0.0, 1.0) * 3.0); // 1.2 kHz .. 9.6 kHz
        self.tone_coef = 1.0 - expf(-2.0 * PI * fc / self.sr);
    }

    pub fn set_wow(&mut self, w: f32) {
        self.wow = clamp(w, 0.0, 1.0);
    }

    #[inline]
    fn read(&self, d: f32) -> f32 {
        // Only read history we still hold. One wrap then always suffices.
        let pos = self.w as f32 - clamp(d, 1., (DELAY_LEN - 1) as f32);
        let pos = if pos < 0.0 { pos + DELAY_LEN as f32 } else { pos };
        let i = pos as usize;
        let f = pos - i as f32;
        let a = self.buf[i & (DELAY_LEN - 1)];
        let b = self.buf[(i + 1) & (DELAY_LEN - 1)];
        a + (b - a) * f
    }

    /// Mono in, stereo wet out.
    #[inline]
    pub fn tick(&mut self, x: f32) -> (f32, f32) {
        self.time += (self.time_target - self.time) * self.time_coef;
        self.wow_phase += 0.55 / self.sr;
        if self.wow_phase >= 1.0 {
            self.wow_phase -= 1.0;
        }
        self.flutter_phase += 6.3 / self.sr;
        if self.flutter_phase >= 1.0 {
            self.flutter_phase -= 1.0;
        }
        let wow = sinf(2.0 * PI * self.wow_phase);
        let flutter = sinf(2.0 * PI * self.flutter_phase);
        let depth = self.wow * self.sr * WOW_SECONDS;
        let mod_l = depth * wow + depth * FLUTTER * flutter;
        let mod_r = depth * sinf(2.0 * PI * (self.wow_phase + 0.25)) + depth * FLUTTER * flutter;

        let tap = self.read(self.time + mod_l);
        let tap_r = self.read(self.time * RIGHT_STRETCH + mod_r);
        // Feedback path: tape filtering and gentle saturation.
        self.lp += (tap - self.lp) * self.tone_coef;
        self.hp += (self.lp - self.hp) * self.hp_coef;
        let fb = tanhf((self.lp - self.hp) * self.feedback * 1.1);
        self.buf[self.w] = tanhf(x + fb);
        self.w = (self.w + 1) & (DELAY_LEN - 1);
        (tap, tap_r)
    }
}

impl Default for TapeEcho {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// Hall reverb (Freeverb topology)
// ---------------------------------------------------------------------------

const COMB_MAX: usize = 4096;
const AP_MAX: usize = 2048;
const COMBS: [usize; 8] = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
const APS: [usize; 4] = [556, 441, 341, 225];
const SPREAD: usize = 23;

#[derive(Clone, Copy)]
struct Comb {
    buf: [f32; COMB_MAX],
    len: usize,
    i: usize,
    store: f32,
}

impl Comb {
    const fn new() -> Self {
        Self { buf: [0.0; COMB_MAX], len: 1000, i: 0, store: 0.0 }
    }
    #[inline]
    fn tick(&mut self, x: f32, feedback: f32, damp: f32) -> f32 {
        let out = self.buf[self.i];
        self.store = out * (1.0 - damp) + self.store * damp;
        self.buf[self.i] = x + self.store * feedback;
        self.i += 1;
        if self.i >= self.len {
            self.i = 0;
        }
        out
    }
}

#[derive(Clone, Copy)]
struct Allpass {
    buf: [f32; AP_MAX],
    len: usize,
    i: usize,
}

impl Allpass {
    const fn new() -> Self {
        Self { buf: [0.0; AP_MAX], len: 500, i: 0 }
    }
    #[inline]
    fn tick(&mut self, x: f32) -> f32 {
        let b = self.buf[self.i];
        self.buf[self.i] = x + b * 0.5;
        self.i += 1;
        if self.i >= self.len {
            self.i = 0;
        }
        b - x
    }
}

/// Stereo hall reverb after Jezar's Freeverb: eight parallel damped combs
/// and four series all-passes per side, the right side slightly detuned.
pub struct Hall {
    combs: [[Comb; 8]; 2],
    aps: [[Allpass; 4]; 2],
    feedback: f32,
    damp: f32,
}

impl Hall {
    pub const fn new() -> Self {
        Self { combs: [[Comb::new(); 8]; 2], aps: [[Allpass::new(); 4]; 2], feedback: 0.84, damp: 0.2 }
    }

    /// Initialise in place (see `TapeEcho::init_at`).
    ///
    /// # Safety
    /// `p` must be valid for writes and properly aligned.
    pub unsafe fn init_at(p: *mut Self) {
        core::ptr::write_bytes(p, 0, 1);
        let h = &mut *p;
        h.feedback = 0.84;
        h.damp = 0.2;
    }

    pub fn prepare(&mut self, sr: f32) {
        let scale = sr / 44_100.0;
        for (side, (combs, aps)) in self.combs.iter_mut().zip(self.aps.iter_mut()).enumerate() {
            let extra = if side == 1 { SPREAD } else { 0 };
            for (c, len) in combs.iter_mut().zip(COMBS) {
                c.buf.fill(0.0);
                c.i = 0;
                c.store = 0.0;
                c.len = (((len + extra) as f32 * scale) as usize).clamp(1, COMB_MAX);
            }
            for (a, len) in aps.iter_mut().zip(APS) {
                a.buf.fill(0.0);
                a.i = 0;
                a.len = (((len + extra) as f32 * scale) as usize).clamp(1, AP_MAX);
            }
        }
    }

    /// `size` 0..1 (room to hall), `damp` 0..1 (bright to dark).
    pub fn set(&mut self, size: f32, damp: f32) {
        self.feedback = 0.7 + clamp(size, 0.0, 1.0) * 0.28;
        self.damp = clamp(damp, 0.0, 1.0) * 0.4;
    }

    /// Mono in, stereo wet out.
    #[inline]
    pub fn tick(&mut self, x: f32) -> (f32, f32) {
        let input = x * 0.015;
        let mut out = [0.0f32; 2];
        for ((combs, aps), o) in self.combs.iter_mut().zip(self.aps.iter_mut()).zip(out.iter_mut()) {
            let mut s = 0.0;
            for c in combs.iter_mut() {
                s += c.tick(input, self.feedback, self.damp);
            }
            for a in aps.iter_mut() {
                s = a.tick(s);
            }
            *o = s * 3.0;
        }
        (out[0], out[1])
    }
}

impl Default for Hall {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// Bus compressor and limiter
// ---------------------------------------------------------------------------

/// Attack times Glue offers, in seconds (a stepped control, like a bus
/// compressor's): 0.1, 0.3, 1, 3, 10 and 30 ms.
pub const GLUE_ATTACKS: [f32; 6] = [0.0001, 0.0003, 0.001, 0.003, 0.01, 0.03];
/// Ratios Glue offers.
pub const GLUE_RATIOS: [f32; 3] = [2.0, 4.0, 10.0];
/// Soft-knee width, dB.
const GLUE_KNEE: f32 = 6.0;
/// The detector's high-pass, Hz: below this the kick doesn't drive Glue.
const GLUE_HPF_HZ: f32 = 100.0;

/// High-pass biquad for Glue's detector (Butterworth, transposed form II).
#[derive(Clone, Copy)]
struct Hp2 {
    b: [f32; 3],
    a: [f32; 2],
    z: [f32; 2],
}

impl Hp2 {
    const fn new() -> Self {
        Self { b: [1.0, 0.0, 0.0], a: [0.0, 0.0], z: [0.0; 2] }
    }

    fn set(&mut self, hz: f32, sr: f32) {
        let k = tanf(PI * hz / sr);
        let q = core::f32::consts::FRAC_1_SQRT_2;
        let n = 1.0 / (1.0 + k / q + k * k);
        self.b = [n, -2.0 * n, n];
        self.a = [2.0 * (k * k - 1.0) * n, (1.0 - k / q + k * k) * n];
    }

    #[inline]
    fn tick(&mut self, x: f32) -> f32 {
        let y = self.b[0] * x + self.z[0];
        self.z[0] = self.b[1] * x - self.a[0] * y + self.z[1];
        self.z[1] = self.b[2] * x - self.a[1] * y;
        y
    }
}

/// Stereo-linked bus compressor for gluing the mix.
///
/// The gain is worked out from the level each sample (a soft knee 6 dB
/// wide around the threshold, then the ratio), then smoothed: it rises with
/// the attack time and falls with the release, so the attack really is the
/// time it takes to clamp down. Optional parts:
///
/// - **Detector high-pass** (100 Hz, on by default): the kick and sub
///   still pass through untouched, but can't pump the whole mix.
/// - **Auto release**: a fast release (80 ms) for single hits and a slow
///   one (1.2 s) that builds up under sustained loudness, so it recovers
///   quickly from a snare but doesn't breathe on a held chord.
/// - **Mix**: blend the compressed signal with the dry one (parallel
///   compression: punch with the weight kept).
///
/// `squash` sets the threshold (0 = 0 dB, 1 = −24 dB); make-up gain is
/// automatic (half the reduction a full-scale signal would get).
pub struct Glue {
    sr: f32,
    squash: f32,
    release_knob: f32,
    threshold: f32,
    ratio: f32,
    attack_i: usize,
    attack: f32,
    release: f32,
    auto: bool,
    fast_release: f32,
    slow_attack: f32,
    slow_release: f32,
    hpf_on: bool,
    hp: [Hp2; 2],
    gr_fast: f32,
    gr_slow: f32,
    gr_db: f32,
    makeup: f32,
    mix: Smoothed,
}

impl Glue {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            squash: 0.4,
            release_knob: 0.4,
            threshold: -9.6,
            ratio: 4.0,
            attack_i: 4,
            attack: 0.0,
            release: 0.0,
            auto: false,
            fast_release: 0.0,
            slow_attack: 0.0,
            slow_release: 0.0,
            hpf_on: true,
            hp: [Hp2::new(); 2],
            gr_fast: 0.0,
            gr_slow: 0.0,
            gr_db: 0.0,
            makeup: 1.0,
            mix: Smoothed::new(1.0),
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.attack = one_pole_coef(GLUE_ATTACKS[self.attack_i], sr);
        self.fast_release = one_pole_coef(0.08, sr);
        self.slow_attack = one_pole_coef(0.3, sr);
        self.slow_release = one_pole_coef(1.2, sr);
        for h in self.hp.iter_mut() {
            h.set(GLUE_HPF_HZ, sr);
        }
        self.mix.prepare(sr, 0.02);
        self.set(self.squash, self.release_knob);
    }

    /// `squash` 0..1 (threshold 0 .. −24 dB), `release` 0..1 (50 ms .. 600 ms).
    pub fn set(&mut self, squash: f32, release: f32) {
        self.squash = clamp(squash, 0.0, 1.0);
        self.release_knob = clamp(release, 0.0, 1.0);
        self.threshold = -24.0 * self.squash;
        self.release = one_pole_coef(0.05 + self.release_knob * 0.55, self.sr);
        self.makeup = db_to_gain(-self.threshold * (1.0 - 1.0 / self.ratio) * 0.5);
    }

    /// Attack, as an index into `GLUE_ATTACKS`.
    pub fn set_attack(&mut self, i: f32) {
        self.attack_i = (clamp(i, 0.0, (GLUE_ATTACKS.len() - 1) as f32) + 0.5) as usize;
        self.attack = one_pole_coef(GLUE_ATTACKS[self.attack_i], self.sr);
    }

    /// Ratio, as an index into `GLUE_RATIOS`.
    pub fn set_ratio(&mut self, i: f32) {
        let i = (clamp(i, 0.0, (GLUE_RATIOS.len() - 1) as f32) + 0.5) as usize;
        self.ratio = GLUE_RATIOS[i];
        self.set(self.squash, self.release_knob);
    }

    pub fn set_hpf(&mut self, on: bool) {
        self.hpf_on = on;
    }

    pub fn set_auto(&mut self, on: bool) {
        self.auto = on;
    }

    /// Wet/dry, 0..1 (1 = fully compressed).
    pub fn set_mix(&mut self, v: f32) {
        self.mix.set(clamp(v, 0.0, 1.0));
    }

    /// Gain reduction in dB (positive), for the meter.
    pub fn reduction(&self) -> f32 {
        self.gr_db
    }

    /// Static curve: reduction in dB for a level `over` dB above threshold.
    #[inline]
    fn curve(&self, over: f32) -> f32 {
        let slope = 1.0 - 1.0 / self.ratio;
        let w = GLUE_KNEE;
        if over <= -w / 2.0 {
            0.0
        } else if over >= w / 2.0 {
            over * slope
        } else {
            let t = over + w / 2.0;
            slope * t * t / (2.0 * w)
        }
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        let (dl, dr) = if self.hpf_on { (self.hp[0].tick(l), self.hp[1].tick(r)) } else { (l, r) };
        let level = gain_to_db(dl.abs().max(dr.abs()));
        let want = self.curve(level - self.threshold);

        let rel = if self.auto { self.fast_release } else { self.release };
        let c = if want > self.gr_fast { self.attack } else { rel };
        self.gr_fast += (want - self.gr_fast) * c;
        self.gr_db = if self.auto {
            let c = if want > self.gr_slow { self.slow_attack } else { self.slow_release };
            self.gr_slow += (want - self.gr_slow) * c;
            self.gr_fast.max(self.gr_slow)
        } else {
            self.gr_fast
        };

        let g = db_to_gain(-self.gr_db) * self.makeup;
        let m = self.mix.tick();
        let wet = g * m + (1.0 - m);
        (l * wet, r * wet)
    }
}

impl Default for Glue {
    fn default() -> Self {
        Self::new()
    }
}

/// Longest look-ahead and delay, in samples (1.5 ms at 192 kHz plus the
/// oversampler's delay, with room to spare).
const WALL_MAX: usize = 512;

/// True-peak limiter with look-ahead.
///
/// The audio is delayed by `latency()` samples (1.5 ms plus the true-peak
/// detector's delay) so the gain can come down smoothly *before* a peak
/// arrives. Peaks are found on the 4× oversampled signal, so the output's
/// true peak stays under the ceiling, not just its samples.
///
/// The gain path: the gain each sample needs (ceiling / true peak), which
/// may drop at once but rises with a release of 60–200 ms (slower after
/// sustained limiting, so it doesn't pump); then the lowest of those over
/// the look-ahead window; then a moving average over the same window, which
/// ramps the gain down linearly and reaches the needed value exactly as the
/// peak passes.
///
/// With `limit` off it still delays (so switching it never shifts the
/// timing or clicks) and only a hard clamp at 0 dBFS remains, which music
/// never reaches.
pub struct Wall {
    coef: [[f32; OS_TAPS]; 4],
    os: [Oversample4; 2],
    ceiling: f32,
    push: f32,
    /// Look-ahead in samples.
    n: usize,
    delay: [[f32; WALL_MAX]; 2],
    dpos: usize,
    env: f32,
    rel_fast: f32,
    rel_slow: f32,
    busy: f32,
    busy_coef: f32,
    // Running minimum over the window: a monotonic queue in a ring.
    q_val: [f32; WALL_MAX],
    q_idx: [u32; WALL_MAX],
    q_head: usize,
    q_len: usize,
    t: u32,
    // Moving average of the minimum.
    boxbuf: [f32; WALL_MAX],
    box_pos: usize,
    box_sum: f64,
    gain: f32,
    min_gain: f32,
}

impl Wall {
    pub const fn new() -> Self {
        Self {
            coef: [[0.0; OS_TAPS]; 4],
            os: [Oversample4::new(); 2],
            ceiling: 0.891_250_9, // -1 dBTP
            push: 1.0,
            n: 72,
            delay: [[0.0; WALL_MAX]; 2],
            dpos: 0,
            env: 1.0,
            rel_fast: 0.0,
            rel_slow: 0.0,
            busy: 0.0,
            busy_coef: 0.0,
            q_val: [0.0; WALL_MAX],
            q_idx: [0; WALL_MAX],
            q_head: 0,
            q_len: 0,
            t: 0,
            boxbuf: [1.0; WALL_MAX],
            box_pos: 0,
            box_sum: 72.0,
            gain: 1.0,
            min_gain: 1.0,
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.coef = os_coefficients();
        self.n = (libm::roundf(0.0015 * sr) as usize).clamp(1, WALL_MAX - OS_DELAY - 8);
        self.rel_fast = one_pole_coef(0.06, sr);
        self.rel_slow = one_pole_coef(0.2, sr);
        self.busy_coef = one_pole_coef(1.0, sr);
        self.reset();
    }

    /// Clear the delay line and the gain state.
    pub fn reset(&mut self) {
        self.os = [Oversample4::new(); 2];
        self.delay = [[0.0; WALL_MAX]; 2];
        self.dpos = 0;
        self.env = 1.0;
        self.busy = 0.0;
        self.q_head = 0;
        self.q_len = 0;
        self.t = 0;
        self.boxbuf = [1.0; WALL_MAX];
        self.box_pos = 0;
        self.box_sum = self.n as f64;
        self.gain = 1.0;
        self.min_gain = 1.0;
    }

    /// Ceiling in dBTP (-12 .. 0).
    pub fn set_ceiling(&mut self, db: f32) {
        self.ceiling = db_to_gain(clamp(db, -12.0, 0.0));
    }

    /// Gain into the limiter in dB (-24 .. +24): the export's loudness
    /// target sets it; it isn't saved in songs.
    pub fn set_push(&mut self, db: f32) {
        self.push = db_to_gain(clamp(db, -24.0, 24.0));
    }

    /// Samples the audio is delayed by.
    pub fn latency(&self) -> usize {
        self.n + OS_DELAY - 1
    }

    /// Gain reduction now, dB (positive).
    pub fn reduction(&self) -> f32 {
        -gain_to_db(self.gain)
    }

    /// Most gain reduction since the last call, dB (positive); then resets.
    pub fn take_max_reduction(&mut self) -> f32 {
        let r = -gain_to_db(self.min_gain);
        self.min_gain = 1.0;
        r
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32, limit: bool) -> (f32, f32) {
        let (l, r) = (l * self.push, r * self.push);
        let peak = self.os[0].push(l, &self.coef).max(self.os[1].push(r, &self.coef));
        let need = if limit && peak > self.ceiling { self.ceiling / peak } else { 1.0 };

        // Down at once, up with a release that slows after sustained limiting.
        if need < self.env {
            self.env = need;
        } else {
            let rel = self.rel_fast + (self.rel_slow - self.rel_fast) * self.busy;
            self.env += (need - self.env) * rel;
        }
        self.busy += (if self.env < 0.97 { 1.0 } else { 0.0 } - self.busy) * self.busy_coef;

        // Lowest needed gain over the last n + 1 samples.
        let e = self.env;
        while self.q_len > 0 && self.q_val[(self.q_head + self.q_len - 1) % WALL_MAX] >= e {
            self.q_len -= 1;
        }
        let back = (self.q_head + self.q_len) % WALL_MAX;
        self.q_val[back] = e;
        self.q_idx[back] = self.t;
        self.q_len += 1;
        while self.t.wrapping_sub(self.q_idx[self.q_head]) > self.n as u32 {
            self.q_head = (self.q_head + 1) % WALL_MAX;
            self.q_len -= 1;
        }
        let hold = self.q_val[self.q_head];
        self.t = self.t.wrapping_add(1);

        // Moving average over n samples: a linear ramp into each peak.
        self.box_sum += hold as f64 - self.boxbuf[self.box_pos] as f64;
        self.boxbuf[self.box_pos] = hold;
        self.box_pos = (self.box_pos + 1) % self.n;
        let g = ((self.box_sum / self.n as f64) as f32).min(1.0);
        self.gain = g;
        if g < self.min_gain {
            self.min_gain = g;
        }

        // The audio, delayed to meet its gain: a sample's peaks are judged
        // OS_DELAY - 1 and OS_DELAY samples after it enters, and the gain
        // that covers them comes n samples after that.
        let d = self.latency();
        self.delay[0][self.dpos] = l;
        self.delay[1][self.dpos] = r;
        let rp = (self.dpos + WALL_MAX - d) % WALL_MAX;
        self.dpos = (self.dpos + 1) % WALL_MAX;
        let (dl, dr) = (self.delay[0][rp], self.delay[1][rp]);
        (clamp(dl * g, -1.0, 1.0), clamp(dr * g, -1.0, 1.0))
    }
}

impl Default for Wall {
    fn default() -> Self {
        Self::new()
    }
}

/// Peak meter with hold: `take()` returns the highest peak since the last
/// call, then resets.
#[derive(Clone, Copy)]
pub struct PeakMeter {
    peak: f32,
}

impl PeakMeter {
    pub const fn new() -> Self {
        Self { peak: 0.0 }
    }
    #[inline]
    pub fn feed(&mut self, x: f32) {
        let a = x.abs();
        if a > self.peak {
            self.peak = a;
        }
    }
    pub fn take(&mut self) -> f32 {
        let p = self.peak;
        self.peak = 0.0;
        p
    }
}

impl Default for PeakMeter {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod effect_tests {
    use super::*;

    #[test]
    fn flat_eq_does_not_replay_old_audio() {
        let mut eq = Eq3::new();
        eq.set_gain(0, 12.);
        eq.tick(1., -1.);
        eq.set_gain(0, 0.);
        assert_eq!(eq.tick(0.25, -0.25), (0.25, -0.25));
        eq.set_gain(0, 12.);
        assert_eq!(eq.tick(0., 0.), (0., 0.));
    }

    #[test]
    fn stretched_tap_and_full_wow_fit_inside_history() {
        let mut echo = TapeEcho::new();
        for sr in [44100., 48000., 96000., 192000.] {
            echo.prepare(sr);
            echo.set_time(100.);
            echo.snap_time();
            echo.set_wow(1.);
            assert!(echo.time * RIGHT_STRETCH + sr * WOW_SECONDS * (1. + FLUTTER) < DELAY_LEN as f32);
            echo.w = 0;
            echo.buf[1] = 0.25;
            echo.buf[2] = 0.75;
            assert_eq!(echo.read(DELAY_LEN as f32 - 1.5), 0.5);
            assert_eq!(echo.read(DELAY_LEN as f32 + 3000.), 0.25);
        }
    }
}

#[cfg(test)]
mod wall_tests {
    extern crate std;
    use super::*;
    use crate::loudness::LoudnessMeter;
    use std::vec::Vec;

    const SR: f32 = 48_000.0;

    fn wall(ceiling_db: f32) -> Wall {
        let mut w = Wall::new();
        w.prepare(SR);
        w.set_ceiling(ceiling_db);
        w
    }

    fn run(w: &mut Wall, x: &[f32], limit: bool) -> Vec<f32> {
        // Push the input, then enough silence to flush the delay.
        let mut out = Vec::new();
        for &s in x.iter().chain(core::iter::repeat_n(&0.0, w.latency() + 8)) {
            out.push(w.tick(s, s, limit).0);
        }
        out
    }

    fn true_peak_db(x: &[f32]) -> f32 {
        let mut m = LoudnessMeter::new();
        m.prepare(SR);
        for &s in x {
            m.feed(s, s);
        }
        m.true_peak_db()
    }

    fn noise(n: usize, amp: f32) -> Vec<f32> {
        let mut seed = 0x1234_5678u32;
        (0..n)
            .map(|_| {
                seed ^= seed << 13;
                seed ^= seed >> 17;
                seed ^= seed << 5;
                amp * (seed as f32 / u32::MAX as f32 * 2.0 - 1.0)
            })
            .collect()
    }

    /// Hostile material, well over the ceiling: the output's true peak (as
    /// the loudness meter measures it) stays at or under the ceiling.
    #[test]
    fn holds_the_true_peak_ceiling() {
        let n = 48_000;
        let square: Vec<f32> = (0..n).map(|i| if (i / 60) % 2 == 0 { 2.0 } else { -2.0 }).collect();
        let quarter: Vec<f32> = (0..n).map(|i| 3.0 * libm::sinf(core::f32::consts::FRAC_PI_2 * i as f32 + 0.785)).collect();
        let clicks: Vec<f32> = (0..n).map(|i| if i % 997 == 0 { 4.0 } else { 0.01 }).collect();
        let bursts: Vec<f32> = (0..n).map(|i| if (i / 4000) % 2 == 0 { 0.05 } else { 3.0 * libm::sinf(i as f32 * 0.31) }).collect();
        for (name, x) in [("square", square), ("quarter-rate sine", quarter), ("clicks", clicks), ("loud noise", noise(n, 4.0)), ("bursts", bursts)] {
            for ceiling in [-1.0, -0.3, -6.0] {
                let out = run(&mut wall(ceiling), &x, true);
                let tp = true_peak_db(&out);
                assert!(tp <= ceiling + 0.1, "{name} at {ceiling} dBTP: true peak {tp}");
                assert!(out.iter().all(|s| s.is_finite()));
            }
        }
    }

    /// Below the ceiling it's transparent: the output is the input, delayed
    /// by exactly `latency()` samples (1.5 ms + the detector's 7).
    #[test]
    fn transparent_and_delayed_below_the_ceiling() {
        let mut w = wall(-1.0);
        assert_eq!(w.latency(), 72 + 7);
        let x: Vec<f32> = (0..4000).map(|i| 0.5 * libm::sinf(i as f32 * 0.05)).collect();
        let out = run(&mut w, &x, true);
        for (i, &s) in x.iter().enumerate() {
            assert!((out[i + w.latency()] - s).abs() < 1e-6, "sample {i}");
        }
        assert!(w.take_max_reduction() < 1e-4);
    }

    /// Look-ahead: a sudden loud hit after quiet is turned down before it
    /// arrives, so the first loud output sample is already under the
    /// ceiling and the gain was ramping during the quiet samples before it.
    #[test]
    fn gain_comes_down_before_the_hit() {
        let mut w = wall(-1.0);
        let mut x = std::vec![0.1f32; 2000];
        x.extend(std::vec![1.8f32; 2000]);
        let out = run(&mut w, &x, true);
        let hit = 2000 + w.latency();
        let ceil = db_to_gain(-1.0);
        assert!(out[hit] <= ceil + 1e-4, "first loud sample {}", out[hit]);
        // The quiet samples just before were already turned down...
        assert!(out[hit - 10] < 0.1 * 0.9, "quiet sample before the hit {}", out[hit - 10]);
        // ...gradually, not in one step.
        let steps: Vec<f32> = (hit - 72..hit).map(|i| out[i] / 0.1).collect();
        for p in steps.windows(2) {
            assert!(p[0] - p[1] < 0.02, "gain fell too fast: {p:?}");
        }
    }

    /// Off: still delayed (so switching never shifts timing), nothing
    /// changed, except overs are clamped at 0 dBFS.
    #[test]
    fn off_is_clean() {
        let mut w = wall(-6.0);
        let x = [0.2, 0.9, -0.95, 1.7, -2.0];
        let out = run(&mut w, &x, false);
        let d = w.latency();
        assert_eq!(&out[d..d + 5], &[0.2, 0.9, -0.95, 1.0, -1.0]);
    }

    /// Push raises the level going in; the ceiling still holds, and the
    /// gain reduction reported matches.
    #[test]
    fn push_and_reduction() {
        let mut w = wall(-1.0);
        w.set_push(12.0);
        let x: Vec<f32> = (0..24_000).map(|i| 0.5 * libm::sinf(i as f32 * 0.0262)).collect(); // 200 Hz, -6 dBFS
        let out = run(&mut w, &x, true);
        assert!(true_peak_db(&out) <= -0.9);
        let gr = w.take_max_reduction();
        // 0.5 pushed 12 dB is +6 dBFS; to -1 dBTP is about 7 dB.
        assert!((gr - 7.0).abs() < 0.3, "reduction {gr}");
    }
}

#[cfg(test)]
mod glue_tests {
    extern crate std;
    use super::*;
    use std::vec::Vec;

    const SR: f32 = 48_000.0;

    fn glue(squash: f32, ratio: f32, attack: f32, hpf: bool) -> Glue {
        let mut g = Glue::new();
        g.prepare(SR);
        g.set(squash, 0.4);
        g.set_ratio(ratio);
        g.set_attack(attack);
        g.set_hpf(hpf);
        g
    }

    /// A square wave keeps |x| constant, so the detector sees one level.
    fn square(n: usize, amp: f32) -> Vec<f32> {
        (0..n).map(|i| if (i / 50) % 2 == 0 { amp } else { -amp }).collect()
    }

    fn run(g: &mut Glue, x: &[f32]) -> Vec<f32> {
        x.iter().map(|&s| g.tick(s, s).0).collect()
    }

    /// Settled reduction follows the curve: above the knee, (level −
    /// threshold) × (1 − 1/ratio); at the threshold, a quarter of the knee
    /// width × the slope (soft knee); well below, none.
    #[test]
    fn static_curve_and_knee() {
        for (ri, ratio) in GLUE_RATIOS.iter().enumerate() {
            let slope = 1.0 - 1.0 / ratio;
            // squash 0.5: threshold -12 dB. Square at -6.02 dBFS: 5.98 dB over.
            let mut g = glue(0.5, ri as f32, 0.0, false);
            run(&mut g, &square(48_000, 0.5));
            assert!((g.reduction() - 5.98 * slope).abs() < 0.05, "ratio {ratio}: {}", g.reduction());
            // At the threshold, inside the 6 dB knee: slope × 3² / 12.
            let mut g = glue(0.5, ri as f32, 0.0, false);
            run(&mut g, &square(48_000, db_to_gain(-12.0)));
            assert!((g.reduction() - 0.75 * slope).abs() < 0.05, "knee, ratio {ratio}: {}", g.reduction());
        }
        let mut g = glue(0.5, 1.0, 0.0, false);
        let out = run(&mut g, &square(48_000, 0.05)); // -26 dBFS
        assert!(g.reduction() < 1e-3);
        // Below threshold only the make-up gain applies: 12 × 0.75 / 2 = 4.5 dB.
        assert!((out[40_000].abs() / 0.05 - db_to_gain(4.5)).abs() < 1e-3);
    }

    /// The attack setting is how long it takes to clamp down: from 0.1 ms
    /// to 30 ms, measured as the time to 63% of the final reduction.
    #[test]
    fn attack_times() {
        for (i, secs) in GLUE_ATTACKS.iter().enumerate() {
            let mut g = glue(0.5, 1.0, i as f32, false);
            run(&mut g, &std::vec![0.0; 1000]);
            let x = square(48_000, 0.5);
            let mut gr = Vec::new();
            for &s in &x {
                g.tick(s, s);
                gr.push(g.reduction());
            }
            let fin = *gr.last().unwrap();
            let t = gr.iter().position(|&v| v >= fin * 0.632).unwrap() as f32 / SR;
            assert!((t / secs - 1.0).abs() < 0.35 || (t - secs).abs() < 2.0 / SR, "attack {secs}: took {t}");
        }
    }

    /// With the detector high-pass on, a loud bass line barely moves Glue,
    /// so the hats and pads over it don't pump; off, it clamps down hard.
    #[test]
    fn detector_high_pass_ignores_the_bass() {
        let x: Vec<f32> = (0..48_000)
            .map(|i| {
                let t = i as f32 / SR;
                0.8 * libm::sinf(2.0 * PI * 45.0 * t) + 0.05 * libm::sinf(2.0 * PI * 3000.0 * t)
            })
            .collect();
        let mut on = glue(0.6, 1.0, 3.0, true);
        let mut off = glue(0.6, 1.0, 3.0, false);
        let (mut max_on, mut max_off) = (0.0f32, 0.0f32);
        for &s in &x[24_000..] {
            on.tick(s, s);
            off.tick(s, s);
            max_on = max_on.max(on.reduction());
            max_off = max_off.max(off.reduction());
        }
        assert!(max_off > 8.0, "off: {max_off}");
        assert!(max_on < max_off * 0.25, "on: {max_on} vs off {max_off}");
    }

    /// Mix 0 is the dry signal exactly; halfway is the average of dry and
    /// fully compressed.
    #[test]
    fn mix_is_parallel_compression() {
        let x = square(48_000, 0.5);
        let mut wet = glue(0.5, 1.0, 0.0, false);
        let w = run(&mut wet, &x);
        let mut dry = glue(0.5, 1.0, 0.0, false);
        dry.set_mix(0.0);
        let d = run(&mut dry, &x);
        let mut half = glue(0.5, 1.0, 0.0, false);
        half.set_mix(0.5);
        let h = run(&mut half, &x);
        for i in 40_000..40_100 {
            assert!((d[i] - x[i]).abs() < 1e-6);
            assert!((h[i] - (w[i] + x[i]) / 2.0).abs() < 1e-4);
        }
    }

    /// Auto release: after a short hit it lets go fast, after a long loud
    /// passage it lets go slowly (it doesn't breathe on sustained sound).
    #[test]
    fn auto_release_is_program_dependent() {
        let recovery = |loud_secs: f32| {
            let mut g = glue(0.6, 1.0, 1.0, false);
            g.set_auto(true);
            run(&mut g, &square((loud_secs * SR) as usize, 0.7));
            let mut n = 0;
            while g.reduction() > 1.0 && n < 10 * 48_000 {
                g.tick(0.001, 0.001);
                n += 1;
            }
            n as f32 / SR
        };
        let (hit, held) = (recovery(0.05), recovery(4.0));
        assert!(hit < 0.4, "after a hit: {hit} s");
        assert!(held > 3.0 * hit, "after a held passage: {held} s vs {hit} s");
    }
}
