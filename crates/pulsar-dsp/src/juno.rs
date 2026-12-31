//! A Juno-style six-voice polysynth.
//!
//! Each voice: one oscillator giving a sawtooth and a pulse (with pulse-width
//! modulation from the LFO) at once, a square sub-oscillator an octave down,
//! and noise; into a four-pole resonant low-pass with envelope, LFO and
//! keyboard tracking; then the amp, driven by the same ADSR (or a plain gate).
//! The voices sum into a high-pass and the stereo chorus, as on the original.

use crate::chorus::Chorus;
use crate::env::Adsr;
use crate::filter::{Ladder4, Svf, SvfMode};
use crate::math::{clamp, powf, Power};
use crate::noise::Noise;
use crate::smooth::Smoothed;

pub const VOICES: usize = 6;

/// All 0..1 unless noted. Field names follow the panel.
#[derive(Clone, Copy, Debug)]
pub struct JunoParams {
    pub lfo_rate: f32,
    pub lfo_delay: f32,
    pub dco_lfo: f32,
    pub pwm: f32,
    pub saw: bool,
    pub pulse: bool,
    pub sub: f32,
    pub noise: f32,
    pub hpf: f32,
    pub cutoff: f32,
    pub resonance: f32,
    pub env: f32,
    pub vcf_lfo: f32,
    pub kybd: f32,
    /// true = amp follows a plain gate instead of the ADSR.
    pub vca_gate: bool,
    pub level: f32,
    pub attack: f32,
    pub decay: f32,
    pub sustain: f32,
    pub release: f32,
    /// 0 off, 1 I, 2 II, 3 I+II.
    pub chorus: u8,
}

impl JunoParams {
    /// The "House stab" patch.
    pub const DEFAULT: Self = Self {
        lfo_rate: 0.5,
        lfo_delay: 0.0,
        dco_lfo: 0.0,
        pwm: 0.0,
        saw: true,
        pulse: false,
        sub: 0.35,
        noise: 0.0,
        hpf: 0.15,
        cutoff: 0.42,
        resonance: 0.25,
        env: 0.55,
        vcf_lfo: 0.0,
        kybd: 0.5,
        vca_gate: false,
        level: 0.8,
        attack: 0.0,
        decay: 0.3,
        sustain: 0.0,
        release: 0.18,
        chorus: 1,
    };

    /// ADSR times in seconds from the slider positions.
    fn times(&self) -> (f32, f32, f32, f32) {
        let a = 0.002 + self.attack * self.attack * 3.0;
        let d = 0.02 + self.decay * self.decay * 4.0;
        let r = 0.01 + self.release * self.release * 5.0;
        (a, d, self.sustain, r)
    }
}

#[derive(Clone, Copy)]
struct Voice {
    note: i32,
    vel: f32,
    age: u32,
    phase: f32,
    sub_phase: f32,
    lfo_ramp: f32,
    lfo_ramp_step: f32,
    /// The ADSR: drives the filter, and the amp unless the VCA is on gate.
    env: Adsr,
    /// A plain gate for the amp in gate mode.
    gate: Adsr,
    filter: Ladder4,
    noise: Noise,
    pitch: Power,
    bend: Power,
    track: Power,
    sweep: Power,
}

impl Voice {
    fn is_active(&self) -> bool {
        self.env.is_active() || self.gate.is_active()
    }

    const fn new(seed: u32) -> Self {
        Self {
            note: -1,
            vel: 0.0,
            age: 0,
            phase: 0.0,
            sub_phase: 0.0,
            lfo_ramp: 0.0,
            lfo_ramp_step: 1.0,
            env: Adsr::new(),
            gate: Adsr::new(),
            filter: Ladder4::new(),
            noise: Noise::new(seed),
            pitch: Power::new(),
            bend: Power::new(),
            track: Power::new(),
            sweep: Power::new(),
        }
    }
}

#[inline]
fn blep(t: f32, dt: f32) -> f32 {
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

pub struct Juno {
    sr: f32,
    params: JunoParams,
    voices: [Voice; VOICES],
    clock: u32,
    lfo_phase: f32,
    hpf: Svf,
    chorus: Chorus,
    level: Smoothed,
    rate: Power,
    cut: Power,
}

impl Juno {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            params: JunoParams::DEFAULT,
            voices: [Voice::new(11), Voice::new(23), Voice::new(37), Voice::new(41), Voice::new(53), Voice::new(67)],
            clock: 0,
            lfo_phase: 0.0,
            hpf: Svf::new(),
            chorus: Chorus::new(),
            level: Smoothed::new(0.8),
            rate: Power::new(),
            cut: Power::new(),
        }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        for v in self.voices.iter_mut() {
            v.env.prepare(sample_rate);
            v.gate.prepare(sample_rate);
            v.gate.set(0.004, 0.05, 1.0, 0.012);
            v.filter.prepare(sample_rate);
            v.note = -1;
        }
        self.hpf.prepare(sample_rate);
        self.chorus.prepare(sample_rate);
        self.level.prepare(sample_rate, 0.01);
        self.set_params(self.params);
    }

    pub fn params(&self) -> JunoParams {
        self.params
    }

    /// Applies live, including to held notes.
    pub fn set_params(&mut self, p: JunoParams) {
        self.params = p;
        let (a, d, s, r) = p.times();
        for v in self.voices.iter_mut() {
            v.env.set(a, d, s, r);
        }
        self.hpf.set(20.0 * powf(2.0, p.hpf * 5.5), 0.7);
        self.chorus.set_mode(p.chorus as usize);
        self.level.set(clamp(p.level, 0.0, 1.0));
    }

    pub fn note_on(&mut self, note: i32, vel: f32) {
        self.clock = self.clock.wrapping_add(1);
        // Same note already sounding: retrigger it. Else a free voice, else the oldest.
        let idx = self
            .voices
            .iter()
            .position(|v| v.note == note && v.is_active())
            .or_else(|| self.voices.iter().position(|v| !v.is_active()))
            .unwrap_or_else(|| {
                let mut oldest = 0;
                for (i, v) in self.voices.iter().enumerate() {
                    if v.age < self.voices[oldest].age {
                        oldest = i;
                    }
                }
                oldest
            });
        let delay = 0.001 + self.params.lfo_delay * 2.5;
        let v = &mut self.voices[idx];
        v.note = note;
        v.vel = vel;
        v.age = self.clock;
        v.lfo_ramp = 0.0;
        v.lfo_ramp_step = 1.0 / (delay * self.sr);
        v.env.gate_on();
        v.gate.gate_on();
    }

    pub fn note_off(&mut self, note: i32) {
        for v in self.voices.iter_mut() {
            if v.note == note && v.env.is_held() {
                v.env.gate_off();
                v.gate.gate_off();
            }
        }
    }

    pub fn all_notes_off(&mut self) {
        for v in self.voices.iter_mut() {
            v.env.gate_off();
            v.gate.gate_off();
        }
    }

    /// Voices whose key is still down (not in their release).
    pub fn held_voices(&self) -> usize {
        self.voices.iter().filter(|v| v.env.is_held()).count()
    }

    pub fn active_voices(&self) -> usize {
        self.voices.iter().filter(|v| v.is_active()).count()
    }

    /// Stereo out.
    #[inline]
    pub fn tick(&mut self) -> (f32, f32) {
        let p = self.params;
        self.lfo_phase += (0.1 * self.rate.of(2.0, p.lfo_rate * 6.0)) / self.sr;
        if self.lfo_phase >= 1.0 {
            self.lfo_phase -= 1.0;
        }
        let lfo = 4.0 * (self.lfo_phase - 0.5).abs() - 1.0;
        let inv_sr = 1.0 / self.sr;
        let k = p.resonance * 3.8;
        let base_cut = 30.0 * self.cut.of(2.0, p.cutoff * 9.2);

        let mut sum = 0.0;
        for v in self.voices.iter_mut() {
            if !v.is_active() {
                continue;
            }
            let e = v.env.tick();
            let g = v.gate.tick();
            let amp = if p.vca_gate { g } else { e };
            v.lfo_ramp = (v.lfo_ramp + v.lfo_ramp_step).min(1.0);
            let vib = lfo * v.lfo_ramp;
            let f = 440.0 * v.pitch.of(2.0, (v.note as f32 - 69.0) / 12.0) * v.bend.of(2.0, p.dco_lfo * 0.05 * vib);
            let dt = (f * inv_sr).min(0.45);

            let t = v.phase;
            let mut x = 0.0;
            if p.saw {
                x += (2.0 * t - 1.0) - blep(t, dt);
            }
            if p.pulse {
                let w = clamp(0.5 + 0.42 * p.pwm * lfo, 0.05, 0.95);
                let mut sq = if t < w { 1.0 } else { -1.0 };
                sq += blep(t, dt);
                let mut t2 = t - w;
                if t2 < 0.0 {
                    t2 += 1.0;
                }
                sq -= blep(t2, dt);
                x += sq;
            }
            v.phase += dt;
            if v.phase >= 1.0 {
                v.phase -= 1.0;
            }
            if p.sub > 0.0 {
                let sdt = dt * 0.5;
                let st = v.sub_phase;
                let mut s = if st < 0.5 { 1.0 } else { -1.0 };
                s += blep(st, sdt);
                let mut st2 = st + 0.5;
                if st2 >= 1.0 {
                    st2 -= 1.0;
                }
                s -= blep(st2, sdt);
                x += s * p.sub * 0.7;
                v.sub_phase += sdt;
                if v.sub_phase >= 1.0 {
                    v.sub_phase -= 1.0;
                }
            }
            if p.noise > 0.0 {
                x += v.noise.tick() * p.noise * 0.6;
            }

            let track = v.track.of(2.0, p.kybd * (v.note - 60) as f32 / 12.0);
            let fc = base_cut * track * v.sweep.of(2.0, p.env * 6.0 * e + p.vcf_lfo * 2.0 * vib);
            let y = v.filter.tick(x * 0.3, fc, k);
            sum += y * amp * v.vel;
        }

        let hp = self.hpf.tick(sum, SvfMode::High);
        let (l, r) = self.chorus.tick(hp);
        let g = self.level.tick() * 0.9;
        (l * g, r * g)
    }
}

impl Default for Juno {
    fn default() -> Self {
        Self::new()
    }
}
