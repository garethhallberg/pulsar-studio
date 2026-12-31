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

use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::thread;
use std::time::Duration;

pub use calls::Call;
pub use pulsar_engine::player::MAX_FRAMES;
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
#[derive(Debug, PartialEq)]
pub enum Msg {
    Now(Call),
    At(f64, Call),
    Take(Vec<(f64, Call)>),
    /// Install the opening settings, start and queue every move in one block. The moves
    /// start again every so many steps, so a take repeats with its song. 0 plays them once.
    Performance(Vec<Call>, Vec<(f64, Call)>, Option<usize>, f64),
    Sample(usize, Vec<i16>),
}

impl Msg {
    /// Parse a message from a UI call. `schedule` carries a position, a call
    /// number (see `calls::NAMES`) and that call's arguments; every other
    /// name is a call to apply now.
    pub fn parse(name: &str, a: &[f64]) -> Option<Msg> {
        if name == "take" {
            let mut events = Vec::new();
            let mut rest = a;
            while !rest.is_empty() {
                let [at, id, len, args @ ..] = rest else { return None };
                if !at.is_finite() || *at < 0. || !id.is_finite() || *id < 0. || !(0.0..=64.0).contains(len) {
                    return None;
                }
                let row = args.get(..*len as usize)?;
                if let Some(c) = Call::from_id(*id as u32, row) {
                    events.push((*at, c));
                }
                rest = &args[row.len()..];
            }
            events.sort_by(|a, b| a.0.total_cmp(&b.0));
            return Some(Msg::Take(events));
        }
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
    OutputChanged,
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
    position: Arc<AtomicU64>,
    engine: Box<Engine>,
    take: Vec<(f64, Call)>,
    next: usize,
    /// The steps between repeats of the take (0 for none), and where the current one began.
    period: f64,
    lap: f64,
    samples: [Vec<i16>; 2],
    retired: rtrb::Producer<Msg>,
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
    position: Arc<AtomicU64>,
    pub calls: rtrb::Producer<Msg>,
    pub status: rtrb::Consumer<Status>,
    retired: rtrb::Consumer<Msg>,
}

impl Ends {
    pub fn position(&self) -> f64 {
        f64::from_bits(self.position.load(Ordering::Relaxed))
    }

    pub fn reclaim(&mut self) {
        while self.retired.pop().is_ok() {}
    }
}

impl Renderer {
    pub fn new(sample_rate: f32) -> (Renderer, Ends) {
        let (retired, reclaim) = rtrb::RingBuffer::new(64);
        let (call_tx, call_rx) = rtrb::RingBuffer::new(CALL_QUEUE);
        let (status_tx, status_rx) = rtrb::RingBuffer::new(STATUS_QUEUE);
        let mut engine = new_engine();
        engine.prepare(sample_rate);
        let position = Arc::new(AtomicU64::new(0));
        let r = Renderer {
            position: position.clone(),
            engine,
            take: Vec::new(), next: 0, period: 0., lap: 0., retired,
            samples: Default::default(),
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
        (r, Ends { position, calls: call_tx, status: status_rx, retired: reclaim })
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
        // One producer. Reserve room for an old take or sample before popping a
        // replacement, so no vector is ever freed in the audio callback.
        while !self.retired.is_full() {
            let Ok(m) = self.calls.pop() else { break };
            match m {
                Msg::Now(c) => {
                    if matches!(c, Call::Start | Call::Stop) {
                        self.next = self.take.len();
                        self.period = 0.;
                    }
                    c.apply(&mut self.engine);
                }
                Msg::Performance(initial, events, entry, period) => {
                    if entry.is_some() { self.engine.stop(); }
                    for call in &initial { call.apply(&mut self.engine); }
                    if let Some(i) = entry {
                        self.engine.start_order(i);
                        self.last_step = -2;
                    } else {
                        self.engine.start();
                    }
                    let old = std::mem::replace(&mut self.take, events);
                    let _ = self.retired.push(Msg::Performance(initial, old, None, 0.));
                    // Starting partway through leaves out what came before.
                    let from = self.engine.position();
                    self.next = if entry.is_some() { self.take.partition_point(|m| m.0 < from) } else { 0 };
                    self.period = period;
                    self.lap = 0.;
                }
                Msg::Take(events) => {
                    let old = std::mem::replace(&mut self.take, events);
                    let _ = self.retired.push(Msg::Take(old));
                    self.next = 0;
                    self.period = 0.;
                    self.lap = 0.;
                }
                Msg::Sample(slot, mut pcm) => {
                    if let Some(old) = self.samples.get_mut(slot) {
                        std::mem::swap(old, &mut pcm);
                        self.engine.sample_changed(slot);
                    }
                    let _ = self.retired.push(Msg::Sample(slot, pcm));
                }
                Msg::At(at, c) => {
                    self.engine.schedule(at, c);
                }
            }
        }
        let horizon = self.engine.position() + 32.;
        while self.engine.scheduled() < pulsar_engine::timed::CAPACITY {
            if self.next == self.take.len() {
                // A repeat is at least a bar, so this can't spin.
                if self.period < 16. || self.take.is_empty() || self.lap + self.period >= horizon { break; }
                self.next = 0;
                self.lap += self.period;
            }
            let (at, call) = self.take[self.next];
            let at = at + self.lap;
            if at >= horizon { break; }
            self.engine.schedule(at, call);
            self.next += 1;
        }
        // Render one frame at a time across a step boundary would be exact,
        // but steps are reported per block, as in the browser (128 frames is
        // under 3 ms).
        let at = self.frames as f64 / self.sample_rate as f64;
        let pos = self.engine.position();
        self.engine.process_with_samples(&mut self.left[..n], &mut self.right[..n], [&self.samples[0], &self.samples[1]]);
        self.frames += n as u64;
        // Stamp incoming moves at audio-block resolution, independently of
        // the much slower UI step notifications.
        let position = if self.engine.is_playing() { self.engine.position() } else { 0. };
        self.position.store(position.to_bits(), Ordering::Relaxed);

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
#[derive(Clone, Debug, PartialEq)]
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
    position: Arc<AtomicU64>,
    calls: Mutex<rtrb::Producer<Msg>>,
    running: Arc<AtomicBool>,
    stop_audio: Option<mpsc::Sender<()>>,
    info: Arc<Mutex<OutputInfo>>,
}

impl Native {
    pub fn start(on_status: impl FnMut(Status) + Send + 'static) -> Result<Native, String> {
        // cpal's stream can't move between threads on every platform, so it
        // is built and kept on a thread of its own until shutdown.
        let (ready_tx, ready_rx) = mpsc::channel::<Result<(Arc<Mutex<OutputInfo>>, Ends), String>>();
        let (stop_tx, stop_rx) = mpsc::channel::<()>();
        thread::Builder::new()
            .name("pulsar-audio".into())
            .spawn(move || {
                let failed = Arc::new(AtomicBool::new(false));
                let (give_back, returned) = mpsc::channel();
                let mut current = match open_output(None, give_back.clone(), failed.clone()) {
                    Ok((stream, info, Some(ends))) => {
                        let shared = Arc::new(Mutex::new(info));
                        let _ = ready_tx.send(Ok((shared.clone(), ends)));
                        (Some(stream), shared)
                    }
                    Err(e) => { let _ = ready_tx.send(Err(e)); return; }
                    _ => unreachable!(),
                };
                let interval = Duration::from_millis(750);
                while let Err(mpsc::RecvTimeoutError::Timeout) = stop_rx.recv_timeout(interval) {
                    if current.0.is_some() && !failed.swap(false, Ordering::Relaxed)
                        && same_output(&current.1.lock().unwrap()) {
                        continue;
                    }
                    // The stream owns the renderer exclusively. Closing it
                    // hands back the song, queues and transport for reuse.
                    drop(current.0.take());
                    let renderer = loop {
                        match returned.recv_timeout(interval) {
                            Ok(r) => break r,
                            Err(_) if stop_rx.try_recv() == Err(mpsc::TryRecvError::Empty) => continue,
                            _ => return,
                        }
                    };
                    if let Ok((stream, info, _)) = open_output(Some(renderer), give_back.clone(), failed.clone()) {
                        *current.1.lock().unwrap() = info;
                        current.0 = Some(stream);
                    }
                }
            })
            .map_err(|e| e.to_string())?;
        let (info, ends) = ready_rx.recv().map_err(|e| e.to_string())??;

        let running = Arc::new(AtomicBool::new(true));
        let alive = running.clone();
        let output = info.clone();
        let mut retired = ends.retired;
        let mut status = ends.status;
        let mut on_status = on_status;
        thread::Builder::new()
            .name("pulsar-status".into())
            .spawn(move || {
                let mut seen = output.lock().unwrap().clone();
                while alive.load(Ordering::Relaxed) {
                    let changed = {
                        let latest = output.lock().unwrap();
                        if *latest == seen { false } else { seen = latest.clone(); true }
                    };
                    if changed { on_status(Status::OutputChanged); }
                    while retired.pop().is_ok() {}
                    while let Ok(s) = status.pop() {
                        on_status(s);
                    }
                    thread::sleep(Duration::from_millis(3));
                }
            })
            .map_err(|e| e.to_string())?;

        Ok(Native { position: ends.position, calls: Mutex::new(ends.calls), running, stop_audio: Some(stop_tx), info })
    }

    pub fn position(&self) -> f64 {
        f64::from_bits(self.position.load(Ordering::Relaxed))
    }

    pub fn performance(&self, initial: Vec<Call>, events: Vec<(f64, Call)>, entry: Option<usize>, period: f64) -> bool {
        self.calls.lock().is_ok_and(|mut q| q.push(Msg::Performance(initial, events, entry, period)).is_ok())
    }

    pub fn info(&self) -> OutputInfo {
        self.info.lock().unwrap().clone()
    }

    /// Queue one call by name. Unknown calls are an error; a full queue drops
    /// the call and says so.
    pub fn call(&self, name: &str, args: &[f64]) -> Result<(), String> {
        let c = Msg::parse(name, args).ok_or_else(|| format!("unknown or malformed call: {name}"))?;
        self.calls.lock().map_err(|_| "call queue poisoned".to_string())?.push(c).map_err(|_| "call queue full".to_string())
    }

    pub fn sample(&self, slot: usize, pcm: Vec<i16>) -> Result<(), String> {
        if slot >= 2 || pcm.len() > MAX_FRAMES {
            return Err("Invalid sample".into());
        }
        self.calls.lock().map_err(|_| "call queue poisoned".to_string())?
            .push(Msg::Sample(slot, pcm)).map_err(|_| "call queue full".to_string())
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

fn same_output(info: &OutputInfo) -> bool {
    use cpal::traits::{DeviceTrait, HostTrait};
    let Some(device) = cpal::default_host().default_output_device() else { return false };
    device.id().map_or(info.device == "default output", |id| id.to_string() == info.device)
        && device.default_output_config().is_ok_and(|c| c.sample_rate() == info.sample_rate && c.channels() == info.channels)
}

/// Whether an error means the stream has to be opened again. A late buffer doesn't: the
/// stream carries on, and reopening it causes a gap and often another late buffer. After a
/// change of device the stream moves by itself, and `same_output` checks its format.
fn stream_is_lost(error: cpal::ErrorKind) -> bool {
    !matches!(error, cpal::ErrorKind::Xrun | cpal::ErrorKind::RealtimeDenied | cpal::ErrorKind::DeviceChanged)
}

// The channel is used only on stream destruction, never when rendering.
struct Lease {
    renderer: Option<Renderer>,
    back: mpsc::Sender<Renderer>,
}

impl Drop for Lease {
    fn drop(&mut self) {
        if let Some(r) = self.renderer.take() {
            let _ = self.back.send(r);
        }
    }
}

impl Lease {
    fn render(&mut self, data: &mut [f32], channels: usize) {
        self.renderer.as_mut().unwrap().render_interleaved(data, channels);
    }
}

fn open_output(renderer: Option<Renderer>, back: mpsc::Sender<Renderer>, failed: Arc<AtomicBool>)
    -> Result<(cpal::Stream, OutputInfo, Option<Ends>), String> {
    use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
    use cpal::{BufferSize, SampleFormat, SupportedBufferSize};

    let mut lease = Lease { renderer, back };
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
    let rate = config.sample_rate as f32;
    let ends = if let Some(r) = lease.renderer.as_mut() {
        if rate != r.sample_rate {
            r.frames = (r.time() * rate as f64) as u64;
            r.sample_rate = rate;
            r.meter_every = (rate / METER_RATE) as u64;
            r.engine.prepare(rate);
        }
        None
    } else {
        let (renderer, ends) = Renderer::new(rate);
        lease.renderer = Some(renderer);
        Some(ends)
    };
    let stream = device
        .build_output_stream(
            config,
            move |data: &mut [f32], _: &cpal::OutputCallbackInfo| lease.render(data, channels),
            move |e| if stream_is_lost(e.kind()) { failed.store(true, Ordering::Relaxed) },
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
    fn bar_triggers_one_shot_and_replacing_audio_retires_the_buffer() {
        let (mut r, mut ends) = Renderer::new(48000.);
        let pcm: Vec<i16> = (0..2400).map(|i| if i % 100 < 50 { 16000 } else { -16000 }).collect();
        ends.calls.push(Msg::Sample(0, pcm.clone())).unwrap();
        ends_call(&mut ends, "set_param", &[5., 92., 72.]);
        ends_call(&mut ends, "set_param", &[5., 356., 43.]);
        ends_call(&mut ends, "start", &[]);
        let mut out = vec![0.; 110000];
        r.render_interleaved(&mut out, 1);
        let peak = |x: &[f32]| x.iter().fold(0f32, |m,v| m.max(v.abs()));
        assert!(peak(&out[..4800]) > 0.01);
        assert!(peak(&out[20000..95000]) < 0.001);
        assert!(peak(&out[96000..101000]) > 0.01);
        ends.calls.push(Msg::Sample(0, vec![])).unwrap();
        r.block(128);
        assert_eq!(ends.retired.pop().unwrap(), Msg::Sample(0, vec![]));
        assert_eq!(ends.retired.pop().unwrap(), Msg::Sample(0, pcm));
        r.render_interleaved(&mut out, 1);
        assert!(peak(&out[40000..]) < 0.001);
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
                Status::OutputChanged => unreachable!(),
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
    fn only_a_lost_device_reopens_the_stream() {
        use cpal::ErrorKind;
        assert!(!stream_is_lost(ErrorKind::Xrun), "a late buffer restarted the audio");
        assert!(!stream_is_lost(ErrorKind::RealtimeDenied) && !stream_is_lost(ErrorKind::DeviceChanged));
        assert!(stream_is_lost(ErrorKind::DeviceNotAvailable) && stream_is_lost(ErrorKind::StreamInvalidated));
    }

    #[test]
    fn native_take_survives_stream_handoff_without_ui_refills() {
        let (renderer, mut ends) = Renderer::new(44100.);
        ends_call(&mut ends, "start", &[]);
        ends_call(&mut ends, "take", &[36., 0., 3., 255., 0., 87.]);
        let (back, rx) = mpsc::channel();
        let mut lease = Lease { renderer: Some(renderer), back };
        lease.render(&mut [0.; 256], 2);
        drop(lease);
        let mut r = rx.recv().unwrap();
        assert_ne!(r.engine.tempo(), 87.);
        while r.engine.position() < 37. { r.block(BLOCK); }
        assert_eq!(r.engine.tempo(), 87.);
        ends_call(&mut ends, "stop", &[]);
        ends_call(&mut ends, "start", &[]);
        r.block(BLOCK);
        assert_eq!(r.engine.scheduled(), 0);
    }

    #[test]
    fn a_take_repeats_with_its_song() {
        let (mut r, mut ends) = Renderer::new(48_000.0);
        let tempo = |bpm: f32| Call::SetParam { unit: unit::GLOBAL, id: pulsar_engine::param::TEMPO, value: bpm };
        let mut play = |r: &mut Renderer, entry, period| {
            let moves = vec![(0., tempo(120.)), (20., tempo(90.)), (30., tempo(100.))];
            ends.calls.push(Msg::Performance(vec![tempo(120.)], moves, entry, period)).unwrap();
            r.block(BLOCK);
        };
        let at = |r: &mut Renderer, step: f64| {
            while r.engine.position() < step { r.block(BLOCK); }
            r.engine.tempo()
        };
        play(&mut r, None, 32.);
        for lap in 0..4 {
            let start = lap as f64 * 32.;
            assert_eq!([10., 21., 31.].map(|s| at(&mut r, start + s)), [120., 90., 100.], "lap {lap}");
        }
        // Without a song it plays once.
        play(&mut r, None, 0.);
        assert_eq!([10., 21., 31., 42.].map(|s| at(&mut r, s)), [120., 90., 100., 100.]);
        // Starting at bar 2 skips what came before, and the next time round is complete.
        r.engine.set_section(0, 1, 0., [0; 6], [255; 6], 0, 0);
        r.engine.set_song_entry(0, 0);
        r.engine.set_song_entry(1, 0);
        r.engine.set_song_length(2);
        r.engine.set_mode(1);
        play(&mut r, Some(1), 32.);
        assert!((16. ..17.).contains(&r.engine.position()));
        assert_eq!([18., 21., 31., 42., 53.].map(|s| at(&mut r, s)), [120., 90., 100., 120., 90.]);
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
