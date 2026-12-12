//! Engine behaviour tests: run natively with `cargo test`.

use pulsar_render::load_pattern;
use pulsar_wasm::{param, Engine};

const SR: f32 = 48_000.0;
const ACID: &str = "Ca C C^s D# - C C^a A#s G - Ca C D# Fs G^a -";

fn render(pattern: &str, seconds: f32, setup: impl Fn(&mut Engine)) -> Vec<f32> {
    let mut e = Engine::new();
    e.prepare(SR);
    load_pattern(&mut e, pattern);
    e.set_param(param::TEMPO, 124.0);
    setup(&mut e);
    e.start();
    let mut buf = vec![0.0; (seconds * SR) as usize];
    for c in buf.chunks_mut(128) {
        e.process(c);
    }
    buf
}

fn rms(x: &[f32]) -> f32 {
    (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
}

/// Crude brightness measure: RMS of the first difference relative to RMS.
fn brightness(x: &[f32]) -> f32 {
    let d: Vec<f32> = x.windows(2).map(|w| w[1] - w[0]).collect();
    rms(&d) / rms(x).max(1e-9)
}

#[test]
fn output_is_finite_and_bounded() {
    let out = render(ACID, 8.0, |_| {});
    assert!(out.iter().all(|v| v.is_finite()), "NaN or inf in output");
    let peak = out.iter().fold(0.0f32, |m, v| m.max(v.abs()));
    assert!(peak <= 1.5, "peak {peak}");
    assert!(rms(&out) > 0.02, "too quiet: {}", rms(&out));
}

#[test]
fn extreme_settings_stay_stable() {
    let out = render(ACID, 4.0, |e| {
        for (id, v) in [(param::CUTOFF, 1.0), (param::RESONANCE, 1.0), (param::ENV_MOD, 1.0), (param::ACCENT, 1.0), (param::DRIVE, 1.0)] {
            e.set_param(id, v);
        }
    });
    assert!(out.iter().all(|v| v.is_finite()));
}

#[test]
fn rendering_is_deterministic() {
    assert_eq!(render(ACID, 2.0, |_| {}), render(ACID, 2.0, |_| {}));
}

#[test]
fn cutoff_opens_the_sound() {
    let dark = render(ACID, 4.0, |e| { e.set_param(param::CUTOFF, 0.1); e.set_param(param::ENV_MOD, 0.0) });
    let bright = render(ACID, 4.0, |e| { e.set_param(param::CUTOFF, 0.8); e.set_param(param::ENV_MOD, 0.0) });
    assert!(brightness(&bright) > brightness(&dark) * 2.0, "dark {} bright {}", brightness(&dark), brightness(&dark));
}

#[test]
fn silent_before_start_and_after_stop() {
    let mut e = Engine::new();
    e.prepare(SR);
    load_pattern(&mut e, ACID);
    let mut buf = [0.0f32; 4800];
    e.process(&mut buf);
    assert!(buf.iter().all(|v| *v == 0.0));
    e.start();
    for _ in 0..200 { e.process(&mut buf[..128]); }
    e.stop();
    for _ in 0..40 { e.process(&mut buf[..128]); } // let the release finish (~8 ms)
    e.process(&mut buf);
    assert!(rms(&buf) < 1e-3, "still sounding after stop: {}", rms(&buf));
}

#[test]
fn no_clicks_at_note_boundaries() {
    // A saw has one big jump per cycle; anything far beyond that is a click.
    let out = render(ACID, 8.0, |e| e.set_param(param::CUTOFF, 0.5));
    let worst = out.windows(2).map(|w| (w[1] - w[0]).abs()).fold(0.0, f32::max);
    assert!(worst < 0.9, "sample-to-sample jump {worst}");
}

#[test]
fn rests_are_silent() {
    // One note then 15 rests: the second half of the bar should be near silent.
    let out = render("C - - - - - - - - - - - - - - -", 1.9, |_| {});
    let step = (SR * 60.0 / 124.0 / 4.0) as usize;
    let tail = &out[step * 4..step * 15];
    assert!(rms(tail) < 1e-3, "rest not silent: {}", rms(tail));
}

#[test]
fn odd_length_pattern_repeats_every_seven_steps() {
    let out = render("C - - D - - -", 4.0, |_| {});
    let step = SR * 60.0 / 124.0 / 4.0;
    let a = (step * 7.0) as usize;
    let b = (step * 14.0) as usize;
    let n = (step * 2.0) as usize;
    // Same notes, though filter/accent state may differ slightly: compare energy.
    let ra = rms(&out[a..a + n]);
    let rb = rms(&out[b..b + n]);
    assert!((ra - rb).abs() / ra < 0.05, "{ra} vs {rb}");
}
