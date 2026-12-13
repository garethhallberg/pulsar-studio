//! Pulsar Studio for the Mac.
//!
//! The window shows the same studio UI as the browser (web/studio). Here the
//! engine runs natively on Core Audio (`pulsar-native`) instead of in an
//! AudioWorklet: `engine.js` sees `window.__TAURI__` and sends its calls to
//! the `engine_calls` command, and listens for `pulsar://status` events.
//!
//! The app also owns the Mac parts: the menu bar, song files in
//! `~/Music/Pulsar`, Open Recent, and asking before unsaved work is lost.
//! Menu choices are sent to the UI as `pulsar://menu` events; the UI decides
//! what they mean and calls back into the `song_*` commands for files.

// No console window on Windows release builds (harmless on the Mac).
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::fs;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

use pulsar_native::{Native, Status};
use serde::Serialize;
use tauri::menu::{AboutMetadata, Menu, MenuBuilder, MenuItemBuilder, SubmenuBuilder};
use tauri::{AppHandle, Emitter, Manager, State, WindowEvent, Wry};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons, MessageDialogKind, MessageDialogResult};

const RECENT_MAX: usize = 10;
const EXT: &str = ".pulsar.json";

/// The running engine, or why it couldn't start.
struct Audio(Result<Native, String>);

/// Recently opened or saved songs, newest first.
struct Recent(Mutex<Vec<PathBuf>>);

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

#[derive(Serialize, Clone)]
struct MenuEvent {
    id: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    path: Option<String>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct EngineInfo {
    device: String,
    sample_rate: u32,
    channels: u16,
    buffer_frames: Option<u32>,
}

/// A song file as the UI sees it.
#[derive(Serialize)]
struct SongDoc {
    path: String,
    name: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    text: Option<String>,
}

// ---- engine ----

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

// ---- song files ----

/// `~/Music/Pulsar`, created if needed.
fn songs_dir(app: &AppHandle) -> PathBuf {
    let dir = app
        .path()
        .audio_dir()
        .or_else(|_| app.path().home_dir().map(|h| h.join("Music")))
        .unwrap_or_else(|_| PathBuf::from("."))
        .join("Pulsar");
    let _ = fs::create_dir_all(&dir);
    dir
}

/// "Acid jam" from ".../Acid jam.pulsar.json".
fn song_name(path: &Path) -> String {
    let file = path.file_name().and_then(|f| f.to_str()).unwrap_or("Untitled");
    file.strip_suffix(EXT).or_else(|| file.strip_suffix(".json")).unwrap_or(file).to_string()
}

fn with_ext(mut path: PathBuf) -> PathBuf {
    let name = path.file_name().and_then(|f| f.to_str()).unwrap_or("").to_string();
    if !name.ends_with(".json") {
        path.set_file_name(format!("{name}{EXT}"));
    }
    path
}

fn read_song(path: &Path) -> Result<SongDoc, String> {
    let text = fs::read_to_string(path).map_err(|e| format!("Couldn't open {}: {e}", path.display()))?;
    Ok(SongDoc { path: path.display().to_string(), name: song_name(path), text: Some(text) })
}

/// Write next to the target and rename over it, so a failed save never
/// leaves half a song behind.
fn write_song(path: &Path, text: &str) -> Result<(), String> {
    let tmp = path.with_extension("json.saving");
    fs::write(&tmp, text).map_err(|e| format!("Couldn't save {}: {e}", path.display()))?;
    fs::rename(&tmp, path).map_err(|e| {
        let _ = fs::remove_file(&tmp);
        format!("Couldn't save {}: {e}", path.display())
    })
}

fn recent_file(app: &AppHandle) -> Option<PathBuf> {
    app.path().app_config_dir().ok().map(|d| d.join("recent.json"))
}

fn load_recent(app: &AppHandle) -> Vec<PathBuf> {
    let Some(f) = recent_file(app) else { return vec![] };
    let list: Vec<String> = fs::read_to_string(f).ok().and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default();
    list.into_iter().map(PathBuf::from).filter(|p| p.exists()).take(RECENT_MAX).collect()
}

/// Put `path` at the top of Open Recent, save the list and rebuild the menu.
fn remember(app: &AppHandle, path: &Path) {
    let list = {
        let recent = app.state::<Recent>();
        let mut r = recent.0.lock().unwrap();
        r.retain(|p| p != path);
        r.insert(0, path.to_path_buf());
        r.truncate(RECENT_MAX);
        r.clone()
    };
    save_recent(app, &list);
}

fn save_recent(app: &AppHandle, list: &[PathBuf]) {
    if let Some(f) = recent_file(app) {
        if let Some(d) = f.parent() {
            let _ = fs::create_dir_all(d);
        }
        let names: Vec<String> = list.iter().map(|p| p.display().to_string()).collect();
        let _ = fs::write(f, serde_json::to_string_pretty(&names).unwrap_or_default());
    }
    if let Ok(menu) = build_menu(app, list) {
        let _ = app.set_menu(menu);
    }
}

/// Choose a song with the Open panel and read it. `None` if cancelled.
#[tauri::command]
async fn song_open(app: AppHandle) -> Result<Option<SongDoc>, String> {
    let dir = songs_dir(&app);
    let a = app.clone();
    let picked = tauri::async_runtime::spawn_blocking(move || {
        a.dialog().file().set_title("Open Song").set_directory(dir).add_filter("Pulsar song", &["json"]).blocking_pick_file()
    })
    .await
    .map_err(|e| e.to_string())?;
    let Some(fp) = picked else { return Ok(None) };
    let path = fp.into_path().map_err(|e| e.to_string())?;
    let doc = read_song(&path)?;
    remember(&app, &path);
    Ok(Some(doc))
}

/// Read a song by path (Open Recent).
#[tauri::command]
fn song_open_path(app: AppHandle, path: String) -> Result<SongDoc, String> {
    let p = PathBuf::from(&path);
    let doc = read_song(&p)?;
    remember(&app, &p);
    Ok(doc)
}

/// Save over an existing song file.
#[tauri::command]
fn song_save(app: AppHandle, path: String, text: String) -> Result<SongDoc, String> {
    let p = PathBuf::from(&path);
    write_song(&p, &text)?;
    remember(&app, &p);
    Ok(SongDoc { name: song_name(&p), path, text: None })
}

/// Choose where to save with the Save panel, then save. `None` if cancelled.
#[tauri::command]
async fn song_save_as(app: AppHandle, name: String, text: String) -> Result<Option<SongDoc>, String> {
    let dir = songs_dir(&app);
    let a = app.clone();
    let file = format!("{}{EXT}", if name.trim().is_empty() { "Untitled" } else { name.trim() });
    let picked = tauri::async_runtime::spawn_blocking(move || {
        a.dialog().file().set_title("Save Song").set_directory(dir).set_file_name(file).add_filter("Pulsar song", &["json"]).blocking_save_file()
    })
    .await
    .map_err(|e| e.to_string())?;
    let Some(fp) = picked else { return Ok(None) };
    let path = with_ext(fp.into_path().map_err(|e| e.to_string())?);
    write_song(&path, &text)?;
    remember(&app, &path);
    Ok(Some(SongDoc { path: path.display().to_string(), name: song_name(&path), text: None }))
}

/// Ask what to do with unsaved changes: "save", "discard" or "cancel".
#[tauri::command]
async fn ask_unsaved(app: AppHandle, name: String) -> Result<String, String> {
    let r = tauri::async_runtime::spawn_blocking(move || {
        app.dialog()
            .message("Your changes will be lost if you don't save them.")
            .title(format!("Save changes to “{name}”?"))
            .kind(MessageDialogKind::Warning)
            .buttons(MessageDialogButtons::YesNoCancelCustom("Save".into(), "Don't Save".into(), "Cancel".into()))
            .blocking_show_with_result()
    })
    .await
    .map_err(|e| e.to_string())?;
    Ok(match r {
        MessageDialogResult::Yes => "save",
        MessageDialogResult::No => "discard",
        MessageDialogResult::Custom(s) if s == "Save" => "save",
        MessageDialogResult::Custom(s) if s == "Don't Save" => "discard",
        _ => "cancel",
    }
    .into())
}

/// Show an error the UI couldn't handle (e.g. a file that isn't a song).
#[tauri::command]
async fn show_error(app: AppHandle, title: String, message: String) {
    let _ = tauri::async_runtime::spawn_blocking(move || {
        app.dialog().message(message).title(title).kind(MessageDialogKind::Error).blocking_show();
    })
    .await;
}

/// Window title: "Acid jam — Edited".
#[tauri::command]
fn set_doc(app: AppHandle, name: String, edited: bool) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.set_title(&if edited { format!("{name} — Edited") } else { name });
    }
}

/// Close for real, after the UI has dealt with unsaved changes.
#[tauri::command]
fn close_app(app: AppHandle) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.destroy();
    }
    app.exit(0);
}

// ---- menu ----

fn build_menu(app: &AppHandle, recent: &[PathBuf]) -> tauri::Result<Menu<Wry>> {
    let item = |id: &str, text: &str, key: Option<&str>| {
        let b = MenuItemBuilder::with_id(id, text);
        match key {
            Some(k) => b.accelerator(k).build(app),
            None => b.build(app),
        }
    };

    let about = AboutMetadata {
        name: Some("Pulsar Studio".into()),
        version: Some(env!("CARGO_PKG_VERSION").into()),
        comments: Some("A studio of analogue-style boxes on one clock.".into()),
        ..Default::default()
    };
    let app_menu = SubmenuBuilder::new(app, "Pulsar Studio")
        .about(Some(about))
        .separator()
        .services()
        .separator()
        .hide()
        .hide_others()
        .show_all()
        .separator()
        .item(&item("quit", "Quit Pulsar Studio", Some("CmdOrCtrl+Q"))?)
        .build()?;

    let mut recent_menu = SubmenuBuilder::new(app, "Open Recent");
    for (i, p) in recent.iter().enumerate() {
        recent_menu = recent_menu.item(&item(&format!("recent:{i}"), &song_name(p), None)?);
    }
    if !recent.is_empty() {
        recent_menu = recent_menu.separator();
    }
    let clear = MenuItemBuilder::with_id("recent-clear", "Clear Menu").enabled(!recent.is_empty()).build(app)?;
    let recent_menu = recent_menu.item(&clear).build()?;

    let file = SubmenuBuilder::new(app, "File")
        .item(&item("new", "New Song", Some("CmdOrCtrl+N"))?)
        .item(&item("open", "Open…", Some("CmdOrCtrl+O"))?)
        .item(&recent_menu)
        .separator()
        .item(&item("close", "Close", Some("CmdOrCtrl+W"))?)
        .item(&item("save", "Save", Some("CmdOrCtrl+S"))?)
        .item(&item("save-as", "Save As…", Some("CmdOrCtrl+Shift+S"))?)
        .separator()
        .item(&item("songs-folder", "Show Songs Folder", None)?)
        .build()?;

    let edit = SubmenuBuilder::new(app, "Edit").undo().redo().separator().cut().copy().paste().select_all().build()?;

    let transport = SubmenuBuilder::new(app, "Transport")
        .item(&item("play", "Start / Stop  (Space)", None)?)
        .build()?;

    let view = SubmenuBuilder::new(app, "View")
        .item(&item("view:rack", "Rack", Some("CmdOrCtrl+1"))?)
        .item(&item("view:mixer", "Mixer", Some("CmdOrCtrl+2"))?)
        .item(&item("view:song", "Song", Some("CmdOrCtrl+3"))?)
        .separator()
        .fullscreen()
        .build()?;

    let window = SubmenuBuilder::new(app, "Window").minimize().build()?;

    MenuBuilder::new(app).items(&[&app_menu, &file, &edit, &transport, &view, &window]).build()
}

fn on_menu(app: &AppHandle, id: &str) {
    let send = |id: &str, path: Option<String>| {
        let _ = app.emit("pulsar://menu", MenuEvent { id: id.into(), path });
    };
    match id {
        "recent-clear" => {
            app.state::<Recent>().0.lock().unwrap().clear();
            save_recent(app, &[]);
        }
        "songs-folder" => {
            let _ = std::process::Command::new("open").arg(songs_dir(app)).spawn();
        }
        _ if id.starts_with("recent:") => {
            let i: usize = id[7..].parse().unwrap_or(usize::MAX);
            let path = app.state::<Recent>().0.lock().unwrap().get(i).cloned();
            if let Some(p) = path {
                send("open-path", Some(p.display().to_string()));
            }
        }
        // "quit" and "close" go to the UI first, to deal with unsaved work.
        _ => send(id, None),
    }
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .setup(|app| {
            let handle = app.handle().clone();
            let audio = Native::start(move |s| {
                let _ = handle.emit("pulsar://status", StatusEvent::from(s));
            });
            if let Err(e) = &audio {
                eprintln!("Pulsar: audio output failed to start: {e}");
            }
            app.manage(Audio(audio));

            let recent = load_recent(app.handle());
            app.set_menu(build_menu(app.handle(), &recent)?)?;
            app.manage(Recent(Mutex::new(recent)));
            songs_dir(app.handle());

            // Closing the window asks the UI first (unsaved changes).
            if let Some(w) = app.get_webview_window("main") {
                let h = app.handle().clone();
                w.on_window_event(move |e| {
                    if let WindowEvent::CloseRequested { api, .. } = e {
                        api.prevent_close();
                        let _ = h.emit("pulsar://menu", MenuEvent { id: "close".into(), path: None });
                    }
                });
            }
            Ok(())
        })
        .on_menu_event(|app, e| on_menu(app, e.id().as_ref()))
        .invoke_handler(tauri::generate_handler![
            engine_info,
            engine_calls,
            song_open,
            song_open_path,
            song_save,
            song_save_as,
            ask_unsaved,
            show_error,
            set_doc,
            close_app,
        ])
        .run(tauri::generate_context!())
        .expect("error while running Pulsar Studio");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_and_extensions() {
        assert_eq!(song_name(Path::new("/m/Acid jam.pulsar.json")), "Acid jam");
        assert_eq!(song_name(Path::new("/m/old.json")), "old");
        assert_eq!(with_ext(PathBuf::from("/m/Acid jam")), PathBuf::from("/m/Acid jam.pulsar.json"));
        assert_eq!(with_ext(PathBuf::from("/m/a.pulsar.json")), PathBuf::from("/m/a.pulsar.json"));
    }

    #[test]
    fn saving_is_atomic_and_round_trips() {
        let dir = std::env::temp_dir().join(format!("pulsar-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let p = dir.join("t.pulsar.json");
        write_song(&p, "{\"a\":1}").unwrap();
        write_song(&p, "{\"a\":2}").unwrap();
        let d = read_song(&p).unwrap();
        assert_eq!(d.text.as_deref(), Some("{\"a\":2}"));
        assert_eq!(d.name, "t");
        assert!(!p.with_extension("json.saving").exists());
        fs::remove_dir_all(&dir).unwrap();
    }
}
