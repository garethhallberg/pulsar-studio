# Dynamics and mastering

Planned 16 December 2026. The aim: recordings and exports from Pulsar that
sound finished and sit at the right loudness for where they're going
(streaming, Bandcamp, a club), measured rather than guessed.

**Status:** steps 1 to 4 built 16 December 2026: the loudness meter (live on
the Mixer's master strip and in the stereo export summary), Wall as a
look-ahead true-peak limiter, the export's loudness target, and the new
Glue. Each strip now has Duck, Drive and four slots for Squeeze. The routine for using them is
[Tutorial 32](tutorials.md#tutorial-32-finish-a-track-loud-enough-not-crushed).

## Where it starts

The master chain is `strips + sends → master fader → Glue → Wall → out`.

- **Glue** (`pulsar_dsp::fx::Glue`) is a stereo-linked feed-forward
  compressor: fixed 4:1, fixed 10 ms attack, hard knee, peak detector on the
  full-range signal, release 50–600 ms, automatic make-up. The kick drives it,
  so it pumps the whole mix rather than gluing it.
- **Wall** (`fx::Wall`) is a peak limiter with no look-ahead: its gain drops
  instantly on the sample that is too loud, then a `tanh` soft ceiling shapes
  everything near the ceiling. Fast transients are distorted rather than
  limited, and inter-sample (true) peaks aren't seen at all.
- **With Wall off**, the master still runs every sample through `tanh` as a
  safety net. That colours the whole mix (about 0.7 dB of squash and some
  distortion at −6 dBFS), not just the overs.
- **No channel compression**, no ducking of bass or pads against the kick.
- **Nothing measures loudness.** Meters are sample peaks; Export reports the
  sample peak only.

## The plan, in order

### 1. Measure: a loudness meter (built)

A `LoudnessMeter` in `pulsar-dsp`, used live by the engine and offline by the
mixdown, so both report the same numbers.

- **ITU-R BS.1770-4 / EBU R128.** K-weighting (the standard high shelf
  around 1.7 kHz and high-pass around 38 Hz, coefficients computed for any
  sample rate), mean square per channel, summed for stereo.
- **Momentary** (400 ms window), **short-term** (3 s), **integrated** (whole
  play since Start, gated at −70 LUFS absolute and −10 LU relative) using
  400 ms blocks every 100 ms. Integrated uses a fixed histogram, so nothing
  allocates on the audio thread.
- **True peak**: 4× oversampled peak (BS.1770 Annex 2 style interpolation),
  in dBTP, held since Start.
- **Loudness range** (EBU Tech 3342) in the export summary.
- Shown on the Mixer's master section: momentary and short-term as bars,
  integrated and true peak as numbers, reset on Start.
- As built: `pulsar_dsp::loudness::LoudnessMeter`. True peak uses a
  16-tap-per-phase Kaiser-windowed sinc interpolator (`Oversample4`), shared
  with Wall. The engine reports the five numbers last in the meter report
  (`mixer::LOUDNESS`), after the case's scope.
- Checked against EBU Tech 3341 test cases (e.g. a −23 dBFS 1 kHz stereo
  sine reads −23.0 LUFS; a full-scale sine at a quarter of the sample rate,
  sampled 45° off its peaks, has a sample peak of −3 dBFS but a true peak of
  0 dBTP).

### 2. A true-peak limiter and a loudness target (built)

**Wall becomes a look-ahead true-peak limiter.**

- 1.5 ms look-ahead: the audio is delayed so the gain can come down smoothly
  *before* a peak arrives, instead of clipping it.
- Detection on the 4× oversampled signal, so inter-sample peaks are caught.
- The gain needed over the look-ahead window is found with a running minimum
  and smoothed so it reaches its target exactly as the peak passes; release
  around 60–200 ms, slower after sustained limiting, so it doesn't pump.
- Default ceiling −1 dBTP (Wall's ceiling control keeps its parameter id and
  range).
- Latency 1.5 ms, live and in exports; exports stay sample-aligned to the
  bar because the mixdown already renders the tail.
- With Wall off, the master is clean: no `tanh`, only a hard safety clamp at
  0 dBFS that real material never reaches.

**Export gets a loudness target.**

- Choices: *As mixed* (default, no change), *Streaming −14 LUFS*,
  *Balanced −11 LUFS*, *Club −8 LUFS*, or a number of your own.
- With a target, the mixdown renders, measures the integrated loudness,
  sets a gain into the limiter (a new master push parameter, applied before
  Wall and never saved in songs) and renders again, up to three passes,
  until it lands within 0.2 LU. Wall is switched on with a −1 dBTP ceiling
  for the export.
- As built, later passes step by the loudness actually gained per dB of
  push in the previous two (the secant method), up to four passes. When more
  push stops adding loudness (a sparse mix limited to −1 dBTP only gets so
  loud), it stops and the summary says the target was out of reach and how
  loud the mix gets. Exports start on the downbeat: Wall's delay is trimmed
  off the front.
- The gain is capped at +18 dB. If hitting the target needs heavy limiting,
  the summary says so (over 6 dB of gain reduction), because a mix that
  quiet usually wants fixing in the mix, not at the limiter.
- The summary reports integrated loudness, true peak, loudness range,
  loudest short-term moment and the limiter's most gain reduction.

**Why targets matter.** Streaming services turn loud tracks down to roughly
−14 LUFS, so a crushed master gains nothing there and loses its punch. Club
and DJ releases usually sit much louder (around −8 LUFS integrated). Pick
the target for where the track is going; the same mix can be exported twice.

### 3. A better Glue (built)

Attack 0.1 / 0.3 / 1 / 3 / 10 / 30 ms, ratio 2 / 4 / 10:1, soft knee,
automatic release option, a high-pass on the detector (about 100 Hz,
switchable) so the kick doesn't pump the whole mix, and a Mix knob for
parallel compression. Same parameter ids where they exist; new ones
appended.

As built (`pulsar_dsp::fx::Glue`): the static curve (6 dB soft knee) is
worked out from the detector level each sample and the gain reduction is
smoothed with the attack and release, so Attack really is the time to
clamp down. Auto release runs two smoothers, 80 ms and a slow 1.2 s one
that only builds under sustained loudness (300 ms attack), and uses
whichever reduces more. The detector high-pass is a 100 Hz Butterworth;
the audio path itself is untouched. Mix blends wet and dry with no delay
between them. Squash and Release keep their ids (31, 32) and ranges; new
ids 33 Attack (index, default 10 ms), 34 Ratio (index, default 4:1), 35
Kick-safe (default on), 36 Mix (default 100%), 37 Auto release (default
off). Older songs open with those defaults, which differ from the old
Glue only by the soft knee and Kick-safe.

### 4. Squeeze, a compressor pedal per channel, with Duck

**Duck, as built (16 December 2026):** every strip has **Duck** (depth,
0–24 dB, param 47) and **Time** (recovery 40–600 ms, param 48). Each kick on
Pulsar-16 or Vector-9 (voice 0, from the pattern or tapped live) calls
`Mixer::kick(strip)`, and every *other* strip with Duck set dips over 3 ms
(no click) and recovers with its Time. A muted or soloed-out drum box
doesn't duck anything. It is keyed from triggers, not audio, so it is
sample-exact and costs nothing when off. Param 49 selects the key. Zero keeps this kick behaviour.
Other choices use the rising edge at 1 V of a case jack, including Studio
In, Euclidean and Conductor gates. These follow the patch independently
of the drum fader and mute.

**Squeeze** uses Glue at 4:1 with a full-range detector. Sustain sets the
threshold from 0 to −24 dB. Attack has Glue's six positions and Release
runs from 50 to 600 ms. Level trims the compressed signal by ±12 dB
before the parallel Mix. The footswitch fades that blend to dry.

**Stems** render one channel at a time with the other voices and triggers
running. The dry tap is before strip processing. The mastered tap includes
the sends and the same master settings for each pass. Both honour mutes
and solos, align the downbeat and keep a common tail.

### Later

Consider a mastering EQ and a mid/side option on Glue.

## Rules

- Same code live and offline: the meter, Glue and Wall are `pulsar-dsp`
  processors used by both the engine and the mixdown.
- Nothing allocates on the audio thread: look-ahead buffers and the
  loudness histogram are fixed-size, sized for 192 kHz.
- Tests measure: loudness against EBU test signals, true peak against
  known inter-sample peaks, the limiter's output never above its ceiling on
  hostile material (square waves, impulses, full-scale noise), its latency
  exactly 1.5 ms, and the export landing on its target.
