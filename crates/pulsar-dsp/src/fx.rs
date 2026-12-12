//! Mixer and pedal effects: EQ, tape echo, hall reverb, bus compressor,
//! limiter and meters. All stereo-capable, allocation-free and sized for
//! sample rates up to 96 kHz.

use crate::math::{clamp, expf, one_pole_coef, powf, tanhf, PI};
use libm::{cosf, log10f, sinf, sqrtf};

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
        self.flat = self.gains.iter().all(|g| g.abs() < 0.05);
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
        self.time_target = clamp(seconds * self.sr, 16.0, (DELAY_LEN - 4) as f32);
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
        let pos = self.w as f32 - d;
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
        let depth = self.wow * self.sr * 0.0025;
        let mod_l = depth * wow + depth * 0.15 * flutter;
        let mod_r = depth * sinf(2.0 * PI * (self.wow_phase + 0.25)) + depth * 0.15 * flutter;

        let tap = self.read(self.time + mod_l);
        let tap_r = self.read(self.time * 1.012 + mod_r);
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

/// Stereo-linked feed-forward compressor with auto make-up, for gluing the
/// mix. `squash` sets the threshold (0 = off, 1 = -24 dB) at 4:1.
pub struct Glue {
    sr: f32,
    threshold: f32,
    ratio: f32,
    env_db: f32,
    attack: f32,
    release: f32,
    makeup: f32,
    gr_db: f32,
}

impl Glue {
    pub const fn new() -> Self {
        Self { sr: 48_000.0, threshold: -12.0, ratio: 4.0, env_db: -120.0, attack: 0.0, release: 0.0, makeup: 1.0, gr_db: 0.0 }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.attack = one_pole_coef(0.01, sr);
        self.set(0.4, 0.4);
    }

    /// `squash` 0..1, `release` 0..1 (50 ms .. 600 ms).
    pub fn set(&mut self, squash: f32, release: f32) {
        self.threshold = -24.0 * clamp(squash, 0.0, 1.0);
        self.release = one_pole_coef(0.05 + clamp(release, 0.0, 1.0) * 0.55, self.sr);
        self.makeup = db_to_gain(-self.threshold * (1.0 - 1.0 / self.ratio) * 0.5);
    }

    /// Gain reduction in dB (positive), for the meter.
    pub fn reduction(&self) -> f32 {
        self.gr_db
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        let level = gain_to_db(l.abs().max(r.abs()));
        let coef = if level > self.env_db { self.attack } else { self.release };
        self.env_db += (level - self.env_db) * coef;
        let over = self.env_db - self.threshold;
        self.gr_db = if over > 0.0 { over * (1.0 - 1.0 / self.ratio) } else { 0.0 };
        let g = db_to_gain(-self.gr_db) * self.makeup;
        (l * g, r * g)
    }
}

impl Default for Glue {
    fn default() -> Self {
        Self::new()
    }
}

/// Peak limiter: instant attack, smooth release, then a soft ceiling so
/// nothing leaves the master above the set level.
pub struct Wall {
    gain: f32,
    release: f32,
    ceiling: f32,
    gr_db: f32,
}

impl Wall {
    pub const fn new() -> Self {
        Self { gain: 1.0, release: 0.0, ceiling: 0.97, gr_db: 0.0 }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.release = one_pole_coef(0.08, sr);
        self.gain = 1.0;
    }

    /// Ceiling in dBFS (-12 .. 0).
    pub fn set_ceiling(&mut self, db: f32) {
        self.ceiling = db_to_gain(clamp(db, -12.0, 0.0));
    }

    pub fn reduction(&self) -> f32 {
        self.gr_db
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        let peak = l.abs().max(r.abs());
        let want = if peak * self.gain > self.ceiling { self.ceiling / peak } else { 1.0 };
        if want < self.gain {
            self.gain = want;
        } else {
            self.gain += (want - self.gain) * self.release;
        }
        self.gr_db = -gain_to_db(self.gain);
        let c = self.ceiling;
        let soft = |x: f32| c * tanhf(x / c);
        (soft(l * self.gain), soft(r * self.gain))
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
