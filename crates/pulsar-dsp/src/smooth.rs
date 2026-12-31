//! Parameter smoothing.

use crate::math::one_pole_coef;

/// One-pole parameter smoother. Set a target; read `tick()` once per sample.
#[derive(Clone, Copy)]
pub struct Smoothed {
    value: f32,
    target: f32,
    coef: f32,
}

impl Smoothed {
    pub const fn new(value: f32) -> Self {
        Self { value, target: value, coef: 1.0 }
    }

    /// `seconds` is the smoothing time constant.
    pub fn prepare(&mut self, sample_rate: f32, seconds: f32) {
        self.coef = one_pole_coef(seconds, sample_rate);
    }

    pub fn set(&mut self, target: f32) {
        self.target = target;
    }

    /// Jump straight to a value (no glide).
    pub fn reset(&mut self, value: f32) {
        self.value = value;
        self.target = value;
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        self.value += (self.target - self.value) * self.coef;
        self.value
    }

    /// Where it is heading.
    pub fn target(&self) -> f32 {
        self.target
    }

    pub fn value(&self) -> f32 {
        self.value
    }
}
