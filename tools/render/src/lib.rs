//! Shared helpers for the renderer and the engine's integration tests.

use pulsar_seq::NoteStep;
use pulsar_wasm::Engine;
use std::io::Write;

const NAMES: [&str; 13] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B", "C"];

/// Parse one token of the preset format into a step.
pub fn parse_step(tok: &str) -> NoteStep {
    if tok == "-" {
        return NoteStep::REST;
    }
    let (name, rest) = if tok.len() > 1 && tok.as_bytes()[1] == b'#' { tok.split_at(2) } else { tok.split_at(1) };
    let note = NAMES.iter().position(|n| *n == name).unwrap_or(0) as u8;
    NoteStep {
        note,
        octave: if rest.contains('^') { 1 } else if rest.contains('v') { -1 } else { 0 },
        accent: rest.contains('a'),
        slide: rest.contains('s'),
        gate: true,
    }
}

pub fn load_pattern(engine: &mut Engine, pattern: &str) {
    let toks: Vec<&str> = pattern.split_whitespace().collect();
    for (i, t) in toks.iter().enumerate() {
        engine.set_step(i, parse_step(t));
    }
    engine.set_length(toks.len().max(1));
}

/// Write mono 16-bit PCM.
pub fn write_wav(path: &str, samples: &[f32], sr: u32) -> std::io::Result<()> {
    let mut f = std::fs::File::create(path)?;
    let data_len = (samples.len() * 2) as u32;
    f.write_all(b"RIFF")?;
    f.write_all(&(36 + data_len).to_le_bytes())?;
    f.write_all(b"WAVEfmt ")?;
    f.write_all(&16u32.to_le_bytes())?;
    f.write_all(&1u16.to_le_bytes())?; // PCM
    f.write_all(&1u16.to_le_bytes())?; // mono
    f.write_all(&sr.to_le_bytes())?;
    f.write_all(&(sr * 2).to_le_bytes())?;
    f.write_all(&2u16.to_le_bytes())?;
    f.write_all(&16u16.to_le_bytes())?;
    f.write_all(b"data")?;
    f.write_all(&data_len.to_le_bytes())?;
    for s in samples {
        let v = (s.clamp(-1.0, 1.0) * 32767.0) as i16;
        f.write_all(&v.to_le_bytes())?;
    }
    Ok(())
}
