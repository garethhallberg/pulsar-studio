//! Deterministic white noise (xorshift32), so renders are repeatable.

#[derive(Clone, Copy)]
pub struct Noise {
    state: u32,
}

impl Noise {
    pub const fn new(seed: u32) -> Self {
        Self { state: if seed == 0 { 0x9E37_79B9 } else { seed } }
    }

    /// One sample in -1..1.
    #[inline]
    pub fn tick(&mut self) -> f32 {
        let mut x = self.state;
        x ^= x << 13;
        x ^= x >> 17;
        x ^= x << 5;
        self.state = x;
        (x as i32 as f32) * (1.0 / 2_147_483_648.0)
    }
}

impl Default for Noise {
    fn default() -> Self {
        Self::new(1)
    }
}
