//! Fixed teaching case. Each input indexes a voltage in the last sample's
//! output table, so even feedback has a bounded cost independent of block size.
use crate::player::Player;
use crate::param::{MOD_SAMPLE_INPUT, MOD_SAMPLE_LOOP, MOD_SAMPLE_FIRE};
use crate::conductor::{roll, Channel, Scope};
use crate::param::{MOD_EXTRA_INPUT, MOD_EXTRA_KNOB, MOD_UTILITY_INPUT, MOD_VOLTAGE};
use crate::param::{MOD_CHANNEL, MOD_GEN_INPUT, MOD_INPUT, MOD_KNOB, MOD_ROOT, MOD_SCALE, MOD_SEED, MOD_STEP, MOD_TIME};
use pulsar_dsp::{
    env::Adsr,
    filter::{DcBlock, Ladder4},
    math::{clamp, mtof, sinf, PI},
    osc::{PolyBlepOsc, Wave},
    smooth::Smoothed,
    Orbit,
};

/// Number of outputs (sockets 1..=OUTS). Socket numbers are part of the
/// song and take formats: append, never renumber.
///  1 Seq pitch, 2 Seq gate, 3 Euclid gate, 4–5 Orbit-1 pitch/gate, 6 LFO,
///  7–8 Env A/B, 9–12 VCO A/B saw/square, 13 Mix, 14 Filter, 15–16 VCA A/B,
///  17–24 Conductor-8, 25–28 Squelch-03 pitch/gate/accent/slide,
///  29–30 Nova-6 pitch/gate, 31–36 Pulsar-16 BD/SD/CP/CH/OH/accent,
///  37–42 Vector-9 BD/SD/CP/CH/OH/accent, 43 bar, 44 section.
///  45 noise, 46 held voltage, 47 quantised pitch, 48 slew.
///  49–56 and 57–64: saw, square, envelope, VCA, LFO, filter, mix, slew.
///  65–67 AND, OR, XOR, 68 switch, 69–70 voltage A/B, 71 B selected.
///  72–73 Sample A/B audio.
pub const OUTS: usize = 73;
/// Inputs: 0–17 as before, 18 Output 2, 19–20 sample and clock, 21 quantiser, 22 slew.
/// Two more sets of pitch, gate, VCA in/CV, filter in/CV, mix A/B and slew.
/// 41–48: logic A/B, switch A/B, clock, reset, voltage A/B.
/// 49–50: Sample A/B trigger.
pub const INS: usize = 51;
const KNOBS: usize = 49;
const TRIGS: usize = 14;
/// Kit voices sent to Studio In: bass drum, snare, clap, closed hat, open hat.
pub const P16_VOICES: [usize; 5] = [0, 1, 6, 10, 9];
pub const V9_VOICES: [usize; 5] = [0, 1, 6, 7, 8];

/// What the other boxes are playing, sampled every tick for Studio In.
#[derive(Default, Clone, Copy)]
pub struct Studio {
    /// MIDI notes; 0 V is C3 (MIDI 48).
    pub sq_note: f32,
    pub sq_gate: bool,
    pub sq_accent: bool,
    pub sq_slide: bool,
    pub nv_note: f32,
    pub nv_gate: bool,
}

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
    const EMPTY: Self = Self {
        next: 0,
        current: None,
        high: false,
        reset_high: false,
        remaining: 0,
        enabled: false,
    };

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

// In the same order as the scale selector. Intervals above the chosen root.
const SCALES: &[&[i32]] = &[
    &[0, 2, 3, 5, 7, 8, 10], // natural minor
    &[0, 2, 4, 5, 7, 9, 11], // major
    &[0, 3, 5, 7, 10],       // minor pentatonic
    &[0, 2, 4, 7, 9],        // major pentatonic
    &[0, 2, 3, 5, 7, 9, 10], // Dorian
    &[0, 1, 3, 5, 7, 8, 10], // Phrygian
    &[0, 2, 4, 6, 7, 9, 11], // Lydian
    &[0, 2, 4, 5, 7, 9, 10], // Mixolydian
    &[0, 1, 3, 5, 6, 8, 10], // Locrian
    &[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
];

fn quantise(volts: f32, root: i32, scale: usize) -> f32 {
    let pitch = clamp(volts, -10., 10.) * 12.;
    // Shift by whole octaves before truncating so negative pitches round down.
    let base = root + ((pitch + 132. - root as f32) as i32 / 12 - 11) * 12;
    let mut lower = base;
    for interval in SCALES[scale].iter().skip(1).copied().chain([12]) {
        let upper = base + interval;
        if 2. * pitch < (lower + upper) as f32 {
            break;
        }
        lower = upper;
    }
    lower as f32 / 12.
}

fn slew(value: f64, target: f32, rise: f32, fall: f32, sr: f32) -> f64 {
    let target = clamp(target, -10., 10.) as f64;
    let time = if target > value { rise } else { fall } as f64;
    if time == 0. {
        return target;
    }
    let step = 1. / (sr as f64 * time * time);
    value + (target - value).clamp(-step, step)
}

pub struct Case {
    pub bank: Option<usize>,
    notes: [u8; 64],
    knobs: [Smoothed; KNOBS],
    targets: [f32; KNOBS],
    inputs: [usize; INS],
    volts: [f32; OUTS + 1],
    trigs: [u32; TRIGS],
    sr: f32,
    heads: [Playhead; 2],
    switch: Playhead,
    channels: [Channel; 8],
    scope: Scope,
    seed: u32,
    noise_cell: u64,
    noise_sample: u32,
    clock_high: bool,
    root: i32,
    scale: usize,
    glide: [f64; 3],
    players: [Player; 2],
    expanded: bool,
    osc: [PolyBlepOsc; 4],
    env: [Adsr; 4],
    phase: [f32; 3],
    filter: [Ladder4; 3],
    dc: [DcBlock; 2],
}

impl Case {
    pub const fn new() -> Self {
        Self {
            bank: Some(0),
            notes: [0; 64],
            knobs: [Smoothed::new(0.0); KNOBS],
            targets: [0.; KNOBS],
            inputs: [0; INS],
            volts: [0.; OUTS + 1],
            trigs: [0; TRIGS],
            sr: 48000.,
            heads: [Playhead::EMPTY; 2],
            switch: Playhead::EMPTY,
            channels: [Channel::new(); 8],
            scope: Scope::new(),
            seed: 1,
            noise_cell: u64::MAX,
            noise_sample: 0,
            clock_high: false,
            root: 0,
            scale: 0,
            glide: [0.; 3],
            players: [Player::NEW; 2],
            expanded: false,
            osc: [PolyBlepOsc::new(); 4],
            env: [Adsr::new(); 4],
            phase: [0.; 3],
            filter: [Ladder4::new(); 3],
            dc: [DcBlock::new(), DcBlock::new()],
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
    pub fn set_bank(&mut self, bank: Option<usize>) {
        // Even a patch with two idle external clocks can have active gates.
        if self.bank.is_some() && bank.is_none() {
            self.reset();
        }
        self.bank = bank;
    }

    pub fn sample_changed(&mut self, slot: usize) {
        if let Some(player) = self.players.get_mut(slot) {
            player.reset();
            self.volts[72 + slot] = 0.;
        }
    }

    pub fn reset(&mut self) {
        for p in &mut self.players { p.reset(); }
        self.volts.fill(0.);
        self.noise_cell = u64::MAX;
        self.clock_high = false;
        self.glide.fill(0.);
        self.trigs = [0; TRIGS];
        self.heads = [Playhead::EMPTY; 2];
        self.switch = Playhead::EMPTY;
        self.scope.reset(self.sr);
        for c in &mut self.channels {
            c.reset();
        }
        self.phase.fill(0.);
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
        for f in &mut self.filter {
            f.prepare(self.sr);
        }
        for d in &mut self.dc {
            d.prepare(self.sr);
        }
    }
    pub fn set(&mut self, id: u32, v: f32) {
        match id {
            MOD_KNOB..=70 | MOD_EXTRA_KNOB..=323 | MOD_VOLTAGE..=327 => {
                let i = if id >= MOD_EXTRA_KNOB { 21 + id - MOD_EXTRA_KNOB } else { id - MOD_KNOB } as usize;
                self.targets[i] = clamp(v, 0., 1.);
                self.knobs[i].set(self.targets[i]);
            }
            MOD_CHANNEL..=249 => {
                let n = (id - MOD_CHANNEL) as usize;
                self.channels[n / 10].set(n % 10, v);
            }
            MOD_TIME => self.scope.time(v, self.sr),
            MOD_SEED => self.seed = (v as u32).min(65535),
            MOD_ROOT => self.root = clamp(v, 0., 11.) as i32,
            MOD_SCALE => self.scale = (v as usize).min(SCALES.len() - 1),
            MOD_SAMPLE_LOOP..=359 => self.players[(id - MOD_SAMPLE_LOOP) as usize].set_loop(v >= 0.5),
            MOD_SAMPLE_FIRE..=361 => self.players[(id - MOD_SAMPLE_FIRE) as usize].trigger(v >= 0.5),
            MOD_INPUT..=98 | MOD_GEN_INPUT..=255 | MOD_EXTRA_INPUT..=347 | MOD_UTILITY_INPUT..=355 | MOD_SAMPLE_INPUT..=357 => {
                // The sequence already owns ids 100–163.
                let index = if id >= MOD_EXTRA_INPUT {
                    23 + id - MOD_EXTRA_INPUT
                } else if id >= MOD_GEN_INPUT {
                    19 + id - MOD_GEN_INPUT
                } else {
                    id - MOD_INPUT
                };
                if id == 97 {
                    self.scope.reset(self.sr);
                }
                self.inputs[index as usize] = if (0.0..(OUTS + 1) as f32).contains(&v) {
                    v as usize
                } else {
                    0
                };
                // Panel placement never determines whether a patch makes sound.
                self.expanded = self.inputs.iter().any(|&source| (49..=64).contains(&source))
                    || self.inputs[23..41].iter().any(|&source| source != 0);
            }
            MOD_STEP..=163 => self.notes[(id - MOD_STEP) as usize] = clamp(v, 0., 25.) as u8,
            _ => {}
        }
    }
    pub fn report(&self, out: &mut [f32], playing: bool) {
        if !playing || self.bank.is_none() {
            out.fill(0.);
            out[OUTS..OUTS + 2].fill(-1.);
            return;
        }
        out[..OUTS].copy_from_slice(&self.volts[1..]);
        let length = 1 + (self.targets[13] * 31. + 0.5) as u64;
        out[OUTS] = self.heads[0].current.map_or(-1., |n| (n % 8) as f32);
        out[OUTS + 1] = self.heads[1].current.map_or(-1., |n| (n % length) as f32);
        self.scope.report(&mut out[OUTS + 2..]);
    }

    /// Studio In triggers for one step: the voices each drum box struck
    /// (bits as in `DrumUnit::struck`), their accents, and the bar and
    /// section pulses. Each trigger is a gate 45% of a step long.
    pub fn studio_step(&mut self, drums: [(u16, bool); 2], bar: bool, section: bool, samples: f64) {
        // Trigger counters only run while the case is in the section.
        if self.bank.is_none() {
            return;
        }
        let len = ((samples * 0.45) as u32).max(1);
        for (k, (struck, accent)) in drums.into_iter().enumerate() {
            let voices = if k == 0 { P16_VOICES } else { V9_VOICES };
            for (j, v) in voices.into_iter().enumerate() {
                if struck & (1 << v) != 0 {
                    self.trigs[k * 6 + j] = len;
                }
            }
            if accent {
                self.trigs[k * 6 + 5] = len;
            }
        }
        if bar {
            self.trigs[12] = len;
        }
        if section {
            self.trigs[13] = len;
        }
    }

    pub(crate) fn gate(&self, jack: usize) -> bool {
        self.bank.is_some() && self.volts[jack] >= 1.
    }

    /// One sample: the two case outputs, left at 0 when unpatched.
    pub fn tick(&mut self, orbit: &Orbit, studio: &Studio, beat: f64, pulse: Option<u64>, samples: f64, pcm: [&[i16]; 2]) -> (f32, f32) {
        let Some(bank) = self.bank else {
            return (0., 0.);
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
        let volts = |on: bool| if on { 5. } else { 0. };
        let (a, b) = (x[41] >= 1., x[42] >= 1.);
        v[65] = volts(a && b);
        v[66] = volts(a || b);
        v[67] = volts(a ^ b);

        // Use the same first-edge and simultaneous reset rules as Sequence.
        let clock = (self.inputs[45] != 0).then_some(x[45]);
        let reset = (self.inputs[46] != 0).then_some(x[46]);
        self.switch.advance(pulse, samples, clock, reset);
        let select_b = self.switch.current.unwrap_or(0) % 2 == 1;
        v[68] = if select_b { x[44] } else { x[43] };
        v[71] = volts(select_b);

        // A positive offset in a feedback loop must never grow without bound.
        for i in 0..2 {
            let gain = 2. * self.knobs[45 + 2 * i].tick() - 1.;
            let offset = 4. * self.knobs[46 + 2 * i].tick() - 2.;
            v[69 + i] = clamp(x[47 + i] * gain + offset, -10., 10.);
        }
        v[25] = (studio.sq_note - 48.) / 12.;
        v[26] = volts(studio.sq_gate);
        v[27] = volts(studio.sq_gate && studio.sq_accent);
        v[28] = volts(studio.sq_slide);
        v[29] = (studio.nv_note - 48.) / 12.;
        v[30] = volts(studio.nv_gate);
        for (i, t) in self.trigs.iter_mut().enumerate() {
            v[31 + i] = volts(*t > 0);
            *t = t.saturating_sub(1);
        }
        self.scope.tick(x[17]);
        // Start a fresh stream every 1/96 beat. Grid-aligned clocks then
        // sample the same white noise at both 44.1 and 48 kHz.
        let cell = ((beat + 1e-10) * 96.) as u64;
        if cell != self.noise_cell {
            self.noise_cell = cell;
            self.noise_sample = 0;
        }
        let noise = roll(self.noise_sample as u64, (cell as u32).wrapping_mul(65537) ^ self.seed ^ 0x53a9);
        self.noise_sample = self.noise_sample.wrapping_add(1);
        let (base, extra) = self.knobs.split_at_mut(21);
        let (voice, generation) = base.split_at_mut(18);
        v[45] = (noise * 2. - 1.) * 5. * generation[0].tick();
        let high = x[20] >= 1.;
        if high && !self.clock_high {
            v[46] = x[19];
        }
        self.clock_high = high;
        v[47] = quantise(x[21], self.root, self.scale);
        self.glide[0] = slew(self.glide[0], x[22], generation[1].tick(), generation[2].tick(), self.sr);
        v[48] = self.glide[0] as f32;
        v[4] = (orbit.pitch() - 48.) / 12.;
        v[5] = if orbit.is_gated() { 5. } else { 0. };
        let count = if self.expanded { 2 } else { 0 };
        // Share the processors while preserving the original socket and knob ids.
        let mut k = [0.; KNOBS];
        for (dst, knob) in k[..18].iter_mut().zip(voice) {
            *dst = knob.tick();
        }
        for (dst, knob) in k[21..45].iter_mut().zip(extra) {
            *dst = knob.tick();
        }
        // A cable can be added at any time, including to the extra voices.
        if self.inputs == [0; INS] {
            return (0., 0.);
        }
        for i in 0..2 + count {
            let (pitch, gate, amp, tune, a, saw, env, vca) = if i < 2 {
                (2 + i, i, 8 + i * 2, 9 + i, 1 + i * 4, 9 + i * 2, 7 + i, 15 + i)
            } else {
                let j = i - 2;
                let input = 23 + j * 9;
                let knob = 21 + j * 12;
                let out = 49 + j * 8;
                (input, input + 1, input + 2, knob, knob + 1, out, out + 2, out + 3)
            };
            let e = &mut self.env[i];
            let high = x[gate] >= 1.;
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
            v[env] = 5. * e.tick();
            let freq = mtof(clamp(48. + 12. * x[pitch] + (k[tune] - 0.5) * 24., 0., 125.));
            let mut square = self.osc[i];
            v[saw] = 5. * self.osc[i].tick(freq, Wave::Saw);
            v[saw + 1] = 5. * square.tick(freq, Wave::Square);
            v[vca] = x[amp] * clamp(x[amp + 1] * 0.2, 0., 1.);
        }
        for i in 0..1 + count {
            let (filter, mix, rate, cut, gain, lfo, low, sum) = if i == 0 {
                (6, 4, 0, 11, 16, 6, 14, 13)
            } else {
                let j = i - 1;
                let input = 23 + j * 9;
                let knob = 21 + j * 12;
                let out = 49 + j * 8;
                self.glide[i] = slew(self.glide[i], x[input + 8], k[knob + 10], k[knob + 11], self.sr);
                v[out + 7] = self.glide[i] as f32;
                (input + 4, input + 6, knob + 5, knob + 6, knob + 8, out + 4, out + 5, out + 6)
            };
            self.phase[i] += (0.05 + 12. * k[rate] * k[rate]) / self.sr;
            if self.phase[i] >= 1. {
                self.phase[i] -= 1.;
            }
            v[lfo] = 5. * sinf(self.phase[i] * 2. * PI);
            v[sum] = x[mix] * (k[gain] - 0.5) + x[mix + 1] * (k[gain + 1] - 0.5);
            let cutoff = mtof(clamp(24. + 108. * k[cut] + 12. * x[filter + 1], 12., 132.));
            v[low] = 5. * self.filter[i].tick(x[filter] * 0.2, cutoff, k[cut + 1] * 3.8);
        }
        for (i, data) in pcm.iter().enumerate() {
            let gate = (self.inputs[49 + i] != 0).then_some(x[49 + i]);
            v[72 + i] = self.players[i].tick(data, gate, self.sr);
        }
        let mut out = [0.; 2];
        for (i, (o, input)) in out.iter_mut().zip([12, 18]).enumerate() {
            let y = self.dc[i].tick(x[input] * 0.08);
            if self.inputs[input] != 0 {
                *o = clamp(y, -0.6, 0.6);
            }
        }
        (out[0], out[1])
    }
}

impl Default for Case {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unpatched_voice_controls_reach_their_targets() {
        let mut case = Case::new();
        case.prepare(48000.);
        case.set_bank(Some(0));
        let orbit = Orbit::new();
        case.set(MOD_KNOB, 0.73);
        case.set(MOD_EXTRA_KNOB, 0.83);
        for _ in 0..2400 {
            case.tick(&orbit, &Studio::default(), 0., None, 6000., [&[], &[]]);
        }
        assert!((case.knobs[0].value() - 0.73).abs() < 0.001);
        assert!((case.knobs[21].value() - 0.83).abs() < 0.001);
    }

    #[test]
    fn nearest_scale_note_across_octaves_and_keys() {
        for octave in -4..=4 {
            let c = octave as f32;
            assert_eq!(quantise(c + 3.25 / 12., 0, 0), (12 * octave + 3) as f32 / 12.);
            assert_eq!(quantise(c + 3.25 / 12., 0, 1), (12 * octave + 4) as f32 / 12.);
            assert_eq!(quantise(c - 0.2 / 12., 0, 0), c);
            // B is the third of G major.
            assert_eq!(quantise(c - 0.8 / 12., 7, 1), (12 * octave - 1) as f32 / 12.);
        }
        for (i, scale) in SCALES.iter().enumerate() {
            for &note in *scale {
                let v = note as f32 / 12.;
                assert_eq!(quantise(v, 0, i), v);
            }
        }
    }

    #[test]
    fn linear_glide_has_independent_times_per_volt() {
        for sr in [44100, 48000] {
            let mut v = 0_f64;
            for i in 0..sr / 4 {
                if i == sr / 8 {
                    assert!((v - 0.5).abs() < 0.001);
                }
                v = slew(v, 1., 0.5, 0.25, sr as f32);
            }
            assert!((v - 1.).abs() < 1e-9);
            // 125 ms at 44.1 kHz ends halfway between samples.
            for i in 0..(sr + 7) / 8 {
                if i == sr / 16 {
                    assert!(v.abs() < 0.001);
                }
                v = slew(v, -1., 0.5, 0.25, sr as f32);
            }
            assert!((v + 1.).abs() < 1e-9);
            assert_eq!(slew(v, 2., 0., 0., sr as f32), 2.);
        }
    }
}
