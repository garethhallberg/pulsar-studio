//! The drum kits as data: an 808-style and a 909-style set of `DrumSpec`s.
//!
//! These follow the recipes the original machines popularised (sine kicks
//! with pitch sweeps, six-oscillator metallic hats, multi-burst claps), tuned
//! by ear. They're characterful approximations, not circuit models.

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

const fn tom808(f: f32) -> DrumSpec {
    DrumSpec { tone_a: ToneSpec::sweep(Sine, f * 1.25, f, 0.025, 1.0), tone_decay: Decay::new(0.12, 0.7), ..E }
}

const fn tom909(f: f32) -> DrumSpec {
    DrumSpec {
        tone_a: ToneSpec::sweep(Sine, f * 1.7, f, 0.03, 1.0),
        tone_decay: Decay::new(0.12, 0.55),
        noise_level: 0.25,
        noise_decay: Decay::new(0.03, 0.0),
        noise_filters: [FilterSpec::lp(1500.0), FilterSpec::OFF],
        ..E
    }
}

const fn hats808(decay: Decay, level: f32) -> DrumSpec {
    DrumSpec { metal_level: level, metal_decay: decay, metal_bp: 10_000.0, metal_hp: 7_000.0, ..E }
}

/// 808-style: soft, round, long kick; snare of two tones and noise; clap;
/// cowbell; six-oscillator cymbal and hats.
pub const KIT_808: KitDef = KitDef {
    ids: ["BD", "SD", "LT", "MT", "HT", "RS", "CP", "CB", "CY", "OH", "CH"],
    specs: [
        // BD
        DrumSpec {
            tone_a: ToneSpec::sweep(Sine, 150.0, 48.0, 0.02, 1.0),
            tone_decay: Decay::new(0.15, 1.4),
            // a short filtered click for the attack
            noise_level: 0.25,
            noise_decay: Decay::new(0.012, 0.0),
            noise_filters: [FilterSpec::lp(3000.0), FilterSpec::OFF],
            ..E
        },
        // SD
        DrumSpec {
            tone_a: ToneSpec::fixed(Tri, 185.0, 0.6),
            tone_b: ToneSpec::fixed(Sine, 330.0, 0.6),
            tone_decay: Decay::new(0.12, 0.0),
            noise_level: 0.7,
            noise_decay: Decay::new(0.06, 0.3),
            noise_filters: [FilterSpec::hp(1800.0), FilterSpec::OFF],
            ..E
        },
        tom808(95.0),
        tom808(135.0),
        tom808(185.0),
        // RS
        DrumSpec {
            tone_a: ToneSpec::fixed(Tri, 1700.0, 1.0),
            tone_b: ToneSpec::fixed(Square, 460.0, 0.4),
            tone_decay: Decay::new(0.015, 0.04),
            tone_filter: FilterSpec::bp(1700.0, 3.0),
            ..E
        },
        // CP
        DrumSpec {
            noise_level: 1.0,
            noise_decay: Decay::new(0.08, 0.35),
            noise_filters: [FilterSpec::bp(1100.0, 1.4), FilterSpec::OFF],
            clap: true,
            ..E
        },
        // CB
        DrumSpec {
            tone_a: ToneSpec::fixed(Square, 540.0, 0.5),
            tone_b: ToneSpec::fixed(Square, 800.0, 0.5),
            tone_decay: Decay::new(0.1, 0.5),
            tone_snap: 0.65,
            tone_filter: FilterSpec::bp(2400.0, 1.0),
            ..E
        },
        // CY
        DrumSpec { metal_level: 0.8, metal_decay: Decay::new(0.4, 1.8), metal_bp: 7_500.0, metal_hp: 5_500.0, ..E },
        // OH
        hats808(Decay::new(0.12, 0.6), 1.0),
        // CH
        hats808(Decay::new(0.02, 0.09), 1.0),
    ],
    chokes: [None, None, None, None, None, None, None, None, None, None, Some(9)],
};

/// 909-style: punchy kick with a fast double sweep, click and drive; crisp
/// snare; brighter, noisier hats; crash and ride.
pub const KIT_909: KitDef = KitDef {
    ids: ["BD", "SD", "LT", "MT", "HT", "RS", "CP", "CH", "OH", "CR", "RD"],
    specs: [
        // BD
        DrumSpec {
            tone_a: ToneSpec::sweep2(Sine, 260.0, 110.0, 52.0, 0.004, 0.03, 1.0),
            tone_decay: Decay::new(0.1, 0.7),
            noise_level: 0.5,
            noise_decay: Decay::new(0.006, 0.0),
            noise_filters: [FilterSpec::lp(4000.0), FilterSpec::OFF],
            drive: 2.5,
            ..E
        },
        // SD
        DrumSpec {
            tone_a: ToneSpec::sweep(Tri, 240.0, 190.0, 0.015, 0.55),
            tone_b: ToneSpec::sweep(Tri, 345.0, 300.0, 0.015, 0.55),
            tone_decay: Decay::new(0.09, 0.0),
            noise_level: 0.8,
            noise_decay: Decay::new(0.07, 0.25),
            noise_filters: [FilterSpec::hp(1200.0), FilterSpec::lp(9000.0)],
            ..E
        },
        tom909(110.0),
        tom909(160.0),
        tom909(220.0),
        // RS
        DrumSpec {
            tone_a: ToneSpec::fixed(Square, 2100.0, 1.0),
            tone_b: ToneSpec::fixed(Tri, 520.0, 1.0),
            tone_decay: Decay::new(0.012, 0.03),
            tone_filter: FilterSpec::bp(2100.0, 4.0),
            ..E
        },
        // CP
        DrumSpec {
            noise_level: 1.0,
            noise_decay: Decay::new(0.14, 0.35),
            noise_filters: [FilterSpec::bp(1400.0, 1.4), FilterSpec::OFF],
            clap: true,
            ..E
        },
        // CH
        DrumSpec {
            noise_level: 0.7,
            noise_decay: Decay::new(0.025, 0.07),
            noise_filters: [FilterSpec::hp(8000.0), FilterSpec::OFF],
            metal_level: 0.3,
            metal_decay: Decay::new(0.03, 0.06),
            metal_mult: 1.4,
            metal_bp: 11_000.0,
            metal_hp: 8_000.0,
            ..E
        },
        // OH
        DrumSpec {
            noise_level: 0.6,
            noise_decay: Decay::new(0.12, 0.6),
            noise_filters: [FilterSpec::hp(7500.0), FilterSpec::OFF],
            ..E
        },
        // CR
        DrumSpec {
            noise_level: 0.55,
            noise_decay: Decay::new(0.7, 1.8),
            noise_filters: [FilterSpec::hp(5000.0), FilterSpec::OFF],
            metal_level: 0.25,
            metal_decay: Decay::new(0.5, 1.2),
            metal_mult: 1.3,
            metal_bp: 8_000.0,
            metal_hp: 5_000.0,
            ..E
        },
        // RD
        DrumSpec {
            noise_level: 0.15,
            noise_decay: Decay::new(0.2, 0.0),
            noise_filters: [FilterSpec::bp(9500.0, 2.0), FilterSpec::OFF],
            metal_level: 0.6,
            metal_decay: Decay::new(0.4, 1.6),
            metal_mult: 1.9,
            metal_bp: 9_000.0,
            metal_hp: 6_000.0,
            ..E
        },
    ],
    chokes: [None, None, None, None, None, None, None, Some(8), None, None, None],
};
