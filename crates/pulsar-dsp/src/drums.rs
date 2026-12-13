//! Analogue-style drum synthesis.
//!
//! Every drum sound is built from the same four parts, each optional:
//! - two **tones** (sine, triangle or square) with a pitch sweep of up to two
//!   exponential stages, optionally through a band-pass;
//! - **noise** through up to two filters, with a hand-clap mode that fires
//!   three quick bursts before the tail;
//! - **metal**: six detuned square waves through a band-pass and high-pass,
//!   the classic analogue cymbal and hi-hat recipe, with an optional second,
//!   lower band on its own decay (the 808 cymbal splits its metal in two);
//! - a **drive** stage for punch;
//! - an optional **crusher** that quantises the noise and metal sources to a
//!   few bits and holds them at a lower clock rate, for the grain of the
//!   909's 6-bit cymbal samples.
//!
//! A `DrumSpec` describes one instrument as plain data, and `Hit` plays it.
//! The 808- and 909-style kits are tables of specs in `kits`.

use crate::filter::{Svf, SvfMode};
use crate::math::{expf, tanhf, PI};
use crate::noise::Noise;
use crate::osc::{PolyBlepOsc, Wave};
use libm::sinf;

/// Time constant that takes an exponential decay to -80 dB in `seconds`.
#[inline]
fn tc_for(seconds: f32) -> f32 {
    (seconds / 9.21).max(1e-4)
}

#[inline]
fn mul_for(tc: f32, sr: f32) -> f32 {
    expf(-1.0 / (tc * sr))
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum ToneWave {
    Sine,
    Tri,
    Square,
}

/// A tone with a two-stage exponential pitch sweep:
/// `f(t) = f_end + (f_mid - f_end)·e^(-t/tc2) + (f0 - f_mid)·e^(-t/tc1)`.
#[derive(Clone, Copy, Debug)]
pub struct ToneSpec {
    pub wave: ToneWave,
    pub f0: f32,
    pub f_mid: f32,
    pub f_end: f32,
    pub tc1: f32,
    pub tc2: f32,
    pub level: f32,
}

impl ToneSpec {
    pub const OFF: Self = Self { wave: ToneWave::Sine, f0: 0.0, f_mid: 0.0, f_end: 0.0, tc1: 1.0, tc2: 1.0, level: 0.0 };

    /// Fixed pitch.
    pub const fn fixed(wave: ToneWave, f: f32, level: f32) -> Self {
        Self { wave, f0: f, f_mid: f, f_end: f, tc1: 1.0, tc2: 1.0, level }
    }

    /// One sweep from `f0` to `f_end`.
    pub const fn sweep(wave: ToneWave, f0: f32, f_end: f32, tc: f32, level: f32) -> Self {
        Self { wave, f0, f_mid: f_end, f_end, tc1: tc, tc2: 1.0, level }
    }

    /// Two sweeps: fast from `f0` to `f_mid`, then slower to `f_end`.
    pub const fn sweep2(wave: ToneWave, f0: f32, f_mid: f32, f_end: f32, tc1: f32, tc2: f32, level: f32) -> Self {
        Self { wave, f0, f_mid, f_end, tc1, tc2, level }
    }
}

/// A noise filter stage. `freq == 0` means off.
#[derive(Clone, Copy, Debug)]
pub struct FilterSpec {
    pub mode: SvfMode,
    pub freq: f32,
    pub q: f32,
}

impl FilterSpec {
    pub const OFF: Self = Self { mode: SvfMode::Low, freq: 0.0, q: 0.7 };
    pub const fn lp(freq: f32) -> Self {
        Self { mode: SvfMode::Low, freq, q: 0.7 }
    }
    pub const fn hp(freq: f32) -> Self {
        Self { mode: SvfMode::High, freq, q: 0.7 }
    }
    pub const fn bp(freq: f32, q: f32) -> Self {
        Self { mode: SvfMode::Band, freq, q }
    }
}

/// Decay time in seconds: `base + scale × decay_knob`.
#[derive(Clone, Copy, Debug)]
pub struct Decay {
    pub base: f32,
    pub scale: f32,
}

impl Decay {
    pub const fn new(base: f32, scale: f32) -> Self {
        Self { base, scale }
    }
    fn seconds(&self, knob: f32) -> f32 {
        self.base + self.scale * knob
    }
}

#[derive(Clone, Copy, Debug)]
pub struct DrumSpec {
    pub tone_a: ToneSpec,
    pub tone_b: ToneSpec,
    pub tone_decay: Decay,
    /// Share of the tone envelope that drops away in ~10 ms (cowbell attack).
    pub tone_snap: f32,
    /// Band-pass over the tones; `freq == 0` means off.
    pub tone_filter: FilterSpec,
    pub noise_level: f32,
    pub noise_decay: Decay,
    pub noise_filters: [FilterSpec; 2],
    /// Three quick bursts, then the tail (hand clap).
    pub clap: bool,
    pub metal_level: f32,
    pub metal_decay: Decay,
    pub metal_mult: f32,
    pub metal_bp: f32,
    pub metal_hp: f32,
    /// Second, lower metal band (band-pass only) with its own decay; 0 = off.
    pub metal_low_level: f32,
    pub metal_low_bp: f32,
    pub metal_low_decay: Decay,
    /// `tanh` drive amount; 0 = clean.
    pub drive: f32,
    /// Quantise noise and metal sources to this many bits; 0 = off.
    pub crush_bits: u8,
    /// Sample-and-hold rate for the crushed sources, in Hz.
    pub crush_hz: f32,
}

impl DrumSpec {
    pub const EMPTY: Self = Self {
        tone_a: ToneSpec::OFF,
        tone_b: ToneSpec::OFF,
        tone_decay: Decay::new(0.1, 0.0),
        tone_snap: 0.0,
        tone_filter: FilterSpec::OFF,
        noise_level: 0.0,
        noise_decay: Decay::new(0.1, 0.0),
        noise_filters: [FilterSpec::OFF, FilterSpec::OFF],
        clap: false,
        metal_level: 0.0,
        metal_decay: Decay::new(0.1, 0.0),
        metal_mult: 1.0,
        metal_bp: 10_000.0,
        metal_hp: 7_000.0,
        metal_low_level: 0.0,
        metal_low_bp: 3_440.0,
        metal_low_decay: Decay::new(0.3, 0.0),
        drive: 0.0,
        crush_bits: 0,
        crush_hz: 30_000.0,
    };
}

const METAL_FREQS: [f32; 6] = [205.3, 304.4, 369.6, 522.7, 540.0, 800.0];
const CLAP_BURSTS: [f32; 3] = [0.0, 0.011, 0.022];
const CLAP_TAIL_AT: f32 = 0.032;

#[derive(Clone, Copy)]
struct ToneState {
    phase: f32,
    e1: f32,
    e2: f32,
    m1: f32,
    m2: f32,
    blep: PolyBlepOsc,
}

impl ToneState {
    const fn new() -> Self {
        Self { phase: 0.0, e1: 0.0, e2: 0.0, m1: 0.0, m2: 0.0, blep: PolyBlepOsc::new() }
    }
}

/// One playing drum sound. Retriggering restarts it.
#[derive(Clone, Copy)]
pub struct Hit {
    spec: DrumSpec,
    sr: f32,
    inv_sr: f32,
    active: bool,
    t: f32,
    tune: f32,
    level: f32,
    tones: [ToneState; 2],
    tone_amp: f32,
    tone_mul: f32,
    snap_amp: f32,
    snap_mul: f32,
    tone_svf: Svf,
    noise: Noise,
    noise_amp: f32,
    noise_mul: f32,
    noise_svf: [Svf; 2],
    clap_burst_mul: f32,
    clap_tail_mul: f32,
    clap_tail_amp: f32,
    metal_osc: [PolyBlepOsc; 6],
    metal_amp: f32,
    metal_mul: f32,
    metal_bp: Svf,
    metal_hp: Svf,
    metal_low_amp: f32,
    metal_low_mul: f32,
    metal_low_bp: Svf,
    crush_phase: f32,
    crush_noise: f32,
    crush_metal: f32,
    drive_norm: f32,
    /// Last output, and what is left of it fading out after a retrigger.
    last: f32,
    fade: f32,
    fade_mul: f32,
}

impl Hit {
    pub const fn new(seed: u32) -> Self {
        Self {
            spec: DrumSpec::EMPTY,
            sr: 48_000.0,
            inv_sr: 1.0 / 48_000.0,
            active: false,
            t: 0.0,
            tune: 1.0,
            level: 1.0,
            tones: [ToneState::new(), ToneState::new()],
            tone_amp: 0.0,
            tone_mul: 0.0,
            snap_amp: 0.0,
            snap_mul: 0.0,
            tone_svf: Svf::new(),
            noise: Noise::new(seed),
            noise_amp: 0.0,
            noise_mul: 0.0,
            noise_svf: [Svf::new(), Svf::new()],
            clap_burst_mul: 0.0,
            clap_tail_mul: 0.0,
            clap_tail_amp: 0.0,
            metal_osc: [PolyBlepOsc::new(); 6],
            metal_amp: 0.0,
            metal_mul: 0.0,
            metal_bp: Svf::new(),
            metal_hp: Svf::new(),
            metal_low_amp: 0.0,
            metal_low_mul: 0.0,
            metal_low_bp: Svf::new(),
            crush_phase: 1.0,
            crush_noise: 0.0,
            crush_metal: 0.0,
            drive_norm: 1.0,
            last: 0.0,
            fade: 0.0,
            fade_mul: 0.0,
        }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.inv_sr = 1.0 / sample_rate;
        self.tone_svf.prepare(sample_rate);
        for f in self.noise_svf.iter_mut() {
            f.prepare(sample_rate);
        }
        self.metal_bp.prepare(sample_rate);
        self.metal_hp.prepare(sample_rate);
        self.metal_low_bp.prepare(sample_rate);
        for o in self.metal_osc.iter_mut() {
            o.prepare(sample_rate);
        }
        for t in self.tones.iter_mut() {
            t.blep.prepare(sample_rate);
        }
        self.active = false;
    }

    pub fn is_active(&self) -> bool {
        self.active
    }

    /// `tune` is a frequency multiplier, `decay_knob` 0..1, `level` the peak gain.
    pub fn trigger(&mut self, spec: &DrumSpec, level: f32, tune: f32, decay_knob: f32) {
        let sr = self.sr;
        // A retrigger while still sounding would jump from the old output to
        // the new one: fade the old one out over a few milliseconds instead.
        self.fade = if self.active { self.last + self.fade } else { 0.0 };
        self.fade_mul = mul_for(0.002, sr);
        self.spec = *spec;
        self.active = true;
        self.t = 0.0;
        self.tune = tune;
        self.level = level;

        for (st, ts) in self.tones.iter_mut().zip([spec.tone_a, spec.tone_b]) {
            // Start at a rising zero crossing (sine at 0, triangle at 3/4) so a
            // hit never begins with a step from silence.
            st.phase = if ts.wave == ToneWave::Tri { 0.75 } else { 0.0 };
            st.e1 = 1.0;
            st.e2 = 1.0;
            st.m1 = mul_for(ts.tc1, sr);
            st.m2 = mul_for(ts.tc2, sr);
            st.blep.reset_phase();
        }
        let tone_tc = tc_for(spec.tone_decay.seconds(decay_knob));
        self.tone_amp = 1.0 - spec.tone_snap;
        self.tone_mul = mul_for(tone_tc, sr);
        self.snap_amp = spec.tone_snap;
        self.snap_mul = mul_for(0.01, sr);
        if spec.tone_filter.freq > 0.0 {
            self.tone_svf.reset();
            self.tone_svf.set(spec.tone_filter.freq * tune, spec.tone_filter.q);
        }

        let noise_seconds = spec.noise_decay.seconds(decay_knob);
        self.noise_amp = 1.0;
        self.noise_mul = mul_for(tc_for(noise_seconds), sr);
        for (f, fs) in self.noise_svf.iter_mut().zip(spec.noise_filters) {
            if fs.freq > 0.0 {
                f.reset();
                f.set(fs.freq * tune, fs.q);
            }
        }
        if spec.clap {
            self.clap_burst_mul = mul_for(0.00474, sr);
            self.clap_tail_mul = mul_for(tc_for(noise_seconds), sr);
            self.clap_tail_amp = 0.0;
        }

        self.metal_amp = 1.0;
        self.metal_mul = mul_for(tc_for(spec.metal_decay.seconds(decay_knob)), sr);
        self.metal_bp.reset();
        self.metal_hp.reset();
        self.metal_bp.set(spec.metal_bp * tune, 0.8);
        self.metal_hp.set(spec.metal_hp * tune, 0.7);
        self.metal_low_amp = 1.0;
        self.metal_low_mul = mul_for(tc_for(spec.metal_low_decay.seconds(decay_knob)), sr);
        self.metal_low_bp.reset();
        self.metal_low_bp.set(spec.metal_low_bp * tune, 0.9);
        self.crush_phase = 1.0;

        self.drive_norm = if spec.drive > 0.0 { 1.0 / tanhf(spec.drive) } else { 1.0 };
    }

    /// Fade out fast (closed hat cutting an open hat).
    pub fn choke(&mut self) {
        let fast = mul_for(0.008, self.sr);
        self.tone_mul = self.tone_mul.min(fast);
        self.noise_mul = self.noise_mul.min(fast);
        self.clap_tail_mul = self.clap_tail_mul.min(fast);
        self.metal_mul = self.metal_mul.min(fast);
        self.metal_low_mul = self.metal_low_mul.min(fast);
    }

    /// Quantise to `bits` (signed), as a low-resolution sample would be.
    #[inline]
    fn quantise(x: f32, bits: u8) -> f32 {
        let steps = ((1u32 << (bits.clamp(2, 16) - 1)) - 1) as f32;
        libm::roundf(x.clamp(-1.0, 1.0) * steps) / steps
    }

    #[inline]
    fn tone(&mut self, i: usize) -> f32 {
        let ts = if i == 0 { self.spec.tone_a } else { self.spec.tone_b };
        if ts.level == 0.0 {
            return 0.0;
        }
        let st = &mut self.tones[i];
        let f = (ts.f_end + (ts.f_mid - ts.f_end) * st.e2 + (ts.f0 - ts.f_mid) * st.e1) * self.tune;
        st.e1 *= st.m1;
        st.e2 *= st.m2;
        let v = match ts.wave {
            ToneWave::Sine => {
                let v = sinf(2.0 * PI * st.phase);
                st.phase += f * self.inv_sr;
                if st.phase >= 1.0 {
                    st.phase -= 1.0;
                }
                v
            }
            ToneWave::Tri => {
                let v = 4.0 * (st.phase - 0.5).abs() - 1.0;
                st.phase += f * self.inv_sr;
                if st.phase >= 1.0 {
                    st.phase -= 1.0;
                }
                v
            }
            ToneWave::Square => st.blep.tick(f, Wave::Square),
        };
        v * ts.level
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        if !self.active {
            return 0.0;
        }
        let spec = self.spec;
        let mut out = 0.0;

        // Tones
        let tone_env = self.tone_amp + self.snap_amp;
        if tone_env > 1e-5 && (spec.tone_a.level > 0.0 || spec.tone_b.level > 0.0) {
            let mut x = self.tone(0) + self.tone(1);
            if spec.tone_filter.freq > 0.0 {
                x = self.tone_svf.tick(x, SvfMode::Band) * 2.0;
            }
            out += x * tone_env;
        }
        self.tone_amp *= self.tone_mul;
        self.snap_amp *= self.snap_mul;

        // Noise
        let noise_env = if spec.clap { self.clap_env() } else { self.noise_amp };
        // The crusher's sample-and-hold clock, shared by noise and metal.
        let crush = spec.crush_bits > 0;
        let mut fresh = false;
        if crush {
            self.crush_phase += spec.crush_hz * self.inv_sr;
            if self.crush_phase >= 1.0 {
                self.crush_phase -= 1.0;
                fresh = true;
            }
        }
        if spec.noise_level > 0.0 && noise_env > 1e-5 {
            let mut n = self.noise.tick();
            if crush {
                if fresh {
                    self.crush_noise = Self::quantise(n, spec.crush_bits);
                }
                n = self.crush_noise;
            }
            for (f, fs) in self.noise_svf.iter_mut().zip(spec.noise_filters) {
                if fs.freq > 0.0 {
                    n = f.tick(n, fs.mode);
                }
            }
            out += n * noise_env * spec.noise_level;
        }
        self.noise_amp *= if spec.clap { self.clap_burst_mul } else { self.noise_mul };

        // Metal
        let metal_on = spec.metal_level > 0.0 && self.metal_amp > 1e-5;
        let low_on = spec.metal_low_level > 0.0 && self.metal_low_amp > 1e-5;
        if metal_on || low_on {
            let mut raw = 0.0;
            for (o, f) in self.metal_osc.iter_mut().zip(METAL_FREQS) {
                raw += o.tick(f * spec.metal_mult * self.tune, Wave::Square);
            }
            raw *= 0.25;
            if crush {
                if fresh {
                    self.crush_metal = Self::quantise(raw, spec.crush_bits);
                }
                raw = self.crush_metal;
            }
            if metal_on {
                let m = self.metal_hp.tick(self.metal_bp.tick(raw, SvfMode::Band), SvfMode::High);
                out += m * self.metal_amp * spec.metal_level * 2.0;
            }
            if low_on {
                let m = self.metal_low_bp.tick(raw, SvfMode::Band);
                out += m * self.metal_low_amp * spec.metal_low_level * 2.0;
            }
        }
        self.metal_amp *= self.metal_mul;
        self.metal_low_amp *= self.metal_low_mul;

        if spec.drive > 0.0 {
            out = tanhf(out * spec.drive) * self.drive_norm;
        }

        self.t += self.inv_sr;
        let still = self.tone_amp + self.snap_amp > 1e-5
            || (!spec.clap && self.noise_amp > 1e-5 && spec.noise_level > 0.0)
            || (spec.clap && (self.t < CLAP_TAIL_AT || self.clap_tail_amp > 1e-5))
            || (self.metal_amp > 1e-5 && spec.metal_level > 0.0)
            || (self.metal_low_amp > 1e-5 && spec.metal_low_level > 0.0);
        if !still {
            self.active = false;
        }
        let y = out * self.level;
        self.last = y;
        if self.fade != 0.0 {
            self.fade *= self.fade_mul;
            if self.fade.abs() < 1e-6 {
                self.fade = 0.0;
            }
        }
        y + self.fade
    }

    /// Clap envelope: three bursts, each decaying to ~15% in 9 ms, then the tail.
    #[inline]
    fn clap_env(&mut self) -> f32 {
        let t = self.t;
        if t < CLAP_TAIL_AT {
            for at in CLAP_BURSTS.iter().rev() {
                if t >= *at {
                    if (t - at) < self.inv_sr {
                        self.noise_amp = 1.0; // restart this burst
                    }
                    return self.noise_amp;
                }
            }
            0.0
        } else {
            if t - CLAP_TAIL_AT < self.inv_sr {
                self.clap_tail_amp = 0.9;
            }
            let v = self.clap_tail_amp;
            self.clap_tail_amp *= self.clap_tail_mul;
            v
        }
    }
}
