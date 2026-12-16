//! Fixed processor identities keep automation attached when pedals move.
use pulsar_dsp::{
    fx::{db_to_gain, Glue},
    math::clamp,
    smooth::Smoothed,
};

pub const SLOTS: usize = 4;
pub const WIDTH: u32 = 6;

struct Squeeze {
    core: Glue,
    sustain: f32,
    release: f32,
    enabled: bool,
    mix: f32,
    wet: Smoothed,
    level: Smoothed,
}

impl Squeeze {
    const fn new() -> Self {
        Self {
            core: Glue::new(),
            sustain: 0.4,
            release: 0.4,
            enabled: false,
            mix: 1.,
            wet: Smoothed::new(0.),
            level: Smoothed::new(1.),
        }
    }

    fn set(&mut self, field: u32, v: f32) {
        let unit = clamp(v, 0., 1.);
        match field {
            0 => self.enabled = unit >= 0.5,
            1 => self.sustain = unit,
            2 => self.core.set_attack(v),
            3 => self.release = unit,
            4 => self.mix = unit,
            5 => self.level.set(db_to_gain(24. * unit - 12.)),
            _ => return,
        }
        self.core.set(self.sustain, self.release);
        self.wet.set(if self.enabled { self.mix } else { 0. });
    }

    #[inline]
    fn tick(&mut self, (l, r): (f32, f32)) -> (f32, f32) {
        let wet = self.wet.tick();
        if wet < 1e-6 && (!self.enabled || self.mix == 0.) {
            return (l, r);
        }
        let gain = self.level.tick();
        let (a, b) = self.core.tick(l, r);
        (l + wet * (a * gain - l), r + wet * (b * gain - r))
    }
}

pub(crate) struct Board {
    drive: Smoothed,
    pedals: [Squeeze; SLOTS],
    order: [usize; SLOTS],
}

impl Board {
    pub const fn new() -> Self {
        Self {
            drive: Smoothed::new(0.),
            pedals: [const { Squeeze::new() }; SLOTS],
            order: [0, 1, 2, 3],
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.drive.prepare(sr, 0.01);
        for p in &mut self.pedals {
            p.core.prepare(sr);
            p.core.set_hpf(false);
            p.wet.prepare(sr, 0.003);
            p.level.prepare(sr, 0.01);
        }
    }

    pub fn set(&mut self, id: u32, v: f32) {
        use crate::param::*;
        match id {
            DRIVE => self.drive.set(clamp(v, 0., 1.)),
            ORDER => {
                // Four two-bit indices in signal order. Ignore duplicates.
                let bits = v as usize;
                let order = core::array::from_fn(|i| (bits >> (2 * i)) & 3);
                if bits <= 255 && order.iter().fold(0, |mask, i| mask | (1 << i)) == 15 {
                    self.order = order;
                }
            }
            INSERT..=INSERT_LAST => {
                let offset = id - INSERT;
                self.pedals[(offset / WIDTH) as usize].set(offset % WIDTH, v);
            }
            _ => {}
        }
    }

    pub fn reductions(&self) -> [f32; SLOTS] {
        self.pedals
            .each_ref()
            .map(|p| if p.enabled { p.core.reduction() } else { 0. })
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        let drive = self.drive.tick() * 8.;
        // Soft saturation with unity gain at full scale and exact dry at zero.
        let sat = |x: f32| x * (1. + drive) / (1. + drive * x.abs());
        let mut pair = if drive < 1e-6 {
            (l, r)
        } else {
            (sat(l), sat(r))
        };
        for i in self.order {
            pair = self.pedals[i].tick(pair);
        }
        pair
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::param::*;

    fn held(b: &mut Board) -> f32 {
        for _ in 0..24000 {
            b.tick(0.8, 0.);
        }
        b.tick(0.8, 0.).0
    }

    #[test]
    fn squeeze_blends_and_bypasses_without_a_step() {
        let mut b = Board::new();
        b.prepare(48000.);
        assert_eq!(held(&mut b), 0.8);
        b.set(INSERT + 1, 1.);
        b.set(INSERT, 1.);
        let wet = held(&mut b);
        assert!(wet < 0.4 && b.reductions()[0] > 15.);
        b.set(INSERT + 4, 0.5);
        assert!((held(&mut b) - (wet + 0.8) / 2.).abs() < 0.001);
        let before = held(&mut b);
        b.set(INSERT, 0.);
        assert!((b.tick(0.8, 0.).0 - before).abs() < 0.01);
        assert_eq!(held(&mut b), 0.8);
        b.set(INSERT + 4, 0.);
        b.set(INSERT, 1.);
        assert_eq!(held(&mut b), 0.8);
    }

    #[test]
    fn moving_a_pedal_changes_signal_order_and_preserves_identity() {
        let mut b = Board::new();
        b.prepare(48000.);
        b.set(INSERT, 1.);
        b.set(INSERT + 1, 1.);
        b.set(INSERT + WIDTH, 1.);
        b.set(INSERT + WIDTH + 1, 0.);
        b.set(INSERT + WIDTH + 5, 0.);
        let after = held(&mut b);
        b.set(ORDER, 225.); // 1, 0, 2, 3
        b.set(ORDER, 0.); // invalid
        assert!(held(&mut b) > after * 1.8);
        b.set(INSERT, 0.);
        assert!((held(&mut b) - 0.2).abs() < 0.01);
    }
}
