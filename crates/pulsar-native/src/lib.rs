//! Pulsar on the Mac's own audio output.
//!
//! The browser runs the engine in an AudioWorklet; the Mac app runs the same
//! engine here, on Core Audio through `cpal`. The UI talks to both with the
//! same call names (see [`calls`]).
//!
//! Three threads:
//! - the **UI thread** parses calls and pushes them into a lock-free queue;
//! - the **audio thread** (Core Audio's callback) drains the queue, renders
//!   and pushes [`Status`] reports (step changes, meters) into another queue;
//! - a **status thread** pops reports and hands them to the app, which
//!   forwards them to the UI.
//!
//! [`Renderer`] is everything the audio thread does, with no device attached,
//! so it can be tested and used for offline rendering.

pub use pulsar_engine::calls;
pub mod mixdown;

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::thread;
use std::time::Duration;

pub use calls::Call;
use pulsar_engine::mixer::METERS;
use pulsar_engine::Engine;

/// Calls the UI can queue before the audio thread drains them. Pushing a
/// whole song is a few thousand calls, so leave room.
const CALL_QUEUE: usize = 16_384;
const STATUS_QUEUE: usize = 1024;
/// The engine renders in blocks of at most this many frames.
const BLOCK: usize = 128;
/// Meter reports per second.
const METER_RATE: f32 = 30.0;

/// A message to the audio thread: a call to apply now, or one to schedule
/// for a song position (take playback).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Msg {
    Now(Call),
    At(f64, Call),
}

impl Msg {
    /// Parse a message from a UI call. `schedule` carries a position, a call
    /// number (see `calls::NAMES`) and that call's arguments; every other
    /// name is a call to apply now.
    pub fn parse(name: &str, a: &[f64]) -> Option<Msg> {
        if name == "schedule" {
            let (at, id) = (*a.first()?, *a.get(1)?);
            if !(0.0..1e6).contains(&id) {
                return None;
            }
            return Call::from_id(id as u32, &a[2..]).map(|c| Msg::At(at, c));
        }
        Call::parse(name, a).map(Msg::Now)
    }
}

/// What the audio thread reports back: the same fields the AudioWorklet posts.
#[derive(Clone, Copy, Debug, PartialEq)]
// Keep the scope snapshot inline. Boxing it would allocate on the audio thread.
#[allow(clippy::large_enum_variant)]
pub enum Status {
    /// The global step changed (-1 when stopped).
    Step {
        /// Global step, -1 when stopped.
        n: i64,
        /// Bank each unit is playing, four bits per unit in rack order (15 = none).
        pb: u32,
        /// Packed song position, -1 if none.
        sp: i32,
        /// Live section queued, -1 if none.
        q: i32,
        /// Clock tempo.
        bpm: f32,
        /// Seconds of audio rendered when this step began.
        at: f64,
        /// Song position (16th steps since Start) at `at`.
        pos: f64,
    },
    /// Meter peaks since the last report.
    Meters([f32; METERS]),
}

/// A heap-allocated engine, built in place (it holds ~1.4 MB of delay lines).
pub fn new_engine() -> Box<Engine> {
    use std::alloc::{alloc, handle_alloc_error, Layout};
    let layout = Layout::new::<Engine>();
    // SAFETY: the layout is the engine's; init_at writes every field before
    // the box is created, and Box frees it with the same layout.
    unsafe {
        let p = alloc(layout) as *mut Engine;
        if p.is_null() {
            handle_alloc_error(layout);
        }
        Engine::init_at(p);
        Box::from_raw(p)
    }
}

/// The audio thread's work: apply queued calls, render, report.
pub struct Renderer {
    engine: Box<Engine>,
    calls: rtrb::Consumer<Msg>,
    status: rtrb::Producer<Status>,
    sample_rate: f32,
    frames: u64,
    last_step: i64,
    meter_every: u64,
    meter_count: u64,
    left: [f32; BLOCK],
    right: [f32; BLOCK],
}

/// The UI's ends of the two queues.
pub struct Ends {
    pub calls: rtrb::Producer<Msg>,
    pub status: rtrb::Consumer<Status>,
}

impl Renderer {
    pub fn new(sample_rate: f32) -> (Renderer, Ends) {
        let (call_tx, call_rx) = rtrb::RingBuffer::new(CALL_QUEUE);
        let (status_tx, status_rx) = rtrb::RingBuffer::new(STATUS_QUEUE);
        let mut engine = new_engine();
        engine.prepare(sample_rate);
        let r = Renderer {
            engine,
            calls: call_rx,
            status: status_tx,
            sample_rate,
            frames: 0,
            last_step: -2,
            meter_every: (sample_rate / METER_RATE) as u64,
            meter_count: 0,
            left: [0.0; BLOCK],
            right: [0.0; BLOCK],
        };
        (r, Ends { calls: call_tx, status: status_rx })
    }

    pub fn sample_rate(&self) -> f32 {
        self.sample_rate
    }

    /// Fill an interleaved buffer of `channels` channels. Left and right go to
    /// the first two; any others get silence (a mono device gets the mix).
    pub fn render_interleaved(&mut self, out: &mut [f32], channels: usize) {
        let channels = channels.max(1);
        let mut frames_left = out.len() / channels;
        let mut pos = 0;
        while frames_left > 0 {
            let n = frames_left.min(BLOCK);
            self.block(n);
            for i in 0..n {
                let frame = &mut out[(pos + i) * channels..(pos + i + 1) * channels];
                match channels {
                    1 => frame[0] = 0.5 * (self.left[i] + self.right[i]),
                    _ => {
                        frame[0] = self.left[i];
                        frame[1] = self.right[i];
                        for s in &mut frame[2..] {
                            *s = 0.0;
                        }
                    }
                }
            }
            pos += n;
            frames_left -= n;
        }
    }

    /// Render `n` (≤ BLOCK) frames into the scratch buffers.
    fn block(&mut self, n: usize) {
        while let Ok(m) = self.calls.pop() {
            match m {
                Msg::Now(c) => c.apply(&mut self.engine),
                Msg::At(at, c) => {
                    self.engine.schedule(at, c);
                }
            }
        }
        // Render one frame at a time across a step boundary would be exact,
        // but steps are reported per block, as in the browser (128 frames is
        // under 3 ms).
        let at = self.frames as f64 / self.sample_rate as f64;
        let pos = self.engine.position();
        self.engine.process(&mut self.left[..n], &mut self.right[..n]);
        self.frames += n as u64;

        let s = self.engine.current_step();
        if s != self.last_step {
            self.last_step = s;
            let e = &self.engine;
            let _ = self.status.push(Status::Step {
                n: s,
                pb: e.playing_banks(),
                sp: e.song_position(),
                q: e.queued_section(),
                bpm: e.tempo(),
                at,
                pos,
            });
        }
        self.meter_count += n as u64;
        if self.meter_count >= self.meter_every {
            self.meter_count = 0;
            let m = *self.engine.take_meters();
            let _ = self.status.push(Status::Meters(m));
        }
    }

    /// Seconds of audio rendered so far.
    pub fn time(&self) -> f64 {
        self.frames as f64 / self.sample_rate as f64
    }
}

/// Information about the running output.
#[derive(Clone, Debug)]
pub struct OutputInfo {
    pub device: String,
    pub sample_rate: u32,
    pub channels: u16,
    /// Frames per callback, if the device reports it.
    pub buffer_frames: Option<u32>,
}

/// The engine running on the default output device.
///
/// Calls are sent with [`Native::call`]; status reports go to the callback
/// given to [`Native::start`], on a thread of their own. Dropping it stops
/// the audio.
pub struct Native {
    calls: Mutex<rtrb::Producer<Msg>>,
    running: Arc<AtomicBool>,
    stop_audio: Option<mpsc::Sender<()>>,
    pub info: OutputInfo,
}

impl Native {
    pub fn start(on_status: impl FnMut(Status) + Send + 'static) -> Result<Native, String> {
        // cpal's stream can't move between threads on every platform, so it
        // is built and kept on a thread of its own until shutdown.
        let (ready_tx, ready_rx) = mpsc::channel::<Result<(OutputInfo, Ends), String>>();
        let (stop_tx, stop_rx) = mpsc::channel::<()>();
        thread::Builder::new()
            .name("pulsar-audio".into())
            .spawn(move || match open_output() {
                Ok((stream, info, ends)) => {
                    let _ = ready_tx.send(Ok((info, ends)));
                    let _ = stop_rx.recv();
                    drop(stream);
                }
                Err(e) => {
                    let _ = ready_tx.send(Err(e));
                }
            })
            .map_err(|e| e.to_string())?;
        let (info, ends) = ready_rx.recv().map_err(|e| e.to_string())??;

        let running = Arc::new(AtomicBool::new(true));
        let alive = running.clone();
        let mut status = ends.status;
        let mut on_status = on_status;
        thread::Builder::new()
            .name("pulsar-status".into())
            .spawn(move || {
                while alive.load(Ordering::Relaxed) {
                    while let Ok(s) = status.pop() {
                        on_status(s);
                    }
                    thread::sleep(Duration::from_millis(3));
                }
            })
            .map_err(|e| e.to_string())?;

        Ok(Native { calls: Mutex::new(ends.calls), running, stop_audio: Some(stop_tx), info })
    }

    /// Queue one call by name. Unknown calls are an error; a full queue drops
    /// the call and says so.
    pub fn call(&self, name: &str, args: &[f64]) -> Result<(), String> {
        let c = Msg::parse(name, args).ok_or_else(|| format!("unknown or malformed call: {name}"))?;
        self.calls.lock().map_err(|_| "call queue poisoned".to_string())?.push(c).map_err(|_| "call queue full".to_string())
    }

    /// Queue a batch of calls in order. Returns how many were rejected.
    pub fn call_many<'a>(&self, batch: impl IntoIterator<Item = (&'a str, &'a [f64])>) -> usize {
        let Ok(mut q) = self.calls.lock() else { return usize::MAX };
        let mut bad = 0;
        for (name, args) in batch {
            match Msg::parse(name, args) {
                Some(c) => {
                    if q.push(c).is_err() {
                        bad += 1;
                    }
                }
                None => bad += 1,
            }
        }
        bad
    }
}

impl Drop for Native {
    fn drop(&mut self) {
        self.running.store(false, Ordering::Relaxed);
        if let Some(tx) = self.stop_audio.take() {
            let _ = tx.send(());
        }
    }
}

fn open_output() -> Result<(cpal::Stream, OutputInfo, Ends), String> {
    use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
    use cpal::{BufferSize, SampleFormat, SupportedBufferSize};

    let host = cpal::default_host();
    let device = host.default_output_device().ok_or("no audio output device")?;
    let name = device.id().map(|d| d.to_string()).unwrap_or_else(|_| "default output".into());
    let supported = device.default_output_config().map_err(|e| e.to_string())?;
    if supported.sample_format() != SampleFormat::F32 {
        return Err(format!("output wants {} samples; only f32 is supported", supported.sample_format()));
    }
    // Ask for small callbacks for low latency, within what the device allows.
    let want = 256;
    let buffer = match supported.buffer_size() {
        SupportedBufferSize::Range { min, max } => Some(want.clamp(*min, *max)),
        SupportedBufferSize::Unknown => None,
    };
    let mut config: cpal::StreamConfig = supported.into();
    if let Some(b) = buffer {
        config.buffer_size = BufferSize::Fixed(b);
    }
    let channels = config.channels as usize;
    let (mut renderer, ends) = Renderer::new(config.sample_rate as f32);
    let stream = device
        .build_output_stream(
            config,
            move |data: &mut [f32], _: &cpal::OutputCallbackInfo| renderer.render_interleaved(data, channels),
            |err| eprintln!("audio stream error: {err}"),
            None,
        )
        .map_err(|e| e.to_string())?;
    stream.play().map_err(|e| e.to_string())?;
    let info = OutputInfo { device: name, sample_rate: config.sample_rate, channels: config.channels, buffer_frames: buffer };
    Ok((stream, info, ends))
}

#[cfg(test)]
mod tests {
    use super::*;
    use pulsar_engine::{param, unit};

    fn ends_call(ends: &mut Ends, name: &str, a: &[f64]) {
        ends.calls.push(Msg::parse(name, a).unwrap()).unwrap();
    }

    #[test]
    fn parses_every_call_the_ui_sends() {
        let cases: &[(&str, &[f64])] = &[
            ("set_param", &[0.0, 0.0, 0.8]),
            ("set_drum_voice", &[1.0, 0.0, 0.9, 0.5, 0.5]),
            ("set_drum_step", &[0.0, 2.0, 0.0, 4.0, 1.0]),
            ("set_length", &[2.0, 1.0, 7.0]),
            ("select_bank", &[3.0, 4.0]),
            ("set_mode", &[2.0]),
            ("set_section", &[0.0, 4.0, 0.0, 0.0, 1.0, 255.0, 2.0, 255.0, 255.0, 7.0, 255.0, 5.0, 3.0]),
            ("set_song_length", &[3.0]),
            ("set_song_entry", &[1.0, 2.0]),
            ("trigger_section", &[1.0]),
            ("drum_trigger", &[0.0, 0.0, 1.0]),
            ("set_bass_step", &[0.0, 3.0, 7.0, 1.0, 1.0, 0.0, 1.0]),
            ("bass_audition", &[7.0, -1.0, 0.0]),
            ("set_chord_step", &[0.0, 0.0, 2.0, 4.0, 48.0, 55.0, 58.0, 62.0, 0.0, 0.0]),
            ("chord_note_on", &[60.0, 0.8]),
            ("chord_note_off", &[60.0]),
            ("start", &[]),
            ("stop", &[]),
        ];
        for (name, a) in cases {
            assert!(Call::parse(name, a).is_some(), "{name} did not parse");
        }
        for (name, a) in [
            ("set_section", &[0.0, 4.0, 0.0, 0.0, 1.0, 255.0, 2.0, 3.0, 255.0, 255.0, 7.0, 255.0, 4.0, 17.0, 3.0][..]),
            ("set_orbit_step", &[1.0, 40.0, 7.0, 1.0, 0.0, 1.0, 1.0][..]),
            ("orbit_key_on", &[64.0, 0.9][..]),
            ("orbit_key_off", &[64.0][..]),
        ] {
            assert!(Call::parse(name, a).is_some(), "{name} did not parse");
        }
        match Call::parse("set_section", &[0.0, 4.0, 0.0, 0.0, 1.0, 255.0, 2.0, 3.0, 255.0, 255.0, 7.0, 255.0, 4.0, 17.0, 3.0]).unwrap() {
            Call::SetSection { banks, fills, mutes, .. } => {
                assert_eq!(banks, [0, 1, 255, 2, 3, 255]);
                assert_eq!(fills, [255, 255, 7, 255, 4, 255]);
                assert_eq!(mutes, 17);
            }
            _ => unreachable!(),
        }
        let six = [0., 4., 0., 0., 1., 255., 2., 3., 6., 255., 255., 7., 255., 4., 5., 32., 3.];
        match Call::parse("set_section", &six).unwrap() {
            Call::SetSection { banks, fills, mutes, .. } => assert_eq!((banks[5], fills[5], mutes), (6, 5, 32)),
            _ => unreachable!(),
        }
        assert_eq!(Call::parse("nope", &[]), None);
        assert_eq!(Call::parse("set_param", &[0.0]), None);
        match Call::parse("set_section", cases[6].1).unwrap() {
            Call::SetSection { banks, fills, .. } => {
                // The four-unit form from before Orbit-1: Orbit-1 sits out.
                assert_eq!(banks, [0, 1, 255, 2, 255, 255]);
                assert_eq!(fills, [255, 255, 7, 255, 255, 255]);
            }
            _ => unreachable!(),
        }
    }

    #[test]
    fn renderer_applies_calls_renders_and_reports() {
        let (mut r, mut ends) = Renderer::new(48_000.0);
        for u in [unit::P16, unit::SQ, unit::NV] {
            ends_call(&mut ends, "set_param", &[u as f64, param::MUTE as f64, 1.0]);
        }
        for s in [0.0, 4.0, 8.0, 12.0] {
            ends_call(&mut ends, "set_drum_step", &[unit::V9 as f64, 0.0, 0.0, s, 1.0]);
        }
        ends_call(&mut ends, "start", &[]);
        // one second of stereo, in awkward callback sizes
        let mut out = vec![0.0f32; 2 * 48_000];
        for chunk in out.chunks_mut(2 * 441) {
            r.render_interleaved(chunk, 2);
        }
        assert!(out.iter().all(|x| x.is_finite() && x.abs() <= 1.0));
        let peak = out.iter().fold(0f32, |m, x| m.max(x.abs()));
        assert!(peak > 0.1, "kicks should be audible, peak {peak}");
        let mut steps = vec![];
        let mut meters = 0;
        while let Ok(s) = ends.status.pop() {
            match s {
                Status::Step { n, pb, .. } => {
                    steps.push(n);
                    assert_eq!(pb & 0xff00, 0, "Vector-9 plays bank A");
                }
                Status::Meters(_) => meters += 1,
            }
        }
        // 120 BPM: a 16th every 125 ms, so 8 steps in a second
        assert_eq!(&steps[..8], &[0, 1, 2, 3, 4, 5, 6, 7]);
        assert!((28..=31).contains(&meters), "about 30 meter reports a second, got {meters}");
        assert!((r.time() - 1.0).abs() < 1e-9);

        ends_call(&mut ends, "stop", &[]);
        let mut tail = vec![0.0f32; 2 * 128];
        r.render_interleaved(&mut tail, 2);
        let last_step = std::iter::from_fn(|| ends.status.pop().ok())
            .filter_map(|s| if let Status::Step { n, .. } = s { Some(n) } else { None })
            .last();
        assert_eq!(last_step, Some(-1));
    }

    #[test]
    fn schedule_messages_parse_and_play_on_time() {
        assert_eq!(Msg::parse("schedule", &[4.0, 5.0, 2.0]), Some(Msg::At(4.0, Call::SetMode(2))));
        assert_eq!(Msg::parse("schedule", &[4.0, 99.0]), None);
        assert_eq!(Msg::parse("schedule", &[4.0]), None);
        let (mut r, mut ends) = Renderer::new(48_000.0);
        ends_call(&mut ends, "start", &[]);
        // set_mode(1) = Song mode, scheduled for step 2
        ends_call(&mut ends, "schedule", &[2.0, 5.0, 1.0]);
        let mut out = vec![0.0f32; 2 * 6000]; // one step at 120 BPM
        r.render_interleaved(&mut out, 2);
        assert_eq!(r.engine.scheduled(), 1);
        let mut out = vec![0.0f32; 2 * 7000];
        r.render_interleaved(&mut out, 2);
        assert_eq!(r.engine.scheduled(), 0, "applied once step 2 was reached");
    }

    #[test]
    fn extra_channels_are_silent_and_mono_gets_the_mix() {
        let (mut r, mut ends) = Renderer::new(48_000.0);
        ends_call(&mut ends, "drum_trigger", &[unit::V9 as f64, 0.0, 1.0]);
        let mut four = vec![0.0f32; 4 * 2048];
        r.render_interleaved(&mut four, 4);
        assert!(four.chunks(4).any(|f| f[0] != 0.0));
        assert!(four.chunks(4).all(|f| f[2] == 0.0 && f[3] == 0.0));
        let mut mono = vec![0.0f32; 512];
        r.render_interleaved(&mut mono, 1);
        assert!(mono.iter().any(|x| *x != 0.0));
    }
}
