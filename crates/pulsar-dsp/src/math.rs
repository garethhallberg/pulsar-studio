//! Small maths helpers. `libm` provides the transcendental functions that
//! `core` lacks on `no_std` targets.

pub use libm::{expf, powf, sinf, sqrtf, tanf, tanhf};

pub const PI: f32 = core::f32::consts::PI;

/// MIDI note number to frequency in Hz (A4 = 69 = 440 Hz).
#[inline]
pub fn mtof(note: f32) -> f32 {
    440.0 * powf(2.0, (note - 69.0) / 12.0)
}

/// Coefficient for a one-pole smoother that covers ~63% of the distance in
/// `seconds`. Returns 1.0 (instant) for zero or negative times.
#[inline]
pub fn one_pole_coef(seconds: f32, sample_rate: f32) -> f32 {
    if seconds <= 0.0 {
        1.0
    } else {
        1.0 - expf(-1.0 / (seconds * sample_rate))
    }
}

/// Clamp to `lo..=hi`. NaN gives `lo`, so a bad value can never reach a
/// filter or delay line and silence everything downstream.
#[inline]
pub fn clamp(x: f32, lo: f32, hi: f32) -> f32 {
    if x.is_nan() || x < lo {
        lo
    } else if x > hi {
        hi
    } else {
        x
    }
}

/// Soft saturation with unity gain at small signals.
#[inline]
pub fn soft_clip(x: f32) -> f32 {
    tanhf(x)
}
