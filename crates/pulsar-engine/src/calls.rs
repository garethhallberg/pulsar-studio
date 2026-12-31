//! Engine calls by name or number, as the UI sends them.
//!
//! Each call is parsed on the UI side into a small `Copy` value and applied on
//! the audio thread, which never allocates.

use crate::Engine;
use pulsar_seq::NoteStep;

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Call {
    SetParam { unit: u32, id: u32, value: f32 },
    SetDrumVoice { unit: u32, voice: usize, level: f32, tune: f32, decay: f32 },
    SetDrumStep { unit: u32, bank: usize, row: usize, step: usize, on: bool },
    SetLength { unit: u32, bank: usize, len: usize },
    SelectBank { unit: u32, bank: usize },
    SetMode(u32),
    SetSection { i: usize, bars: u32, tempo: f32, banks: [u8; 6], fills: [u8; 6], mutes: u32, fx: u32 },
    SetSongLength(usize),
    SetSongEntry { i: usize, section: usize },
    TriggerSection(usize),
    DrumTrigger { unit: u32, voice: usize, accent: bool },
    SetBassStep { bank: usize, i: usize, step: NoteStep },
    BassAudition(NoteStep),
    SetChordStep { bank: usize, i: usize, kind: u32, count: u32, notes: [u8; 6] },
    ChordNoteOn { note: i32, velocity: f32 },
    ChordNoteOff(i32),
    Start,
    Stop,
    SetOrbitStep { bank: usize, i: usize, step: NoteStep },
    OrbitKeyOn { note: i32, velocity: f32 },
    OrbitKeyOff(i32),
    /// Take a control over from the take. `control` comes from `Hands::control`.
    Hold { control: usize, steps: f32 },
}

fn step(note: f64, octave: f64, accent: f64, slide: f64, gate: f64) -> NoteStep {
    NoteStep {
        note: (note.max(0.0) as u32).min(12) as u8,
        octave: (octave as i32).clamp(-1, 1) as i8,
        accent: accent != 0.0,
        slide: slide != 0.0,
        gate: gate != 0.0,
    }
}

/// A bank or fill from the UI: 0..7, anything else is "none" (255).
fn bank_byte(x: f64) -> u8 {
    if (0.0..255.0).contains(&x) { x as u8 } else { 255 }
}

/// Call names by number, for backends that can't pass strings (the
/// AudioWorklet's `schedule` export). The order is part of the interface:
/// Saved takes store indices into this list. Append only.
pub const NAMES: [&str; 22] = [
    "set_param", "set_drum_voice", "set_drum_step", "set_length", "select_bank", "set_mode",
    "set_section", "set_song_length", "set_song_entry", "trigger_section", "drum_trigger",
    "set_bass_step", "bass_audition", "set_chord_step", "chord_note_on", "chord_note_off", "start", "stop",
    "set_orbit_step", "orbit_key_on", "orbit_key_off", "hold",
];

impl Call {
    /// Parse a call from its number in [`NAMES`].
    pub fn from_id(id: u32, a: &[f64]) -> Option<Call> {
        NAMES.get(id as usize).and_then(|n| Call::parse(n, a))
    }

    /// Parse a call from its export name and numeric arguments. Unknown names
    /// and short argument lists give `None`.
    pub fn parse(name: &str, a: &[f64]) -> Option<Call> {
        // Calls come from the UI, song files and takes: none of them has a
        // reason to send NaN or infinity, so such a call is malformed.
        if a.iter().any(|x| !x.is_finite()) {
            return None;
        }
        let n = |i: usize| a.get(i).copied();
        let u = |i: usize| n(i).map(|x| x.max(0.0) as u32);
        let us = |i: usize| n(i).map(|x| x.max(0.0) as usize);
        let f = |i: usize| n(i).map(|x| x as f32).filter(|x| x.is_finite());
        let b = |i: usize| n(i).map(|x| x != 0.0);
        Some(match name {
            "set_param" => Call::SetParam { unit: u(0)?, id: u(1)?, value: f(2)? },
            "set_drum_voice" => Call::SetDrumVoice { unit: u(0)?, voice: us(1)?, level: f(2)?, tune: f(3)?, decay: f(4)? },
            "set_drum_step" => Call::SetDrumStep { unit: u(0)?, bank: us(1)?, row: us(2)?, step: us(3)?, on: b(4)? },
            "set_length" => Call::SetLength { unit: u(0)?, bank: us(1)?, len: us(2)? },
            "select_bank" => Call::SelectBank { unit: u(0)?, bank: us(1)? },
            "set_mode" => Call::SetMode(u(0)?),
            "set_section" => {
                // i, bars, tempo, a bank per unit, a fill per unit, mutes, fx.
                // Four units (13 arguments) is the format from before Orbit-1:
                // Orbit-1 then sits the section out.
                let units = match a.len() {
                    n if n >= 17 => 6,
                    n if n >= 15 => 5,
                    13 | 14 => 4,
                    _ => return None,
                };
                let mut banks = [255u8; 6];
                let mut fills = [255u8; 6];
                for k in 0..units {
                    banks[k] = bank_byte(a[3 + k]);
                    fills[k] = bank_byte(a[3 + units + k]);
                }
                Call::SetSection { i: us(0)?, bars: u(1)?, tempo: f(2)?, banks, fills, mutes: u(3 + 2 * units)?, fx: u(4 + 2 * units)? }
            }
            "set_song_length" => Call::SetSongLength(us(0)?),
            "set_song_entry" => Call::SetSongEntry { i: us(0)?, section: us(1)? },
            "trigger_section" => Call::TriggerSection(us(0)?),
            "drum_trigger" => Call::DrumTrigger { unit: u(0)?, voice: us(1)?, accent: b(2)? },
            "set_bass_step" => {
                if a.len() < 7 {
                    return None;
                }
                Call::SetBassStep { bank: us(0)?, i: us(1)?, step: step(a[2], a[3], a[4], a[5], a[6]) }
            }
            "bass_audition" => {
                if a.len() < 3 {
                    return None;
                }
                Call::BassAudition(step(a[0], a[1], a[2], 0.0, 1.0))
            }
            "set_chord_step" => {
                if a.len() < 10 {
                    return None;
                }
                Call::SetChordStep {
                    bank: us(0)?,
                    i: us(1)?,
                    kind: u(2)?,
                    count: u(3)?,
                    notes: [4, 5, 6, 7, 8, 9].map(|k| a[k].clamp(0.0, 127.0) as u8),
                }
            }
            "chord_note_on" => Call::ChordNoteOn { note: n(0)? as i32, velocity: f(1)? },
            "chord_note_off" => Call::ChordNoteOff(n(0)? as i32),
            "set_orbit_step" => {
                if a.len() < 7 {
                    return None;
                }
                Call::SetOrbitStep { bank: us(0)?, i: us(1)?, step: step(a[2], a[3], a[4], a[5], a[6]) }
            }
            "orbit_key_on" => Call::OrbitKeyOn { note: n(0)? as i32, velocity: f(1)? },
            "orbit_key_off" => Call::OrbitKeyOff(n(0)? as i32),
            "hold" => Call::Hold { control: us(0)?, steps: f(1)? },
            "start" => Call::Start,
            "stop" => Call::Stop,
            _ => return None,
        })
    }

    /// Apply to the engine. Runs on the audio thread: no allocation.
    pub fn apply(self, e: &mut Engine) {
        match self {
            Call::SetParam { unit, id, value } => e.set_param(unit, id, value),
            Call::SetDrumVoice { unit, voice, level, tune, decay } => e.set_drum_voice(unit, voice, level, tune, decay),
            Call::SetDrumStep { unit, bank, row, step, on } => e.set_drum_step(unit, bank, row, step, on),
            Call::SetLength { unit, bank, len } => e.set_length(unit, bank, len),
            Call::SelectBank { unit, bank } => e.select_bank(unit, bank),
            Call::SetMode(m) => e.set_mode(m),
            Call::SetSection { i, bars, tempo, banks, fills, mutes, fx } => e.set_section(i, bars, tempo, banks, fills, mutes, fx),
            Call::SetSongLength(n) => e.set_song_length(n),
            Call::SetSongEntry { i, section } => e.set_song_entry(i, section),
            Call::TriggerSection(s) => e.trigger_section(s),
            Call::DrumTrigger { unit, voice, accent } => e.drum_trigger(unit, voice, accent),
            Call::SetBassStep { bank, i, step } => e.set_bass_step(bank, i, step),
            Call::BassAudition(step) => e.bass_audition(step),
            Call::SetChordStep { bank, i, kind, count, notes } => e.set_chord_step(bank, i, Engine::chord_step_from(kind, notes, count)),
            Call::ChordNoteOn { note, velocity } => e.chord_note_on(note, velocity),
            Call::ChordNoteOff(note) => e.chord_note_off(note),
            Call::Start => e.start(),
            Call::Stop => e.stop(),
            Call::SetOrbitStep { bank, i, step } => e.set_orbit_step(bank, i, step),
            Call::OrbitKeyOn { note, velocity } => e.orbit_key_on(note, velocity),
            Call::OrbitKeyOff(note) => e.orbit_key_off(note),
            Call::Hold { control, steps } => e.hold(control, steps),
        }
    }
}
