# Working on Pulsar Studio

Notes for anyone changing this code, person or AI (Codex, Claude, …). Read
`README.md` for what the project is and `docs/design.md` for the decisions,
roadmap and what's left to do. `docs/tutorials.md` is the user guide.

## The shape of it

- `crates/` — the engine, all Rust, `no_std` except the native host:
  `pulsar-dsp` (voices, filters, effects), `pulsar-seq` (clock, patterns,
  arp), `pulsar-engine` (units, banks, mixer, sections, song, timed queue,
  call parsing), `pulsar-native` (Core Audio via cpal, offline `mixdown`).
- `app/src-tauri/` — the Mac app (Tauri 2). Its **own Cargo workspace**.
- `web/studio/` — the Mac app's UI, plain ES modules, no build step.
  `engine.js` talks to the native engine through `window.__TAURI__`. There is
  no browser version any more (retired 14 December 2026): don't add one back
  without asking.
- `tools/render/` — offline renderer and the engine integration tests.
- `songs/` — example songs, also test fixtures.

## Build and test

```sh
cargo test --release                       # engine, DSP, native host (81 tests)
cargo clippy --release --workspace --all-targets   # must be clean
node tools/test_songfile.mjs               # song files + untrusted-file helpers (18)
cd app && cargo tauri dev                  # the Mac app (cargo tauri build for the .app)
cd app/src-tauri && cargo test && cargo clippy --all-targets
```

Run all of them before committing.

## Rules that matter

**Audio thread.** No allocation, locks, I/O or logging in the audio path.
Every processor is `new()` (const), `prepare(sample_rate)`, then `tick()`.
Big buffers are initialised in place (`init_at`). UI parameters arrive
normalised 0..1 and are smoothed in the engine. The clock lives in the
engine; the UI never schedules notes.

**No NaN, ever.** One NaN or infinity in a filter or delay line silences the
whole output for good. `Call::parse` rejects non-finite arguments,
`Engine::set_param` ignores them, `pulsar_dsp::math::clamp` maps NaN to the
low end. Keep it that way, and clamp anything new that comes from outside.
The hostile-input tests in `tools/render/tests/engine.rs` must keep passing.

**Song files are untrusted** (people share them). Every unit's `restore()`
copies only known fields of the same type, through `merge`, `num` and
`noteStep` in `web/studio/ui.js`. Anything from a file that ends up in HTML
goes through `esc`. Never `Object.assign` file data into state. In the Mac
app, the file commands only touch paths the user picked in a panel or Open
Recent, and there's a Content Security Policy in `tauri.conf.json`; don't
loosen either without a good reason.

**Engine calls are an API.** Call names are numbered by their position in
`pulsar_engine::calls::NAMES`, mirrored in `CALL_NAMES` in
`web/studio/engine.js`: **append only, never reorder or remove**, or old
takes and songs replay the wrong calls. Parameter ids live in
`pulsar_engine::param` and the per-unit maps in `engine.js`; append, don't
renumber (songs and takes store them).

**Adding a box** touches: a voice in `pulsar-dsp`, a unit in
`pulsar-engine/src/units.rs`, `unit::` id and params in `lib.rs`,
`song::UNITS`, `mixer::STRIPS` and its level defaults, `set_section` arity in
`calls.rs`, native parsing tests, the playing-banks
packing (4 bits per unit, 15 = none), and on the web side `units/<box>.js`,
`app.js`, `mixer.js` strip defaults, `song.js` sections, `songfile.js`
`UNIT_KEYS`, `index.html` and `studio.css`. Old songs without the box must
still open (it sits out every section). Orbit-1's commit (9122748) is a
worked example.

**The meter report** (`Engine::take_meters`, `mixer::METERS`) is the audio
meters (`AUDIO_METERS`), then the case's report (`conductor::REPORT`), then
five loudness numbers (`LOUDNESS`). Slice each part by its bounds; never
read "from here to the end". `mixer.js` strips the loudness off before the
case's scope sees the report.

**Dynamics** are planned and tracked in `docs/mastering.md`. Wall is a
look-ahead true-peak limiter that always runs (off just stops limiting), so
the master is delayed by `Wall::latency()`; the mixdown trims that off.

**Takes** record the calls in `PERF` in `web/studio/take.js` at song
positions. If you add a live-performance call, add it there (and to
`NOTES`/`OFF` if it's a note).

## Style

- Original names and designs "in the style of" Roland classics: no Roland
  names, logos or panel livery anywhere in the UI or docs.
- British English, plain words. Comments say why, not what.
- Keep `docs/design.md` up to date when something is decided or built, and
  `docs/tutorials.md` when the UI changes in a way users would notice.
- Commits: a short summary line, then what changed and why. Tests prove
  behaviour (measure pitches, levels, positions), not just that code runs.
