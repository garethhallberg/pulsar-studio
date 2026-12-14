//! Fixed teaching case. Each input indexes a voltage in the last sample's
//! output table, so even feedback has a bounded cost independent of block size.
use crate::conductor::{Channel, Scope};
use crate::param::{MOD_CHANNEL, MOD_INPUT, MOD_KNOB, MOD_SEED, MOD_STEP, MOD_TIME};
use pulsar_dsp::{
    env::Adsr,
    filter::{DcBlock, Ladder4},
    math::{clamp, mtof, sinf, PI},
    osc::{PolyBlepOsc, Wave},
    smooth::Smoothed,
    Orbit,
};

#[derive(Default, Clone, Copy)]
struct Playhead {
    next: u64,
    current: Option<u64>,
    high: bool,
    reset_high: bool,
    remaining: u32,
    enabled: bool,
}

impl Playhead {
    fn advance(
        &mut self,
        pulse: Option<u64>,
        samples: f64,
        clock: Option<f32>,
        reset: Option<f32>,
    ) -> Option<u64> {
        let reset_now = reset.is_some_and(|v| v >= 1.);
        if reset_now && !self.reset_high {
            self.next = 0;
        }
        self.reset_high = reset_now;
        let high = clock.is_some_and(|v| v >= 1.);
        let edge = if clock.is_some() {
            high && !self.high
        } else {
            pulse.is_some()
        };
        self.high = high;
        if !edge {
            return None;
        }
        let n = if clock.is_none() && reset.is_none() {
            pulse?
        } else {
            self.next
        };
        self.next = n.wrapping_add(1);
        self.current = Some(n);
        self.remaining = (samples * 0.45) as u32;
        Some(n)
    }
    fn gate(&mut self, external: bool) -> f32 {
        let on = if external {
            self.high
        } else {
            self.remaining > 0
        };
        self.remaining = self.remaining.saturating_sub(1);
        if on && self.enabled {
            5.
        } else {
            0.
        }
    }
}

pub struct Case {
    pub bank: Option<usize>,
    notes: [u8; 64],
    knobs: [Smoothed; 18],
    targets: [f32; 18],
    inputs: [usize; 18],
    volts: [f32; 25],
    sr: f32,
    heads: [Playhead; 2],
    channels: [Channel; 8],
    scope: Scope,
    seed: u32,
    osc: [PolyBlepOsc; 2],
    env: [Adsr; 2],
    phase: f32,
    filter: Ladder4,
    dc: DcBlock,
}

impl Case {
    pub const fn new() -> Self {
        Self {
            bank: Some(0),
            notes: [0; 64],
            knobs: [Smoothed::new(0.0); 18],
            targets: [0.; 18],
            inputs: [0; 18],
            volts: [0.; 25],
            sr: 48000.,
            heads: [Playhead {
                next: 0,
                current: None,
                high: false,
                reset_high: false,
                remaining: 0,
                enabled: false,
            }; 2],
            channels: [Channel::new(); 8],
            scope: Scope::new(),
            seed: 1,
            osc: [PolyBlepOsc::new(); 2],
            env: [Adsr::new(); 2],
            phase: 0.,
            filter: Ladder4::new(),
            dc: DcBlock::new(),
        }
    }
    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        for c in &mut self.channels {
            c.prepare(sr);
        }
        for k in &mut self.knobs {
            k.prepare(sr, 0.004);
        }
        self.reset();
    }
    pub fn reset(&mut self) {
        self.volts.fill(0.);
        self.heads = [Playhead::default(); 2];
        self.scope.reset(self.sr);
        for c in &mut self.channels {
            c.reset();
        }
        self.phase = 0.;
        for (k, v) in self.knobs.iter_mut().zip(self.targets) {
            k.reset(v);
        }
        for o in &mut self.osc {
            o.prepare(self.sr);
            o.reset_phase();
        }
        for e in &mut self.env {
            *e = Adsr::new();
            e.prepare(self.sr);
        }
        self.filter.prepare(self.sr);
        self.dc.prepare(self.sr);
    }
    pub fn set(&mut self, id: u32, v: f32) {
        match id {
            MOD_KNOB..=67 => {
                let i = (id - MOD_KNOB) as usize;
                self.targets[i] = clamp(v, 0., 1.);
                self.knobs[i].set(self.targets[i]);
            }
            MOD_CHANNEL..=249 => {
                let n = (id - MOD_CHANNEL) as usize;
                self.channels[n / 10].set(n % 10, v);
            }
            MOD_TIME => self.scope.time(v, self.sr),
            MOD_SEED => self.seed = (v as u32).min(65535),
            MOD_INPUT..=97 => {
                if id == 97 {
                    self.scope.reset(self.sr);
                }
                self.inputs[(id - MOD_INPUT) as usize] = if (0.0..25.0).contains(&v) {
                    v as usize
                } else {
                    0
                }
            }
            MOD_STEP..=163 => self.notes[(id - MOD_STEP) as usize] = clamp(v, 0., 25.) as u8,
            _ => {}
        }
    }
    pub fn report(&self, out: &mut [f32], playing: bool) {
        if !playing || self.bank.is_none() {
            out.fill(0.);
            out[24..26].fill(-1.);
            return;
        }
        out[..24].copy_from_slice(&self.volts[1..]);
        let length = 1 + (self.targets[13] * 31. + 0.5) as u64;
        out[24] = self.heads[0].current.map_or(-1., |n| (n % 8) as f32);
        out[25] = self.heads[1].current.map_or(-1., |n| (n % length) as f32);
        self.scope.report(&mut out[26..]);
    }

    pub fn tick(&mut self, orbit: &Orbit, beat: f64, pulse: Option<u64>, samples: f64) -> f32 {
        let Some(bank) = self.bank else {
            if pulse.is_some() && self.heads.iter().any(|h| h.current.is_some()) {
                self.reset();
            }
            return 0.;
        };
        let x = self.inputs.map(|i| self.volts[i]);
        let v = &mut self.volts;
        for (i, c) in self.channels.iter_mut().enumerate() {
            v[17 + i] = c.tick(beat, self.seed * 8 + i as u32 + 1);
        }
        for (i, h) in self.heads.iter_mut().enumerate() {
            let j = 13 + 2 * i;
            let clock = (self.inputs[j] != 0).then_some(x[j]);
            let reset = (self.inputs[j + 1] != 0).then_some(x[j + 1]);
            if let Some(n) = h.advance(pulse, samples, clock, reset) {
                if i == 0 {
                    let note = self.notes[bank * 8 + (n % 8) as usize];
                    if note != 0 {
                        v[1] = (note as f32 - 13.) / 12.;
                    }
                    h.enabled = note != 0;
                } else {
                    let len = 1 + (self.targets[13] * 31. + 0.5) as u32;
                    h.enabled = pulsar_seq::euclidean(
                        n,
                        len,
                        (self.targets[14] * 32. + 0.5) as u32,
                        (self.targets[15] * 31. + 0.5) as u32,
                    );
                }
            }
            v[2 + i] = h.gate(clock.is_some());
        }
        self.scope.tick(x[17]);
        if self.inputs == [0; 18] {
            return 0.;
        }
        let k = self.knobs.each_mut().map(|v| v.tick());
        v[4] = (orbit.pitch() - 48.) / 12.;
        v[5] = if orbit.is_gated() { 5. } else { 0. };
        self.phase += (0.05 + 12. * k[0] * k[0]) / self.sr;
        if self.phase >= 1. {
            self.phase -= 1.;
        }
        v[6] = 5. * sinf(self.phase * 2. * PI);
        for (i, e) in self.env.iter_mut().enumerate() {
            let high = x[i] >= 1.;
            let a = 1 + i * 4;
            e.set(
                0.001 + k[a] * k[a] * 2.,
                0.01 + k[a + 1] * 2.,
                k[a + 2],
                0.01 + k[a + 3] * 3.,
            );
            if high && !e.is_held() {
                e.gate_on();
            }
            if !high && e.is_held() {
                e.gate_off();
            }
            v[7 + i] = 5. * e.tick();
        }
        for i in 0..2 {
            let freq = mtof(clamp(
                48. + 12. * x[2 + i] + (k[9 + i] - 0.5) * 24.,
                0.,
                125.,
            ));
            let mut square = self.osc[i];
            v[9 + i * 2] = 5. * self.osc[i].tick(freq, Wave::Saw);
            v[10 + i * 2] = 5. * square.tick(freq, Wave::Square);
        }
        v[13] = x[4] * (k[16] - 0.5) + x[5] * (k[17] - 0.5);
        let cutoff = mtof(clamp(24. + 108. * k[11] + 12. * x[7], 12., 132.));
        v[14] = 5. * self.filter.tick(x[6] * 0.2, cutoff, k[12] * 3.8);
        for i in [0, 1] {
            v[15 + i] = x[8 + i * 2] * clamp(x[9 + i * 2] * 0.2, 0., 1.);
        }
        let out = self.dc.tick(x[12] * 0.08);
        if self.inputs[12] == 0 {
            0.0
        } else {
            clamp(out, -0.6, 0.6)
        }
    }
}
