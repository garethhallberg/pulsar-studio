//! Beat-synchronous voltages. Deriving cycles from transport position keeps
//! divisions aligned through rate edits, section changes and offline renders.
use pulsar_dsp::{
    math::{clamp, sinf, PI},
    smooth::Smoothed,
};

const RATES: [f64; 16] = [
    1. / 64.,
    1. / 32.,
    1. / 16.,
    1. / 8.,
    1. / 4.,
    1. / 3.,
    1. / 2.,
    1.,
    1.5,
    2.,
    3.,
    4.,
    6.,
    8.,
    12.,
    16.,
];

#[derive(Clone, Copy)]
pub struct Channel {
    rate: f64,
    shape: u8,
    level: Smoothed,
    target: f32,
    width: f32,
    phase: f64,
    chance: f32,
    length: u32,
    hits: u32,
    repeat: u64,
    bipolar: bool,
}

// A pure function of cycle and seed, so skipped cycles never change a later roll.
pub(crate) fn roll(cycle: u64, seed: u32) -> f32 {
    let mut x = (cycle as u32).wrapping_add(seed.wrapping_mul(0x9e3779b9));
    x = (x ^ (x >> 16)).wrapping_mul(0x7feb352d);
    x = (x ^ (x >> 15)).wrapping_mul(0x846ca68b);
    ((x ^ (x >> 16)) >> 8) as f32 / 16777216.
}

impl Channel {
    pub const fn new() -> Self {
        Self {
            rate: 1.,
            shape: 0,
            level: Smoothed::new(1.),
            target: 1.,
            width: 0.5,
            phase: 0.,
            chance: 1.,
            length: 8,
            hits: 3,
            repeat: 0,
            bipolar: false,
        }
    }
    pub fn prepare(&mut self, sr: f32) {
        self.level.prepare(sr, 0.003);
    }
    pub fn reset(&mut self) {
        self.level.reset(self.target);
    }
    pub fn set(&mut self, field: usize, v: f32) {
        match field {
            0 => self.rate = RATES[(v as usize).min(RATES.len() - 1)],
            1 => self.shape = (v as u8).min(5),
            2 => {
                self.target = clamp(v, 0., 1.);
                self.level.set(self.target);
            }
            3 => self.width = clamp(v, 0.01, 0.99),
            4 => self.phase = clamp(v, 0., 1.) as f64,
            5 => self.chance = clamp(v, 0., 1.),
            6 => self.length = (v as u32).clamp(1, 32),
            7 => self.hits = (v as u32).min(32),
            8 => self.repeat = (v as u64).min(64),
            _ => self.bipolar = v >= 0.5,
        }
    }
    pub fn tick(&mut self, beat: f64, seed: u32) -> f32 {
        let level = self.level.tick() * 5.;
        let pos = beat * self.rate - self.phase + 1e-10;
        if pos < 0. {
            return 0.;
        }
        let cycle = pos as u64;
        let phase = (pos - cycle as f64) as f32;
        let index = if self.repeat == 0 {
            cycle
        } else {
            cycle % self.repeat
        };
        if self.chance < 1. && roll(index, seed) >= self.chance {
            return 0.;
        }
        let wave = match self.shape {
            1 => 0.5 + 0.5 * sinf(2. * PI * phase),
            2 => {
                if phase < self.width {
                    phase / self.width
                } else {
                    (1. - phase) / (1. - self.width)
                }
            }
            3 => roll(index, seed ^ 0xa341316c),
            4 => {
                let tail = 1. - phase / self.width;
                tail.max(0.) * tail.max(0.)
            }
            5 if !pulsar_seq::euclidean(cycle, self.length, self.hits, 0) => return 0.,
            _ => {
                if phase < self.width {
                    1.
                } else {
                    0.
                }
            }
        };
        level * if self.bipolar { 2. * wave - 1. } else { wave }
    }
}

// Each scope column keeps both extremes, preserving brief pulses even on
// the slowest sweep. The audio thread only writes into this fixed ring.
const POINTS: usize = 160;
pub const REPORT: usize = crate::modular::OUTS + 2 + POINTS * 2;
pub struct Scope {
    ring: [[f32; 2]; POINTS],
    head: usize,
    elapsed: f64,
    interval: f64,
    range: [f32; 2],
    scale: usize,
}
impl Scope {
    pub const fn new() -> Self {
        Self {
            ring: [[0.; 2]; POINTS],
            head: 0,
            elapsed: 0.,
            interval: 600.,
            range: [f32::MAX, f32::MIN],
            scale: 2,
        }
    }
    pub fn reset(&mut self, sr: f32) {
        let scale = self.scale;
        *self = Self::new();
        self.scale = scale;
        self.interval = ([0.01, 0.1, 2., 8.][scale] * sr as f64 / POINTS as f64).max(1.);
    }
    pub fn time(&mut self, v: f32, sr: f32) {
        self.scale = (v as usize).min(3);
        self.reset(sr);
    }
    pub fn tick(&mut self, v: f32) {
        self.range[0] = self.range[0].min(v);
        self.range[1] = self.range[1].max(v);
        self.elapsed += 1.;
        if self.elapsed >= self.interval {
            self.ring[self.head] = self.range;
            self.range = [f32::MAX, f32::MIN];
            self.head = (self.head + 1) % POINTS;
            self.elapsed -= self.interval;
        }
    }
    pub fn report(&self, out: &mut [f32]) {
        for (i, pair) in out.chunks_exact_mut(2).enumerate() {
            pair.copy_from_slice(&self.ring[(self.head + i) % POINTS]);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn voltage_ranges_phase_and_skew() {
        let mut c = Channel::new();
        c.set(2, 0.4);
        c.set(4, 0.25);
        c.reset();
        assert_eq!(c.tick(0.1, 1), 0.);
        assert_eq!(c.tick(0.25, 1), 2.);
        assert_eq!(c.tick(0.75, 1), 0.);
        c.set(1, 1.);
        c.set(9, 1.);
        assert_eq!(c.tick(0.5, 1), 2.);
        assert_eq!(c.tick(1., 1), -2.);
        c.set(1, 2.);
        c.set(3, 0.25);
        assert_eq!(c.tick(0.5, 1), 2.);
        assert_eq!(c.tick(0.25, 1), -2.);
        c.set(1, 4.);
        c.set(9, 0.);
        assert_eq!(c.tick(0.375, 1), 0.5);
    }

    #[test]
    fn random_and_skips_repeat_from_seed() {
        let mut c = Channel::new();
        c.set(1, 3.);
        c.set(8, 8.);
        c.set(5, 0.25);
        let pattern = |c: &mut Channel, seed, start| -> [f32; 8] {
            core::array::from_fn(|i| c.tick((start + i) as f64, seed))
        };
        let a = pattern(&mut c, 123, 0);
        assert!(a.contains(&0.) && a.iter().any(|v| *v > 0.));
        assert_eq!(a, pattern(&mut c, 123, 8));
        assert_ne!(a, pattern(&mut c, 124, 0));
        c.reset();
        assert_eq!(a, pattern(&mut c, 123, 0));
    }

    #[test]
    fn scope_preserves_one_sample_transients_and_wraps() {
        let mut s = Scope::new();
        s.time(0., 48000.);
        for _ in 0..480 {
            s.tick(0.);
        }
        s.tick(-4.);
        s.tick(5.);
        s.tick(1.);
        let mut history = [0.; POINTS * 2];
        s.report(&mut history);
        assert_eq!(&history[318..], &[-4., 5.]);
        assert_eq!(history[0], 0.);
        s.time(3., 48000.);
        s.report(&mut history);
        assert_eq!(history, [0.; 320]);
    }
}
