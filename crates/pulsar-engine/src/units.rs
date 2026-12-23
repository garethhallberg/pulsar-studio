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
    /// Voices the sequencer struck on the last step (bit per voice), for Studio In.
    pub struck: u16,
    /// Whether the last step was accented, for Studio In.
    pub struck_accent: bool,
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
            struck: 0,
            struck_accent: false,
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
        self.struck = 0;
        self.struck_accent = false;
        let Some(b) = self.bank else { return };
        let pat = self.banks[b];
        let len = pat.len.max(1);
        let i = (n % len as u64) as usize;
        for v in 0..KIT_VOICES {
            if pat.rows[v][i] {
                self.trigger(v, pat.accent[i]);
                self.struck |= 1 << v;
            }
        }
        self.struck_accent = self.struck != 0 && pat.accent[i];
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
    /// MIDI note and accent of the last sequenced step, for Studio In.
    pub cv_note: f32,
    pub cv_accent: bool,
}

impl BassUnit {
    pub const fn new() -> Self {
        Self { voice: Voice303::new(), banks: [NotePattern::empty(); BANKS], bank: Some(0), gate_left: 0, cv_note: 48.0, cv_accent: false }
    }

    /// Studio In: gate open (including a held slide).
    pub fn gate_cv(&self) -> bool {
        self.gate_left != 0
    }

    /// Studio In: this note slides into the next.
    pub fn slide_cv(&self) -> bool {
        self.gate_left == u32::MAX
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
        self.cv_note = st.midi(BASS_BASE_NOTE);
        self.cv_accent = st.accent;
        self.voice.note_on(self.cv_note, st.accent, slide_in);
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
    /// Newest note played (lowest note of a chord), for Studio In.
    pub cv_note: u8,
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
            cv_note: 48,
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
                if let Some(low) = notes.iter().take(count).min() {
                    self.cv_note = *low;
                }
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
            self.cv_note = note;
            self.held[0] = note;
            self.held_count = 1;
            self.release_in = (step_samples * (self.gate * 0.95).max(0.15) as f64) as u32;
        }
    }

    pub fn stop(&mut self) {
        self.release();
        self.synth.all_notes_off();
    }

    /// Studio In: a note or chord is held.
    pub fn gate_cv(&self) -> bool {
        self.held_count > 0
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
    /// Arpeggiator over the keys held (Off plays the pattern and keys as usual).
    pub arp: ArpMode,
    /// Arp note length: 0 = 1/4, 1 = 1/8, 2 = 1/16, 3 = 1/32.
    pub arp_rate: u8,
    /// Octaves the arp climbs through (1..3).
    pub arp_oct: u8,
    /// Hold: released keys keep sounding (and keep arpeggiating) until the
    /// next key goes down with none held.
    hold: bool,
    /// Semitones added to every pattern note (key transpose).
    pub transpose: i8,
    /// Samples until the gate closes; `u32::MAX` = held into a tie.
    gate_left: u32,
    /// Keys physically down, oldest first (last-note priority).
    keys: [i8; ORBIT_KEYS],
    held: usize,
    /// Notes the arp plays (and Hold keeps): the keys down, plus any held over.
    set: [i8; ORBIT_KEYS],
    in_set: usize,
    arp_index: usize,
    /// Samples to the next arp note when free-running (stopped) or for the
    /// second 1/32 note in a step; 0 = none due.
    arp_next: u32,
    /// Step length in samples at the current tempo, and whether the clock
    /// runs; see `set_clock`.
    step_len: f64,
    running: bool,
    rng: u32,
}

impl OrbitUnit {
    pub const fn new() -> Self {
        Self {
            voice: Orbit::new(),
            banks: [NotePattern::empty(); BANKS],
            bank: Some(0),
            gate: 0.5,
            arp: ArpMode::Off,
            arp_rate: 2,
            arp_oct: 1,
            hold: false,
            transpose: 0,
            gate_left: 0,
            keys: [0; ORBIT_KEYS],
            held: 0,
            set: [0; ORBIT_KEYS],
            in_set: 0,
            arp_index: 0,
            arp_next: 0,
            step_len: 5512.5,
            running: false,
            rng: 0x9e37_79b9,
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

    /// Called by the engine each block: the step length at the current
    /// tempo, and whether the clock runs. On Start the arp hands its timing
    /// to the clock.
    pub fn set_clock(&mut self, step_len: f64, running: bool) {
        self.step_len = step_len;
        if running && !self.running {
            self.arp_next = 0;
        }
        self.running = running;
    }

    fn arp_on(&self) -> bool {
        self.arp != ArpMode::Off && self.in_set > 0
    }

    /// Arp note length in samples.
    fn arp_len(&self) -> f64 {
        self.step_len * [4.0, 2.0, 1.0, 0.5][self.arp_rate.min(3) as usize]
    }

    pub fn on_step(&mut self, n: u64, step_samples: f64) {
        self.step_len = step_samples;
        if self.arp_on() {
            // The arp takes over from the pattern while it has notes.
            let every = [4u64, 2, 1, 1][self.arp_rate.min(3) as usize];
            if n.is_multiple_of(every) {
                self.arp_note();
                self.arp_next = if self.arp_rate >= 3 { (step_samples * 0.5) as u32 } else { 0 };
            }
            return;
        }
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
        let note = (st.midi(ORBIT_BASE_NOTE) + self.transpose as f32).clamp(0.0, 127.0);
        self.voice.note_on(note, vel, tied_in);
        self.gate_left = if st.slide && next.gate { u32::MAX } else { ((step_samples * self.gate as f64) as u32).max(1) };
    }

    fn rand(&mut self) -> u32 {
        let mut x = self.rng;
        x ^= x << 13;
        x ^= x >> 17;
        x ^= x << 5;
        self.rng = x;
        x
    }

    /// Play the next arp note.
    fn arp_note(&mut self) {
        let mut up = [0i8; ORBIT_KEYS];
        let n = self.in_set;
        up[..n].copy_from_slice(&self.set[..n]);
        up[..n].sort_unstable();
        let oct = self.arp_oct.clamp(1, 3) as usize;
        let total = n * oct;
        let at = |k: usize| up[k % n] as i32 + 12 * (k / n) as i32;
        let idx = self.arp_index;
        let k = match self.arp {
            ArpMode::Up => idx % total,
            ArpMode::Down => total - 1 - idx % total,
            ArpMode::UpDown => {
                let period = if total > 1 { 2 * total - 2 } else { 1 };
                let p = idx % period;
                if p < total { p } else { period - p }
            }
            ArpMode::Random => self.rand() as usize % total,
            ArpMode::Off => return,
        };
        self.arp_index = self.arp_index.wrapping_add(1);
        self.voice.note_on(at(k).clamp(0, 127) as f32, 0.8, false);
        self.gate_left = ((self.arp_len() * self.gate as f64) as u32).max(1);
    }

    pub fn set_arp(&mut self, mode: ArpMode) {
        if mode == self.arp {
            return;
        }
        let was = self.arp_on();
        self.arp = mode;
        self.arp_index = 0;
        self.arp_next = 0;
        if was && !self.arp_on() {
            // Back to plain keys: sound the top key still down, or stop.
            self.gate_left = 0;
            if self.held > 0 {
                self.voice.note_on(self.keys[self.held - 1] as f32, 0.8, false);
            } else {
                self.voice.note_off();
            }
        } else if !was && self.arp_on() && !self.running {
            self.arp_next = 1;
        }
    }

    pub fn hold(&self) -> bool {
        self.hold
    }

    /// Hold off lets go of every note not physically down.
    pub fn set_hold(&mut self, on: bool) {
        self.hold = on;
        if on {
            return;
        }
        self.in_set = self.held;
        self.set[..self.held].copy_from_slice(&self.keys[..self.held]);
        if self.held == 0 && self.arp == ArpMode::Off && self.gate_left == 0 {
            self.voice.note_off();
        }
        if self.in_set == 0 {
            self.arp_next = 0;
        }
    }

    /// A key pressed on the computer keyboard (MIDI note).
    pub fn key_on(&mut self, note: i32, velocity: f32) {
        let note = note.clamp(0, 127) as i8;
        if self.held == 0 && self.hold {
            // A fresh hand after letting go: a new held set.
            self.in_set = 0;
        }
        let was_arp = self.arp_on();
        remove(&mut self.keys, &mut self.held, note);
        push(&mut self.keys, &mut self.held, note);
        remove(&mut self.set, &mut self.in_set, note);
        push(&mut self.set, &mut self.in_set, note);
        if self.arp != ArpMode::Off {
            if !was_arp {
                self.arp_index = 0;
                // Stopped, the arp runs on its own; playing, it waits for the next step.
                if !self.running {
                    self.arp_next = 1;
                }
            }
            return;
        }
        let legato = self.held > 1;
        self.voice.note_on(note as f32, velocity, legato);
        self.gate_left = 0;
    }

    /// A key released: fall back to the last key still held, if any.
    pub fn key_off(&mut self, note: i32) {
        let note = note.clamp(0, 127) as i8;
        let was_top = self.held > 0 && self.keys[self.held - 1] == note;
        remove(&mut self.keys, &mut self.held, note);
        if !self.hold {
            remove(&mut self.set, &mut self.in_set, note);
        }
        if self.arp != ArpMode::Off {
            if self.in_set == 0 {
                self.arp_next = 0;
                self.gate_left = 0;
                self.voice.note_off();
            }
            return;
        }
        if !was_top {
            return;
        }
        if self.held > 0 {
            self.voice.note_on(self.keys[self.held - 1] as f32, 0.8, true);
        } else if !self.hold {
            self.voice.note_off();
        }
    }

    pub fn stop(&mut self) {
        // Keys can arrive before the next block refreshes the clock state.
        self.running = false;
        self.voice.stop();
        self.gate_left = 0;
        self.held = 0;
        self.in_set = 0;
        self.arp_next = 0;
        self.arp_index = 0;
    }

    #[inline]
    pub fn tick(&mut self) -> f32 {
        if self.arp_next != 0 {
            self.arp_next -= 1;
            if self.arp_next == 0 && self.arp_on() {
                self.arp_note();
                if !self.running {
                    self.arp_next = (self.arp_len() as u32).max(1);
                }
            }
        }
        if self.gate_left != 0 && self.gate_left != u32::MAX {
            self.gate_left -= 1;
            if self.gate_left == 0 && (self.held == 0 || self.arp_on()) {
                self.voice.note_off();
            }
        }
        self.voice.tick()
    }
}

fn remove(list: &mut [i8; ORBIT_KEYS], len: &mut usize, note: i8) {
    if let Some(i) = list[..*len].iter().position(|&k| k == note) {
        list.copy_within(i + 1..*len, i);
        *len -= 1;
    }
}

fn push(list: &mut [i8; ORBIT_KEYS], len: &mut usize, note: i8) {
    if *len == ORBIT_KEYS {
        list.copy_within(1.., 0);
        *len -= 1;
    }
    list[*len] = note;
    *len += 1;
}

impl Default for OrbitUnit {
    fn default() -> Self {
        Self::new()
    }
}
