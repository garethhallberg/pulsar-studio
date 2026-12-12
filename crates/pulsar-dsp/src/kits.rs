//! The drum kits as data: an 808-style and a 909-style set of `DrumSpec`s.
//!
//! Tuned from published analyses of the original circuits, so the two kits
//! differ the way the machines do:
//!
//! **808-style**: almost every voice is a *bridged-T resonator*, a filter that
//! rings when struck and dies away on its own. So pitches barely sweep: the
//! kick sits near 56 Hz with only a small drop (plus a brief jump at the
//! attack), the snare is two resonators near 238 and 476 Hz with high-passed
//! noise, the toms drop only slightly as they decay, the cowbell is 540 and
//! 800 Hz squares through a band-pass near 2.64 kHz, and the cymbal splits its
//! six-oscillator metal into a low band (~3.4 kHz) and a high band on
//! different decays.
//!
//! **909-style**: the kick is a swept oscillator shaped towards a sine, with a
//! much stronger downward sweep, a noise-and-pulse click and some drive. The
//! snare is two shaped oscillators near 180 and 330 Hz with a brighter, longer
//! noise path. The hi-hats, crash and ride on the original are 6-bit samples
//! of real cymbals; here they're synthesised (noise plus metal) and run
//! through a 6-bit crusher at a ~30 kHz clock, which gives the gritty sheen
//! that sets the 909's cymbals apart.
//!
//! Sources: the TR-808 service notes; Gordon Reid's *Synth Secrets* (Sound On
//! Sound, 2002); K. J. Werner et al., CCRMA papers on the 808 bass drum
//! (DAFx 2014) and cymbal (ICMC 2014); measured tom and snare tunings from
//! builders of 808 clones. These are characterful approximations, not circuit
//! models.

use crate::drums::{Decay, DrumSpec, FilterSpec, ToneSpec, ToneWave::*};

/// Voices in a kit, in panel order. The last slot of a pattern is accent.
pub const KIT_VOICES: usize = 11;

pub struct KitDef {
    pub ids: [&'static str; KIT_VOICES],
    pub specs: [DrumSpec; KIT_VOICES],
    /// `chokes[i] = Some(j)`: triggering voice `i` cuts voice `j`.
    pub chokes: [Option<usize>; KIT_VOICES],
}

const E: DrumSpec = DrumSpec::EMPTY;

// ---------------------------------------------------------------------------
// 808-style
// ---------------------------------------------------------------------------

/// Bridged-T tom: starts a little sharp and settles as it decays; the low
/// tom gets a touch of filtered noise "reverb" as on the original.
const fn tom808(f: f32, decay: f32, noise: f32) -> DrumSpec {
    DrumSpec {
        tone_a: ToneSpec::sweep(Sine, f * 1.18, f, 0.03, 1.0),
        tone_decay: Decay::new(decay, decay * 2.0),
        noise_level: noise,
        noise_decay: Decay::new(decay * 1.4, 0.0),
        noise_filters: [FilterSpec::lp(1200.0), FilterSpec::OFF],
        ..E
    }
}

const fn hats808(decay: Decay) -> DrumSpec {
    DrumSpec { metal_level: 1.0, metal_decay: decay, metal_bp: 8_000.0, metal_hp: 6_500.0, ..E }
}

pub const KIT_808: KitDef = KitDef {
    ids: ["BD", "SD", "LT", "MT", "HT", "RS", "CP", "CB", "CY", "OH", "CH"],
    specs: [
        // BD: ~56 Hz resonator. A brief jump to double pitch at the strike,
        // then a slow "sigh" a little flat over the long tail. The click is a
        // short low-passed pulse.
        DrumSpec {
            tone_a: ToneSpec::sweep2(Sine, 112.0, 58.0, 53.0, 0.0025, 0.35, 1.0),
            tone_decay: Decay::new(0.3, 1.5),
            noise_level: 0.18,
            noise_decay: Decay::new(0.005, 0.0),
            noise_filters: [FilterSpec::lp(1800.0), FilterSpec::OFF],
            ..E
        },
        // SD: two resonators at ~238 and ~476 Hz, mostly the lower; noise
        // high-passed for the snares. "Snappy" lengthens the noise.
        DrumSpec {
            tone_a: ToneSpec::sweep(Sine, 252.0, 238.0, 0.01, 0.6),
            tone_b: ToneSpec::sweep(Sine, 500.0, 476.0, 0.01, 0.3),
            tone_decay: Decay::new(0.13, 0.04),
            noise_level: 0.5,
            noise_decay: Decay::new(0.12, 0.25),
            noise_filters: [FilterSpec::hp(2000.0), FilterSpec::lp(9000.0)],
            ..E
        },
        tom808(90.0, 0.2, 0.12),
        tom808(135.0, 0.13, 0.0),
        tom808(185.0, 0.1, 0.0),
        // RS: resonators near 455 and 1667 Hz, very short, band-limited.
        DrumSpec {
            tone_a: ToneSpec::fixed(Sine, 1667.0, 1.0),
            tone_b: ToneSpec::fixed(Sine, 455.0, 0.6),
            tone_decay: Decay::new(0.018, 0.02),
            tone_filter: FilterSpec::bp(1300.0, 1.2),
            ..E
        },
        // CP: noise through a band-pass near 1.1 kHz (Q ~2), a sawtooth
        // envelope fired three times ~11 ms apart, then the "reverb" tail.
        DrumSpec {
            noise_level: 2.0,
            noise_decay: Decay::new(0.12, 0.3),
            noise_filters: [FilterSpec::bp(1140.0, 1.95), FilterSpec::OFF],
            clap: true,
            ..E
        },
        // CB: 540 and 800 Hz squares through a band-pass near 2.64 kHz; a
        // fast initial drop, then a longer ring.
        DrumSpec {
            tone_a: ToneSpec::fixed(Square, 540.0, 0.4),
            tone_b: ToneSpec::fixed(Square, 800.0, 0.4),
            tone_decay: Decay::new(0.12, 0.5),
            tone_snap: 0.6,
            tone_filter: FilterSpec::bp(2640.0, 1.3),
            ..E
        },
        // CY: the six-oscillator metal split in two bands: a low band (~3.4
        // kHz) on the Decay knob and a high band (~7 kHz) on a medium decay.
        DrumSpec {
            metal_level: 0.55,
            metal_decay: Decay::new(0.35, 0.4),
            metal_bp: 7_100.0,
            metal_hp: 5_000.0,
            metal_low_level: 0.6,
            metal_low_bp: 3_440.0,
            metal_low_decay: Decay::new(0.3, 1.8),
            ..E
        },
        // OH, CH: the high band only, through a high-pass.
        hats808(Decay::new(0.18, 0.55)),
        hats808(Decay::new(0.035, 0.06)),
    ],
    chokes: [None, None, None, None, None, None, None, None, None, None, Some(9)],
};

// ---------------------------------------------------------------------------
// 909-style
// ---------------------------------------------------------------------------

/// Swept-oscillator tom: a bigger downward sweep than the 808's, plus noise.
const fn tom909(f: f32) -> DrumSpec {
    DrumSpec {
        tone_a: ToneSpec::sweep(Tri, f * 1.9, f, 0.035, 1.0),
        tone_decay: Decay::new(0.14, 0.5),
        noise_level: 0.22,
        noise_decay: Decay::new(0.05, 0.0),
        noise_filters: [FilterSpec::lp(2500.0), FilterSpec::OFF],
        drive: 0.8,
        ..E
    }
}

/// 909 cymbal family: synthesised metal and noise crushed to 6 bits at a
/// ~30 kHz clock, then filtered and enveloped (as the sample was after its DAC).
const fn crushed(noise: f32, metal: f32, mult: f32, hp: f32, decay: Decay) -> DrumSpec {
    DrumSpec {
        noise_level: noise,
        noise_decay: decay,
        noise_filters: [FilterSpec::hp(hp), FilterSpec::lp(15_000.0)],
        metal_level: metal,
        metal_decay: decay,
        metal_mult: mult,
        metal_bp: hp * 1.4,
        metal_hp: hp,
        crush_bits: 6,
        crush_hz: 30_000.0,
        ..E
    }
}

pub const KIT_909: KitDef = KitDef {
    ids: ["BD", "SD", "LT", "MT", "HT", "RS", "CP", "CH", "OH", "CR", "RD"],
    specs: [
        // BD: triangle (shaped saw) swept hard from ~330 Hz to ~55 Hz,
        // waveshaped by drive; click = short low-passed noise burst.
        DrumSpec {
            tone_a: ToneSpec::sweep2(Tri, 330.0, 120.0, 55.0, 0.006, 0.045, 1.0),
            tone_decay: Decay::new(0.16, 0.65),
            noise_level: 0.55,
            noise_decay: Decay::new(0.008, 0.0),
            noise_filters: [FilterSpec::lp(6000.0), FilterSpec::OFF],
            drive: 1.8,
            ..E
        },
        // SD: two shaped oscillators near 180 and 330 Hz with a small pitch
        // drop; bright noise (low-passed, then high-passed for the snares).
        DrumSpec {
            tone_a: ToneSpec::sweep(Tri, 210.0, 180.0, 0.015, 0.6),
            tone_b: ToneSpec::sweep(Tri, 380.0, 330.0, 0.015, 0.45),
            tone_decay: Decay::new(0.1, 0.03),
            noise_level: 0.95,
            noise_decay: Decay::new(0.1, 0.35),
            noise_filters: [FilterSpec::lp(10_000.0), FilterSpec::hp(1400.0)],
            drive: 1.1,
            ..E
        },
        tom909(105.0),
        tom909(150.0),
        tom909(205.0),
        // RS: short, bright and noisy.
        DrumSpec {
            tone_a: ToneSpec::fixed(Square, 2200.0, 0.4),
            tone_b: ToneSpec::fixed(Tri, 520.0, 0.4),
            tone_decay: Decay::new(0.012, 0.03),
            tone_filter: FilterSpec::bp(2200.0, 3.0),
            noise_level: 0.25,
            noise_decay: Decay::new(0.01, 0.0),
            noise_filters: [FilterSpec::hp(3000.0), FilterSpec::OFF],
            ..E
        },
        // CP: brighter, wider band than the 808's, and a longer tail.
        DrumSpec {
            noise_level: 2.0,
            noise_decay: Decay::new(0.18, 0.35),
            noise_filters: [FilterSpec::bp(1300.0, 1.3), FilterSpec::hp(700.0)],
            clap: true,
            ..E
        },
        // CH, OH, CR, RD: the 6-bit crushed family.
        crushed(0.75, 0.45, 1.8, 7000.0, Decay::new(0.045, 0.1)),
        crushed(0.65, 0.4, 1.8, 6500.0, Decay::new(0.25, 0.7)),
        crushed(0.6, 0.35, 1.3, 4000.0, Decay::new(1.0, 2.0)),
        // RD: more metal, less noise, higher partials (the bell of the cymbal).
        crushed(0.2, 0.75, 2.4, 5000.0, Decay::new(0.9, 1.8)),
    ],
    chokes: [None, None, None, None, None, None, None, Some(8), None, None, None],
};
