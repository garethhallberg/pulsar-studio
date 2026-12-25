# Pulsar Studio code review — issues

Historical review of the earlier studio. References to the removed UI and export commands apply to Git revision `65afebe`. Engine findings remain relevant.

**Overall score:** about **7.5/10** for engineering craft and design, **6/10** for boundary safety as it stands today.

This is an unusually disciplined codebase: the audio thread avoids allocation, the engine/DSP/native/UI layers are clearly separated, the documentation is thoughtful, and the tests assert measured audio behaviour rather than merely exercising code. The reason this is not higher is that several central guarantees — especially “no NaN, ever” and “song files are untrusted” — are only partially enforced. The current test suites pass, including the hostile-input tests, but they do not cover the gaps below.

## High severity

### 1. Untrusted song-file parameters can still poison the DSP

The intended trust chain is:

- `web/studio/ui.js:22-30` — `merge()` accepts only known keys with matching types and finite numbers
- `crates/pulsar-engine/src/lib.rs:281-286` — `Engine::set_param` rejects non-finite values
- DSP processors — are expected to keep themselves safe

The first two gates do not enforce usable ranges, and the DSP safety is inconsistent.

`merge()` does not clamp values. `web/studio/units/bass.js:126`, `web/studio/units/nova.js:210`, and `web/studio/units/orbit.js:267` copy unit parameters with `merge(u.p, s.p)`. `Engine::set_param` rejects NaN/infinity but passes most Nova-6 and Orbit-1 values through unchanged (`lib.rs:391-417`, `437-468`).

Concrete example: a song file with `nv.p.resonance = 1e38` is finite, so it survives both checks. In `Juno::tick`, `k = p.resonance * 3.8` (`crates/pulsar-dsp/src/juno.rs:252`) overflows `f32` to infinity. In `Ladder4::tick` (`crates/pulsar-dsp/src/filter.rs:43-46`), the feedback expression then produces `inf * 0`, i.e. NaN, and the filter state is permanently poisoned. Orbit-1 has the same pattern via `resonance * 4.1` (`crates/pulsar-dsp/src/orbit.rs:323`).

`Voice303::set_params` already clamps every parameter defensively (`crates/pulsar-dsp/src/voice303.rs:198-206`), so the safety pattern exists — it is simply not applied consistently.

**Recommendation:** make `Engine::set_param` the authoritative clamping boundary for every unit parameter, and add tests that feed extreme finite values such as `1e30` and `1e38` through restore and `Call::parse`, not only NaN and infinity.

## Medium severity

### 2. `TapeEcho` reads the wrong sample near maximum delay

`set_time` clamps the target to `DELAY_LEN - 4` (`crates/pulsar-dsp/src/fx.rs:231-232`), but `tick()` reads:

- left: `self.time + mod_l`
- right: `self.time * 1.012 + mod_r` (`fx.rs:279-280`)

`read()` wraps only once (`fx.rs:251-259`). At maximum delay the right tap is roughly 3,142 samples longer than `DELAY_LEN`. Whenever the write pointer is low, subtracting the delay gives a negative position; adding `DELAY_LEN` once still leaves it negative. The cast to `usize` saturates to zero and the fractional part is negative, producing a bogus interpolated sample. The left tap can reach the same state at maximum delay with full wow. The right-tap overflow occurs during part of every buffer cycle at high delay settings.

**Recommendation:** use proper modulo wrapping in `read()`, and bound the maximum delay target against the 1.012 right-channel stretch and modulation depth.

### 3. Stem exports report the last stem’s loudness as the export summary

In `export_audio`, each stem iteration overwrites `last = Some(summary)` (`app/src-tauri/src/main.rs:438-452`). With seven stems, the returned summary belongs to Modular 2. `web/studio/export.js:152-154` then displays loudness, true peak, range, loudest short-term value, and `summaryNote()` for stem exports too, without saying the numbers describe one strip rather than the mix or an aggregate.

**Recommendation:** return per-stem summaries, return no loudness summary for multi-file exports, or clearly label which stem the figures describe.

## Medium/low severity

### 4. Live-mode queued section survives transport stop/start

`Song::start()` and `Song::stop()` (`crates/pulsar-engine/src/song.rs:109-130`) do not clear `queued`. If a section is queued while playing, then the transport is stopped and restarted, `bar_line` consumes the stale queue at the first bar line (`song.rs:184-188`) and overrides the section the user expected.

**Recommendation:** clear `queued` in `start()` and/or `stop()`.

### 5. Modular voice and extra smoothers freeze while unpatched

`Case::tick` returns early when `inputs == [0; INS]` (`crates/pulsar-engine/src/modular.rs:448-450`), before ticking the voice knobs (`455-457`) and extra knobs (`458-460`). Changing a knob while nothing is patched updates its target but not its smoothed value. Patching later starts from a stale voltage and glides or jumps unexpectedly.

**Recommendation:** tick the smoothers before the early return, or otherwise keep them running while unpatched.

### 6. EQ flat bypass leaves stale biquad state

`Eq3::tick` returns the dry signal when flat (`crates/pulsar-dsp/src/fx.rs:138-141`) without advancing or resetting the filter state. Re-enabling the EQ can produce a transient from state left over before bypass.

**Recommendation:** either keep the filters running with a zero-gain identity state or reset them when entering/leaving flat mode.

## Low severity and robustness

### 7. `Call::parse` does not guarantee finite `f32` values

The parser rejects non-finite incoming `f64` arguments (`crates/pulsar-engine/src/calls.rs:69-74`), but `x as f32` (`calls.rs:78`) turns a finite large `f64` into `f32::INFINITY`. Some call handlers then silently ignore the value and others clamp it to a maximum. The parser contract says malformed or non-finite calls return `None`; they do not. Convert with a checked range check or reject anything outside `f32::MIN..=f32::MAX` (and ideally inside the parameter’s legal range).

### 8. `PolyBlepOsc::tick` has no lower bound on `dt`

`(freq * self.inv_sr).min(0.45)` (`crates/pulsar-dsp/src/osc.rs:45`) protects only the upper end. Current callers clamp notes enough to avoid negative frequencies, but a new caller or an upstream overflow can feed negative or NaN values into `poly_blep`’s divisions (`osc.rs:17-27`) or make phase drift unbounded. Clamp both ends defensively.

### 9. Export writes are not atomic as a group

`export_audio` creates the stem output directory before decoding samples (`app/src-tauri/src/main.rs:417-425`), then writes stems sequentially. A decode failure, overlong render, or later write failure leaves an empty directory or a partial stem set.

`write_wav` also leaves its `.wav.saving` file behind on a write error and uses unchecked `u32` arithmetic for WAV lengths (`crates/pulsar-native/src/mixdown.rs:265-280`). The current one-hour/192 kHz limit happens to stay just under 4 GiB, so this is not an immediate corruption bug, but the header math should be range-checked rather than relying on that coincidence.

**Recommendation:** validate and decode before creating output folders, clean up partial output on failure, remove the temp file on error, and use checked size arithmetic.

### 10. Duplicate `esc` helper omits apostrophe escaping

`web/studio/export.js:7` defines its own HTML escaper without escaping `'`, unlike the shared helper in `web/studio/ui.js:16`. Current call sites are text contexts, so there is no active XSS here, but two subtly different escaping helpers are a footgun for future attribute interpolation.

**Recommendation:** import and use the shared `esc` helper instead of maintaining a second copy.

## Architecture notes

- Parameter safety is fragmented across UI restore, engine setters, and DSP internals. The same parameter ranges and IDs are duplicated across Rust and JavaScript, which makes drift likely. One authoritative range table at the engine boundary would remove the largest class of issue here.
- The hostile-input tests currently cover NaN, infinity, and wrong types, but not large finite out-of-range numbers. Adding those cases is the most valuable test expansion.
- The dry-stem behaviour in `Mixer::tick` (`crates/pulsar-engine/src/mixer.rs:351-352`) is intentional: the UI documents dry stems as “before effects, pan and faders”, and tests assert that drive does not affect them. It is not a defect, though the early return bypasses normal processing and metering and is worth watching as the mixer grows.

## Suggested fix order

1. Clamp all unit parameters authoritatively in `Engine::set_param`; add extreme-finite-value tests.
2. Fix `TapeEcho::read` wrapping and maximum delay sizing.
3. Fix stem-export summary reporting.
4. Clear stale Live queue state and keep Modular smoothers ticking.
5. Address the low-severity boundary and export-robustness issues.
