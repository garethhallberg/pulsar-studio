//! Filters.
//!
//! `Ladder4` is a four-pole low-pass in the topology-preserving-transform
//! (zero-delay feedback) form described by Vadim Zavalishin in "The Art of VA
//! Filter Design". The feedback loop is solved exactly each sample, so
//! resonance stays stable and in tune as the cutoff sweeps, and a `tanh` on the
//! loop input adds the squelchy saturation analogue filters have near
//! self-oscillation. Squelch-03 uses its own unequal poles and
//! feedback law in `voice303`.

use crate::math::{clamp, tanf, tanhf, PI};

#[derive(Clone, Copy)]
pub struct Ladder4 {
    s: [f32; 4],
    sr: f32,
}

impl Ladder4 {
    pub const fn new() -> Self {
        Self { s: [0.0; 4], sr: 48_000.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.s = [0.0; 4];
    }

    /// `cutoff` in Hz, `k` feedback amount (0 = none, ~4 = self-oscillation).
    #[inline]
    pub fn tick(&mut self, input: f32, cutoff: f32, k: f32) -> f32 {
        let k = clamp(k, 0., 5.);
        let fc = clamp(cutoff, 10.0, self.sr * 0.45);
        let g = tanf(PI * fc / self.sr);
        let big_g = g / (1.0 + g);
        let inv = 1.0 / (1.0 + g);

        // Each TPT one-pole stage's output is G*x + s/(1+g). Unroll the
        // cascade to solve the feedback loop without a unit delay.
        let g2 = big_g * big_g;
        let g3 = g2 * big_g;
        let g4 = g3 * big_g;
        let sigma = g3 * self.s[0] * inv + g2 * self.s[1] * inv + big_g * self.s[2] * inv + self.s[3] * inv;
        let y4_est = (g4 * input + sigma) / (1.0 + k * g4);

        // Loop input with saturation; compensate some passband loss at high resonance.
        let mut x = tanhf(input * (1.0 + 0.5 * k) - k * y4_est);

        for s in self.s.iter_mut() {
            let v = (x - *s) * big_g;
            let y = v + *s;
            *s = y + v;
            x = y;
        }
        x
    }
}

impl Default for Ladder4 {
    fn default() -> Self {
        Self::new()
    }
}

/// One-pole high-pass, used as a DC blocker on outputs.
#[derive(Clone, Copy)]
pub struct DcBlock {
    x1: f32,
    y1: f32,
    r: f32,
}

impl DcBlock {
    pub const fn new() -> Self {
        Self { x1: 0.0, y1: 0.0, r: 0.995 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        // ~20 Hz corner.
        self.r = 1.0 - (2.0 * PI * 20.0 / sample_rate);
        self.x1 = 0.0;
        self.y1 = 0.0;
    }

    #[inline]
    pub fn tick(&mut self, x: f32) -> f32 {
        let y = x - self.x1 + self.r * self.y1;
        self.x1 = x;
        self.y1 = y;
        y
    }
}

impl Default for DcBlock {
    fn default() -> Self {
        Self::new()
    }
}

/// Which output of the state-variable filter to use.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum SvfMode {
    Low,
    Band,
    High,
}

/// Two-pole state-variable filter (Andrew Simper's trapezoidal form).
/// Coefficients are set with `set`, which costs a `tan`, so call it when the
/// frequency changes (e.g. at a drum trigger), not every sample.
#[derive(Clone, Copy)]
pub struct Svf {
    ic1: f32,
    ic2: f32,
    a1: f32,
    a2: f32,
    a3: f32,
    k: f32,
    sr: f32,
}

impl Svf {
    pub const fn new() -> Self {
        Self { ic1: 0.0, ic2: 0.0, a1: 1.0, a2: 0.0, a3: 0.0, k: 1.4, sr: 48_000.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.reset();
    }

    pub fn reset(&mut self) {
        self.ic1 = 0.0;
        self.ic2 = 0.0;
    }

    pub fn set(&mut self, cutoff: f32, q: f32) {
        let fc = clamp(cutoff, 10.0, self.sr * 0.45);
        let g = tanf(PI * fc / self.sr);
        self.k = 1.0 / q.max(0.05);
        self.a1 = 1.0 / (1.0 + g * (g + self.k));
        self.a2 = g * self.a1;
        self.a3 = g * self.a2;
    }

    #[inline]
    pub fn tick(&mut self, v0: f32, mode: SvfMode) -> f32 {
        let v3 = v0 - self.ic2;
        let v1 = self.a1 * self.ic1 + self.a2 * v3;
        let v2 = self.ic2 + self.a2 * self.ic1 + self.a3 * v3;
        self.ic1 = 2.0 * v1 - self.ic1;
        self.ic2 = 2.0 * v2 - self.ic2;
        match mode {
            SvfMode::Low => v2,
            SvfMode::Band => v1,
            SvfMode::High => v0 - self.k * v1 - v2,
        }
    }
}

impl Default for Svf {
    fn default() -> Self {
        Self::new()
    }
}
