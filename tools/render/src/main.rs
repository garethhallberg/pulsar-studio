//! Offline renderer for listening tests.
//!
//! ```text
//! cargo run -p pulsar-render --release -- out.wav [seconds]
//! ```
//!
//! Renders the rack's "Acid house" groove: both drum boxes, the bass line and
//! the chord stabs, through the master, to a stereo WAV.

use pulsar_engine::Engine;
use pulsar_render::{load_acid_house, render, write_wav_stereo};
use std::time::Instant;

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let path = args.get(1).map(String::as_str).unwrap_or("render.wav");
    let seconds: f32 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(16.0);
    let sr = 48_000u32;

    let mut e = Engine::new();
    e.prepare(sr as f32);
    load_acid_house(&mut e);
    e.start();

    let t0 = Instant::now();
    let (l, r) = render(&mut e, seconds, sr);
    let took = t0.elapsed().as_secs_f64();
    eprintln!("rendered {seconds:.1} s in {:.1} ms ({:.2}% of real time)", took * 1000.0, 100.0 * took / seconds as f64);
    write_wav_stereo(path, &l, &r, sr).expect("write wav");
    eprintln!("wrote {path}");
}
