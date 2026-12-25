# Working on Pulsar Studio

Notes for anyone changing this code, person or AI (Codex, Claude, …). Read
`README.md` for what the project is and `docs/design.md` for the decisions,
roadmap and what's left to do. `docs/native/guide.md` is the user guide.

## The shape of it

- `crates/` — the engine, all Rust, `no_std` except the native host:
  `pulsar-dsp` (voices, filters, effects), `pulsar-seq` (clock, patterns,
  arp), `pulsar-engine` (units, banks, mixer, sections, song, timed queue,
  call parsing), `pulsar-native` (Core Audio via cpal, offline `mixdown`).
- `app/squelch/` — the sole Mac app. SwiftUI windows share a Studio model.
  `Squelch.h` and `src/lib.rs` bridge to the Rust host in the root workspace.
  Keep the app native. Do not add a browser version without asking.
- `tools/render/` — offline renderer and the engine integration tests.
- `songs/` — example songs, also test fixtures.

## Build and test

```sh
cargo test --release
cargo clippy --release --workspace --all-targets
app/squelch/build.sh    # builds and signs the app, checks songs and audio, renders snapshots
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

**Song files are untrusted.** Validate types, finite numbers, bounds and
sample sizes in `app/squelch/Song.swift`. Preserve unknown fields and takes
when saving edits. File paths inside a song never authorise reads or writes.
Keep conflict and newer-version checks. Test with `SongChecks.swift`.

**Engine calls are an API.** Call names are numbered by their position in
`pulsar_engine::calls::NAMES`. Append only. Never reorder or remove them.
Keep `pulsar_engine::param`, the bridge and Swift controls in sync. Append
parameter IDs without renumbering existing ones. Songs and takes store them.

**Adding a box** touches: a voice in `pulsar-dsp`, a unit in
`pulsar-engine/src/units.rs`, `unit::` id and params in `lib.rs`,
`song::UNITS`, `mixer::STRIPS` and its level defaults, `set_section` arity in
`calls.rs`, native parsing tests, the playing-banks
packing (4 bits per unit, 15 = none), the Rust bridge, SwiftUI window,
Studio state, mixer, sections and song codec. Old songs without the box
must still open with it sitting out every section.

**The meter report** (`Engine::take_meters`, `mixer::METERS`) is the audio
meters (`AUDIO_METERS`), then the case's report (`conductor::REPORT`), then
five loudness numbers (`LOUDNESS`). Slice each part by its bounds; never
read "from here to the end". The Rust bridge separates the scope and mixer reports.

**Dynamics** are planned and tracked in `docs/mastering.md`. Wall is a
look-ahead true-peak limiter that always runs (off just stops limiting), so
the master is delayed by `Wall::latency()`; the mixdown trims that off.

**Takes** are preserved in version 1 files. Native recording and replay
are pending. Keep the engine’s timed queue and call compatibility intact.

## Style

- Original names and designs "in the style of" Roland classics: no Roland
  names, logos or panel livery anywhere in the UI or docs.
- British English, plain words. Comments say why, not what.
- Keep `docs/design.md` up to date when something is decided or built, and
  `docs/native/guide.md` when the UI changes in a way users would notice.
- Commits: a short summary line, then what changed and why. Tests prove
  behaviour (measure pitches, levels, positions), not just that code runs.
