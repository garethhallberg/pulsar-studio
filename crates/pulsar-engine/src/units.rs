//! The rack's units. Each owns its sound engine and its pattern, and is
//! stepped by the shared clock; each loops its own pattern length, so a
//! 7-step bass line phases against 16-step drums. Levels, mutes and effects
//! live in the mixer; units output their raw signal.
//!
//! Every unit has eight pattern banks (A–H). The engine chooses which bank
//! plays (or none, to sit a section out) and switches only on bar lines.

use pulsar_dsp::math::powf;
use pulsar_dsp::{Hit, Juno, KitDef, Orbit, Voice303, KIT_VOICES};
use pulsar_seq::{ArpMode, ChordPattern, ChordStep, DrumPattern, NotePattern, NoteStep, CHORD_NOTES, MAX_STEPS};

/// Pattern banks per unit (A–H).
pub const BANKS: usize = 8;

// ---------------------------------------------------------------------------
// Drum machines
// ---------------------------------------------------------------------------

#[derive(Clone, Copy)]
pub struct VoiceKnobs {
    pub level: f32,
    /// 0..1, centre = original pitch; spans about ±0.6 octave.
    pub tune: f32,
    pub decay: f32,
}

pub struct DrumUnit {
    pub kit: &'static KitDef,
    hits: [Hit; KIT_VOICES],
    pub knobs: [VoiceKnobs; KIT_VOICES],
    /// Accent gain multiplier minus one, from the accent "voice" level.
    pub accent_level: f32,
    pub banks: [DrumPattern<KIT_VOICES>; BANKS],
    /// The bank playing now; `None` sits the unit out.
    pub bank: Option<usize>,
}

const ACCENT_BOOST: f32 = 0.45;

impl DrumUnit {
    pub const fn new(kit: &'static KitDef, seed: u32) -> Self {
        Self {
            kit,
            hits: [
                Hit::new(seed),
                Hit::new(seed + 1),
                Hit::new(seed + 2),
                Hit::new(seed + 3),
                Hit::new(seed + 4),
                Hit::new(seed + 5),
                Hit::new(seed + 6),
                Hit::new(seed + 7),
                Hit::new(seed + 8),
                Hit::new(seed + 9),
                Hit::new(seed + 10),
            ],
            knobs: [VoiceKnobs { level: 0.7, tune: 0.5, decay: 0.5 }; KIT_VOICES],
            accent_level: 0.6,
            banks: [DrumPattern::empty(); BANKS],
            bank: Some(0),
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        for h in self.hits.iter_mut() {
            h.prepare(sr);
        }
    }

    pub fn trigger(&mut self, voice: usize, accent: bool) {
        if voice >= KIT_VOICES {
            return;
        }
        if let Some(j) = self.kit.chokes[voice] {
            self.hits[j].choke();
        }
        let k = self.knobs[voice];
        let level = k.level * if accent { 1.0 + ACCENT_BOOST * (self.accent_level / 0.6) } else { 1.0 };
        let tune = powf(2.0, (k.tune * 2.0 - 1.0) * 0.6);
        self.hits[voice].trigger(&self.kit.specs[voice], level, tune, k.decay);
    }

    pub fn on_step(&mut self, n: u64) {
        let Some(b) = self.bank else { return };
        let pat = self.banks[b];
        let len = pat.len.max(1);
        let i = (n % len as u64) as usize;
        for v in 0..KIT_VOICES {
            if pat.rows[v][i] {
                self.trigger(v, pat.accent[i]);
            }
        }
    }

    /// Bank playing at global step `n`'s position, for the UI.
    pub fn position(&self, n: u64) -> Option<usize> {
        self.bank.map(|b| (n % self.banks[b].len.max(1) as u64) as usize)
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        let mut s = 0.0;
        for h in self.hits.iter_mut() {
            if h.is_active() {
                s += h.tick();
            }
        }
        s * 0.7
    }
}

// ---------------------------------------------------------------------------
// 303-style bass
// ---------------------------------------------------------------------------

const BASS_BASE_NOTE: i32 = 36; // C2
const BASS_GATE: f64 = 0.55;

pub struct BassUnit {
    pub voice: Voice303,
    pub banks: [NotePattern; BANKS],
    pub bank: Option<usize>,
    /// Samples until the gate closes; `u32::MAX` = held for a slide.
    gate_left: u32,
}

impl BassUnit {
    pub const fn new() -> Self {
        Self { voice: Voice303::new(), banks: [NotePattern::empty(); BANKS], bank: Some(0), gate_left: 0 }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.voice.prepare(sr);
    }

    /// Switch bank (or sit out). Stops a held slide from hanging over.
    pub fn set_bank(&mut self, bank: Option<usize>) {
        if bank != self.bank {
            self.bank = bank;
            if self.gate_left == u32::MAX {
                self.gate_left = 1;
            }
        }
    }

    pub fn on_step(&mut self, n: u64, step_samples: f64) {
        let Some(b) = self.bank else { return };
        let pat = &self.banks[b];
        let len = pat.len.max(1);
        let i = (n % len as u64) as usize;
        let st = pat.step(i);
        if !st.gate {
            return;
        }
        let prev = pat.step((i + len - 1) % len);
        let next = pat.step(i + 1);
        let slide_in = n > 0 && prev.gate && prev.slide;
        self.voice.note_on(st.midi(BASS_BASE_NOTE), st.accent, slide_in);
        self.gate_left = if st.slide && next.gate { u32::MAX } else { (step_samples * BASS_GATE) as u32 };
    }

    /// Play one note now, for auditioning from the UI.
    pub fn audition(&mut self, step: NoteStep, seconds: f32, sr: f32) {
        self.voice.note_on(step.midi(BASS_BASE_NOTE), step.accent, false);
        self.gate_left = (seconds * sr) as u32;
    }

    pub fn stop(&mut self) {
        self.voice.silence();
        self.gate_left = 0;
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        if self.gate_left != 0 && self.gate_left != u32::MAX {
            self.gate_left -= 1;
            if self.gate_left == 0 {
                self.voice.gate_off();
            }
        }
        self.voice.tick()
    }
}

impl Default for BassUnit {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// Juno-style chord synth
// ---------------------------------------------------------------------------

pub struct ChordUnit {
    pub synth: Juno,
    pub banks: [ChordPattern; BANKS],
    pub bank: Option<usize>,
    pub arp: ArpMode,
    /// 0..1 note length.
    pub gate: f32,
    held: [u8; CHORD_NOTES],
    held_count: usize,
    release_in: u32,
    arp_index: usize,
    rng: u32,
}

impl ChordUnit {
    pub const fn new() -> Self {
        Self {
            synth: Juno::new(),
            banks: [ChordPattern::empty(); BANKS],
            bank: Some(0),
            arp: ArpMode::Off,
            gate: 0.5,
            held: [0; CHORD_NOTES],
            held_count: 0,
            release_in: 0,
            arp_index: 0,
            rng: 0x1234_5678,
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.synth.prepare(sr);
    }

    fn release(&mut self) {
        for i in 0..self.held_count {
            self.synth.note_off(self.held[i] as i32);
        }
        self.held_count = 0;
        self.release_in = 0;
    }

    fn rand(&mut self) -> u32 {
        let mut x = self.rng;
        x ^= x << 13;
        x ^= x >> 17;
        x ^= x << 5;
        self.rng = x;
        x
    }

    /// Switch bank (or sit out), releasing any chord still held.
    pub fn set_bank(&mut self, bank: Option<usize>) {
        if bank != self.bank {
            self.bank = bank;
            self.release();
        }
    }

    pub fn on_step(&mut self, n: u64, step_samples: f64) {
        let Some(b) = self.bank else { return };
        let pat = &self.banks[b];
        let len = pat.len.max(1);
        let i = (n % len as u64) as usize;
        let step = pat.steps[i];
        let next = pat.steps[(i + 1) % len];
        let Some((notes, count)) = pat.active(i) else {
            if self.held_count > 0 && self.release_in == 0 {
                self.release();
            }
            return;
        };
        let count = (count as usize).min(CHORD_NOTES);

        if self.arp == ArpMode::Off {
            if let ChordStep::Chord { .. } = step {
                self.release();
                for (k, note) in notes.iter().take(count).enumerate() {
                    self.synth.note_on(*note as i32, 0.8);
                    self.held[k] = *note;
                }
                self.held_count = count;
            }
            if next != ChordStep::Hold {
                self.release_in = (step_samples * (self.gate * 1.6).max(0.1) as f64) as u32;
            }
        } else {
            if let ChordStep::Chord { .. } = step {
                self.arp_index = 0;
            }
            // Two octaves of the chord, sorted.
            let mut up = [0u8; CHORD_NOTES * 2];
            for k in 0..count {
                up[k] = notes[k];
                up[k + count] = notes[k].saturating_add(12);
            }
            let n_up = count * 2;
            up[..n_up].sort_unstable();
            if n_up == 0 {
                return;
            }
            let idx = self.arp_index;
            let note = match self.arp {
                ArpMode::Up => up[idx % n_up],
                ArpMode::Down => up[n_up - 1 - idx % n_up],
                ArpMode::UpDown => {
                    let period = if n_up > 1 { 2 * n_up - 2 } else { 1 };
                    let p = idx % period;
                    if p < n_up { up[p] } else { up[period - p] }
                }
                ArpMode::Random => up[(self.rand() as usize) % n_up],
                ArpMode::Off => unreachable!(),
            };
            self.arp_index += 1;
            self.release();
            self.synth.note_on(note as i32, 0.75);
            self.held[0] = note;
            self.held_count = 1;
            self.release_in = (step_samples * (self.gate * 0.95).max(0.15) as f64) as u32;
        }
    }

    pub fn stop(&mut self) {
        self.release();
        self.synth.all_notes_off();
    }

    #[inline]
    pub fn tick(&mut self) -> (f32, f32) {
        if self.release_in > 0 {
            self.release_in -= 1;
            if self.release_in == 0 {
                self.release();
            }
        }
        self.synth.tick()
    }
}

impl Default for ChordUnit {
    fn default() -> Self {
        Self::new()
    }
}

/// Clamp a pattern length from the UI.
pub fn clamp_len(n: usize) -> usize {
    n.clamp(1, MAX_STEPS)
}

// ---------------------------------------------------------------------------
// Orbit-1: SH-101-style monosynth
// ---------------------------------------------------------------------------

/// Orbit-1's written C, at the 8' range: middle C.
const ORBIT_BASE_NOTE: i32 = 60;
/// Live keys held at once, for last-note priority.
const ORBIT_KEYS: usize = 10;

/// Sequencer for Orbit-1. A step's `slide` flag is a tie: the note runs into
/// the next one without retriggering the envelopes (and glides in auto
/// portamento). `accent` plays the step a little harder.
pub struct OrbitUnit {
    pub voice: Orbit,
    pub banks: [NotePattern; BANKS],
    pub bank: Option<usize>,
    /// Gate length as a fraction of a step (0.05..1).
    pub gate: f32,
    /// Samples until the gate closes; `u32::MAX` = held into a tie.
    gate_left: u32,
    /// Live keys held, oldest first (last-note priority).
    keys: [i8; ORBIT_KEYS],
    held: usize,
}

impl OrbitUnit {
    pub const fn new() -> Self {
        Self {
            voice: Orbit::new(),
            banks: [NotePattern::empty(); BANKS],
            bank: Some(0),
            gate: 0.5,
            gate_left: 0,
            keys: [0; ORBIT_KEYS],
            held: 0,
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.voice.prepare(sr);
    }

    pub fn set_bank(&mut self, bank: Option<usize>) {
        if bank != self.bank {
            self.bank = bank;
            if self.gate_left == u32::MAX {
                self.gate_left = 1;
            }
        }
    }

    pub fn on_step(&mut self, n: u64, step_samples: f64) {
        let Some(b) = self.bank else { return };
        let pat = &self.banks[b];
        let len = pat.len.max(1);
        let i = (n % len as u64) as usize;
        let st = pat.step(i);
        if !st.gate {
            return;
        }
        let prev = pat.step((i + len - 1) % len);
        let next = pat.step(i + 1);
        let tied_in = n > 0 && prev.gate && prev.slide && self.gate_left == u32::MAX;
        let vel = if st.accent { 1.0 } else { 0.7 };
        self.voice.note_on(st.midi(ORBIT_BASE_NOTE), vel, tied_in);
        self.gate_left = if st.slide && next.gate { u32::MAX } else { ((step_samples * self.gate as f64) as u32).max(1) };
    }

    /// A key pressed on the computer keyboard (MIDI note).
    pub fn key_on(&mut self, note: i32, velocity: f32) {
        let note = note.clamp(0, 127) as i8;
        self.remove_key(note);
        if self.held == ORBIT_KEYS {
            self.keys.copy_within(1.., 0);
            self.held -= 1;
        }
        self.keys[self.held] = note;
        self.held += 1;
        let legato = self.held > 1;
        self.voice.note_on(note as f32, velocity, legato);
        self.gate_left = 0;
    }

    /// A key released: fall back to the last key still held, if any.
    pub fn key_off(&mut self, note: i32) {
        let note = note.clamp(0, 127) as i8;
        let was_top = self.held > 0 && self.keys[self.held - 1] == note;
        self.remove_key(note);
        if !was_top {
            return;
        }
        if self.held > 0 {
            self.voice.note_on(self.keys[self.held - 1] as f32, 0.8, true);
        } else {
            self.voice.note_off();
        }
    }

    fn remove_key(&mut self, note: i8) {
        if let Some(i) = self.keys[..self.held].iter().position(|&k| k == note) {
            self.keys.copy_within(i + 1..self.held, i);
            self.held -= 1;
        }
    }

    pub fn stop(&mut self) {
        self.voice.stop();
        self.gate_left = 0;
        self.held = 0;
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        if self.gate_left != 0 && self.gate_left != u32::MAX {
            self.gate_left -= 1;
            if self.gate_left == 0 && self.held == 0 {
                self.voice.note_off();
            }
        }
        self.voice.tick()
    }
}

impl Default for OrbitUnit {
    fn default() -> Self {
        Self::new()
    }
}
