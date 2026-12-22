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
//!
//! The file commands only touch files the user chose: in an Open, Save or
//! Export panel this session, or from Open Recent. A song file is data from
//! anywhere, so the page is never trusted to name a path itself.

// No console window on Windows release builds (harmless on the Mac).
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;

use pulsar_native::{mixdown, Call, Native, Status};
use serde::{Deserialize, Serialize};
use tauri::menu::{AboutMetadata, Menu, MenuBuilder, MenuItemBuilder, SubmenuBuilder};
use tauri::{AppHandle, Emitter, Manager, RunEvent, State, WindowEvent, Wry};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons, MessageDialogKind, MessageDialogResult};

const RECENT_MAX: usize = 10;
const EXT: &str = ".pulsar.json";

/// The running engine, or why it couldn't start.
struct Audio(Result<Native, String>);

/// Recently opened or saved songs, newest first.
struct Recent(Mutex<Vec<PathBuf>>);

/// Files the user picked in a panel this session (songs and exports).
#[derive(Default)]
struct Picked(Mutex<HashSet<PathBuf>>);

/// Set once the UI has dealt with unsaved work, so quitting can go ahead.
#[derive(Default)]
struct Closing(AtomicBool);

/// What `song_save` answers for a path the user hasn't chosen; the UI then
/// asks with the Save panel instead.
const NEEDS_SAVE_AS: &str = "needs-save-as";

fn pick(app: &AppHandle, path: &Path) {
    app.state::<Picked>().0.lock().unwrap_or_else(|e| e.into_inner()).insert(path.to_path_buf());
}

fn picked(app: &AppHandle, path: &Path) -> bool {
    app.state::<Picked>().0.lock().unwrap_or_else(|e| e.into_inner()).contains(path)
}

fn in_recent(app: &AppHandle, path: &Path) -> bool {
    app.state::<Recent>().0.lock().unwrap_or_else(|e| e.into_inner()).iter().any(|p| p == path)
}

#[derive(Serialize, Clone)]
#[serde(tag = "t")]
enum StatusEvent {
    #[serde(rename = "output")]
    OutputChanged,
    #[serde(rename = "step")]
    Step { n: i64, pb: u32, sp: i32, q: i32, bpm: f32, at: f64, pos: f64 },
    #[serde(rename = "meters")]
    Meters { m: Vec<f32> },
}

impl From<Status> for StatusEvent {
    fn from(s: Status) -> Self {
        match s {
            Status::Step { n, pb, sp, q, bpm, at, pos } => StatusEvent::Step { n, pb, sp, q, bpm, at, pos },
            Status::OutputChanged => StatusEvent::OutputChanged,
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
    let info = n.info();
    Ok(EngineInfo {
        device: info.device,
        sample_rate: info.sample_rate,
        channels: info.channels,
        buffer_frames: info.buffer_frames,
    })
}

/// A batch of engine calls, `[name, [args…]]` each, applied in order.
/// Returns how many were rejected (unknown name, bad arguments, full queue).
#[tauri::command]
fn engine_calls(audio: State<Audio>, batch: Vec<(String, Vec<f64>)>) -> Result<usize, String> {
    let n = audio.0.as_ref().map_err(|e| e.clone())?;
    Ok(n.call_many(batch.iter().map(|(f, a)| (f.as_str(), a.as_slice()))))
}

// Embedded mono PCM is the only sample source. Imported songs cannot name paths.
fn decode_sample(data: &str) -> Result<Vec<i16>, String> {
    use base64::{engine::general_purpose::STANDARD, Engine};
    if data.len() > (pulsar_native::MAX_FRAMES * 2).div_ceil(3) * 4 {
        return Err("Sample exceeds 15 minutes".into());
    }
    let bytes = STANDARD.decode(data).map_err(|_| "Invalid sample data")?;
    if bytes.len() % 2 != 0 || bytes.len() / 2 > pulsar_native::MAX_FRAMES {
        return Err("Invalid sample length".into());
    }
    Ok(bytes.chunks_exact(2).map(|b| i16::from_le_bytes([b[0], b[1]])).collect())
}

#[tauri::command]
fn load_sample(audio: State<Audio>, slot: usize, data: String) -> Result<(), String> {
    audio.0.as_ref().map_err(|e| e.clone())?.sample(slot, decode_sample(&data)?)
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
        let mut r = recent.0.lock().unwrap_or_else(|e| e.into_inner());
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
    pick(&app, &path);
    let doc = read_song(&path)?;
    remember(&app, &path);
    Ok(Some(doc))
}

/// Read a song from Open Recent.
#[tauri::command]
fn song_open_path(app: AppHandle, path: String) -> Result<SongDoc, String> {
    let p = PathBuf::from(&path);
    if !in_recent(&app, &p) && !picked(&app, &p) {
        return Err(format!("{} isn't in Open Recent.", p.display()));
    }
    let doc = read_song(&p)?;
    remember(&app, &p);
    Ok(doc)
}

/// Save over the song file that is open. Only a file chosen in a panel or in
/// Open Recent; anything else answers `NEEDS_SAVE_AS`.
#[tauri::command]
fn song_save(app: AppHandle, path: String, text: String) -> Result<SongDoc, String> {
    let p = PathBuf::from(&path);
    if !in_recent(&app, &p) && !picked(&app, &p) {
        return Err(NEEDS_SAVE_AS.into());
    }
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
    pick(&app, &path);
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

fn window_title(name: &str, edited: bool) -> String {
    let marker = if edited { " — Edited" } else { "" };
    format!("{name}{marker} — Pulsar Studio {}", env!("CARGO_PKG_VERSION"))
}

#[tauri::command]
fn set_doc(app: AppHandle, name: String, edited: bool) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.set_title(&window_title(&name, edited));
    }
}

/// Close for real, after the UI has dealt with unsaved changes.
#[tauri::command]
fn close_app(app: AppHandle) {
    app.state::<Closing>().0.store(true, Ordering::SeqCst);
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.destroy();
    }
    app.exit(0);
}

// ---- mixdown ----

#[derive(Clone, Copy, Default, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase")]
enum ExportMode {
    #[default]
    Mix,
    Dry,
    Mastered,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ExportRequest {
    #[serde(default)]
    mode: ExportMode,
    name: String,
    #[serde(default)]
    samples: [String; 2],
    /// The studio as engine calls, as the UI sends them to the live engine.
    calls: Vec<(String, Vec<f64>)>,
    /// A recorded take: `[position, name, args]`, positions in 16th steps.
    #[serde(default)]
    take: Vec<(f64, String, Vec<f64>)>,
    bars: u32,
    sample_rate: u32,
    bits: u16,
    max_tail: f32,
    /// Integrated loudness to reach, LUFS (`None`: as mixed).
    #[serde(default)]
    target_lufs: Option<f32>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct ExportDone {
    path: String,
    seconds: f64,
    #[serde(flatten)]
    mix: Option<MixLevels>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct MixLevels {
    tail: f64,
    peak_db: f32,
    lufs: f32,
    true_peak_db: f32,
    range_lu: f32,
    max_short_lufs: f32,
    max_reduction_db: f32,
    push_db: f32,
    target_lufs: Option<f32>,
}

// Stage the whole set beside its destination so Finder sees all seven at once.
fn write_stems<T>(dest: &Path, render: impl FnOnce(&Path) -> Result<T, String>) -> Result<T, String> {
    if dest.try_exists().map_err(|e| e.to_string())? {
        return Err("Choose a new folder name.".into());
    }
    let name = dest.file_name().and_then(|n| n.to_str()).ok_or("Invalid stem folder name")?;
    let staging = dest.with_file_name(format!(".{name}.{}.saving", std::process::id()));
    fs::create_dir(&staging).map_err(|e| format!("Couldn’t create the stem folder. {e}"))?;
    let result = render(&staging).and_then(|summary| {
        if dest.try_exists().map_err(|e| e.to_string())? {
            return Err("The stem folder already exists. Choose a new name.".into());
        }
        fs::rename(&staging, dest).map_err(|e| format!("Couldn’t save the stems. {e}"))?;
        Ok(summary)
    });
    if result.is_err() {
        let _ = fs::remove_dir_all(&staging);
    }
    result
}

/// Choose where to save, then render the song to a WAV, reporting progress
/// as `pulsar://export` events (0..1). `None` if the Save panel is cancelled.
#[tauri::command]
async fn export_audio(app: AppHandle, req: ExportRequest) -> Result<Option<ExportDone>, String> {
    let dir = songs_dir(&app).join("Exports");
    let _ = fs::create_dir_all(&dir);
    let a = app.clone();
    let mode = req.mode;
    let file = format!("{}.wav", if req.name.trim().is_empty() { "Untitled" } else { req.name.trim() });
    let picked = tauri::async_runtime::spawn_blocking(move || {
        if mode != ExportMode::Mix {
            return a.dialog().file().set_title("Name a new folder for the seven stems").set_directory(dir)
                .set_file_name(format!("{} Stems", file.trim_end_matches(".wav"))).blocking_save_file();
        }
        a.dialog().file().set_title("Export Audio").set_directory(dir).set_file_name(file).add_filter("WAV audio", &["wav"]).blocking_save_file()
    })
    .await
    .map_err(|e| e.to_string())?;
    let Some(fp) = picked else { return Ok(None) };
    let mut path = fp.into_path().map_err(|e| e.to_string())?;
    if mode == ExportMode::Mix && path.extension().and_then(|x| x.to_str()).map(|x| x.to_ascii_lowercase()) != Some("wav".into()) {
        let name = path.file_name().and_then(|f| f.to_str()).unwrap_or("Untitled").to_string();
        path.set_file_name(format!("{name}.wav"));
    }
    let pcm = [decode_sample(&req.samples[0])?, decode_sample(&req.samples[1])?];
    let calls: Vec<Call> = req.calls.iter().filter_map(|(f, a)| Call::parse(f, a)).collect();
    let take: Vec<(f64, Call)> = req.take.iter().filter_map(|(at, f, a)| Call::parse(f, a).map(|c| (*at, c))).collect();
    let spec = mixdown::Spec {
        sample_rate: req.sample_rate.clamp(22_050, 192_000),
        bars: req.bars.clamp(1, 4096),
        bits: if req.bits == 16 { 16 } else { 24 },
        max_tail: req.max_tail.clamp(0.0, 30.0),
        target_lufs: req.target_lufs.filter(|t| mode == ExportMode::Mix && t.is_finite()).map(|t| t.clamp(-30.0, -5.0)),
    };
    let h = app.clone();
    let out = path.clone();
    let done = tauri::async_runtime::spawn_blocking(move || {
        let render = |dest: &Path| {
            let count = if mode == ExportMode::Mix { 1 } else { mixdown::STEM_NAMES.len() };
            let mut first = None;
            for (strip, name) in mixdown::STEM_NAMES.iter().take(count).enumerate() {
                let progress = |p| {
                    let _ = h.emit("pulsar://export", (strip as f32 + p) / count as f32);
                };
                let stem = (mode != ExportMode::Mix).then_some(mixdown::Stem { strip, dry: mode == ExportMode::Dry });
                let (samples, summary) = mixdown::render_with_samples(&calls, &take, spec, stem, [&pcm[0], &pcm[1]], progress);
                if summary.truncated {
                    return Err("The song exceeds one hour. Export fewer bars.".into());
                }
                let file = if mode == ExportMode::Mix { dest.to_path_buf() } else { dest.join(format!("{name}.wav")) };
                mixdown::write_wav(&file, &samples, spec.sample_rate, spec.bits).map_err(|e| format!("Couldn't write {}: {e}", file.display()))?;
                first.get_or_insert(summary);
            }
            Ok::<_, String>(first.expect("at least one output"))
        };
        let s = if mode == ExportMode::Mix { render(&out)? } else { write_stems(&out, render)? };
        Ok::<_, String>(ExportDone {
            path: out.display().to_string(),
            seconds: s.seconds,
            mix: (mode == ExportMode::Mix).then_some(MixLevels {
                tail: s.tail,
                peak_db: s.peak_db,
                lufs: s.lufs,
                true_peak_db: s.true_peak_db,
                range_lu: s.range_lu,
                max_short_lufs: s.max_short_lufs,
                max_reduction_db: s.max_reduction_db,
                push_db: s.push_db,
                target_lufs: spec.target_lufs,
            }),
        })
    })
    .await
    .map_err(|e| e.to_string())??;
    pick(&app, &path);
    Ok(Some(done))
}

/// Show an exported file in the Finder.
#[tauri::command]
fn reveal(app: AppHandle, path: String) {
    let p = PathBuf::from(path);
    // Only a file exported this session, and always an absolute path, so it
    // can't be read as one of `open`'s options.
    if p.is_absolute() && picked(&app, &p) {
        let _ = std::process::Command::new("open").arg("-R").arg(p).spawn();
    }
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
        .item(&item("export", "Export Audio…", Some("CmdOrCtrl+E"))?)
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
        .item(&item("view:modular", "Modular", Some("CmdOrCtrl+4"))?)
        .separator()
        .fullscreen()
        .build()?;

    let window = SubmenuBuilder::new(app, "Window").minimize().build()?;

    let help = SubmenuBuilder::new(app, "Help")
        .item(&item("tutorials", "Pulsar Studio Tutorials", None)?)
        .item(&item("first-cables", "Your First Cables", None)?)
        .item(&item("modular-workshop", "Modular Workshop", None)?)
        .build()?;

    MenuBuilder::new(app).items(&[&app_menu, &file, &edit, &transport, &view, &window, &help]).build()
}

fn on_menu(app: &AppHandle, id: &str) {
    let send = |id: &str, path: Option<String>| {
        let _ = app.emit("pulsar://menu", MenuEvent { id: id.into(), path });
    };
    match id {
        "recent-clear" => {
            app.state::<Recent>().0.lock().unwrap_or_else(|e| e.into_inner()).clear();
            save_recent(app, &[]);
        }
        "tutorials" | "first-cables" | "modular-workshop" => {
            let guide = app.path().resource_dir().ok().map(|dir| dir.join("docs").join(format!("{id}.html")));
            if !guide.is_some_and(|p| p.is_file() && std::process::Command::new("open").arg(p).spawn().is_ok()) {
                let handle = app.clone();
                tauri::async_runtime::spawn(show_error(handle, "Help".into(), "Couldn’t open the bundled guide.".into()));
            }
        }
        "songs-folder" => {
            let _ = std::process::Command::new("open").arg(songs_dir(app)).spawn();
        }
        _ if id.starts_with("recent:") => {
            let i: usize = id[7..].parse().unwrap_or(usize::MAX);
            let path = app.state::<Recent>().0.lock().unwrap_or_else(|e| e.into_inner()).get(i).cloned();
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
            app.manage(Picked::default());
            app.manage(Closing::default());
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
            load_sample,
            song_open,
            song_open_path,
            song_save,
            song_save_as,
            ask_unsaved,
            show_error,
            set_doc,
            close_app,
            export_audio,
            reveal,
        ])
        .build(tauri::generate_context!())
        .expect("error while building Pulsar Studio")
        .run(|app, event| {
            // Quit from the Dock, logging out or shutting down: ask the UI
            // about unsaved work first, as the menu and the close button do.
            // `close_app` sets Closing and exits with a code, which goes through.
            if let RunEvent::ExitRequested { api, code: None, .. } = event {
                if !app.state::<Closing>().0.load(Ordering::SeqCst) {
                    api.prevent_exit();
                    let _ = app.emit("pulsar://menu", MenuEvent { id: "close".into(), path: None });
                }
            }
        });
}

#[cfg(test)]
mod tests {
    #[test]
    fn window_title_keeps_version_when_song_changes() {
        let version = env!("CARGO_PKG_VERSION");
        assert_eq!(super::window_title("Untitled", false), format!("Untitled — Pulsar Studio {version}"));
        assert_eq!(super::window_title("Roadside", true), format!("Roadside — Edited — Pulsar Studio {version}"));
    }

    use super::*;

    #[test]
    fn names_and_extensions() {
        assert_eq!(song_name(Path::new("/m/Acid jam.pulsar.json")), "Acid jam");
        assert_eq!(song_name(Path::new("/m/old.json")), "old");
        assert_eq!(with_ext(PathBuf::from("/m/Acid jam")), PathBuf::from("/m/Acid jam.pulsar.json"));
        assert_eq!(with_ext(PathBuf::from("/m/a.pulsar.json")), PathBuf::from("/m/a.pulsar.json"));
    }

    #[test]
    fn samples_are_bounded_little_endian_pcm() {
        assert_eq!(decode_sample("AID/fw==").unwrap(), vec![-32768, 32767]);
        assert!(decode_sample("").unwrap().is_empty());
        assert!(decode_sample("AA==").is_err());
        assert!(decode_sample("../song").is_err());
        assert_eq!(decode_sample(&"A".repeat(1_280_000)).unwrap().len(), 20 * 24_000);
        assert!(decode_sample(&"A".repeat(57_600_004)).is_err());
    }

    #[test]
    fn export_request_reads_the_ui_json() {
        let j = r#"{"name":"Jam","calls":[["set_param",[255,0,124]]],"take":[[13.2,"set_param",[1,1,1]],[26,"chord_note_on",[60,0.8]]],"bars":8,"sampleRate":48000,"bits":24,"maxTail":10}"#;
        let r: ExportRequest = serde_json::from_str(j).unwrap();
        assert_eq!(r.take.len(), 2);
        assert!(Call::parse(&r.take[0].1, &r.take[0].2).is_some());
        // Older UIs send no take.
        let r: ExportRequest = serde_json::from_str(r#"{"name":"x","calls":[],"bars":1,"sampleRate":44100,"bits":16,"maxTail":0}"#).unwrap();
        assert!(r.take.is_empty());
    }

    #[test]
    fn stems_appear_together_and_never_replace_an_existing_folder() {
        let dir = std::env::temp_dir().join(format!("pulsar-stems-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let dest = dir.join("Stems");
        let result = write_stems(&dest, |stage| {
            fs::write(stage.join("first.wav"), b"partial").unwrap();
            assert!(!dest.exists());
            Err::<(), _>("disk full".into())
        });
        assert_eq!(result.unwrap_err(), "disk full");
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 0);
        write_stems(&dest, |stage| {
            for name in mixdown::STEM_NAMES {
                fs::write(stage.join(format!("{name}.wav")), b"complete").unwrap();
            }
            Ok(())
        }).unwrap();
        assert!(write_stems(&dest, |_| Ok(())).is_err());
        assert_eq!(fs::read_dir(&dest).unwrap().count(), 7);
        fs::remove_dir_all(dir).unwrap();
        let done = ExportDone { path: "Stems".into(), seconds: 4., mix: None };
        assert_eq!(serde_json::to_value(done).unwrap(), serde_json::json!({"path":"Stems","seconds":4.0}));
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
