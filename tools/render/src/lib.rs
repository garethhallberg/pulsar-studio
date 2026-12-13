//! Shared helpers for the renderer and the engine's integration tests:
//! loading patterns from the same text formats the web UI's presets use, and
//! writing WAV files.

use pulsar_engine::{param, unit, Engine};
use pulsar_seq::{NoteStep, CHORD_NOTES};
use std::io::Write;

const NAMES: [&str; 13] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B", "C"];

/// One token of the bass format: `-` rest, else a note with optional `^`/`v`
/// (octave), `a` (accent), `s` (slide), e.g. `C^as`.
pub fn parse_bass_step(tok: &str) -> NoteStep {
    if tok == "-" {
        return NoteStep::REST;
    }
    let (name, rest) = if tok.len() > 1 && tok.as_bytes()[1] == b'#' { tok.split_at(2) } else { tok.split_at(1) };
    NoteStep {
        note: NAMES.iter().position(|n| *n == name).unwrap_or(0) as u8,
        octave: if rest.contains('^') { 1 } else if rest.contains('v') { -1 } else { 0 },
        accent: rest.contains('a'),
        slide: rest.contains('s'),
        gate: true,
    }
}

pub fn load_bass(engine: &mut Engine, pattern: &str) {
    load_bass_bank(engine, 0, pattern);
}

pub fn load_bass_bank(engine: &mut Engine, bank: usize, pattern: &str) {
    let toks: Vec<&str> = pattern.split_whitespace().collect();
    for (i, t) in toks.iter().enumerate() {
        engine.set_bass_step(bank, i, parse_bass_step(t));
    }
    engine.set_length(unit::SQ, bank, toks.len().max(1));
}

/// Drum rows as `("BD", "x...x...")`; `"AC"` is the accent row.
pub fn load_drums(engine: &mut Engine, u: u32, rows: &[(&str, &str)]) {
    load_drums_bank(engine, u, 0, rows);
}

pub fn load_drums_bank(engine: &mut Engine, u: u32, bank: usize, rows: &[(&str, &str)]) {
    let ids = if u == unit::P16 { pulsar_dsp::KIT_808.ids } else { pulsar_dsp::KIT_909.ids };
    for (id, row) in rows {
        let r = if *id == "AC" { ids.len() } else { ids.iter().position(|x| x == id).expect("unknown drum id") };
        for (i, c) in row.chars().enumerate() {
            engine.set_drum_step(u, bank, r, i, c == 'x');
        }
    }
}

/// Chord lane: tokens `-` rest, `=` hold, `1`..`8` a chord from `set`.
pub fn load_chords(engine: &mut Engine, set: &[&[u8]], steps: &str) {
    let toks: Vec<&str> = steps.split_whitespace().collect();
    for (i, t) in toks.iter().enumerate() {
        let (kind, notes, count) = match *t {
            "-" => (0, [0u8; CHORD_NOTES], 0),
            "=" => (1, [0u8; CHORD_NOTES], 0),
            d => {
                let c = set[d.parse::<usize>().unwrap_or(1).clamp(1, set.len()) - 1];
                let mut n = [0u8; CHORD_NOTES];
                n[..c.len()].copy_from_slice(c);
                (2, n, c.len() as u32)
            }
        };
        engine.set_chord_step(0, i, Engine::chord_step_from(kind, notes, count));
    }
    engine.set_length(unit::NV, 0, toks.len().max(1));
}

/// The "Detroit stabs" chord set: minor-11 stacks on eight roots.
pub fn detroit_stabs() -> Vec<Vec<u8>> {
    [48u8, 51, 53, 55, 56, 58, 50, 45].iter().map(|r| [0u8, 7, 10, 14, 17].iter().map(|x| r + x).collect()).collect()
}

/// The rack's "Acid house" groove, as in the web UI.
pub fn load_acid_house(e: &mut Engine) {
    e.set_param(unit::GLOBAL, param::TEMPO, 124.0);
    e.set_param(unit::GLOBAL, param::SWING, 0.12);
    load_drums(
        e,
        unit::V9,
        &[
            ("BD", "x...x...x...x..."),
            ("CP", "....x.......x..."),
            ("CH", "x...x...x...x..."),
            ("OH", "..x...x...x...x."),
            ("RD", ".x.x.x.x.x.x.x.x"),
            ("AC", "..x...x...x...x."),
        ],
    );
    load_drums(e, unit::P16, &[("CB", "...x.....x....x."), ("RS", "......x.......x.")]);
    load_bass(e, "Ca C C^s D# - C C^a A#s G - Ca C D# Fs G^a -");
    let set = detroit_stabs();
    let refs: Vec<&[u8]> = set.iter().map(|v| v.as_slice()).collect();
    load_chords(e, &refs, "- - 1 - - - 1 - - - 4 - - - 4 -");
    e.set_param(unit::NV, param::GATE, 0.35);
}

/// Interleaved stereo 16-bit PCM.
pub fn write_wav_stereo(path: &str, left: &[f32], right: &[f32], sr: u32) -> std::io::Result<()> {
    let mut f = std::fs::File::create(path)?;
    let data_len = (left.len() * 4) as u32;
    f.write_all(b"RIFF")?;
    f.write_all(&(36 + data_len).to_le_bytes())?;
    f.write_all(b"WAVEfmt ")?;
    f.write_all(&16u32.to_le_bytes())?;
    f.write_all(&1u16.to_le_bytes())?;
    f.write_all(&2u16.to_le_bytes())?;
    f.write_all(&sr.to_le_bytes())?;
    f.write_all(&(sr * 4).to_le_bytes())?;
    f.write_all(&4u16.to_le_bytes())?;
    f.write_all(&16u16.to_le_bytes())?;
    f.write_all(b"data")?;
    f.write_all(&data_len.to_le_bytes())?;
    for (l, r) in left.iter().zip(right) {
        f.write_all(&((l.clamp(-1.0, 1.0) * 32767.0) as i16).to_le_bytes())?;
        f.write_all(&((r.clamp(-1.0, 1.0) * 32767.0) as i16).to_le_bytes())?;
    }
    Ok(())
}

/// A heap-allocated engine, built in place. The engine holds its delay lines
/// inline (about 1.4 MB), so building one on a thread's stack can overflow it.
pub fn new_engine() -> Box<Engine> {
    use std::alloc::{alloc, handle_alloc_error, Layout};
    let layout = Layout::new::<Engine>();
    unsafe {
        let p = alloc(layout) as *mut Engine;
        if p.is_null() {
            handle_alloc_error(layout);
        }
        Engine::init_at(p);
        Box::from_raw(p)
    }
}

/// Render `seconds` of the engine as it stands, in 128-frame blocks.
pub fn render(e: &mut Engine, seconds: f32, sr: u32) -> (Vec<f32>, Vec<f32>) {
    let n = (seconds * sr as f32) as usize;
    let (mut l, mut r) = (vec![0.0f32; n], vec![0.0f32; n]);
    for (cl, cr) in l.chunks_mut(128).zip(r.chunks_mut(128)) {
        e.process(cl, cr);
    }
    (l, r)
}
