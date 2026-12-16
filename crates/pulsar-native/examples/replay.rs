//! Replay a JSON batch of UI calls (`[["name",[args…]],…]`) through the
//! native renderer, add `start`, render two seconds and report.
//!
//!     cargo run -p pulsar-native --example replay -- calls.json
//!     cargo run --release -p pulsar-native --example replay -- calls.json out.wav 64   # mixdown, 64 bars
fn main() {
    let path = std::env::args().nth(1).expect("path to a calls.json");
    let text = std::fs::read_to_string(path).unwrap();
    // Tiny parser for [["name",[n,n,…]],…] so the crate needs no JSON dependency.
    let mut calls = vec![];
    for item in text.split("],[\"").map(|s| s.trim_matches(|c| c == '[' || c == ']' || c == '"')) {
        let (name, rest) = item.split_once("\",[").or_else(|| item.split_once("\",")).unwrap_or((item, ""));
        let args: Vec<f64> = rest.split(',').filter_map(|x| x.trim_matches(|c| c == '[' || c == ']').parse().ok()).collect();
        calls.push((name.trim_matches('"').to_string(), args));
    }
    if let (Some(wav), Some(bars)) = (std::env::args().nth(2), std::env::args().nth(3)) {
        let parsed: Vec<_> = calls.iter().filter_map(|(n, a)| pulsar_native::Call::parse(n, a)).collect();
        let spec = pulsar_native::mixdown::Spec { sample_rate: 48_000, bars: bars.parse().unwrap(), bits: 24, max_tail: 10.0, target_lufs: None };
        let t = std::time::Instant::now();
        let (out, s) = pulsar_native::mixdown::render(&parsed, &[], spec, |_| {});
        let took = t.elapsed().as_secs_f64();
        pulsar_native::mixdown::write_wav(std::path::Path::new(&wav), &out, 48_000, 24).unwrap();
        println!("{:.1} s of audio (tail {:.2} s, peak {:.1} dBFS) rendered in {took:.2} s = {:.1}x real time", s.seconds, s.tail, s.peak_db, s.seconds / took);
        return;
    }
    let (mut r, mut ends) = pulsar_native::Renderer::new(48_000.0);
    let mut bad = vec![];
    for (name, a) in calls.iter().chain(std::iter::once(&("start".to_string(), vec![]))) {
        match pulsar_native::Call::parse(name, a) {
            Some(c) => ends.calls.push(pulsar_native::Msg::Now(c)).expect("queue full"),
            None => bad.push(format!("{name}{a:?}")),
        }
    }
    let mut out = vec![0.0f32; 2 * 96_000];
    for chunk in out.chunks_mut(512) {
        r.render_interleaved(chunk, 2);
    }
    let peak = out.iter().fold(0f32, |m, x| m.max(x.abs()));
    let rms = (out.iter().map(|x| x * x).sum::<f32>() / out.len() as f32).sqrt();
    println!("{} calls, {} rejected {:?}; 2 s rendered: peak {peak:.3}, rms {rms:.3}", calls.len(), bad.len(), &bad[..bad.len().min(5)]);
}
