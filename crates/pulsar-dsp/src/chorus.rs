//! Juno-style stereo chorus: one short delay line read at two points swept
//! in opposite directions by a triangle LFO, mixed with the dry signal.
//! Modes I and II differ in rate; I+II is a fast, shallow vibrato-like sweep.

use crate::math::clamp;

const LEN: usize = 4096; // ~85 ms at 48 kHz; plenty for a 3.5 ms ± 2 ms sweep at 96 kHz

/// (rate in Hz, depth in seconds) for modes Off, I, II, I+II.
const MODES: [(f32, f32); 4] = [(0.5, 0.0), (0.513, 0.0018), (0.863, 0.0018), (9.75, 0.00035)];
const BASE_DELAY: f32 = 0.0035;

pub struct Chorus {
    buf: [f32; LEN],
    write: usize,
    phase: f32,
    sr: f32,
    mode: usize,
}

impl Chorus {
    pub const fn new() -> Self {
        Self { buf: [0.0; LEN], write: 0, phase: 0.0, sr: 48_000.0, mode: 1 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.buf = [0.0; LEN];
        self.write = 0;
    }

    /// 0 = off, 1 = I, 2 = II, 3 = I+II.
    pub fn set_mode(&mut self, mode: usize) {
        self.mode = mode.min(3);
    }

    #[inline]
    fn read(&self, delay_samples: f32) -> f32 {
        let d = clamp(delay_samples, 1.0, (LEN - 2) as f32);
        let pos = self.write as f32 - d;
        let pos = if pos < 0.0 { pos + LEN as f32 } else { pos };
        let i = pos as usize;
        let frac = pos - i as f32;
        let a = self.buf[i % LEN];
        let b = self.buf[(i + 1) % LEN];
        a + (b - a) * frac
    }

    /// Mono in, stereo out.
    #[inline]
    pub fn tick(&mut self, x: f32) -> (f32, f32) {
        self.buf[self.write] = x;
        let (rate, depth) = MODES[self.mode];
        self.phase += rate / self.sr;
        if self.phase >= 1.0 {
            self.phase -= 1.0;
        }
        let tri = 4.0 * (self.phase - 0.5).abs() - 1.0;
        let out = if self.mode == 0 {
            (x, x)
        } else {
            let l = self.read((BASE_DELAY + depth * tri) * self.sr);
            let r = self.read((BASE_DELAY - depth * tri) * self.sr);
            (0.75 * x + 0.8 * l, 0.75 * x + 0.8 * r)
        };
        self.write = (self.write + 1) % LEN;
        out
    }
}

impl Default for Chorus {
    fn default() -> Self {
        Self::new()
    }
}
