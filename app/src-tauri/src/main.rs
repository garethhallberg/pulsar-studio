//! Pulsar Studio for the Mac.
//!
//! The window shows the same studio UI as the browser (web/studio). Here the
//! engine runs natively on Core Audio (`pulsar-native`) instead of in an
//! AudioWorklet: `engine.js` sees `window.__TAURI__` and sends its calls to
//! the `engine_calls` command, and listens for `pulsar://status` events.

// No console window on Windows release builds (harmless on the Mac).
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use pulsar_native::{Native, Status};
use serde::Serialize;
use tauri::{Emitter, Manager, State};

/// The running engine, or why it couldn't start.
struct Audio(Result<Native, String>);

#[derive(Serialize, Clone)]
#[serde(tag = "t")]
enum StatusEvent {
    #[serde(rename = "step")]
    Step { n: i64, pb: u32, sp: i32, q: i32, bpm: f32, at: f64 },
    #[serde(rename = "meters")]
    Meters { m: Vec<f32> },
}

impl From<Status> for StatusEvent {
    fn from(s: Status) -> Self {
        match s {
            Status::Step { n, pb, sp, q, bpm, at } => StatusEvent::Step { n, pb, sp, q, bpm, at },
            Status::Meters(m) => StatusEvent::Meters { m: m.to_vec() },
        }
    }
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct EngineInfo {
    device: String,
    sample_rate: u32,
    channels: u16,
    buffer_frames: Option<u32>,
}

/// Where the audio is going, or the error that stopped it starting.
#[tauri::command]
fn engine_info(audio: State<Audio>) -> Result<EngineInfo, String> {
    let n = audio.0.as_ref().map_err(|e| e.clone())?;
    Ok(EngineInfo {
        device: n.info.device.clone(),
        sample_rate: n.info.sample_rate,
        channels: n.info.channels,
        buffer_frames: n.info.buffer_frames,
    })
}

/// A batch of engine calls, `[name, [args…]]` each, applied in order.
/// Returns how many were rejected (unknown name, bad arguments, full queue).
#[tauri::command]
fn engine_calls(audio: State<Audio>, batch: Vec<(String, Vec<f64>)>) -> Result<usize, String> {
    let n = audio.0.as_ref().map_err(|e| e.clone())?;
    Ok(n.call_many(batch.iter().map(|(f, a)| (f.as_str(), a.as_slice()))))
}

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            let handle = app.handle().clone();
            let audio = Native::start(move |s| {
                let _ = handle.emit("pulsar://status", StatusEvent::from(s));
            });
            if let Err(e) = &audio {
                eprintln!("Pulsar: audio output failed to start: {e}");
            }
            app.manage(Audio(audio));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![engine_info, engine_calls])
        .run(tauri::generate_context!())
        .expect("error while running Pulsar Studio");
}
