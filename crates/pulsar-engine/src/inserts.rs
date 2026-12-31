//! Fixed processor identities keep automation attached when pedals move.
//!
//! A slot can hold any pedal. Squeeze came first and keeps its own parameters. The others
//! share a second block, where KIND says which one is in the slot.
use pulsar_dsp::{
    fx::{db_to_gain, Glue},
    math::clamp,
    pedals::{Beat, Scorch, Swirl},
    smooth::Smoothed,
};

pub const SLOTS: usize = 4;
pub const WIDTH: u32 = 6;
/// Parameters for each slot in the second block: four knobs, then these three.
pub const PEDAL_WIDTH: u32 = 7;
const FOLLOW: u32 = 4;
const ON: u32 = 5;
/// 0 none, 1 Scorch, 2 Swirl. Last, so the knobs are set before the pedal is heard.
const KIND: u32 = 6;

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

/// A pedal's own knobs, and the pedals they work. Only one sounds at a time. Changing
/// from one to another fades both, so the swap doesn't click.
struct Slot {
    kind: u32,
    on: bool,
    /// The Mix knob for Scorch, then for Swirl.
    mix: [f32; 2],
    scorch: Scorch,
    swirl: Swirl,
    wet: [Smoothed; 2],
    level: Smoothed,
}

impl Slot {
    const fn new() -> Self {
        Self {
            kind: 0,
            on: true,
            mix: [1., 0.5],
            scorch: Scorch::new(),
            swirl: Swirl::new(),
            wet: [Smoothed::new(0.), Smoothed::new(0.)],
            level: Smoothed::new(1.),
        }
    }

    fn prepare(&mut self, sr: f32) {
        self.scorch.prepare(sr);
        self.swirl.prepare(sr);
        for wet in &mut self.wet {
            wet.prepare(sr, 0.003);
        }
        self.level.prepare(sr, 0.01);
    }

    /// Scorch: drive, tone, mix, level. Swirl: rate, depth, feedback, mix.
    fn set(&mut self, field: u32, v: f32) {
        let unit = clamp(v, 0., 1.);
        match field {
            0 => {
                self.scorch.set_drive(unit);
                self.swirl.set_rate(unit);
            }
            1 => {
                self.scorch.set_tone(unit);
                self.swirl.set_depth(unit);
            }
            2 => {
                self.swirl.set_feedback(unit);
                self.mix[0] = unit;
            }
            3 => {
                self.level.set(db_to_gain(24. * unit - 12.));
                self.mix[1] = unit;
            }
            FOLLOW => self.swirl.set_follow(unit >= 0.5),
            ON => self.on = unit >= 0.5,
            KIND => self.kind = clamp(v, 0., 2.) as u32,
            _ => return,
        }
        for (i, wet) in self.wet.iter_mut().enumerate() {
            wet.set(if self.on && self.kind == i as u32 + 1 { self.mix[i] } else { 0. });
        }
    }

    #[inline]
    fn tick(&mut self, (mut l, mut r): (f32, f32), beat: Beat) -> (f32, f32) {
        let gain = self.level.tick();
        for i in 0..2 {
            if self.wet[i].target() == 0. && self.wet[i].value() < 1e-6 {
                continue;
            }
            if self.wet[i].value() < 1e-6 {
                if i == 0 { self.scorch.clear() } else { self.swirl.clear() }
            }
            let wet = self.wet[i].tick().max(1.1e-6);
            let (a, b) = if i == 0 {
                let (a, b) = self.scorch.tick(l, r);
                (a * gain, b * gain)
            } else {
                self.swirl.tick(l, r, beat)
            };
            l += wet * (a - l);
            r += wet * (b - r);
        }
        (l, r)
    }
}

pub(crate) struct Board {
    drive: Smoothed,
    slots: [Slot; SLOTS],
    pedals: [Squeeze; SLOTS],
    order: [usize; SLOTS],
}

impl Board {
    pub const fn new() -> Self {
        Self {
            drive: Smoothed::new(0.),
            pedals: [const { Squeeze::new() }; SLOTS],
            slots: [const { Slot::new() }; SLOTS],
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
        for slot in &mut self.slots {
            slot.prepare(sr);
        }
    }

    /// Playback has started from the top.
    pub fn restart(&mut self) {
        for slot in &mut self.slots {
            slot.swirl.restart();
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
            PEDAL..=PEDAL_LAST => {
                let offset = id - PEDAL;
                self.slots[(offset / PEDAL_WIDTH) as usize].set(offset % PEDAL_WIDTH, v);
            }
            _ => {}
        }
    }

    /// What each slot's display shows: Squeeze's gain reduction in dB, how hard Scorch
    /// is working or where Swirl's sweep is.
    pub fn displays(&self) -> [f32; SLOTS] {
        core::array::from_fn(|i| {
            let (squeeze, slot) = (&self.pedals[i], &self.slots[i]);
            match slot.kind {
                1 if slot.on => slot.scorch.heat(),
                2 => slot.swirl.phase(),
                0 if squeeze.enabled => squeeze.core.reduction(),
                _ => 0.,
            }
        })
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32, beat: Beat) -> (f32, f32) {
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
            pair = self.slots[i].tick(pair, beat);
        }
        pair
    }
}

#[cfg(test)]
mod tests {
    extern crate std;
    use std::vec::Vec;
    use super::*;
    use crate::param::*;

    fn held(b: &mut Board) -> f32 {
        for _ in 0..24000 {
            b.tick(0.8, 0., Beat::STOPPED);
        }
        b.tick(0.8, 0., Beat::STOPPED).0
    }

    #[test]
    fn squeeze_blends_and_bypasses_without_a_step() {
        let mut b = Board::new();
        b.prepare(48000.);
        assert_eq!(held(&mut b), 0.8);
        b.set(INSERT + 1, 1.);
        b.set(INSERT, 1.);
        let wet = held(&mut b);
        assert!(wet < 0.4 && b.displays()[0] > 15.);
        b.set(INSERT + 4, 0.5);
        assert!((held(&mut b) - (wet + 0.8) / 2.).abs() < 0.001);
        let before = held(&mut b);
        b.set(INSERT, 0.);
        assert!((b.tick(0.8, 0., Beat::STOPPED).0 - before).abs() < 0.01);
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

    const DRIVEN: u32 = PEDAL + PEDAL_WIDTH; // Slot 2.

    /// A bright, busy signal, heard through the board from silence.
    fn play(b: &mut Board, n: usize, from: usize) -> Vec<f32> {
        (from..from + n)
            .map(|i| {
                let t = i as f32 / 48000.;
                let x = 0.5 * ((t * 110.).fract() * 2. - 1.);
                b.tick(x, x, Beat { position: i as f64 / 6000., step: 6000. }).0
            })
            .collect()
    }

    fn rms(x: &[f32]) -> f32 {
        (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
    }

    #[test]
    fn an_empty_slot_changes_nothing() {
        let mut b = Board::new();
        b.prepare(48000.);
        for field in 0..PEDAL_WIDTH - 1 {
            b.set(DRIVEN + field, 1.);
        }
        let mut dry = Board::new();
        dry.prepare(48000.);
        assert_eq!(play(&mut b, 4000, 0), play(&mut dry, 4000, 0));
    }

    #[test]
    fn scorch_thickens_the_sound_and_keeps_its_loudness() {
        let mut dry = Board::new();
        dry.prepare(48000.);
        let clean = rms(&play(&mut dry, 48000, 0));
        for drive in [0., 0.25, 0.5, 0.75, 1.] {
            let mut b = Board::new();
            b.prepare(48000.);
            for (i, v) in [drive, 0.6, 1., 0.5, 0., 1., 1.].into_iter().enumerate() {
                b.set(DRIVEN + i as u32, v);
            }
            play(&mut b, 24000, 0);
            let wet = play(&mut b, 48000, 24000);
            let db = 20. * (rms(&wet) / clean).log10();
            assert!(db.abs() < 6., "Drive {drive} changed the level by {db} dB");
            assert!(wet.iter().sum::<f32>().abs() / 48000. < 0.01, "Drive {drive} left an offset");
            assert!(b.displays()[1] > 0.05 && b.displays()[1] <= 1.);
        }
    }

    #[test]
    fn swirl_follows_the_song_and_is_the_same_every_time() {
        let run = |blocks: &[usize]| {
            let mut b = Board::new();
            b.prepare(48000.);
            for (i, v) in [3. / 7., 1., 0.5, 0.5, 1., 1., 2.].into_iter().enumerate() {
                b.set(DRIVEN + i as u32, v);
            }
            b.restart();
            let (mut out, mut at) = (Vec::new(), 0);
            for &n in blocks {
                out.extend(play(&mut b, n, at));
                at += n;
            }
            (out, b.displays()[1])
        };
        // One sweep to a bar of 96,000 samples: halfway round at the middle.
        let (a, half) = run(&[48000]);
        assert!((half - 0.5).abs() < 0.001, "{half}");
        assert_eq!(a, run(&[100, 7, 41000, 6893]).0);
        // Seeking into the song joins the sweep where it would have been.
        let mut b = Board::new();
        b.prepare(48000.);
        b.set(DRIVEN + 6, 2.);
        b.set(DRIVEN, 3. / 7.);
        b.restart();
        play(&mut b, 200, 24000);
        assert!((b.displays()[1] - 0.252).abs() < 0.002);
    }

    #[test]
    fn switching_pedals_does_not_click() {
        // On a smooth tone, any jump between samples is the switch itself.
        let mut b = Board::new();
        b.prepare(48000.);
        for (i, v) in [0.5, 0.5, 0.5, 0.5, 1., 1., 0.].into_iter().enumerate() {
            b.set(DRIVEN + i as u32, v);
        }
        let (mut last, mut most) = (0f32, 0f32);
        for i in 0..96000 {
            match i {
                12000 => b.set(DRIVEN + 6, 1.),
                24000 => b.set(DRIVEN + 5, 0.),
                36000 => b.set(DRIVEN + 5, 1.),
                48000 => b.set(DRIVEN + 6, 2.),
                60000 => b.set(DRIVEN + 5, 0.),
                72000 => b.set(DRIVEN + 5, 1.),
                84000 => b.set(DRIVEN + 6, 0.),
                _ => {}
            }
            let x = 0.5 * (i as f32 * 0.0131).sin();
            let y = b.tick(x, x, Beat::STOPPED).0;
            most = most.max((y - last).abs());
            last = y;
        }
        assert!(most < 0.03, "{most}");
    }

    #[test]
    fn hostile_settings_stay_bounded() {
        for kind in [1., 2.] {
            let mut b = Board::new();
            b.prepare(48000.);
            b.set(DRIVEN + 6, kind);
            let mut seed = 1u32;
            let mut noise = || {
                seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
                seed as f32 / u32::MAX as f32
            };
            for i in 0..200_000 {
                if i % 37 == 0 {
                    let field = (noise() * 6.) as u32;
                    b.set(DRIVEN + field, [1e9, -1e9, 0., 1., noise()][i / 37 % 5]);
                }
                let x = noise() * 8. - 4.;
                let (l, r) = b.tick(x, -x, Beat { position: noise() as f64 * 1e6, step: noise() as f64 * 1e4 });
                assert!(l.is_finite() && r.is_finite() && l.abs() < 60., "pedal {kind} gave {l}");
            }
            for _ in 0..96000 {
                b.tick(0., 0., Beat::STOPPED);
            }
            assert!(b.tick(0., 0., Beat::STOPPED).0.abs() < 1e-5);
        }
    }
}
