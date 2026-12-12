//! Offline renderer for listening tests and golden files.
//!
//! ```text
//! cargo run -p pulsar-render --release -- out.wav [seconds] [pattern]
//! ```
//!
//! The pattern uses the same text format as the web UI's presets: 16 tokens,
//! `-` for a rest, otherwise a note name with optional `^`/`v` (octave up or
//! down), `a` (accent) and `s` (slide), e.g. `Ca C C^s D# - ...`.

use pulsar_wasm::{param, Engine};
use std::time::Instant;

pub const ACID_HOUSE: &str = "Ca C C^s D# - C C^a A#s G - Ca C D# Fs G^a -";

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let path = args.get(1).map(String::as_str).unwrap_or("render.wav");
    let seconds: f32 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(16.0);
    let pattern = args.get(3).map(String::as_str).unwrap_or(ACID_HOUSE);
    let sr = 48_000u32;

    let mut engine = Engine::new();
    engine.prepare(sr as f32);
    pulsar_render::load_pattern(&mut engine, pattern);
    engine.set_param(param::TEMPO, 124.0);
    engine.start();

    let frames = (seconds * sr as f32) as usize;
    let mut buf = vec![0.0f32; frames];
    // Sweep the cutoff from closed to open over the render, as a listening test.
    let t0 = Instant::now();
    for (b, chunk) in buf.chunks_mut(128).enumerate() {
        let t = (b * 128) as f32 / frames as f32;
        engine.set_param(param::CUTOFF, 0.15 + 0.6 * t);
        engine.process(chunk);
    }
    let took = t0.elapsed().as_secs_f64();
    eprintln!(
        "rendered {seconds:.1} s in {:.2} ms ({:.3}% of real time)",
        took * 1000.0,
        100.0 * took / seconds as f64
    );
    pulsar_render::write_wav(path, &buf, sr).expect("write wav");
    eprintln!("wrote {path}");
}
