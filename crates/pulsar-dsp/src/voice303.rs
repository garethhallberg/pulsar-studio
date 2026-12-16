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
use crate::filter::DcBlock;
use crate::math::{clamp, mtof, one_pole_coef, powf, tanf, tanhf, PI};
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

// About 60 ms to travel 95% of the interval.
const SLIDE_SECONDS: f32 = 0.020;

/// Small-signal diode ladder, with a soft limit inside the feedback loop.
/// See docs/design.md for the transfer function and the accent circuit.
struct AcidFilter {
    state: [f32; 4],
}

impl AcidFilter {
    // Pole frequencies relative to the frequency of 180° phase shift.
    // Factoring the ladder this way avoids a poorly conditioned direct-form IIR
    // at bass frequencies. Each stage sees the same prewarped frequency.
    fn coefficients(fc: f32, sr: f32) -> [f32; 4] {
        let g = tanf(PI * clamp(fc, 15., 0.4 * sr) / (2. * sr));
        [0.1076506, 0.8730175, 1.9554096, 2.7207766].map(|p| g * p / (1. + g * p))
    }

    fn tick(&mut self, x: f32, poles: [f32; 4], feedback: f32) -> f32 {
        // The four trapezoidal stages together give y = gain * u + memory.
        let mut gain = 1.;
        let mut memory = 0.;
        for (a, s) in poles.iter().zip(self.state) {
            gain *= a;
            memory = s + a * (memory - s);
        }
        // Solve u = tanh(x - feedback * y) without delaying the resonance.
        // Start at the linear solution. Two fixed Newton steps bound the cost.
        let b = x - feedback * memory;
        let k = feedback * gain;
        let mut u = b / (1. + k);
        for _ in 0..2 {
            let t = tanhf(b - k * u);
            u += (t - u) / (1. + k * (1. - t * t));
        }
        for (a, s) in poles.iter().zip(&mut self.state) {
            let delta = a * (u - *s);
            u = *s + delta;
            *s = u + delta;
        }
        u
    }
}

#[derive(Default)]
struct AccentSweep {
    cap: f32,
}

impl AccentSweep {
    fn tick(&mut self, pulse: f32, res: f32, sr: f32) -> f32 {
        // Resistances in kΩ with a 1 µF capacitor. The resonance pot moves
        // the cutoff tap from the immediate pulse towards the stored voltage.
        let source = 47. + 100. * res;
        let tail = 100. * (1. - res);
        let divider = 100. / (source + 100.);
        let supply = pulse * divider;
        // When the diode cuts off the only discharge path is via the tap.
        let (target, resistance) =
            if supply * (100. + tail) > self.cap * 100. { (supply, source * divider) } else { (0., 100.) };
        let tau_ms = resistance + tail;
        self.cap += (target - self.cap) / (1. + 0.001 * sr * tau_ms);
        self.cap + (target - self.cap) * tail / tau_ms
    }
}

pub struct Voice303 {
    sr: f32,
    params: Voice303Params,
    osc: PolyBlepOsc,
    ladder: AcidFilter,
    history: [f32; 7],
    body: f32,
    body_coef: f32,
    accent_amp: Smoothed,
    dc: DcBlock,
    filter_env: DecayEnv,
    sweep: AccentSweep,
    accent: Smoothed,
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
            ladder: AcidFilter { state: [0.; 4] },
            history: [0.; 7],
            body: 0.,
            body_coef: 0.,
            accent_amp: Smoothed::new(0.),
            dc: DcBlock::new(),
            filter_env: DecayEnv::new(),
            sweep: AccentSweep { cap: 0. },
            accent: Smoothed::new(0.6),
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
        self.osc.prepare(2. * sample_rate);
        self.ladder.state.fill(0.);
        self.history.fill(0.);
        self.body = 0.;
        self.body_coef = one_pole_coef(1. / (2. * PI * 150.), 2. * sample_rate);
        // Separate 47 kΩ / 33 nF path into the amplifier.
        self.accent_amp.prepare(sample_rate, 0.001551);
        self.accent_amp.reset(0.);
        self.dc.prepare(sample_rate);
        self.filter_env.prepare(sample_rate);
        self.amp.prepare(sample_rate, 0.001, 1.6, 0.005);
        self.sweep.cap = 0.;
        self.accent_on = false;
        self.slide_coef = one_pole_coef(SLIDE_SECONDS, sample_rate);
        for s in
            [&mut self.cutoff, &mut self.reso, &mut self.env_mod, &mut self.accent, &mut self.drive, &mut self.volume]
        {
            s.prepare(sample_rate, 0.012);
        }
        self.set_params(self.params);
    }

    pub fn params(&self) -> Voice303Params {
        self.params
    }

    pub fn set_params(&mut self, p: Voice303Params) {
        self.params = Voice303Params { tune: clamp(p.tune, -12., 12.), decay: clamp(p.decay, 0., 1.), ..p };
        self.accent.set(clamp(p.accent, 0., 1.));
        self.cutoff.set(clamp(p.cutoff, 0.0, 1.0));
        self.reso.set(clamp(p.resonance, 0.0, 1.0));
        self.env_mod.set(clamp(p.env_mod, 0.0, 1.0));
        self.drive.set(clamp(p.drive, 0.0, 1.0));
        self.volume.set(clamp(p.volume, 0.0, 1.0));
    }

    /// Start a note. `slide_in` means the previous note slid into this one:
    /// glide the pitch and leave the envelopes alone.
    pub fn note_on(&mut self, note: f32, accent: bool, slide_in: bool) {
        self.pitch_target = clamp(note + self.params.tune, -12., 139.);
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
        self.amp.gate_on(0.56);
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
        let fe = self.filter_env.tick();
        let res = self.reso.tick();
        let accent = self.accent.tick();
        let pulse = if self.accent_on { fe * accent } else { 0. };
        let sweep = self.sweep.tick(pulse, res, self.sr);

        let octaves = self.cutoff.tick() * 8.5 + self.env_mod.tick() * 5. * fe + 9. * sweep;
        let poles = AcidFilter::coefficients(30. * powf(2., octaves), self.sr);
        // The linear ladder rings indefinitely at 17. Leave a margin even
        // with the knob fully open. Restore part of the lost bass after it.
        let feedback = 16.5 * res * (1.5 - 0.5 * res);
        let makeup = (1. + 0.45 * feedback) * 2.5;
        self.accent_amp.set(pulse);
        let amp = self.amp.tick() * (1. + 1.05 * self.accent_amp.tick());
        let drive = 1. + self.drive.tick() * 9.;
        let h = &mut self.history;
        h.copy_within(2.., 0);
        for sample in &mut h[5..] {
            let osc = self.osc.tick(freq, wave);
            let y = self.ladder.tick(0.32 * osc, poles, feedback);
            // Recover the fundamental before drive, without feeding a dry
            // oscillator around the filter when the cutoff is closed.
            self.body += self.body_coef * (y - self.body);
            *sample = tanhf((y + 1.55 * res * self.body) * makeup * drive);
        }
        // Half-band FIR before dropping back to the host rate.
        let shaped = 0.5 * h[3] + 0.28125 * (h[2] + h[4]) - 0.03125 * (h[0] + h[6]);
        let out = self.dc.tick(shaped * amp * self.volume.tick() / tanhf(drive));
        // A fully accented square can overshoot on polarity changes after
        // DC removal. Round those peaks without changing ordinary notes.
        let clean = clamp(out, -1., 1.);
        let excess = out - clean;
        clean + excess / (1. + 2. * excess.abs())
    }
}

impl Default for Voice303 {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::math::sinf;

    #[test]
    fn diode_ladder_gain_at_the_phase_crossing() {
        for sr in [44_100, 48_000, 96_000] {
            let poles = AcidFilter::coefficients(1000., sr as f32);
            for feedback in [0., 12., 16.5] {
                let mut filter = AcidFilter { state: [0.; 4] };
                let mut input = 0.;
                let mut output = 0.;
                for i in 0..sr {
                    let x = 0.0001 * sinf(PI * 1000. * i as f32 / sr as f32);
                    let y = filter.tick(x, poles, feedback);
                    if i >= sr / 2 {
                        input += x * x;
                        output += y * y;
                    }
                }
                // At 180° the open-loop response is -1/17. Test the closed
                // loop at low level so saturation doesn't mask tuning errors.
                let ratio = output / input * (17. - feedback) * (17. - feedback);
                assert!((ratio - 1.).abs() < 0.01, "{sr} {feedback} {ratio}");
            }
        }
    }

    #[test]
    fn resonance_delays_the_accent_and_successive_hits_build() {
        for sr in [44_100, 48_000] {
            let mut direct = AccentSweep::default();
            let mut stored = AccentSweep::default();
            let mut peaks = [0_f32; 2];
            for peak in &mut peaks {
                let mut pulse = DecayEnv::new();
                pulse.prepare(sr as f32);
                pulse.trigger(1., 0.2 / 3.);
                let mut peak_sample = 0;
                for i in 0..sr / 8 {
                    let x = pulse.tick();
                    let low = direct.tick(x, 0., sr as f32);
                    let high = stored.tick(x, 1., sr as f32);
                    if i == 0 {
                        assert!(low > 0.5 && high < 0.1);
                    }
                    if high > *peak {
                        *peak = high;
                        peak_sample = i;
                    }
                }
                assert!((sr / 30..sr / 12).contains(&peak_sample));
            }
            assert!(peaks[1] > 1.15 * peaks[0]);
        }
    }

    #[test]
    fn slide_reaches_the_target_without_restarting_the_accent() {
        for sr in [44_100, 48_000] {
            let mut voice = Voice303::new();
            voice.prepare(sr as f32);
            voice.note_on(36., true, false);
            for _ in 0..sr / 8 {
                voice.tick();
            }
            let before = voice.accent_amp.value();
            voice.note_on(48., false, true);
            for _ in 0..sr * 60 / 1000 {
                voice.tick();
            }
            assert!((voice.pitch - 47.4).abs() < 0.03);
            assert!(voice.accent_amp.value() < before * 0.5);
        }
    }

    #[test]
    fn accent_adds_attack_then_gets_out_of_the_way() {
        let energy = |accent| {
            let mut voice = Voice303::new();
            voice.prepare(48_000.);
            voice.set_params(Voice303Params {
                cutoff: 1.,
                env_mod: 0.,
                resonance: 0.,
                accent: 1.,
                ..Voice303Params::DEFAULT
            });
            for _ in 0..4800 {
                voice.tick();
            }
            voice.note_on(36., accent, false);
            let mut energy = [0.; 2];
            for i in 0..14400 {
                let y = voice.tick();
                if i < 2400 {
                    energy[0] += y * y;
                } else if i >= 12000 {
                    energy[1] += y * y;
                }
            }
            energy
        };
        let plain = energy(false);
        let hit = energy(true);
        assert!(hit[0] > 2. * plain[0]);
        assert!((hit[1] / plain[1] - 1.).abs() < 0.06);
    }

    #[test]
    fn extreme_filter_sweeps_stay_bounded_and_release() {
        let mut voice = Voice303::new();
        for sr in [44_100, 48_000, 96_000] {
            voice.prepare(sr as f32);
            for i in 0..32 {
                voice.set_params(Voice303Params {
                    resonance: 1.,
                    accent: 1.,
                    drive: 1.,
                    env_mod: 1.,
                    cutoff: (i % 2) as f32,
                    square: i % 4 < 2,
                    ..Voice303Params::DEFAULT
                });
                voice.note_on(36., true, false);
                for _ in 0..sr / 16 {
                    assert!(voice.tick().abs() < 1.5);
                }
                assert!(voice.ladder.state.iter().all(|x| x.is_finite() && x.abs() < 3.));
            }
            voice.gate_off();
            for _ in 0..sr / 4 {
                voice.tick();
            }
            assert!(voice.tick().abs() < 1e-5);
        }
    }
}
