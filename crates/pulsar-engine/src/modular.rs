//! Fixed teaching case. Each input indexes a voltage in the last sample's
//! output table, so even feedback has a bounded cost independent of block size.
use crate::param::{MOD_INPUT, MOD_KNOB, MOD_STEP};
use pulsar_dsp::{
    env::Adsr,
    filter::{DcBlock, Ladder4},
    math::{clamp, mtof, sinf, PI},
    osc::{PolyBlepOsc, Wave},
    smooth::Smoothed,
    Orbit,
};

pub struct Case {
    pub bank: Option<usize>,
    notes: [u8; 64],
    knobs: [Smoothed; 18],
    targets: [f32; 18],
    inputs: [usize; 13],
    volts: [f32; 17],
    sr: f32,
    gate: u32,
    hit: bool,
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
            inputs: [0; 13],
            volts: [0.; 17],
            sr: 48000.,
            gate: 0,
            hit: false,
            osc: [PolyBlepOsc::new(); 2],
            env: [Adsr::new(); 2],
            phase: 0.,
            filter: Ladder4::new(),
            dc: DcBlock::new(),
        }
    }
    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        for k in &mut self.knobs {
            k.prepare(sr, 0.004);
        }
        self.reset();
    }
    pub fn reset(&mut self) {
        self.volts.fill(0.);
        self.gate = 0;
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
            MOD_INPUT..=92 => {
                self.inputs[(id - MOD_INPUT) as usize] = if (0.0..17.0).contains(&v) {
                    v as usize
                } else {
                    0
                }
            }
            MOD_STEP..=163 => self.notes[(id - MOD_STEP) as usize] = clamp(v, 0., 25.) as u8,
            _ => {}
        }
    }
    pub fn step(&mut self, n: u64, samples: f64) {
        let Some(b) = self.bank else {
            self.reset();
            return;
        };
        let note = self.notes[b * 8 + (n % 8) as usize];
        if note != 0 {
            self.volts[1] = (note as f32 - 13.) / 12.;
        }
        self.volts[2] = if note != 0 { 5. } else { 0. };
        self.gate = (samples * 0.45) as u32;
        let len = 1 + (self.targets[13] * 31. + 0.5) as u32;
        self.hit = pulsar_seq::euclidean(
            n,
            len,
            (self.targets[14] * 32. + 0.5) as u32,
            (self.targets[15] * 31. + 0.5) as u32,
        );
    }
    pub fn tick(&mut self, orbit: &Orbit) -> f32 {
        if self.bank.is_none() {
            return 0.;
        }
        // A blank case costs nothing on older songs. Keep the sequencer
        // advancing so a new cable cannot resurrect an expired gate.
        if self.inputs == [0; 13] {
            self.gate = self.gate.saturating_sub(1);
            if self.gate == 0 {
                self.volts[2] = 0.;
            }
            return 0.;
        }
        let k = self.knobs.each_mut().map(|v| v.tick());
        let x = self.inputs.map(|i| self.volts[i]);
        let v = &mut self.volts;
        // 0 is an open jack. Pitch uses C3 at 0 V. Gates are 5 V.
        if self.gate == 0 {
            v[2] = 0.;
        }
        v[3] = if self.hit && self.gate > 0 { 5. } else { 0. };
        self.gate = self.gate.saturating_sub(1);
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
