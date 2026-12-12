//! Envelopes.

use crate::math::one_pole_coef;

/// Exponential decay envelope: jumps to a peak on trigger, then decays toward
/// zero. Used for the 303's filter envelope and its accent sweep.
#[derive(Clone, Copy)]
pub struct DecayEnv {
    value: f32,
    coef: f32,
    sr: f32,
}

impl DecayEnv {
    pub const fn new() -> Self {
        Self { value: 0.0, coef: 0.0, sr: 48_000.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.value = 0.0;
    }

    /// `decay` is the time constant in seconds.
    pub fn trigger(&mut self, peak: f32, decay: f32) {
        self.value = peak;
        self.coef = one_pole_coef(decay, self.sr);
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        self.value -= self.value * self.coef;
        self.value
    }
}

impl Default for DecayEnv {
    fn default() -> Self {
        Self::new()
    }
}

/// Amplifier envelope: fast attack, slow decay while the gate is held, short
/// release when it closes. Retriggering ramps from the current level, so
/// there's no click.
#[derive(Clone, Copy)]
pub struct AmpEnv {
    value: f32,
    target: f32,
    stage: u8, // 0 idle, 1 attack, 2 decay, 3 release
    attack_coef: f32,
    decay_coef: f32,
    release_coef: f32,
}

impl AmpEnv {
    pub const fn new() -> Self {
        Self { value: 0.0, target: 0.0, stage: 0, attack_coef: 1.0, decay_coef: 0.0, release_coef: 1.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32, attack: f32, decay: f32, release: f32) {
        self.attack_coef = one_pole_coef(attack, sample_rate);
        self.decay_coef = one_pole_coef(decay, sample_rate);
        self.release_coef = one_pole_coef(release, sample_rate);
        self.value = 0.0;
        self.stage = 0;
    }

    pub fn gate_on(&mut self, level: f32) {
        self.target = level;
        self.stage = 1;
    }

    pub fn gate_off(&mut self) {
        if self.stage != 0 {
            self.stage = 3;
        }
    }

    pub fn is_active(&self) -> bool {
        self.stage != 0
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        match self.stage {
            1 => {
                self.value += (self.target * 1.02 - self.value) * self.attack_coef;
                if self.value >= self.target {
                    self.value = self.target;
                    self.stage = 2;
                }
            }
            2 => self.value -= self.value * self.decay_coef,
            3 => {
                self.value -= self.value * self.release_coef;
                if self.value < 1e-5 {
                    self.value = 0.0;
                    self.stage = 0;
                }
            }
            _ => {}
        }
        self.value
    }
}

impl Default for AmpEnv {
    fn default() -> Self {
        Self::new()
    }
}

/// ADSR envelope in the style of the Juno: linear attack, exponential decay
/// to the sustain level, exponential release. In gate mode it's a fast
/// on/off instead. Retriggering starts the attack from the current level.
#[derive(Clone, Copy)]
pub struct Adsr {
    value: f32,
    stage: u8, // 0 idle, 1 attack, 2 decay/sustain, 3 release
    sr: f32,
    attack_step: f32,
    decay_coef: f32,
    sustain: f32,
    release_coef: f32,
}

impl Adsr {
    pub const fn new() -> Self {
        Self { value: 0.0, stage: 0, sr: 48_000.0, attack_step: 1.0, decay_coef: 0.0, sustain: 1.0, release_coef: 1.0 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.value = 0.0;
        self.stage = 0;
    }

    /// Times in seconds; `sustain` 0..1. Safe to call while running.
    pub fn set(&mut self, attack: f32, decay: f32, sustain: f32, release: f32) {
        self.attack_step = 1.0 / (attack.max(0.0005) * self.sr);
        self.decay_coef = one_pole_coef(decay / 3.0, self.sr);
        self.sustain = sustain;
        self.release_coef = one_pole_coef(release / 4.0, self.sr);
    }

    pub fn gate_on(&mut self) {
        self.stage = 1;
    }

    pub fn gate_off(&mut self) {
        if self.stage != 0 {
            self.stage = 3;
        }
    }

    pub fn is_active(&self) -> bool {
        self.stage != 0
    }

    pub fn is_held(&self) -> bool {
        self.stage == 1 || self.stage == 2
    }

    pub fn value(&self) -> f32 {
        self.value
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        match self.stage {
            1 => {
                self.value += self.attack_step;
                if self.value >= 1.0 {
                    self.value = 1.0;
                    self.stage = 2;
                }
            }
            2 => self.value += (self.sustain - self.value) * self.decay_coef,
            3 => {
                self.value -= self.value * self.release_coef;
                if self.value < 1e-5 {
                    self.value = 0.0;
                    self.stage = 0;
                }
            }
            _ => {}
        }
        self.value
    }
}

impl Default for Adsr {
    fn default() -> Self {
        Self::new()
    }
}
