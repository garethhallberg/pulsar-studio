//! Band-limited oscillators using PolyBLEP, which removes most of the aliasing
//! a naive sawtooth or square produces at high pitches.

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Wave {
    Saw,
    Square,
}

#[derive(Clone, Copy)]
pub struct PolyBlepOsc {
    phase: f32,
    inv_sr: f32,
}

#[inline]
fn poly_blep(t: f32, dt: f32) -> f32 {
    if t < dt {
        let x = t / dt;
        x + x - x * x - 1.0
    } else if t > 1.0 - dt {
        let x = (t - 1.0) / dt;
        x * x + x + x + 1.0
    } else {
        0.0
    }
}

impl PolyBlepOsc {
    pub const fn new() -> Self {
        Self { phase: 0.0, inv_sr: 1.0 / 48_000.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.inv_sr = 1.0 / sample_rate;
    }

    pub fn reset_phase(&mut self) {
        self.phase = 0.0;
    }

    /// One sample at `freq` Hz, in -1..1.
    #[inline]
    pub fn tick(&mut self, freq: f32, wave: Wave) -> f32 {
        let dt = (freq * self.inv_sr).min(0.45);
        let t = self.phase;
        let out = match wave {
            Wave::Saw => (2.0 * t - 1.0) - poly_blep(t, dt),
            Wave::Square => {
                let naive = if t < 0.5 { 1.0 } else { -1.0 };
                let mut t2 = t + 0.5;
                if t2 >= 1.0 {
                    t2 -= 1.0;
                }
                naive + poly_blep(t, dt) - poly_blep(t2, dt)
            }
        };
        self.phase += dt;
        if self.phase >= 1.0 {
            self.phase -= 1.0;
        }
        out
    }
}

impl Default for PolyBlepOsc {
    fn default() -> Self {
        Self::new()
    }
}
