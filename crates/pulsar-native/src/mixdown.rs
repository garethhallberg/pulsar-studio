//! Mixdown: render the studio to a WAV file, offline and faster than real time.
//!
//! The UI describes the studio as the same calls it sends the live engine.
//! A fresh engine gets those calls, plays a whole number of bars from the
//! top, stops exactly at the end of the last bar, then keeps rendering until
//! the echo and reverb tails have died away (or a time limit is reached).
//! The live engine is untouched, so the studio can keep playing.
//!
//! A recorded take (calls stamped with song positions) is fed to the
//! engine's timed queue as rendering goes, so knob rides, mutes and live
//! notes land exactly where they were played.
//!
//! Every export is measured (BS.1770 loudness, true peak, loudness range).
//! With a loudness target, the song is rendered, measured, and rendered
//! again with a gain into Wall (switched on at -1 dBTP) until the
//! integrated loudness lands within 0.2 LU, up to four passes.

use std::fs::File;
use std::io::{self, BufWriter, Write};
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::{new_engine, Call};
use pulsar_dsp::loudness::{LoudnessMeter, SILENT_LUFS};
use pulsar_engine::{param, unit};
pub use pulsar_engine::mixer::Stem;
pub const STEM_NAMES: [&str; pulsar_engine::mixer::STRIPS] = [
    "01 Pulsar-16", "02 Vector-9", "03 Squelch-03", "04 Nova-6", "05 Orbit-1", "06 Modular 1", "07 Modular 2",
];

#[derive(Clone, Copy, Debug)]
pub struct Spec {
    pub sample_rate: u32,
    /// Bars to play (16 steps each) before the tail.
    pub bars: u32,
    /// 16 or 24.
    pub bits: u16,
    /// Longest tail to keep after the last bar, in seconds.
    pub max_tail: f32,
    /// Integrated loudness to reach, LUFS. `None` leaves the mix as it is.
    pub target_lufs: Option<f32>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Summary {
    pub truncated: bool,
    pub frames: usize,
    pub seconds: f64,
    /// Seconds after the last bar that were kept as tail.
    pub tail: f64,
    /// Highest sample, in dBFS.
    pub peak_db: f32,
    /// Integrated loudness, LUFS.
    pub lufs: f32,
    /// Highest true peak, dBTP.
    pub true_peak_db: f32,
    /// Loudness range, LU.
    pub range_lu: f32,
    /// Loudest short-term (3 s) moment, LUFS.
    pub max_short_lufs: f32,
    /// Most gain reduction Wall applied, dB.
    pub max_reduction_db: f32,
    /// Gain into Wall for the loudness target, dB (0 without one).
    pub push_db: f32,
    /// Renders it took (1 without a target).
    pub passes: u32,
}

/// Passes at most, how close counts as on target (LU), and the most gain
/// a target may add (dB). A target the mix can't reach (a sparse mix limited
/// to -1 dBTP only gets so loud) ends at the loudest pass, a short way off;
/// the caller compares `lufs` with the target to say so.
const PASSES: u32 = 4;
const CLOSE_LU: f32 = 0.2;
const MAX_PUSH_DB: f32 = 18.0;

/// Below this (about -90 dBFS) the tail counts as silent.
const SILENCE: f32 = 3.2e-5;
/// The tail must stay below SILENCE for this long to end.
const QUIET_SECS: f32 = 0.25;
const BLOCK: usize = 256;

/// How far ahead of the playhead take events are queued, in steps.
const TAKE_AHEAD: f64 = 32.0;

/// Render to interleaved stereo. `take` is calls at song positions (16th
/// steps since start), in any order. `progress` gets 0..1 now and then.
pub fn render(calls: &[Call], take: &[(f64, Call)], spec: Spec, progress: impl FnMut(f32)) -> (Vec<f32>, Summary) {
    render_with_samples(calls, take, spec, None, [&[], &[]], progress)
}

pub fn render_with_samples(calls: &[Call], take: &[(f64, Call)], spec: Spec, stem: Option<Stem>, pcm: [&[i16]; 2], progress: impl FnMut(f32)) -> (Vec<f32>, Summary) {
    render_cancellable(calls, take, spec, stem, pcm, &AtomicBool::new(false), progress)
        .expect("uncancellable render")
}

/// A cancelled pass never supplies partial audio, including when an earlier
/// loudness pass has already finished.
pub fn render_cancellable(calls: &[Call], take: &[(f64, Call)], spec: Spec, stem: Option<Stem>,
                          pcm: [&[i16]; 2], cancel: &AtomicBool, mut progress: impl FnMut(f32)) -> Option<(Vec<f32>, Summary)> {
    let render = |push, report: &mut dyn FnMut(f32)| {
        render_pass(calls, take, spec, stem, push, pcm, &mut Control { cancel, report })
    };
    let Some(target) = spec.target_lufs.filter(|_| stem.is_none()) else {
        return render(None, &mut progress);
    };
    let mut push = 0.0f32;
    let mut best: Option<(Vec<f32>, Summary)> = None;
    let mut passes = 0;
    let mut last: Option<(f32, f32)> = None; // (push, loudness) of the pass before
    while passes < PASSES {
        let base = passes as f32;
        let (out, s) = render(Some(push), &mut |p| progress(((base + p) / PASSES as f32).min(0.99)))?;
        passes += 1;
        let miss = target - s.lufs;
        if best.as_ref().is_none_or(|(_, b)| (target - b.lufs).abs() > miss.abs()) {
            best = Some((out, s));
        }
        if s.truncated || s.lufs <= SILENT_LUFS + 1.0 || miss.abs() <= CLOSE_LU {
            break;
        }
        // Limiting makes each dB of push worth less than a dB of loudness.
        // The first step assumes a dB for a dB; after that, the slope seen
        // between the last two passes (secant method).
        let slope = match last {
            Some((p0, l0)) if (push - p0).abs() > 0.01 => ((s.lufs - l0) / (push - p0)).clamp(0.1, 1.0),
            _ => 1.0,
        };
        // Pushing harder no longer makes it louder, only more crushed: as
        // loud as this mix goes at -1 dBTP. Stop; the summary shows the gap.
        if slope < 0.15 && last.is_some() {
            break;
        }
        last = Some((push, s.lufs));
        let next = (push + miss / slope).clamp(-24.0, MAX_PUSH_DB);
        if (next - push).abs() < 0.01 {
            break; // at the cap
        }
        push = next;
    }
    progress(1.0);
    let (out, s) = best.expect("at least one pass");
    Some((out, Summary { passes, ..s }))
}

/// Stems share a fixed tail and never chase a loudness target separately.
pub fn render_stem(calls: &[Call], take: &[(f64, Call)], spec: Spec, stem: Stem, progress: impl FnMut(f32)) -> (Vec<f32>, Summary) {
    render_with_samples(calls, take, spec, Some(stem), [&[], &[]], progress)
}

struct Control<'a> {
    cancel: &'a AtomicBool,
    report: &'a mut dyn FnMut(f32),
}

/// One render. `push_db`: force Wall on at -1 dBTP with this gain into it.
fn render_pass(calls: &[Call], take: &[(f64, Call)], spec: Spec, stem: Option<Stem>, push_db: Option<f32>, pcm: [&[i16]; 2], control: &mut Control<'_>) -> Option<(Vec<f32>, Summary)> {
    let cancelled = || control.cancel.load(Ordering::Relaxed);
    if cancelled() { return None; }
    let mut take: Vec<(f64, Call)> = take.iter().copied().filter(|(at, c)| at.is_finite() && *at >= 0.0 && !matches!(c, Call::Start | Call::Stop)).collect();
    take.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut next = 0;
    let sr = spec.sample_rate as f32;
    let mut e = new_engine();
    e.prepare(sr);
    e.mix.stem = stem;
    for c in calls {
        // The calls set the studio up; transport calls in them are ignored.
        if !matches!(c, Call::Start | Call::Stop) {
            c.apply(&mut e);
        }
    }
    if let Some(db) = push_db {
        e.set_param(unit::GLOBAL, param::WALL_ON, 1.0);
        e.set_param(unit::GLOBAL, param::WALL_CEILING, -1.0);
        e.set_param(unit::GLOBAL, param::WALL_PUSH, db);
    }
    let mut max_reduction = 0.0f32;
    let end_step = spec.bars.max(1) as i64 * 16;
    e.stop_at(end_step);
    e.start();

    let mut out: Vec<f32> = Vec::new();
    let (mut l, mut r) = ([0.0f32; BLOCK], [0.0f32; BLOCK]);
    let mut last_report = -1.0f32;

    // The bars, block by block, until the engine stops itself.
    while e.is_playing() {
        if cancelled() { return None; }
        let pos = e.position();
        while next < take.len() && take[next].0 < pos + TAKE_AHEAD && e.scheduled() < pulsar_engine::timed::CAPACITY - 1 {
            e.schedule(take[next].0, take[next].1);
            next += 1;
        }
        // In the last step, go a frame at a time so the end is exact.
        let n = if e.current_step() >= end_step - 1 { 1 } else { BLOCK };
        e.process_with_samples(&mut l[..n], &mut r[..n], pcm);
        max_reduction = max_reduction.max(e.mix.wall.take_max_reduction());
        let ended = !e.is_playing();
        push(&mut out, &l, &r, n);
        if ended {
            break; // that frame was the first of the tail
        }
        let p = (e.current_step().max(0) as f32 / end_step as f32).min(1.0) * 0.95;
        if p - last_report >= 0.01 {
            last_report = p;
            (control.report)(p);
        }
        // Guard against a call list that never starts the clock.
        if out.len() > 2 * spec.sample_rate as usize * 60 * 60 {
            break;
        }
    }
    // The frame where the engine stopped is the first of the tail; Wall's
    // look-ahead delays the audio by `latency` frames, so the bars end that
    // much later in `out`. They're trimmed off the start below.
    let truncated = e.is_playing();
    let latency = if stem.is_some_and(|s| s.dry) { 0 } else { e.mix.wall.latency() };
    let body = (out.len() / 2).saturating_sub(1) + latency;

    // The tail: render until it has been quiet for a while, or the limit.
    let max_tail = (spec.max_tail.max(0.0) * sr) as usize;
    let quiet_needed = (QUIET_SECS * sr) as usize;
    let (mut tail, mut quiet) = (0usize, 0usize);
    while !truncated && tail < max_tail + latency {
        if cancelled() { return None; }
        e.process_with_samples(&mut l, &mut r, pcm);
        max_reduction = max_reduction.max(e.mix.wall.take_max_reduction());
        let loud = l.iter().chain(r.iter()).any(|x| x.abs() > SILENCE);
        quiet = if loud { 0 } else { quiet + BLOCK };
        push(&mut out, &l, &r, BLOCK);
        tail += BLOCK;
        if stem.is_none() && quiet >= quiet_needed {
            break;
        }
    }
    // Undo Wall's delay, so the export starts on the downbeat and the bars
    // end exactly where they should (loops line up).
    let latency = latency.min(out.len() / 2);
    out.drain(..latency * 2);
    let body = body - latency;
    // Trim trailing silence back to the last sound plus a little air.
    let air = (0.05 * sr) as usize;
    let last_loud = out.chunks(2).rposition(|f| f[0].abs() > SILENCE || f[1].abs() > SILENCE).map_or(body, |i| i + 1);
    // The last block may extend past the requested cap, even for a zero-tail loop.
    let limit = (body + max_tail).min(out.len() / 2);
    let frames = if stem.is_some() { limit } else { (last_loud + air).max(body).min(limit) };
    out.truncate(frames * 2);
    let mut peak = 0f32;
    let mut meter = LoudnessMeter::new();
    meter.prepare(sr);
    for block in out.chunks(8192) {
        if cancelled() { return None; }
        for f in block.chunks_exact(2) {
            peak = peak.max(f[0].abs()).max(f[1].abs());
            meter.feed(f[0], f[1]);
        }
    }
    (control.report)(1.0);
    let summary = Summary {
        truncated,
        frames,
        seconds: frames as f64 / sr as f64,
        tail: (frames - body) as f64 / sr as f64,
        peak_db: if peak > 0.0 { 20.0 * peak.log10() } else { SILENT_LUFS },
        lufs: meter.integrated(),
        true_peak_db: meter.true_peak_db(),
        range_lu: meter.range(),
        max_short_lufs: meter.max_short_term(),
        max_reduction_db: max_reduction,
        push_db: push_db.unwrap_or(0.0),
        passes: 1,
    };
    Some((out, summary))
}

fn push(out: &mut Vec<f32>, l: &[f32], r: &[f32], n: usize) {
    for i in 0..n {
        out.push(l[i]);
        out.push(r[i]);
    }
}

fn wav_size(samples: usize, bytes_per: u32) -> io::Result<u32> {
    u32::try_from(samples).ok()
        .and_then(|n| n.checked_mul(bytes_per))
        .filter(|&len| len <= u32::MAX - 36)
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "Audio exceeds the WAV file size limit"))
}

/// Write interleaved stereo as a PCM WAV, 16-bit (with TPDF dither) or 24-bit.
pub fn write_wav(path: &Path, samples: &[f32], sample_rate: u32, bits: u16) -> io::Result<()> {
    write_wav_cancellable(path, samples, sample_rate, bits, &AtomicBool::new(false))
}

/// The rename is the commit point. A cancellation leaves any previous WAV intact.
pub fn write_wav_cancellable(path: &Path, samples: &[f32], sample_rate: u32, bits: u16, cancel: &AtomicBool) -> io::Result<()> {
    let check = || {
        if cancel.load(Ordering::Relaxed) {
            Err(io::Error::new(io::ErrorKind::Interrupted, "Export cancelled"))
        } else { Ok(()) }
    };
    let bits: u16 = if bits == 16 { 16 } else { 24 };
    let bytes_per = (bits / 8) as u32;
    let data_len = wav_size(samples.len(), bytes_per)?;
    let byte_rate = sample_rate.checked_mul(2 * bytes_per)
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "Invalid WAV sample rate"))?;
    let tmp = path.with_extension("wav.saving");
    // Never truncate or clean up another writer's temporary file.
    let file = File::create_new(&tmp)?;
    let result = (|| {
        let mut w = BufWriter::new(file);
        w.write_all(b"RIFF")?;
        w.write_all(&(36 + data_len).to_le_bytes())?;
        w.write_all(b"WAVEfmt ")?;
        w.write_all(&16u32.to_le_bytes())?;
        w.write_all(&1u16.to_le_bytes())?; // PCM
        w.write_all(&2u16.to_le_bytes())?;
        w.write_all(&sample_rate.to_le_bytes())?;
        w.write_all(&byte_rate.to_le_bytes())?;
        w.write_all(&((2 * bytes_per) as u16).to_le_bytes())?;
        w.write_all(&bits.to_le_bytes())?;
        w.write_all(b"data")?;
        w.write_all(&data_len.to_le_bytes())?;
        let mut rng = 0x2545_f491_u32;
        let mut rand = move || {
            rng ^= rng << 13;
            rng ^= rng >> 17;
            rng ^= rng << 5;
            rng as f32 / u32::MAX as f32
        };
        for (i, &s) in samples.iter().enumerate() {
            if i % 8192 == 0 { check()?; }
            let s = s.clamp(-1.0, 1.0);
            if bits == 16 {
                // Triangular dither of ±1 LSB before rounding.
                let d = rand() - rand();
                let v = (s * 32767.0 + d).round().clamp(-32768.0, 32767.0) as i16;
                w.write_all(&v.to_le_bytes())?;
            } else {
                let v = (s * 8_388_607.0).round() as i32;
                w.write_all(&v.to_le_bytes()[..3])?;
            }
        }
        w.flush()?;
        drop(w);
        check()?;
        std::fs::rename(&tmp, path)
    })();
    if result.is_err() {
        let _ = std::fs::remove_file(tmp);
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    fn groove() -> Vec<Call> {
        let p = |n: &str, a: &[f64]| Call::parse(n, a).unwrap();
        let mut c = vec![p("set_param", &[255.0, 0.0, 120.0])];
        // Vector-9 kick on every beat, bank A; everything else muted.
        for u in [0.0, 2.0, 3.0] {
            c.push(p("set_param", &[u, 1.0, 1.0]));
        }
        for s in [0.0, 4.0, 8.0, 12.0] {
            c.push(p("set_drum_step", &[1.0, 0.0, 0.0, s, 1.0]));
        }
        c.push(p("start", &[]));
        c
    }

    #[test]
    fn recorded_sample_hit_lands_on_the_second_modular_stem() {
        let spec = Spec { sample_rate: 44100, bars: 1, bits: 24, max_tail: 0.05, target_lufs: None };
        let set = |id, value| Call::SetParam { unit: unit::MOD, id, value };
        let calls = [set(98, 73.)];
        let take = [(4., set(param::MOD_SAMPLE_FIRE + 1, 1.))];
        let pcm: Vec<i16> = (0..2400).map(|i| if i % 100 < 50 { 16000 } else { -16000 }).collect();
        let run = |stem| render_with_samples(&calls, &take, spec, stem, [&[], &pcm], |_| {}).0;
        for audio in [run(None), run(Some(Stem { strip: 6, dry: true }))] {
            assert!(audio[..44000].iter().all(|x| *x == 0.));
            assert!(audio[44100..45000].iter().any(|x| x.abs() > 0.01));
        }
        assert!(run(Some(Stem { strip: 5, dry: true })).iter().all(|x| *x == 0.));
    }

    #[test]
    fn stems_isolate_and_align_without_shifting_the_downbeat() {
        let spec = Spec { sample_rate: 44100, bars: 1, bits: 24, max_tail: 0.05, target_lufs: None };
        let mut calls = groove();
        let stem = |calls: &[Call], strip, dry| render_stem(calls, &[], spec, Stem { strip, dry }, |_| {}).0;
        let dry = stem(&calls, 1, true);
        let wet = stem(&calls, 1, false);
        assert_eq!(wet.len(), dry.len());
        assert!(dry[..400].iter().any(|x| x.abs() > 0.01));
        assert_eq!(&wet[..10000], &render(&calls, &[], spec, |_| {}).0[..10000]);
        assert!(stem(&calls, 0, false).iter().all(|x| *x == 0.));
        calls.push(Call::SetParam { unit: 1, id: param::DRIVE, value: 1. });
        assert_eq!(dry, stem(&calls, 1, true));
        assert_ne!(wet[..1000], stem(&calls, 1, false)[..1000]);
    }

    #[test]
    fn renders_whole_bars_then_a_tail() {
        let spec = Spec { sample_rate: 48_000, bars: 2, bits: 24, max_tail: 10.0, target_lufs: None };
        let mut prog = vec![];
        let (out, s) = render(&groove(), &[], spec, |p| prog.push(p));
        // 2 bars at 120 BPM = 4 s exactly
        let body = 4.0;
        assert!(s.seconds > body && s.seconds < body + 10.0, "{s:?}");
        assert!((s.seconds - body - s.tail).abs() < 1e-3, "{s:?}");
        assert!(s.peak_db < 0.0 && s.peak_db > -20.0, "{s:?}");
        assert_eq!(out.len(), s.frames * 2);
        assert_eq!(*prog.last().unwrap(), 1.0);
        assert!(prog.windows(2).all(|w| w[1] >= w[0]));
        // Nothing plays on the downbeat after the last bar: the kick that
        // would start bar 3 must not be there.
        let at = |t: f64| (t * 48_000.0) as usize * 2;
        let after = &out[at(body + 0.01)..at(body + 0.05)];
        let before = &out[at(body - 0.49)..at(body - 0.45)];
        let rms = |x: &[f32]| (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt();
        assert!(rms(after) < 0.1 * rms(before), "a kick played after the end: {} vs {}", rms(after), rms(before));
    }

    #[test]
    fn loops_end_on_the_bar_and_cancel_never_replaces_a_file() {
        let mut spec = Spec { sample_rate: 48_000, bars: 1, bits: 24, max_tail: 0.0, target_lufs: None };
        let (samples, summary) = render(&groove(), &[], spec, |_| {});
        assert_eq!(summary.frames, 96_000);
        assert_eq!(summary.tail, 0.0);

        let cancel = AtomicBool::new(false);
        spec.target_lufs = Some(-14.0);
        let result = render_cancellable(&groove(), &[], spec, None, [&[], &[]], &cancel, |p| {
            if p > 0.05 { cancel.store(true, Ordering::Relaxed); }
        });
        assert!(result.is_none());
        let path = std::env::temp_dir().join(format!("pulsar-cancel-{}.wav", std::process::id()));
        File::create_new(&path).unwrap().write_all(b"original").unwrap();
        let err = write_wav_cancellable(&path, &samples, 48_000, 24, &cancel).unwrap_err();
        assert_eq!(err.kind(), io::ErrorKind::Interrupted);
        assert_eq!(std::fs::read(&path).unwrap(), b"original");
        assert!(!path.with_extension("wav.saving").exists());
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn tail_is_capped() {
        let spec = Spec { sample_rate: 48_000, bars: 1, bits: 16, max_tail: 0.1, target_lufs: None };
        let (_, s) = render(&groove(), &[], spec, |_| {});
        assert!(s.tail <= 0.1, "{s:?}");
    }

    #[test]
    fn take_events_land_in_the_render() {
        // Mute Vector-9 from bar 2 (step 16): bar 1 has kicks, bar 2 is silent.
        let mute = Call::parse("set_param", &[1.0, 1.0, 1.0]).unwrap();
        let spec = Spec { sample_rate: 48_000, bars: 2, bits: 24, max_tail: 0.0, target_lufs: None };
        let (out, _) = render(&groove(), &[(16.0, mute)], spec, |_| {});
        let rms = |a: f64, b: f64| {
            let x = &out[(a * 48_000.0) as usize * 2..(b * 48_000.0) as usize * 2];
            (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
        };
        let (bar1, bar2) = (rms(0.0, 1.9), rms(2.1, 3.9));
        assert!(bar1 > 0.05, "{bar1}");
        assert!(bar2 < bar1 * 0.02, "muted in bar 2: {bar2} vs {bar1}");
        // Many events are fed through the fixed-size queue as it plays.
        let many: Vec<(f64, Call)> = (0..5000).map(|i| (i as f64 * 0.006, Call::parse("set_param", &[1.0, 0.0, 0.8]).unwrap())).collect();
        let (out2, _) = render(&groove(), &many, spec, |_| {});
        assert!(out2.iter().any(|x| x.abs() > 0.1));
    }

    /// The export starts on the downbeat: Wall's look-ahead delay is
    /// trimmed off, so the first kick begins in the first few frames.
    #[test]
    fn starts_on_the_downbeat() {
        let spec = Spec { sample_rate: 48_000, bars: 1, bits: 24, max_tail: 0.5, target_lufs: None };
        let (out, _) = render(&groove(), &[], spec, |_| {});
        let first = out.chunks(2).position(|f| f[0].abs() > 1e-3).unwrap();
        assert!(first < 8, "first sound at frame {first}");
    }

    /// Every export is measured, and a loudness target is reached within
    /// 0.2 LU (louder or quieter than the mix), with the true peak held at
    /// -1 dBTP and the push and limiting reported.
    #[test]
    fn loudness_target() {
        let base = Spec { sample_rate: 48_000, bars: 4, bits: 24, max_tail: 1.0, target_lufs: None };
        let (_, mixed) = render(&groove(), &[], base, |_| {});
        assert!(mixed.lufs > -40.0 && mixed.lufs < -5.0, "{mixed:?}");
        assert_eq!((mixed.passes, mixed.push_db), (1, 0.0));
        for target in [-14.0, -30.0, -9.0] {
            let mut prog = vec![];
            let (out, s) = render(&groove(), &[], Spec { target_lufs: Some(target), ..base }, |p| prog.push(p));
            if target == -9.0 {
                // Kicks alone, limited to -1 dBTP, top out around -11.4 LUFS:
                // it stops pushing when more gain stops adding loudness.
                assert!(s.lufs < -10.5 && s.lufs > -12.5, "{s:?}");
                assert!(s.push_db < MAX_PUSH_DB, "{s:?}");
            } else {
                assert!((s.lufs - target).abs() <= 0.2, "target {target}: {s:?}");
            }
            assert!(s.true_peak_db <= -0.9, "target {target}: {s:?}");
            assert!(s.passes >= 1 && s.passes <= 3);
            assert!((s.push_db > 0.0) == (target > mixed.lufs), "push the right way: {s:?}");
            // The summary measures the samples that are written.
            let mut m = LoudnessMeter::new();
            m.prepare(48_000.0);
            out.chunks(2).for_each(|f| m.feed(f[0], f[1]));
            assert!((m.integrated() - s.lufs).abs() < 1e-3);
            assert!(prog.windows(2).all(|w| w[1] >= w[0]), "progress only goes up");
            assert_eq!(*prog.last().unwrap(), 1.0);
        }
    }

    #[test]
    fn wav_header_reserves_room_for_riff_and_failed_rename_leaves_no_temp() {
        let max = (u32::MAX - 36) as usize / 3;
        assert!(wav_size(max, 3).is_ok());
        assert!(wav_size(max + 1, 3).is_err());
        assert!(wav_size(usize::MAX, 2).is_err());
        let p = std::env::temp_dir().join(format!("pulsar-blocked-{}.wav", std::process::id()));
        std::fs::create_dir(&p).unwrap();
        assert!(write_wav(&p, &[0., 0.], 48000, 24).is_err());
        assert!(!p.with_extension("wav.saving").exists());
        std::fs::remove_dir(p).unwrap();
    }

    #[test]
    fn writes_valid_wavs() {
        let dir = std::env::temp_dir();
        let samples: Vec<f32> = (0..2000).map(|i| ((i as f32) * 0.05).sin() * 0.5).collect();
        for bits in [16u16, 24] {
            let p = dir.join(format!("pulsar-mixdown-{}-{bits}.wav", std::process::id()));
            write_wav(&p, &samples, 44_100, bits).unwrap();
            let b = std::fs::read(&p).unwrap();
            assert_eq!(&b[0..4], b"RIFF");
            assert_eq!(&b[8..16], b"WAVEfmt ");
            assert_eq!(u16::from_le_bytes([b[34], b[35]]), bits);
            assert_eq!(u32::from_le_bytes([b[24], b[25], b[26], b[27]]), 44_100);
            let data = u32::from_le_bytes([b[40], b[41], b[42], b[43]]) as usize;
            assert_eq!(data, samples.len() * bits as usize / 8);
            assert_eq!(b.len(), 44 + data);
            // second sample of 24-bit: sin(0.05)*0.5
            if bits == 24 {
                let v = i32::from_le_bytes([b[47], b[48], b[49], 0]) << 8 >> 8;
                assert!(((v as f32 / 8_388_607.0) - samples[1]).abs() < 1e-6);
            }
            std::fs::remove_file(&p).unwrap();
        }
    }
}
