//! A 303-style acid bass voice: one oscillator into a resonant four-pole
//! low-pass, a decaying filter envelope, accent and slide.
//!
//! Character notes, after the original:
//! - Accent forces a short filter decay, boosts the amp and adds an extra
//!   filter sweep. That sweep charges an "accent capacitor" that doesn't fully
//!   discharge between notes, so runs of accented notes climb higher and higher
//!   (the classic wow on consecutive accents).
//! - Slide glides the pitch into the next note without retriggering either
//!   envelope.
//! - The amp envelope decays slowly while the gate is held, then closes
//!   quickly when the gate drops.

use crate::env::{AmpEnv, DecayEnv};
use crate::filter::{DcBlock, Ladder4};
use crate::math::{clamp, mtof, one_pole_coef, powf, tanhf};
use crate::osc::{PolyBlepOsc, Wave};
use crate::smooth::Smoothed;

/// UI-facing parameters, all normalised 0..1 unless noted.
#[derive(Clone, Copy)]
pub struct Voice303Params {
    pub cutoff: f32,
    pub resonance: f32,
    pub env_mod: f32,
    pub decay: f32,
    pub accent: f32,
    pub drive: f32,
    pub volume: f32,
    pub square: bool,
    /// Semitones, -12..12.
    pub tune: f32,
}

impl Voice303Params {
    pub const DEFAULT: Self = Self {
        cutoff: 0.32,
        resonance: 0.7,
        env_mod: 0.55,
        decay: 0.35,
        accent: 0.6,
        drive: 0.35,
        volume: 0.8,
        square: false,
        tune: 0.0,
    };
}

const SLIDE_SECONDS: f32 = 0.055;
const ACCENT_CAP_SECONDS: f32 = 0.045;

pub struct Voice303 {
    sr: f32,
    params: Voice303Params,
    osc: PolyBlepOsc,
    ladder: Ladder4,
    dc: DcBlock,
    filter_env: DecayEnv,
    accent_env: DecayEnv,
    accent_cap: f32,
    accent_cap_coef: f32,
    amp: AmpEnv,
    pitch: f32,
    pitch_target: f32,
    glide_coef: f32,
    slide_coef: f32,
    cutoff: Smoothed,
    reso: Smoothed,
    env_mod: Smoothed,
    drive: Smoothed,
    volume: Smoothed,
    accent_on: bool,
}

impl Voice303 {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            params: Voice303Params::DEFAULT,
            osc: PolyBlepOsc::new(),
            ladder: Ladder4::new(),
            dc: DcBlock::new(),
            filter_env: DecayEnv::new(),
            accent_env: DecayEnv::new(),
            accent_cap: 0.0,
            accent_cap_coef: 0.0,
            amp: AmpEnv::new(),
            pitch: 36.0,
            pitch_target: 36.0,
            glide_coef: 1.0,
            slide_coef: 0.0,
            cutoff: Smoothed::new(0.32),
            reso: Smoothed::new(0.7),
            env_mod: Smoothed::new(0.55),
            drive: Smoothed::new(0.35),
            volume: Smoothed::new(0.8),
            accent_on: false,
        }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.osc.prepare(sample_rate);
        self.ladder.prepare(sample_rate);
        self.dc.prepare(sample_rate);
        self.filter_env.prepare(sample_rate);
        self.accent_env.prepare(sample_rate);
        self.amp.prepare(sample_rate, 0.003, 1.6, 0.008);
        self.accent_cap = 0.0;
        self.accent_cap_coef = one_pole_coef(ACCENT_CAP_SECONDS, sample_rate);
        self.slide_coef = one_pole_coef(SLIDE_SECONDS, sample_rate);
        for s in [&mut self.cutoff, &mut self.reso, &mut self.env_mod, &mut self.drive, &mut self.volume] {
            s.prepare(sample_rate, 0.012);
        }
        self.set_params(self.params);
    }

    pub fn params(&self) -> Voice303Params {
        self.params
    }

    pub fn set_params(&mut self, p: Voice303Params) {
        self.params = p;
        self.cutoff.set(clamp(p.cutoff, 0.0, 1.0));
        self.reso.set(clamp(p.resonance, 0.0, 1.0));
        self.env_mod.set(clamp(p.env_mod, 0.0, 1.0));
        self.drive.set(clamp(p.drive, 0.0, 1.0));
        self.volume.set(clamp(p.volume, 0.0, 1.0));
    }

    /// Start a note. `slide_in` means the previous note slid into this one:
    /// glide the pitch and leave the envelopes alone.
    pub fn note_on(&mut self, note: f32, accent: bool, slide_in: bool) {
        self.pitch_target = note + self.params.tune;
        if slide_in && self.amp.is_active() {
            self.glide_coef = self.slide_coef;
            return;
        }
        self.glide_coef = 1.0;
        self.pitch = self.pitch_target;
        self.accent_on = accent;
        let decay_seconds = if accent { 0.2 } else { 0.2 + self.params.decay * 1.8 };
        // Time constant is a third of the audible decay time.
        self.filter_env.trigger(1.0, decay_seconds / 3.0);
        let level = if accent { 0.62 + 0.38 * self.params.accent } else { 0.62 };
        self.amp.gate_on(level);
        if accent {
            self.accent_env.trigger(1.0, 0.07);
        }
    }

    pub fn gate_off(&mut self) {
        self.amp.gate_off();
    }

    /// Stop immediately-ish (fast release), e.g. on transport stop.
    pub fn silence(&mut self) {
        self.amp.gate_off();
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        self.pitch += (self.pitch_target - self.pitch) * self.glide_coef;
        let freq = mtof(self.pitch);
        let wave = if self.params.square { Wave::Square } else { Wave::Saw };
        let osc = self.osc.tick(freq, wave);

        let fe = self.filter_env.tick();
        let ae = self.accent_env.tick();
        self.accent_cap += (ae - self.accent_cap) * self.accent_cap_coef;

        let cutoff = self.cutoff.tick();
        let env_mod = self.env_mod.tick();
        let base_hz = 30.0 * powf(2.0, cutoff * 8.5);
        let octaves = env_mod * 4.5 * fe + self.params.accent * 9.0 * self.accent_cap;
        let fc = base_hz * powf(2.0, octaves);
        let k = self.reso.tick() * 4.1;

        let y = self.ladder.tick(osc * 0.8, fc, k);
        let amp = self.amp.tick();
        let drive = 1.0 + self.drive.tick() * 9.0;
        let shaped = tanhf(y * drive) / tanhf(drive).max(0.76);
        let out = self.dc.tick(shaped * amp * self.volume.tick());
        clamp(out, -1.5, 1.5)
    }
}

impl Default for Voice303 {
    fn default() -> Self {
        Self::new()
    }
}
