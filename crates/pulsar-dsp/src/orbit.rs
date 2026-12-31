//! Orbit-1: an SH-101-style monophonic synth voice.
//!
//! One oscillator whose saw, pulse and sub all come from a single phase, as
//! on the original: the sub is a flip-flop divider of the main oscillator,
//! one octave down (square), two octaves down (square) or two octaves down
//! (25% pulse). A source mixer blends them with white noise, into a resonant
//! four-pole low-pass, then an amp that follows the ADSR or simply the gate.
//!
//! Modulation, after the original's panel:
//! - LFO: triangle, square, random (sample and hold) or noise; one rate.
//! - VCO: range 16'/8'/4'/2', vibrato from the LFO, pulse width set by hand,
//!   by the LFO or by the envelope.
//! - VCF: cutoff, resonance, envelope amount, LFO amount, keyboard follow.
//! - Portamento: off, always, or auto (only when notes overlap: legato).
//!
//! Everything is band-limited with PolyBLEP, including the sub transitions.

use crate::env::Adsr;
use crate::filter::{DcBlock, Ladder4};
use crate::math::{clamp, one_pole_coef, powf, tanhf, Power};
use crate::noise::Noise;
use crate::smooth::Smoothed;

/// UI-facing parameters, normalised 0..1 unless noted.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct OrbitParams {
    /// 0..3 = 16', 8', 4', 2' (8' plays the written note).
    pub range: u8,
    /// Semitones, -12..12.
    pub tune: f32,
    pub lfo_rate: f32,
    /// 0 triangle, 1 square, 2 random (S&H), 3 noise.
    pub lfo_wave: u8,
    /// LFO to pitch.
    pub vibrato: f32,
    /// Manual pulse width: 0 = square (50%), 1 = narrowest (about 5%).
    pub pw: f32,
    /// Source of pulse-width modulation: 0 manual, 1 LFO, 2 envelope.
    pub pwm_src: u8,
    /// Mixer levels.
    pub pulse: f32,
    pub saw: f32,
    pub sub: f32,
    /// 0 one octave down, 1 two octaves down, 2 two octaves down 25% pulse.
    pub sub_mode: u8,
    pub noise: f32,
    pub cutoff: f32,
    pub resonance: f32,
    pub env_amt: f32,
    pub vcf_lfo: f32,
    pub kybd: f32,
    pub attack: f32,
    pub decay: f32,
    pub sustain: f32,
    pub release: f32,
    /// VCA follows the gate instead of the envelope.
    pub gate_vca: bool,
    pub porta: f32,
    /// 0 off, 1 on, 2 auto (legato only).
    pub porta_mode: u8,
    pub volume: f32,
}

impl OrbitParams {
    /// A bright, singing lead.
    pub const DEFAULT: Self = Self {
        range: 1,
        tune: 0.0,
        lfo_rate: 0.45,
        lfo_wave: 0,
        vibrato: 0.12,
        pw: 0.3,
        pwm_src: 1,
        pulse: 0.0,
        saw: 0.8,
        sub: 0.3,
        sub_mode: 0,
        noise: 0.0,
        cutoff: 0.55,
        resonance: 0.35,
        env_amt: 0.4,
        vcf_lfo: 0.0,
        kybd: 0.5,
        attack: 0.05,
        decay: 0.45,
        sustain: 0.6,
        release: 0.3,
        gate_vca: false,
        porta: 0.25,
        porta_mode: 2,
        volume: 0.8,
    };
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

/// Band-limited pulse of `width` (fraction high) at phase `t`, step `dt`.
#[inline]
fn pulse(t: f32, dt: f32, width: f32) -> f32 {
    let naive = if t < width { 1.0 } else { -1.0 };
    let mut t2 = t + 1.0 - width;
    if t2 >= 1.0 {
        t2 -= 1.0;
    }
    naive + blep(t, dt) - blep(t2, dt)
}

/// Seconds for an envelope stage from a 0..1 knob: 1 ms to `max` s, exponential.
#[inline]
fn env_time(x: f32, max: f32) -> f32 {
    0.001 * powf(max / 0.001, clamp(x, 0.0, 1.0))
}

pub struct Orbit {
    sr: f32,
    p: OrbitParams,
    phase: f32,
    /// Counts main-oscillator cycles, for the sub dividers.
    cycles: u32,
    lfo_phase: f32,
    lfo_held: f32,
    lfo_noise: f32,
    noise: Noise,
    ladder: Ladder4,
    dc: DcBlock,
    env: Adsr,
    gate_env: Adsr,
    /// Current pitch (MIDI note, glides) and target.
    pitch: f32,
    target: f32,
    gated: bool,
    sounding: bool,
    velocity: f32,
    glide_coef: f32,
    cutoff: Smoothed,
    vol: Smoothed,
    rate: Power,
    tone: Power,
    base: Power,
    sweep: Power,
}

impl Orbit {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            p: OrbitParams::DEFAULT,
            phase: 0.0,
            cycles: 0,
            lfo_phase: 0.0,
            lfo_held: 0.0,
            lfo_noise: 0.0,
            noise: Noise::new(0x0b17_1001),
            ladder: Ladder4::new(),
            dc: DcBlock::new(),
            env: Adsr::new(),
            gate_env: Adsr::new(),
            pitch: 60.0,
            target: 60.0,
            gated: false,
            sounding: false,
            velocity: 1.0,
            glide_coef: 1.0,
            cutoff: Smoothed::new(0.55),
            vol: Smoothed::new(0.8),
            rate: Power::new(),
            tone: Power::new(),
            base: Power::new(),
            sweep: Power::new(),
        }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.ladder.prepare(sample_rate);
        self.dc.prepare(sample_rate);
        self.env.prepare(sample_rate);
        self.gate_env.prepare(sample_rate);
        self.gate_env.set(0.002, 0.01, 1.0, 0.006);
        self.cutoff.prepare(sample_rate, 0.008);
        self.vol.prepare(sample_rate, 0.02);
        self.cutoff.reset(self.p.cutoff);
        self.vol.reset(self.p.volume);
        self.set_params(self.p);
    }

    pub fn params(&self) -> OrbitParams {
        self.p
    }

    pub fn set_params(&mut self, p: OrbitParams) {
        self.p = p;
        self.env.set(env_time(p.attack, 3.0), env_time(p.decay, 8.0), clamp(p.sustain, 0.0, 1.0), env_time(p.release, 8.0));
        // Portamento: 0 to about 1.5 s to cover most of an interval.
        let secs = 1.5 * p.porta * p.porta;
        self.glide_coef = if secs < 0.001 { 1.0 } else { one_pole_coef(secs / 3.0, self.sr) };
        self.cutoff.set(p.cutoff);
        self.vol.set(p.volume);
    }

    /// Start a note (MIDI number). `legato` = the previous note is still held
    /// (a tie in the sequencer, or overlapping keys): the envelopes carry on,
    /// and in auto portamento the pitch glides.
    pub fn note_on(&mut self, note: f32, velocity: f32, legato: bool) {
        self.target = note;
        let glide = match self.p.porta_mode {
            0 => false,
            1 => self.sounding,
            _ => legato && self.gated,
        };
        if !glide || self.glide_coef >= 1.0 {
            self.pitch = note;
        }
        self.velocity = clamp(velocity, 0.0, 1.0);
        if !(legato && self.gated) {
            self.env.gate_on();
            self.gate_env.gate_on();
            if self.p.lfo_wave == 2 {
                // Random LFO gets a fresh value on each new note too.
                self.lfo_held = self.noise.tick();
            }
        }
        self.gated = true;
        self.sounding = true;
    }

    pub fn note_off(&mut self) {
        self.gated = false;
        self.env.gate_off();
        self.gate_env.gate_off();
    }

    /// Stop at once (transport stop).
    pub fn stop(&mut self) {
        self.note_off();
    }

    /// Pitch after portamento, before oscillator tuning.
    pub fn pitch(&self) -> f32 { self.pitch }

    pub fn is_gated(&self) -> bool {
        self.gated
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        let p = self.p;
        let env = self.env.tick();
        let vca_env = if p.gate_vca { self.gate_env.tick() } else {
            self.gate_env.tick();
            env
        };
        if !self.env.is_active() && !self.gate_env.is_active() {
            self.sounding = false;
        }

        // ---- LFO (0.1 to 30 Hz) ----
        let rate = 0.1 * self.rate.of(300.0, clamp(p.lfo_rate, 0.0, 1.0));
        self.lfo_phase += rate / self.sr;
        let wrapped = self.lfo_phase >= 1.0;
        if wrapped {
            self.lfo_phase -= 1.0;
        }
        let lfo = match p.lfo_wave {
            0 => 1.0 - 4.0 * (self.lfo_phase - 0.5).abs(),
            1 => if self.lfo_phase < 0.5 { 1.0 } else { -1.0 },
            2 => {
                if wrapped {
                    self.lfo_held = self.noise.tick();
                }
                self.lfo_held
            }
            _ => {
                // Noise, smoothed to the LFO rate.
                let c = one_pole_coef(1.0 / (rate * 6.0), self.sr);
                self.lfo_noise += (self.noise.tick() - self.lfo_noise) * c;
                clamp(self.lfo_noise * 3.0, -1.0, 1.0)
            }
        };

        // ---- pitch ----
        if self.pitch != self.target {
            self.pitch += (self.target - self.pitch) * self.glide_coef;
            if (self.pitch - self.target).abs() < 1e-3 {
                self.pitch = self.target;
            }
        }
        let octave = (p.range.min(3) as f32 - 1.0) * 12.0;
        let vib = p.vibrato * p.vibrato * 1.5 * lfo;
        let freq = 440.0 * self.tone.of(2.0, (self.pitch + octave + p.tune + vib - 69.0) / 12.0);
        let dt = (freq / self.sr).min(0.45);

        // ---- oscillator: saw, pulse, sub from one phase ----
        let t = self.phase;
        let pw_amt = match p.pwm_src {
            1 => p.pw * (0.5 + 0.5 * lfo),
            2 => p.pw * env,
            _ => p.pw,
        };
        let width = 0.5 - 0.45 * clamp(pw_amt, 0.0, 1.0);
        let saw = (2.0 * t - 1.0) - blep(t, dt);
        let pul = pulse(t, dt, width);
        let sub = match p.sub_mode {
            0 => pulse(((self.cycles & 1) as f32 + t) * 0.5, dt * 0.5, 0.5),
            1 => pulse(((self.cycles & 3) as f32 + t) * 0.25, dt * 0.25, 0.5),
            _ => pulse(((self.cycles & 3) as f32 + t) * 0.25, dt * 0.25, 0.25),
        };
        self.phase += dt;
        if self.phase >= 1.0 {
            self.phase -= 1.0;
            self.cycles = self.cycles.wrapping_add(1);
        }
        let noise = self.noise.tick();
        let mix = 0.5 * (p.saw * saw + p.pulse * pul + p.sub * sub + p.noise * noise);

        // ---- filter: cutoff 20 Hz to 18 kHz plus modulation in octaves ----
        let base = 20.0 * self.base.of(900.0, clamp(self.cutoff.tick(), 0.0, 1.0));
        let octs = p.env_amt * 7.0 * env + p.vcf_lfo * 3.0 * lfo + p.kybd * (self.pitch + octave - 60.0) / 12.0;
        let fc = clamp(base * self.sweep.of(2.0, octs), 20.0, self.sr * 0.45);
        let k = p.resonance * 4.1;
        let y = self.ladder.tick(mix, fc, k);

        // ---- amp ----
        let amp = vca_env * (0.6 + 0.4 * self.velocity) * self.vol.tick();
        let out = self.dc.tick(tanhf(y * 1.3) * amp);
        out * 0.9
    }
}

impl Default for Orbit {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    extern crate std;
    use super::*;
    use std::vec::Vec;

    fn run(o: &mut Orbit, n: usize) -> Vec<f32> {
        (0..n).map(|_| o.tick()).collect()
    }
    fn rms(x: &[f32]) -> f32 {
        (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
    }
    /// Zero crossings per second, rising, as a rough pitch.
    fn rising(x: &[f32], sr: f32) -> f32 {
        let n = x.windows(2).filter(|w| w[0] < 0.0 && w[1] >= 0.0).count();
        n as f32 * sr / x.len() as f32
    }

    fn voice(p: OrbitParams) -> Orbit {
        let mut o = Orbit::new();
        o.prepare(48_000.0);
        o.set_params(p);
        o
    }

    #[test]
    fn plays_in_tune_and_is_silent_after_release() {
        // Pure sub-free saw, filter open: pitch of A4 (69) at 8'.
        let p = OrbitParams { saw: 1.0, sub: 0.0, cutoff: 1.0, env_amt: 0.0, kybd: 0.0, vibrato: 0.0, resonance: 0.0, sustain: 1.0, porta_mode: 0, ..OrbitParams::DEFAULT };
        let mut o = voice(p);
        o.note_on(69.0, 1.0, false);
        run(&mut o, 4800);
        let x = run(&mut o, 48_000);
        let f = rising(&x, 48_000.0);
        assert!((f - 440.0).abs() < 3.0, "{f}");
        assert!(x.iter().all(|v| v.is_finite() && v.abs() < 1.0));
        o.note_off();
        run(&mut o, 48_000 * 2);
        assert!(rms(&run(&mut o, 4800)) < 1e-4);
    }

    #[test]
    fn range_shifts_octaves() {
        let base = OrbitParams { saw: 1.0, sub: 0.0, cutoff: 1.0, env_amt: 0.0, kybd: 0.0, vibrato: 0.0, sustain: 1.0, porta_mode: 0, ..OrbitParams::DEFAULT };
        let f = |range| {
            let mut o = voice(OrbitParams { range, ..base });
            o.note_on(57.0, 1.0, false);
            run(&mut o, 4800);
            rising(&run(&mut o, 48_000), 48_000.0)
        };
        let (a, b, c) = (f(0), f(1), f(2));
        assert!((b - 220.0).abs() < 2.0 && (a - 110.0).abs() < 2.0 && (c - 440.0).abs() < 3.0, "{a} {b} {c}");
    }

    #[test]
    fn sub_modes_sit_one_and_two_octaves_down() {
        let base = OrbitParams { saw: 0.0, sub: 1.0, cutoff: 1.0, env_amt: 0.0, kybd: 0.0, vibrato: 0.0, sustain: 1.0, porta_mode: 0, ..OrbitParams::DEFAULT };
        for (mode, want) in [(0u8, 220.0f32), (1, 110.0), (2, 110.0)] {
            let mut o = voice(OrbitParams { sub_mode: mode, ..base });
            o.note_on(69.0, 1.0, false);
            run(&mut o, 4800);
            let f = rising(&run(&mut o, 48_000), 48_000.0);
            assert!((f - want).abs() < 2.0, "sub mode {mode}: {f}");
        }
    }

    #[test]
    fn auto_portamento_glides_only_on_legato() {
        let p = OrbitParams { porta: 0.6, porta_mode: 2, ..OrbitParams::DEFAULT };
        let mut o = voice(p);
        o.note_on(60.0, 1.0, false);
        run(&mut o, 2000);
        o.note_on(72.0, 1.0, true);
        run(&mut o, 200);
        assert!(o.pitch > 60.0 && o.pitch < 71.0, "glides on legato: {}", o.pitch);
        o.note_off();
        run(&mut o, 100);
        o.note_on(60.0, 1.0, false);
        assert_eq!(o.pitch, 60.0, "a detached note jumps straight there");
    }

    #[test]
    fn gate_vca_and_envelope_differ() {
        // Slow attack: envelope VCA starts quiet, gate VCA starts loud.
        let p = OrbitParams { attack: 0.8, ..OrbitParams::DEFAULT };
        let mut env = voice(p);
        let mut gate = voice(OrbitParams { gate_vca: true, ..p });
        env.note_on(60.0, 1.0, false);
        gate.note_on(60.0, 1.0, false);
        let (a, b) = (rms(&run(&mut env, 2400)), rms(&run(&mut gate, 2400)));
        assert!(b > 4.0 * a, "gate {b} vs env {a}");
    }

    #[test]
    fn every_lfo_and_pwm_source_is_finite() {
        for wave in 0..4u8 {
            for src in 0..3u8 {
                let p = OrbitParams { lfo_wave: wave, pwm_src: src, pulse: 1.0, noise: 0.3, vcf_lfo: 0.5, vibrato: 0.6, lfo_rate: 0.9, resonance: 1.0, ..OrbitParams::DEFAULT };
                let mut o = voice(p);
                o.note_on(48.0, 1.0, false);
                let x = run(&mut o, 9600);
                assert!(x.iter().all(|v| v.is_finite() && v.abs() < 1.5), "wave {wave} src {src}");
                assert!(rms(&x) > 0.01);
            }
        }
    }
}
