//! Engine behaviour tests, run natively with `cargo test`.

use pulsar_engine::{param, unit, Engine};
use pulsar_engine::modular::OUTS;
use pulsar_render::{load_acid_house, load_bass, load_chords, load_drums, new_engine, render};

const SR: u32 = 48_000;

fn engine() -> Box<Engine> {
    let mut e = new_engine();
    e.prepare(SR as f32);
    e.set_param(unit::GLOBAL, param::TEMPO, 124.0);
    e
}

fn rms(x: &[f32]) -> f32 {
    (x.iter().map(|v| v * v).sum::<f32>() / x.len().max(1) as f32).sqrt()
}

/// Crude brightness: RMS of the first difference relative to RMS.
fn brightness(x: &[f32]) -> f32 {
    let d: Vec<f32> = x.windows(2).map(|w| w[1] - w[0]).collect();
    rms(&d) / rms(x).max(1e-9)
}

fn step_samples() -> usize {
    (SR as f32 * 60.0 / 124.0 / 4.0) as usize
}

fn mute_all_but(e: &mut Engine, keep: u32) {
    for u in [unit::P16, unit::V9, unit::SQ, unit::NV, unit::OB] {
        e.set_param(u, param::MUTE, if u == keep { 0.0 } else { 1.0 });
    }
}

// ---- whole rack ------------------------------------------------------------

#[test]
fn full_groove_is_finite_bounded_and_audible() {
    let mut e = engine();
    load_acid_house(&mut e);
    e.start();
    let (l, r) = render(&mut e, 8.0, SR);
    assert!(l.iter().chain(&r).all(|v| v.is_finite()));
    assert!(l.iter().chain(&r).all(|v| v.abs() <= 1.0), "master soft clip should keep within ±1");
    assert!(rms(&l) > 0.05, "too quiet: {}", rms(&l));
}

#[test]
fn rendering_is_deterministic() {
    let run = || {
        let mut e = engine();
        load_acid_house(&mut e);
        e.start();
        render(&mut e, 2.0, SR)
    };
    assert_eq!(run(), run());
}

#[test]
fn chord_synth_output_is_stereo() {
    let mut e = engine();
    load_acid_house(&mut e);
    mute_all_but(&mut e, unit::NV);
    e.start();
    let (l, r) = render(&mut e, 4.0, SR);
    let diff: f32 = l.iter().zip(&r).map(|(a, b)| (a - b).abs()).sum();
    assert!(rms(&l) > 0.01, "chord unit silent");
    assert!(diff > 1.0, "chorus should make left and right differ");
}

#[test]
fn mute_silences_a_unit() {
    let mut e = engine();
    load_acid_house(&mut e);
    for u in [unit::P16, unit::V9, unit::SQ, unit::NV] {
        e.set_param(u, param::MUTE, 1.0);
    }
    e.start();
    let (l, _) = render(&mut e, 2.0, SR);
    assert!(rms(&l[4800..]) < 1e-4, "{}", rms(&l[4800..]));
}

#[test]
fn stop_silences_sustaining_units() {
    let mut e = engine();
    load_acid_house(&mut e);
    e.start();
    render(&mut e, 2.0, SR);
    e.stop();
    // drums ring out on their own; bass and chords stop within their release
    render(&mut e, 2.5, SR);
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l) < 1e-3, "still sounding after stop: {}", rms(&l));
}

// ---- drums -----------------------------------------------------------------

#[test]
fn every_drum_voice_sounds_and_decays() {
    for u in [unit::P16, unit::V9] {
        for v in 0..pulsar_dsp::KIT_VOICES {
            let mut e = engine();
            e.drum_trigger(u, v, false);
            let (l, _) = render(&mut e, 4.0, SR);
            let head = peak(&l[..4800]);
            assert!(head > 0.05, "unit {u} voice {v} too quiet: {head}");
            assert!(l.iter().all(|x| x.is_finite()));
            assert!(rms(&l[l.len() - 4800..]) < 1e-4, "unit {u} voice {v} doesn't decay");
        }
    }
}

#[test]
fn closed_hat_chokes_open_hat() {
    let ring = |choke: bool| {
        let mut e = engine();
        e.set_drum_voice(unit::P16, 9, 0.7, 0.5, 1.0); // long open hat
        e.drum_trigger(unit::P16, 9, false);
        render(&mut e, 0.05, SR);
        if choke {
            e.set_drum_voice(unit::P16, 10, 0.0, 0.5, 0.0); // silent closed hat, choke only
            e.drum_trigger(unit::P16, 10, false);
        }
        let (l, _) = render(&mut e, 0.2, SR);
        rms(&l[4800..])
    };
    assert!(ring(true) < ring(false) * 0.05, "choke {} vs ring {}", ring(true), ring(false));
}

#[test]
fn accent_is_louder() {
    let peak = |acc: bool| {
        let mut e = engine();
        e.drum_trigger(unit::V9, 1, acc);
        let (l, _) = render(&mut e, 0.1, SR);
        l.iter().fold(0.0f32, |m, v| m.max(v.abs()))
    };
    assert!(peak(true) > peak(false) * 1.2);
}

#[test]
fn drum_pattern_respects_its_own_length() {
    let mut e = engine();
    load_drums(&mut e, unit::P16, &[("RS", "x..")]);
    e.set_length(unit::P16, 0, 3);
    e.start();
    let (l, _) = render(&mut e, 2.0, SR);
    let s = step_samples();
    // hits on steps 0, 3, 6: loud near those, quiet on step 1
    let at = |k: usize| rms(&l[k * s..k * s + 600]);
    assert!(at(3) > 0.01 && at(6) > 0.01, "{} {}", at(3), at(6));
    assert!(at(1) < at(3) * 0.1);
}

// ---- bass ------------------------------------------------------------------

#[test]
fn bass_cutoff_opens_the_sound() {
    let b = |cut: f32| {
        let mut e = engine();
        load_bass(&mut e, "Ca C C^s D# - C C^a A#s G - Ca C D# Fs G^a -");
        mute_all_but(&mut e, unit::SQ);
        e.set_param(unit::SQ, param::SQ_CUTOFF, cut);
        e.set_param(unit::SQ, param::SQ_ENV_MOD, 0.0);
        e.start();
        brightness(&render(&mut e, 3.0, SR).0)
    };
    assert!(b(0.8) > b(0.1) * 2.0);
}

#[test]
fn bass_rests_are_silent() {
    let mut e = engine();
    load_bass(&mut e, "C - - - - - - - - - - - - - - -");
    e.start();
    let (l, _) = render(&mut e, 1.9, SR);
    let s = step_samples();
    assert!(rms(&l[s * 4..s * 15]) < 1e-3);
}

#[test]
fn seven_step_bass_phases_against_sixteen_step_drums() {
    let mut e = engine();
    load_bass(&mut e, "C - - - - - -");
    e.start();
    let (l, _) = render(&mut e, 3.0, SR);
    let s = step_samples();
    for k in [0usize, 7, 14] {
        assert!(rms(&l[k * s..k * s + s / 2]) > 0.02, "no note on step {k}");
    }
    assert!(rms(&l[3 * s..4 * s]) < 1e-3);
}

// ---- chords ----------------------------------------------------------------

#[test]
fn chord_holds_sustain_and_rests_release() {
    let mut e = engine();
    mute_all_but(&mut e, unit::NV);
    let set: [&[u8]; 1] = [&[60, 64, 67]];
    load_chords(&mut e, &set, "1 = = = - - - - - - - - - - - -");
    e.set_param(unit::NV, param::NV_SUSTAIN, 1.0);
    e.set_param(unit::NV, param::NV_RELEASE, 0.1);
    e.start();
    let (l, _) = render(&mut e, 1.9, SR);
    let s = step_samples();
    assert!(rms(&l[3 * s..4 * s]) > 0.01, "held chord should still sound on step 3");
    assert!(rms(&l[8 * s..15 * s]) < 1e-3, "rest should be silent");
}

#[test]
fn polyphony_is_six_voices_with_stealing() {
    let mut e = engine();
    for n in 60..70 {
        e.chord_note_on(n, 0.8);
    }
    render(&mut e, 0.1, SR);
    assert_eq!(e.nv.synth.active_voices(), 6);
}

#[test]
fn arpeggio_plays_single_notes() {
    let mut e = engine();
    mute_all_but(&mut e, unit::NV);
    let set: [&[u8]; 1] = [&[60, 64, 67]];
    load_chords(&mut e, &set, "1 = = = = = = = = = = = = = = =");
    e.set_param(unit::NV, param::ARP, 1.0);
    e.start();
    let s = step_samples();
    let mut max_voices = 0;
    for _ in 0..(s * 8 / 128) {
        let (mut l, mut r) = ([0.0; 128], [0.0; 128]);
        e.process(&mut l, &mut r);
        max_voices = max_voices.max(e.nv.synth.held_voices());
    }
    assert_eq!(max_voices, 1, "arp should hold one note at a time");
}

// ---- mixer -----------------------------------------------------------------

fn peak(x: &[f32]) -> f32 {
    x.iter().fold(0.0f32, |m, v| m.max(v.abs()))
}

#[test]
fn solo_isolates_a_channel() {
    let mut e = engine();
    load_acid_house(&mut e);
    e.set_param(unit::SQ, param::SOLO, 1.0);
    e.start();
    let (with_solo, _) = render(&mut e, 3.0, SR);
    let mut f = engine();
    load_acid_house(&mut f);
    mute_all_but(&mut f, unit::SQ);
    f.start();
    let (only_bass, _) = render(&mut f, 3.0, SR);
    let diff: f32 = with_solo.iter().zip(&only_bass).map(|(a, b)| (a - b).abs()).sum::<f32>() / with_solo.len() as f32;
    assert!(diff < 1e-3, "solo should equal muting the others: {diff}");
}

#[test]
fn echo_send_repeats_after_the_hit() {
    let mut e = engine();
    e.set_param(unit::P16, param::SEND_ECHO, 1.0);
    e.set_param(unit::GLOBAL, param::ECHO_STEPS, 4.0); // a quarter note at 124 bpm = 0.484 s
    e.set_param(unit::GLOBAL, param::ECHO_FEEDBACK, 0.0);
    e.set_param(unit::GLOBAL, param::ECHO_WOW, 0.0);
    e.start(); // syncs the echo to the tempo
    e.stop();
    e.drum_trigger(unit::P16, 5, false); // short rimshot
    let (l, _) = render(&mut e, 1.0, SR);
    let echo_at = (0.484 * SR as f32) as usize;
    assert!(rms(&l[echo_at - 200..echo_at + 1500]) > 0.01, "no echo at the delay time");
    assert!(rms(&l[echo_at / 2..echo_at / 2 + 1500]) < 1e-3, "nothing should sound halfway");
}

#[test]
fn hall_send_leaves_a_tail() {
    let tail = |send: f32| {
        let mut e = engine();
        e.set_param(unit::P16, param::SEND_HALL, send);
        e.drum_trigger(unit::P16, 5, false);
        let (l, _) = render(&mut e, 1.5, SR);
        rms(&l[SR as usize / 2..])
    };
    assert!(tail(1.0) > tail(0.0) * 20.0 + 1e-4, "{} vs {}", tail(1.0), tail(0.0));
}

#[test]
fn limiter_holds_the_ceiling() {
    let mut e = engine();
    load_acid_house(&mut e);
    e.set_param(unit::GLOBAL, param::MASTER, 1.0);
    e.set_param(unit::GLOBAL, param::WALL_CEILING, -6.0);
    for u in [unit::P16, unit::V9, unit::SQ, unit::NV] {
        e.set_param(u, param::LEVEL, 1.0);
    }
    e.start();
    let (l, r) = render(&mut e, 4.0, SR);
    let ceiling = 10f32.powf(-6.0 / 20.0);
    assert!(peak(&l).max(peak(&r)) <= ceiling + 1e-4, "peak {} over ceiling {}", peak(&l), ceiling);
}

#[test]
fn eq_high_shelf_changes_the_top_end() {
    let hat = |high: f32| {
        let mut e = engine();
        e.set_param(unit::V9, param::EQ_HIGH, high);
        render(&mut e, 0.05, SR); // let the EQ settle
        e.drum_trigger(unit::V9, 8, false); // open hat
        rms(&render(&mut e, 0.3, SR).0)
    };
    let (up, down) = (hat(1.0), hat(0.0));
    assert!(up > down * 3.0, "+12 dB {up} vs -12 dB {down}");
}

#[test]
fn meters_report_and_reset() {
    let mut e = engine();
    load_acid_house(&mut e);
    e.start();
    render(&mut e, 0.5, SR);
    let master = pulsar_engine::mixer::STRIPS * 2;
    let m = *e.take_meters();
    assert!(m[master] > 0.01 && m[master + 1] > 0.01, "master meters empty: {:?}", &m[master..master + 2]);
    let again = *e.take_meters();
    assert_eq!(again[master], 0.0, "meters should reset after reading");
}

#[test]
fn pan_moves_a_mono_channel() {
    let mut e = engine();
    mute_all_but(&mut e, unit::P16);
    e.set_param(unit::GLOBAL, param::GLUE_ON, 0.0);
    e.set_param(unit::P16, param::PAN, 0.0); // hard left
    render(&mut e, 0.05, SR); // let the pan glide settle
    e.drum_trigger(unit::P16, 1, false);
    let (l, r) = render(&mut e, 0.3, SR);
    assert!(rms(&r) < rms(&l) * 0.01, "L {} R {}", rms(&l), rms(&r));
}

#[test]
fn in_place_init_matches_new() {
    // `Engine::new()` builds on the stack, so give this thread a big one.
    let run = |e: &mut Engine| {
        e.prepare(SR as f32);
        e.set_param(unit::GLOBAL, param::TEMPO, 124.0);
        load_acid_house(e);
        e.set_param(unit::NV, param::SEND_HALL, 0.5);
        e.set_param(unit::SQ, param::SEND_ECHO, 0.5);
        e.start();
        render(e, 2.0, SR)
    };
    let from_new = std::thread::Builder::new()
        .stack_size(64 << 20)
        .spawn(move || {
            let mut e = Box::new(Engine::new());
            run(&mut e)
        })
        .unwrap()
        .join()
        .unwrap();
    let from_init_at = run(&mut new_engine());
    assert_eq!(from_new, from_init_at);
}

// ---- banks and songs -------------------------------------------------------

fn bar_samples() -> usize {
    step_samples() * 16
}

#[test]
fn bank_change_waits_for_the_bar_line() {
    let mut e = engine();
    mute_all_but(&mut e, unit::P16);
    load_drums(&mut e, unit::P16, &[("BD", "x...............")]);
    pulsar_render::load_drums_bank(&mut e, unit::P16, 1, &[("RS", "....x...........")]);
    e.start();
    render(&mut e, 0.2, SR);
    e.select_bank(unit::P16, 1); // mid-bar: bank A keeps playing to the bar line
    let (l, _) = render(&mut e, 4.0, SR);
    let b = e.playing_banks() & 0xf;
    assert_eq!(b, 1);
    // RS on step 4 of the second bar onwards, nothing on step 4 of the first
    let s = step_samples();
    let start = (0.2 * SR as f32) as usize;
    let at = |step: usize| rms(&l[step * s - start..step * s - start + 800]);
    assert!(at(4 + 16) > 0.01, "bank B not playing in bar 2");
    assert!(at(16) < at(4 + 16) * 0.05, "bank A's kick should be gone in bar 2");
}

#[test]
fn song_plays_sections_with_banks_mutes_and_fills() {
    let mut e = engine();
    load_acid_house(&mut e);
    pulsar_render::load_bass_bank(&mut e, 1, "C^a - - - - - - - - - - - - - - -");
    // section 0: everything, 1 bar; section 1: bass only on bank B, 1 bar
    e.set_section(0, 1, 0.0, [0, 0, 0, 0, 255, 255], [255; 6], 0, 3);
    e.set_section(1, 1, 0.0, [255, 255, 1, 255, 255, 255], [255; 6], 0b1000, 3);
    e.set_song_entry(0, 0);
    e.set_song_entry(1, 1);
    e.set_song_length(2);
    e.set_mode(1);
    e.start();
    let (l, _) = render(&mut e, 0.05, SR);
    let _ = l;
    assert_eq!(e.song_position() >> 8 & 0xff, 0);
    render(&mut e, (bar_samples() as f32) / SR as f32, SR);
    assert_eq!(e.song_position() >> 8 & 0xff, 1, "second section should be playing");
    assert_eq!(e.playing_banks(), 15 | 15 << 4 | 1 << 8 | 15 << 12 | 15 << 16 | 15 << 20);
}

#[test]
fn live_mode_switches_on_the_next_bar() {
    let mut e = engine();
    e.set_section(0, 4, 0.0, [0; 6], [255; 6], 0, 3);
    e.set_section(1, 4, 0.0, [2; 6], [255; 6], 0, 3);
    e.set_mode(2);
    e.trigger_section(0);
    e.start();
    render(&mut e, 0.3, SR);
    e.trigger_section(1);
    assert_eq!(e.queued_section(), 1);
    assert_eq!(e.playing_banks() & 0xf, 0);
    render(&mut e, (bar_samples() as f32) / SR as f32, SR);
    assert_eq!(e.playing_banks() & 0xf, 2);
    assert_eq!(e.queued_section(), -1);
}

#[test]
fn section_tempo_changes_the_clock() {
    let mut e = engine();
    e.set_section(0, 1, 100.0, [0; 6], [255; 6], 0, 3);
    e.set_song_entry(0, 0);
    e.set_song_length(1);
    e.set_mode(1);
    e.start();
    render(&mut e, 0.05, SR);
    assert!((e.tempo() - 100.0).abs() < 1e-3);
}

// ---- click-free drum onsets ------------------------------------------------

/// Largest jump between neighbouring samples in `x`.
fn max_jump(x: &[f32]) -> f32 {
    x.windows(2).fold(0.0, |m, w| m.max((w[1] - w[0]).abs()))
}

#[test]
fn kicks_and_toms_start_from_silence_without_a_step() {
    use pulsar_dsp::{Hit, KIT_808, KIT_909};
    for (kit, name) in [(&KIT_808, "808"), (&KIT_909, "909")] {
        for v in [0, 2, 3, 4] {
            let mut h = Hit::new(1);
            h.prepare(48_000.0);
            h.trigger(&kit.specs[v], 1.0, 1.0, 0.5);
            let first = h.tick();
            // the 909 kick's noise click is allowed, but not a full-scale step
            assert!(first.abs() < 0.3, "{name} {} starts at {first}", kit.ids[v]);
        }
    }
}

#[test]
fn retriggering_a_ringing_kick_does_not_jump() {
    use pulsar_dsp::{Hit, KIT_909};
    let mut h = Hit::new(1);
    h.prepare(48_000.0);
    h.trigger(&KIT_909.specs[0], 1.0, 1.0, 1.0);
    // let it ring to some point mid-cycle, then hit again
    let before: Vec<f32> = (0..2_000).map(|_| h.tick()).collect();
    let last = *before.last().unwrap();
    h.trigger(&KIT_909.specs[0], 1.0, 1.0, 1.0);
    let after: Vec<f32> = (0..200).map(|_| h.tick()).collect();
    let jump = (after[0] - last).abs();
    assert!(jump < 0.35, "retrigger jumped by {jump} (from {last})");
    assert!(max_jump(&after) < 0.35);
}

// ---- timed calls (take playback) --------------------------------------------

#[test]
fn position_counts_steps_on_the_grid() {
    let mut e = engine();
    assert_eq!(e.position(), -1.0);
    e.start();
    render(&mut e, (step_samples() as f32 * 2.5) / SR as f32, SR);
    assert!((e.position() - 2.5).abs() < 1e-3, "{}", e.position());
}

#[test]
fn scheduled_call_lands_on_its_step() {
    use pulsar_engine::calls::Call;
    let mut e = engine();
    mute_all_but(&mut e, unit::V9);
    load_drums(&mut e, unit::V9, &[("BD", "x.x.x.x.x.x.x.x.")]);
    e.start();
    // Mute Vector-9 exactly at step 8: kicks on 0..6 play, 8.. are silent.
    assert!(e.schedule(8.0, Call::parse("set_param", &[unit::V9 as f64, param::MUTE as f64, 1.0]).unwrap()));
    assert!(!e.schedule(1.0, Call::Start), "transport calls are never scheduled");
    assert_eq!(e.scheduled(), 1);
    let (l, _) = render(&mut e, (step_samples() * 14) as f32 / SR as f32, SR);
    let s = step_samples();
    let win = |step: usize| rms(&l[step * s + 50..step * s + 1500]);
    assert!(win(6) > 0.05, "kick before the mute");
    assert!(win(10) < win(6) * 0.05, "muted after step 8: {} vs {}", win(10), win(6));
    assert_eq!(e.scheduled(), 0);
}

#[test]
fn stop_and_start_clear_the_schedule() {
    use pulsar_engine::calls::Call;
    let mut e = engine();
    e.start();
    e.schedule(100.0, Call::SetMode(1));
    e.stop();
    assert_eq!(e.scheduled(), 0);
    e.schedule(100.0, Call::SetMode(1));
    e.start();
    assert_eq!(e.scheduled(), 0);
}

// ---- Orbit-1 -----------------------------------------------------------------

fn orbit_note(note: u8, octave: i8, tie: bool) -> pulsar_seq::NoteStep {
    pulsar_seq::NoteStep { note, octave, accent: false, slide: tie, gate: true }
}

#[test]
fn orbit_plays_its_sequence_and_sits_out_when_told() {
    let mut e = engine();
    mute_all_but(&mut e, unit::OB);
    for i in [0, 4, 8, 12] {
        e.set_orbit_step(0, i, orbit_note(0, 0, false));
    }
    e.start();
    let (l, _) = render(&mut e, 1.0, SR);
    assert!(rms(&l) > 0.02, "Orbit-1 sequence audible: {}", rms(&l));
    assert!(l.iter().all(|x| x.is_finite() && x.abs() <= 1.0));
    // A section with Orbit-1 out: silent.
    e.stop();
    e.set_section(0, 4, 0.0, [0, 0, 0, 0, 255, 255], [255; 6], 0, 3);
    e.set_song_entry(0, 0);
    e.set_song_length(1);
    e.set_mode(1);
    render(&mut e, 1.0, SR);
    e.start();
    let (l, _) = render(&mut e, 1.0, SR);
    assert!(rms(&l) < 1e-3, "sat out: {}", rms(&l));
    assert_eq!(e.playing_banks() >> 16 & 0xf, 15);
}

#[test]
fn orbit_patterns_run_to_64_steps() {
    let mut e = engine();
    mute_all_but(&mut e, unit::OB);
    e.set_length(unit::OB, 0, 64);
    // One note, on step 40 only.
    e.set_orbit_step(0, 40, orbit_note(7, 0, false));
    e.start();
    let s = step_samples();
    let (l, _) = render(&mut e, (s * 48) as f32 / SR as f32, SR);
    assert!(rms(&l[..s * 39]) < 1e-3, "quiet before step 40");
    assert!(rms(&l[s * 40..s * 41]) > 0.02, "plays on step 40");
}

#[test]
fn orbit_ties_hold_the_gate_across_steps() {
    // Without a tie, the gate (50%) closes mid-step and the note fades; with
    // a tie the note is still at full level at the end of the step.
    let level_at_step_end = |tie: bool| {
        let mut e = engine();
        mute_all_but(&mut e, unit::OB);
        e.set_param(unit::OB, param::OB_RELEASE, 0.0);
        e.set_param(unit::OB, param::OB_SUSTAIN, 1.0);
        e.set_orbit_step(0, 0, orbit_note(0, 0, tie));
        e.set_orbit_step(0, 1, orbit_note(0, 0, false));
        e.start();
        let s = step_samples();
        let (l, _) = render(&mut e, s as f32 / SR as f32, SR);
        rms(&l[s - 600..s])
    };
    let (plain, tied) = (level_at_step_end(false), level_at_step_end(true));
    assert!(tied > 4.0 * plain, "tied {tied} vs plain {plain}");
}

#[test]
fn orbit_live_keys_use_last_note_priority() {
    let mut e = engine();
    mute_all_but(&mut e, unit::OB);
    e.set_param(unit::OB, param::OB_RELEASE, 0.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(64, 1.0);
    let (a, _) = render(&mut e, 0.2, SR);
    e.orbit_key_off(64); // falls back to 60, still sounding
    let (b, _) = render(&mut e, 0.2, SR);
    e.orbit_key_off(60);
    render(&mut e, 0.2, SR);
    let (c, _) = render(&mut e, 0.1, SR);
    assert!(rms(&a) > 0.02 && rms(&b) > 0.02, "{} {}", rms(&a), rms(&b));
    assert!(rms(&c) < 1e-3, "released: {}", rms(&c));
}

// ---- Orbit-1 arpeggiator, hold and key transpose --------------------------

/// A plain, steady saw so pitch can be read from zero crossings.
fn orbit_plain(e: &mut pulsar_engine::Engine) {
    mute_all_but(e, unit::OB);
    for (id, v) in [
        (param::OB_SAW, 1.0),
        (param::OB_SUB, 0.0),
        (param::OB_PULSE, 0.0),
        (param::OB_CUTOFF, 1.0),
        (param::OB_RESONANCE, 0.0),
        (param::OB_ENV, 0.0),
        (param::OB_VIBRATO, 0.0),
        (param::OB_PORTA_MODE, 0.0),
        (param::OB_ATTACK, 0.0),
        (param::OB_SUSTAIN, 1.0),
        (param::OB_RELEASE, 0.0),
    ] {
        e.set_param(unit::OB, id, v);
    }
}

/// Frequency from rising zero crossings (with a little hysteresis).
fn pitch(x: &[f32]) -> f32 {
    let (mut armed, mut first, mut last, mut n) = (false, None, 0usize, 0usize);
    for (i, &v) in x.iter().enumerate() {
        if v < -0.02 {
            armed = true;
        } else if armed && v > 0.02 {
            armed = false;
            if first.is_none() {
                first = Some(i);
            } else {
                n += 1;
            }
            last = i;
        }
    }
    match first {
        Some(f) if n > 0 => n as f32 * SR as f32 / (last - f) as f32,
        _ => 0.0,
    }
}

fn hz(midi: i32) -> f32 {
    440.0 * 2f32.powf((midi - 69) as f32 / 12.0)
}

/// Pitch of the note sounding in each step's first 40%.
fn step_pitches(l: &[f32], steps: usize) -> Vec<f32> {
    let s = step_samples();
    (0..steps).map(|k| pitch(&l[k * s + 300..k * s + s * 2 / 5])).collect()
}

fn near(got: f32, midi: i32) -> bool {
    (got / hz(midi) - 1.0).abs() < 0.03
}

#[test]
fn orbit_arp_climbs_the_held_keys_while_stopped() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.set_param(unit::OB, param::OB_ARP, 1.0); // up
    e.orbit_key_on(64, 1.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(67, 1.0);
    let (l, _) = render(&mut e, (step_samples() * 5) as f32 / SR as f32, SR);
    let p = step_pitches(&l, 5);
    for (got, want) in p.iter().zip([60, 64, 67, 60, 64]) {
        assert!(near(*got, want), "arp up: {p:?}");
    }
}

#[test]
fn orbit_arp_accepts_keys_in_the_same_block_as_stop() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.start();
    render(&mut e, 0.25, SR);
    e.stop();
    e.set_param(unit::OB, param::OB_ARP, 1.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(67, 1.0);
    let (l, _) = render(&mut e, (step_samples() * 3) as f32 / SR as f32, SR);
    let p = step_pitches(&l, 3);
    assert!(near(p[0], 60) && near(p[1], 67) && near(p[2], 60), "after stop: {p:?}");
}

#[test]
fn orbit_arp_octaves_and_down() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.set_param(unit::OB, param::OB_ARP, 2.0); // down
    e.set_param(unit::OB, param::OB_ARP_OCT, 2.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(67, 1.0);
    let (l, _) = render(&mut e, (step_samples() * 5) as f32 / SR as f32, SR);
    let p = step_pitches(&l, 5);
    for (got, want) in p.iter().zip([79, 72, 67, 60, 79]) {
        assert!(near(*got, want), "arp down over 2 octaves: {p:?}");
    }
}

#[test]
fn orbit_arp_takes_over_from_the_pattern_on_the_clock() {
    let mut e = engine();
    orbit_plain(&mut e);
    for i in 0..16 {
        e.set_orbit_step(0, i, orbit_note(2, 0, false)); // D everywhere
    }
    e.set_param(unit::OB, param::OB_ARP, 1.0);
    e.set_param(unit::OB, param::OB_ARP_RATE, 1.0); // 1/8: every other step
    e.start();
    let (l, _) = render(&mut e, (step_samples() * 2) as f32 / SR as f32, SR);
    assert!(near(step_pitches(&l, 1)[0], 62), "pattern plays with no keys down");
    e.orbit_key_on(55, 1.0);
    e.orbit_key_on(59, 1.0);
    let (l, _) = render(&mut e, (step_samples() * 4) as f32 / SR as f32, SR);
    // Steps 2..5: arp notes on 2 and 4, nothing new started on 3 and 5.
    let p = step_pitches(&l, 4);
    assert!(near(p[0], 55) && near(p[2], 59), "arp on the 8ths: {p:?}");
    e.orbit_key_off(55);
    e.orbit_key_off(59);
    let (l, _) = render(&mut e, (step_samples() * 2) as f32 / SR as f32, SR);
    assert!(near(step_pitches(&l, 1)[0], 62), "pattern back after the keys go up");
}

#[test]
fn orbit_hold_keeps_the_arp_going_until_a_new_hand() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.set_param(unit::OB, param::OB_ARP, 1.0);
    e.set_param(unit::OB, param::OB_HOLD, 1.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(64, 1.0);
    e.orbit_key_off(60);
    e.orbit_key_off(64);
    let (l, _) = render(&mut e, (step_samples() * 4) as f32 / SR as f32, SR);
    let p = step_pitches(&l, 4);
    for (got, want) in p.iter().zip([60, 64, 60, 64]) {
        assert!(near(*got, want), "held after release: {p:?}");
    }
    // A new key with none down starts a new held set.
    e.orbit_key_on(69, 1.0);
    e.orbit_key_off(69);
    let (l, _) = render(&mut e, (step_samples() * 3) as f32 / SR as f32, SR);
    let p = step_pitches(&l, 3);
    assert!(p.iter().skip(1).all(|&f| near(f, 69)), "new hand: {p:?}");
    // Hold off lets go.
    e.set_param(unit::OB, param::OB_HOLD, 0.0);
    render(&mut e, 0.2, SR);
    let (l, _) = render(&mut e, 0.1, SR);
    assert!(rms(&l) < 1e-3, "silent once hold is off: {}", rms(&l));
}

#[test]
fn orbit_hold_sustains_a_plain_key() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.set_param(unit::OB, param::OB_HOLD, 1.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_off(60);
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l[l.len() - 2000..]) > 0.05, "still sounding");
}

#[test]
fn orbit_transpose_shifts_the_pattern() {
    let mut e = engine();
    orbit_plain(&mut e);
    for i in 0..16 {
        e.set_orbit_step(0, i, orbit_note(0, 0, false));
    }
    e.set_param(unit::OB, param::OB_TRANSPOSE, 7.0);
    e.start();
    let (l, _) = render(&mut e, (step_samples() * 2) as f32 / SR as f32, SR);
    assert!(near(step_pitches(&l, 1)[0], 67), "C up a fifth: {}", step_pitches(&l, 1)[0]);
    e.set_param(unit::OB, param::OB_TRANSPOSE, -5.0);
    let (l, _) = render(&mut e, (step_samples() * 2) as f32 / SR as f32, SR);
    assert!(near(step_pitches(&l, 1)[0], 55), "down a fourth");
}

#[test]
fn orbit_arp_32nds_play_twice_a_step() {
    let mut e = engine();
    orbit_plain(&mut e);
    e.set_param(unit::OB, param::OB_ARP, 1.0);
    e.set_param(unit::OB, param::OB_ARP_RATE, 3.0);
    e.orbit_key_on(60, 1.0);
    e.orbit_key_on(72, 1.0);
    e.start();
    let s = step_samples();
    let (l, _) = render(&mut e, (s * 2) as f32 / SR as f32, SR);
    let half = s / 2;
    let p: Vec<f32> = (0..4).map(|k| pitch(&l[k * half + 200..k * half + half * 2 / 5])).collect();
    for (got, want) in p.iter().zip([60, 72, 60, 72]) {
        assert!(near(*got, want), "32nds: {p:?}");
    }
}

// ---- hostile input ---------------------------------------------------------

#[test]
fn extreme_finite_calls_leave_both_synths_audible() {
    use pulsar_engine::calls::Call;
    for (u, res) in [(unit::NV, param::NV_RESONANCE), (unit::OB, param::OB_RESONANCE)] {
        let set = |v| Call::parse("set_param", &[u as f64, res as f64, v]);
        assert!(set(1e300).is_none());
        assert!(set(-1e300).is_none());
        for v in [1e30, -1e30, 1e38, -1e38] {
            let mut e = engine();
            set(v).unwrap().apply(&mut e);
            if u == unit::NV { e.chord_note_on(60, 1.); } else { e.orbit_key_on(60, 1.); }
            let (l, r) = render(&mut e, 0.05, SR);
            assert!(l.iter().chain(&r).all(|s| s.is_finite()));
            set(0.25).unwrap().apply(&mut e);
            let (l, _) = render(&mut e, 0.1, SR);
            assert!(rms(&l) > 0.001, "unit {u} silent after {v}");
        }
    }
}

/// Every parameter of every unit, set to NaN or infinity: ignored, so the
/// output stays finite (one NaN in a filter would silence everything for good).
#[test]
fn non_finite_params_never_poison_the_output() {
    for v in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        let mut e = engine();
        for i in [0, 4, 8, 12] {
            e.set_orbit_step(0, i, orbit_note(0, 0, false));
        }
        e.start();
        for u in [0u32, 1, 2, 3, 4, 255] {
            for id in 0..64u32 {
                e.set_param(u, id, v);
            }
        }
        e.chord_note_on(60, v);
        e.orbit_key_on(60, v);
        let (l, r) = render(&mut e, 0.5, SR);
        assert!(l.iter().chain(r.iter()).all(|x| x.is_finite()), "non-finite output after {v}");
        assert!(rms(&l) > 0.01, "still playing after {v}");
    }
}

/// Random calls with hostile arguments (NaN, huge, negative, out of range),
/// as a corrupt song file or take could send: no panics (debug builds check
/// overflow) and the output stays finite.
#[test]
fn random_hostile_calls_never_panic_or_poison() {
    use pulsar_engine::calls::{Call, NAMES};
    let mut seed = 0x1234_5678_9abc_def0u64;
    let mut rnd = move || {
        seed ^= seed << 13;
        seed ^= seed >> 7;
        seed ^= seed << 17;
        seed
    };
    let vals = [
        f64::NAN, f64::INFINITY, -f64::INFINITY, 1e300, -1e300, 1e30, -1e30, 1e38, -1e38, -1.0, 0.0, 0.5, 1.0, 3.0, 7.0, 8.0, 15.0, 16.0, 63.0, 64.0, 65.0,
        127.0, 128.0, 255.0, 256.0, 4e9, -4e9, 1e6,
    ];
    for _ in 0..40 {
        let mut e = engine();
        e.start();
        for _ in 0..200 {
            let name = NAMES[(rnd() % NAMES.len() as u64) as usize];
            let n = (rnd() % 16) as usize;
            let a: Vec<f64> =
                (0..n).map(|_| if rnd() % 3 == 0 { vals[(rnd() % vals.len() as u64) as usize] } else { (rnd() % 300) as f64 / 7.0 }).collect();
            if let Some(c) = Call::parse(name, &a) {
                c.apply(&mut e);
            }
            // The wasm exports skip Call::parse: hit the engine directly too.
            let x = vals[(rnd() % vals.len() as u64) as usize];
            e.chord_note_on(x as i32, x as f32);
            e.chord_note_off(x as i32);
            e.orbit_key_on(x as i32, x as f32);
            e.orbit_key_off(x as i32);
            let (l, r) = render(&mut e, 0.005, SR);
            assert!(l.iter().chain(r.iter()).all(|x| x.is_finite()), "non-finite output after {name} {a:?}");
        }
    }
}

#[test]
fn modular_pitch_gates_and_unplug() {
    let mut e = engine();
    // Sequence drives VCO A and VCA A directly.
    for (id, v) in [(59, 0.5), (82, 1.), (88, 9.), (89, 2.), (92, 15.), (100, 13.), (101, 25.)] {
        e.set_param(unit::MOD, id, v);
    }
    e.start();
    let (l, _) = render(&mut e, 0.4, SR);
    let p = step_pitches(&l, 2);
    assert!(near(p[0], 48) && near(p[1], 60), "{p:?}");
    assert!(rms(&l[step_samples()*2..]) < 0.001);
    e.set_param(unit::MOD, 92, 0.);
    let (l, _) = render(&mut e, 1., SR);
    assert!(rms(&l) < 0.001);
}

#[test]
fn modular_follows_muted_orbit_and_respects_section_mute() {
    let mut e = engine();
    for (id, v) in [(59, 0.5), (82, 4.), (88, 9.), (89, 5.), (92, 15.)] {
        e.set_param(unit::MOD, id, v);
    }
    e.set_param(unit::OB, param::MUTE, 1.);
    e.set_section(0, 1, 0., [0; 6], [255; 6], 0, 3);
    e.set_section(1, 1, 0., [0; 6], [255; 6], 32, 3);
    e.set_song_length(2);
    e.set_song_entry(0, 0);
    e.set_song_entry(1, 1);
    e.set_mode(1);
    e.start();
    e.orbit_key_on(69, 1.);
    let (l, _) = render(&mut e, 2.5, SR);
    assert!(near(pitch(&l[5000..20000]), 69));
    assert!(rms(&l[100000..]) < 0.001);
}

/// The case's part of the meter report (loudness follows it).
fn modular_report(e: &mut Engine) -> &[f32] {
    use pulsar_engine::mixer::{AUDIO_METERS, LOUDNESS, METERS};
    &e.take_meters()[AUDIO_METERS..METERS - LOUDNESS]
}

fn advance_samples(e: &mut Engine, n: usize) {
    e.process(&mut vec![0.; n], &mut vec![0.; n]);
}

#[test]
fn conductor_follows_swing_and_resets_both_playheads_on_the_same_edge() {
    let mut e = engine();
    e.set_param(unit::GLOBAL, param::TEMPO, 120.);
    e.set_param(unit::GLOBAL, param::SWING, 0.5);
    // Output 1 ×4, output 2 ×2. The two clocks coincide every other pulse.
    for (id, v) in [(170, 11.), (180, 9.), (93, 17.), (94, 18.), (95, 17.), (96, 18.), (63, 7./31.)] {
        e.set_param(unit::MOD, id, v);
    }
    e.start();
    advance_samples(&mut e, 1);
    assert_eq!(&modular_report(&mut e)[OUTS..OUTS + 2], &[-1., -1.]);
    advance_samples(&mut e, 7979);
    assert_eq!(&modular_report(&mut e)[OUTS..OUTS + 2], &[0., 0.]);
    advance_samples(&mut e, 1);
    assert_eq!(modular_report(&mut e)[16], 5.);
    advance_samples(&mut e, 1);
    assert_eq!(&modular_report(&mut e)[OUTS..OUTS + 2], &[1., 1.]);
    advance_samples(&mut e, 4020);
    assert_eq!(&modular_report(&mut e)[OUTS..OUTS + 2], &[0., 0.]);
    e.stop();
    assert_eq!(modular_report(&mut e)[16], 0.);
    e.start();
    advance_samples(&mut e, 2);
    assert_eq!(&modular_report(&mut e)[OUTS..OUTS + 2], &[0., 0.]);
}

#[test]
fn conductor_scope_and_audio_are_block_independent() {
    let play = |block| {
        let mut e = engine();
        for (id, v) in [(170, 9.), (180, 4.), (181, 1.), (182, 0.4), (93, 17.), (97, 18.),
                        (100, 13.), (101, 18.), (59, 0.5), (82, 1.), (88, 9.), (89, 2.), (92, 15.)] {
            e.set_param(unit::MOD, id, v);
        }
        e.start();
        let mut audio = vec![0.; 96000];
        let mut right = vec![0.; block];
        for chunk in audio.chunks_mut(block) {
            let n = chunk.len();
            e.process(chunk, &mut right[..n]);
        }
        let scope = &modular_report(&mut e)[OUTS + 2..];
        assert!(scope.iter().all(|x| (0.0..=2.0).contains(x)));
        assert!(scope.iter().any(|v| *v > 1.99));
        assert!(rms(&audio) > 0.01);
        (audio, scope.to_vec())
    };
    assert_eq!(play(128), play(317));
}

#[test]
fn studio_in_follows_squelch_nova_drums_and_the_bar() {
    let mut e = engine();
    load_bass(&mut e, "Ca D^s E -");
    load_chords(&mut e, &[&[64, 60, 67]], "1 - - -");
    load_drums(&mut e, unit::P16, &[("BD", "x..."), ("CH", ".x.."), ("AC", "x...")]);
    load_drums(&mut e, unit::V9, &[("SD", "..x.")]);
    e.start();
    let at = |e: &mut Engine, n: usize| {
        advance_samples(e, n);
        modular_report(e)[..OUTS].to_vec()
    };
    // Report index = socket number - 1.
    let r = at(&mut e, 10);
    assert_eq!(r[24], -1., "Squelch-03 C2 is -1 V");
    assert_eq!((r[25], r[26], r[27]), (5., 5., 0.), "gate, accent, no slide");
    assert_eq!((r[28], r[29]), (1., 5.), "Nova-6 lowest note C4, gate");
    assert_eq!((r[30], r[33], r[35]), (5., 0., 5.), "Pulsar-16 BD and accent");
    assert_eq!((r[36], r[37], r[42], r[43]), (0., 0., 5., 0.), "bar pulse, no section in Pattern mode");
    let r = at(&mut e, step_samples());
    assert_eq!(r[24], 2. / 12.);
    assert_eq!((r[25], r[26], r[27]), (5., 0., 5.), "D slides into E");
    assert_eq!((r[30], r[33], r[35], r[42]), (0., 5., 0., 0.));
    let r = at(&mut e, step_samples());
    assert_eq!(r[24], -8. / 12., "E2");
    assert_eq!((r[37], r[30]), (5., 0.), "Vector-9 snare");
    let r = at(&mut e, step_samples());
    assert_eq!((r[25], r[27], r[37]), (0., 0., 0.), "rest: gates closed");
}

#[test]
fn modular_second_output_has_its_own_strip() {
    let mut e = engine();
    e.set_param(unit::MOD, 98, 9.); // VCO A saw → Output 2
    e.start();
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l[4000..]) > 0.01, "Output 2 plays on its own");
    e.set_param(unit::MOD2, param::MUTE, 1.);
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l[12000..]) < 0.001, "Modular 2 strip mutes it");
    e.set_param(unit::MOD2, param::MUTE, 0.);
    e.set_param(unit::MOD, 98, (OUTS + 1) as f32); // no such socket: unplugged
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l[12000..]) < 0.001);
    // A section mute on the case mutes both of its strips.
    e.set_param(unit::MOD, 98, 9.);
    e.set_section(0, 1, 0., [0; 6], [255; 6], 32, 3);
    e.set_song_length(1);
    e.set_song_entry(0, 0);
    e.set_mode(1);
    e.stop();
    e.start();
    let (l, _) = render(&mut e, 0.5, SR);
    assert!(rms(&l[12000..]) < 0.001);
}

#[test]
fn studio_in_drops_hits_while_the_case_sits_out_but_keeps_the_return_downbeat() {
    let mut e = engine();
    e.set_param(unit::GLOBAL, param::TEMPO, 120.);
    load_drums(&mut e, unit::V9, &[("BD", "....x..........."), ("AC", "....x...........")]);
    load_drums(&mut e, unit::P16, &[("SD", "x...............")]);
    e.set_section(0, 1, 0., [255, 0, 255, 255, 255, 255], [255; 6], 0, 3);
    e.set_section(1, 1, 0., [0, 255, 255, 255, 255, 0], [255; 6], 0, 3);
    e.set_song_entry(0, 0);
    e.set_song_entry(1, 1);
    e.set_song_length(2);
    e.set_mode(1);
    e.start();
    for _ in 0..2 {
        advance_samples(&mut e, 2 * SR as usize + 10);
        let r = modular_report(&mut e);
        assert_eq!((r[36], r[41]), (0., 0.), "no delayed Vector-9 kick or accent");
        assert_eq!((r[31], r[42], r[43]), (5., 5., 5.), "new snare, bar and section");
        advance_samples(&mut e, 2 * SR as usize - 10);
    }
}

#[test]
fn clocked_noise_holds_the_actual_sample_and_replays_at_both_export_rates() {
    let melody = |sr: usize, seed: f32| {
        let mut e = new_engine();
        e.prepare(sr as f32);
        e.set_param(unit::GLOBAL, param::TEMPO, 120.);
        // Conductor ×2 clocks Noise → S&H → Quantiser → Slew → VCO A.
        for (id, v) in [(170, 9.), (251, seed), (68, 0.2), (252, 45.), (253, 17.),
                        (254, 46.), (255, 47.), (69, 0.2), (70, 0.2), (82, 48.), (92, 9.)] {
            e.set_param(unit::MOD, id, v);
        }
        e.start();
        let mut melody = Vec::new();
        for _ in 0..8 {
            advance_samples(&mut e, 1);
            let noise = modular_report(&mut e)[44];
            assert!(noise.abs() <= 1.);
            advance_samples(&mut e, 1);
            assert_eq!(modular_report(&mut e)[45], noise);
            advance_samples(&mut e, sr / 4 - 2);
            let report = modular_report(&mut e);
            assert_eq!(report[45], noise);
            assert_eq!(report[46], report[47]);
            let note = (report[46] * 12.).round() as i32;
            assert!([0, 2, 3, 5, 7, 8, 10].contains(&note.rem_euclid(12)));
            melody.push(note);
        }
        e.stop();
        e.start();
        advance_samples(&mut e, 3);
        assert_eq!((modular_report(&mut e)[46] * 12.).round() as i32, melody[0]);
        melody
    };
    let notes = melody(48000, 1.);
    assert!(notes.windows(2).any(|pair| pair[0] != pair[1]));
    assert_eq!(notes, melody(44100, 1.));
    assert_ne!(notes, melody(48000, 2.));
}

#[test]
fn live_slew_controls_change_vco_pitch_independently() {
    // At 60 bpm each step lasts 250 ms. Alternate C3 and C4 through
    // Quantiser → Slew → VCO A, keeping the oscillator audible throughout.
    for (rise, fall, expected) in [(1., 0., [49, 48]), (0., 1., [60, 59])] {
        let mut e = engine();
        e.set_param(unit::GLOBAL, param::TEMPO, 60.);
        for (id, v) in [(100, 13.), (101, 25.), (102, 13.), (254, 1.), (255, 47.),
                        (82, 48.), (59, 0.5), (92, 9.)] {
            e.set_param(unit::MOD, id, v);
        }
        e.start();
        e.set_param(unit::MOD, 69, rise);
        e.set_param(unit::MOD, 70, fall);
        advance_samples(&mut e, SR as usize / 4);
        for note in expected {
            let (audio, _) = render(&mut e, 0.25, SR);
            let got = pitch(&audio[3000..5000]);
            assert!(near(got, note), "rise {rise}, fall {fall}: expected MIDI {note}, got {got} Hz");
        }
    }
}

#[test]
fn extra_oscillators_keep_independent_pitches_and_routes() {
    let mut e = engine();
    // C and D use the same pitch input but sit an octave apart.
    for (id, value) in [(300, 0.5), (312, 1.), (330, 1.), (339, 1.),
                        (100, 13.), (92, 49.), (98, 57.)] {
        e.set_param(unit::MOD, id, value);
    }
    e.start();
    for (left, right) in [(48, 60), (48, 48)] {
        let (l, _) = render(&mut e, 0.12, SR);
        let mut c = Vec::new();
        let mut d = Vec::new();
        for _ in 0..2400 {
            e.process(&mut [0.], &mut [0.]);
            let r = modular_report(&mut e);
            c.push(r[48]);
            d.push(r[56]);
        }
        assert!(rms(&l) > 0.01);
        assert!(near(pitch(&c), left) && near(pitch(&d), right));
        e.set_param(unit::MOD, 312, 0.5);
    }
}

#[test]
fn both_extra_voice_chains_follow_their_own_gates() {
    let mut e = engine();
    for j in 0..2 {
        let k = param::MOD_EXTRA_KNOB + 12 * j;
        let input = param::MOD_EXTRA_INPUT + 9 * j;
        let out = (49 + 8 * j) as f32;
        // Saw → mix → filter → VCA, driven by a separate envelope.
        for (id, v) in [(k, 0.5), (k+3, 1.), (k+6, 0.8), (k+8, 1.),
                        (input+1, if j == 0 { 17. } else { 0. }),
                        (input+2, out+5.), (input+3, out+2.), (input+4, out+6.),
                        (input+6, out), (input+8, 17.), (k+10, 1.)] {
            e.set_param(unit::MOD, id, v);
        }
    }
    e.start();
    advance_samples(&mut e, 2400);
    let r = modular_report(&mut e);
    assert!(r[50] > 4. && r[58] == 0.);
    assert!((r[55] - 0.05).abs() < 0.001 && (r[63] - 0.05).abs() < 0.001);
    let mut a = Vec::new();
    let mut b = Vec::new();
    for _ in 0..512 {
        e.process(&mut [0.], &mut [0.]);
        let r = modular_report(&mut e);
        a.push(r[51]);
        b.push(r[59]);
    }
    assert!(rms(&a) > 0.1 && rms(&b) == 0.);
}

#[test]
fn logic_tracks_both_gate_levels_including_overlaps() {
    for sr in [44100, 48000] {
        let mut e = new_engine();
        e.prepare(sr as f32);
        e.set_param(unit::GLOBAL, param::TEMPO, 120.);
        // ×1 and ×2 give all four input pairs within one beat.
        for (id, v) in [(170, 7.), (180, 9.), (348, 17.), (349, 18.)] {
            e.set_param(unit::MOD, id, v);
        }
        e.start();
        for expected in [[5., 5., 0.], [0., 5., 5.], [0., 5., 5.], [0., 0., 0.]] {
            advance_samples(&mut e, sr / 8);
            assert_eq!(&modular_report(&mut e)[64..67], &expected);
        }
    }
}

#[test]
fn switch_selects_a_then_b_and_reset_wins_on_a_clock_edge() {
    let mut e = engine();
    e.set_param(unit::GLOBAL, param::TEMPO, 120.);
    // Voltage A and B supply constant +1 and -1 V. Clock at ×2.
    for (id, v) in [(325, 0.75), (327, 0.25), (350, 69.), (351, 70.), (352, 17.), (170, 9.)] {
        e.set_param(unit::MOD, id, v);
    }
    e.start();
    let check = |e: &mut Engine, n, pitch, gate| {
        advance_samples(e, n);
        let r = modular_report(e);
        assert_eq!((r[67], r[70]), (pitch, gate));
    };
    check(&mut e, 3, 1., 0.);
    check(&mut e, 12000, -1., 5.);
    check(&mut e, 12000, 1., 0.);
    advance_samples(&mut e, 8000);
    e.set_param(unit::MOD, 353, 17.);
    check(&mut e, 4000, 1., 0.);
    e.set_param(unit::MOD, 353, 0.);
    check(&mut e, 12000, -1., 5.);
    e.stop();
    e.start();
    check(&mut e, 3, 1., 0.);
}

#[test]
fn voltage_inverts_before_offset_and_bounds_feedback() {
    let mut e = engine();
    // -50% of a high gate, plus 1 V. Feed B back with +2 V per sample.
    for (id, v) in [(324, 0.25), (325, 0.75), (354, 17.), (326, 1.), (327, 1.), (355, 70.)] {
        e.set_param(unit::MOD, id, v);
    }
    e.start();
    advance_samples(&mut e, 2);
    assert_eq!(&modular_report(&mut e)[68..70], &[-1.5, 4.]);
    advance_samples(&mut e, 1000);
    assert_eq!(&modular_report(&mut e)[68..70], &[-1.5, 10.]);
    e.set_param(unit::MOD, 327, 0.);
    advance_samples(&mut e, 8000);
    assert_eq!(modular_report(&mut e)[69], -10.);
}

// ---- loudness on the master --------------------------------------------------

fn loudness(e: &mut Engine) -> [f32; 5] {
    use pulsar_engine::mixer::{LOUDNESS, METERS};
    let m = e.take_meters();
    m[METERS - LOUDNESS..].try_into().unwrap()
}

/// The meter report ends with momentary, short-term and integrated
/// loudness, true peak and range, measured after Wall; Start begins a new
/// measurement.
#[test]
fn master_loudness_is_reported_and_reset_on_start() {
    let mut e = engine();
    for i in 0..16 {
        e.set_orbit_step(0, i, orbit_note((i % 5) as u8, 0, i % 4 == 0));
    }
    e.set_param(unit::GLOBAL, param::WALL_PUSH, 12.0); // drive Wall hard
    e.start();
    let (l, _) = render(&mut e, 4.0, SR);
    let [m, s, i, tp, lra] = loudness(&mut e);
    for v in [m, s, i] {
        assert!(v > -40.0 && v < 0.0, "loudness {v}");
    }
    // Wall's default ceiling is -1 dBTP, and it holds while driven 12 dB.
    assert!(tp <= -0.9 && tp > -6.0, "true peak {tp}");
    assert!(lra >= 0.0);
    assert!(l.iter().all(|x| x.abs() <= 0.9));
    e.stop();
    e.start();
    render(&mut e, 0.2, SR);
    assert_eq!(loudness(&mut e)[2], pulsar_dsp::loudness::SILENT_LUFS, "integrated starts again");
}

/// Glue's new controls reach it through the engine: a harder ratio and a
/// faster attack squash more, and the detector high-pass lets a bass-heavy
/// part through with less reduction.
#[test]
fn glue_controls_reach_the_compressor() {
    let gr = |set: &[(u32, f32)]| {
        let mut e = engine();
        mute_all_but(&mut e, unit::SQ);
        for i in 0..16 {
            e.set_bass_step(0, i, pulsar_seq::NoteStep { note: 0, octave: -1, accent: true, slide: false, gate: true });
        }
        e.set_param(unit::GLOBAL, param::WALL_ON, 0.0);
        e.set_param(unit::GLOBAL, param::GLUE_SQUASH, 1.0);
        for &(id, v) in set {
            e.set_param(unit::GLOBAL, id, v);
        }
        e.start();
        let mut most = 0.0f32;
        for _ in 0..40 {
            render(&mut e, 0.05, SR);
            most = most.max(e.take_meters()[pulsar_engine::mixer::STRIPS * 2 + 2]);
        }
        most
    };
    let base = [(param::GLUE_HPF, 0.0)];
    let (r2, r10) = (gr(&[base[0], (param::GLUE_RATIO, 0.0)]), gr(&[base[0], (param::GLUE_RATIO, 2.0)]));
    assert!(r10 > r2 * 1.3, "ratio 10 {r10} vs 2 {r2}");
    let (slow, fast) = (gr(&[base[0], (param::GLUE_ATTACK, 5.0)]), gr(&[base[0], (param::GLUE_ATTACK, 0.0)]));
    assert!(fast > slow, "fast attack {fast} vs slow {slow}");
    let hpf = gr(&[(param::GLUE_HPF, 1.0)]);
    let no_hpf = gr(&base);
    assert!(hpf < no_hpf, "detector high-pass {hpf} vs off {no_hpf}");
}

/// Duck: every Pulsar-16 kick pushes Orbit-1's strip down by the depth
/// set, and it comes back before the next beat. Without Duck, or with the
/// drum strip muted, nothing dips.
#[test]
fn kicks_duck_other_strips() {
    let dip = |depth: f32, mute_kick: bool, key: f32| {
        let mut e = engine();
        e.set_param(unit::GLOBAL, param::WALL_ON, 0.0);
        e.set_param(unit::GLOBAL, param::GLUE_ON, 0.0);
        for i in 0..16 {
            e.set_orbit_step(0, i, orbit_note(0, 0, true)); // one long held note
            e.set_drum_step(unit::P16, 0, 0, i, i % 4 == 0);
        }
        // The kick is heard by nobody (fader at 0) but still ducks.
        e.set_param(unit::P16, param::LEVEL, 0.0);
        e.set_param(unit::P16, param::MUTE, if mute_kick { 1.0 } else { 0.0 });
        e.set_param(unit::OB, param::DUCK_KEY, key);
        e.set_param(unit::OB, param::DUCK_DEPTH, depth);
        e.set_param(unit::OB, param::DUCK_TIME, 0.15);
        e.start();
        let (l, _) = render(&mut e, (step_samples() * 32) as f32 / SR as f32, SR);
        let s = step_samples();
        let ms = |m: f32| (m * SR as f32 / 1000.0) as usize;
        // Second bar, beat 2: just after the kick vs just before the next.
        let kick = s * 20;
        let after = rms(&l[kick + ms(8.0)..kick + ms(25.0)]);
        let before = rms(&l[kick + 4 * s - ms(25.0)..kick + 4 * s - ms(5.0)]);
        20.0 * (after / before).log10()
    };
    let ducked = dip(0.5, false, 0.);
    assert!(dip(0.5, false, 31.) < -8., "Studio In BD");
    assert!(dip(0.5, false, 32.).abs() < 0.5, "no SD, independent of kicks");
    assert!(ducked < -8.0 && ducked > -13.0, "12 dB duck: {ducked:.1} dB");
    assert!(dip(0.0, false, 0.).abs() < 0.5, "no duck");
    assert!(dip(0.5, true, 0.).abs() < 0.5, "muted kick doesn't duck");
}
