//! The Pulsar engine: the rack's units on one sample-accurate clock, mixed
//! to stereo. Plain `no_std` Rust with no allocation, so the same code runs in
//! the browser (via `pulsar-wasm`), in the offline renderer and tests, and
//! later in a native app.
//!
//! Everything the UI can change goes through a small, flat API (`set_param`,
//! the `set_*_step` functions, triggers), which the WebAssembly exports mirror
//! one-to-one.

#![no_std]

pub mod calls;
pub mod hands;
mod inserts;
pub mod mixer;
pub mod modular;
pub mod player;
mod conductor;
pub mod song;
pub mod timed;
pub mod units;

use mixer::{Mixer, METERS};
use pulsar_dsp::pedals::Beat;
use pulsar_dsp::math::clamp;
use pulsar_dsp::{KIT_808, KIT_909, KIT_VOICES};
use pulsar_seq::{ArpMode, ChordStep, Clock, NoteStep, CHORD_NOTES, MAX_STEPS};
use song::{Cue, Mode, Section, Song, NONE, STEPS_PER_BAR};
use units::{clamp_len, BassUnit, ChordUnit, DrumUnit, OrbitUnit, BANKS};

/// Unit ids, in rack order.
pub mod unit {
    pub const P16: u32 = 0;
    pub const V9: u32 = 1;
    pub const SQ: u32 = 2;
    pub const NV: u32 = 3;
    pub const OB: u32 = 4;
    pub const MOD: u32 = 5;
    /// The modular case's second output: a mixer strip only.
    pub const MOD2: u32 = 6;
    pub const GLOBAL: u32 = 255;
}

/// The bass drum's voice on both drum boxes; it keys Duck.
const KICK: usize = 0;

/// Parameter ids. Ids below 10 are the same for every unit.
pub mod param {
    // every unit (level, mute and the mixer strip live in the mixer)
    pub const LEVEL: u32 = 0;
    pub const MUTE: u32 = 1;
    pub const LENGTH: u32 = 2;
    pub const PAN: u32 = 40;
    pub const EQ_LOW: u32 = 41;
    pub const EQ_MID: u32 = 42;
    pub const EQ_HIGH: u32 = 43;
    pub const SEND_ECHO: u32 = 44;
    pub const SEND_HALL: u32 = 45;
    pub const SOLO: u32 = 46;
    /// Duck: how far the kick pushes this strip down, 0..1 = 0..24 dB (0 = off).
    pub const DUCK_DEPTH: u32 = 47;
    /// Duck: how long it takes to come back, 0..1 = 40..600 ms.
    pub const DUCK_TIME: u32 = 48;
    pub const DUCK_KEY: u32 = 49;
    pub const DRIVE: u32 = 400;
    pub const ORDER: u32 = 401;
    pub const INSERT: u32 = 402;
    pub const INSERT_LAST: u32 = INSERT + crate::inserts::WIDTH * crate::inserts::SLOTS as u32 - 1;
    /// The second block of insert parameters, for the pedals after Squeeze.
    pub const PEDAL: u32 = INSERT_LAST + 1;
    pub const PEDAL_LAST: u32 = PEDAL + crate::inserts::PEDAL_WIDTH * crate::inserts::SLOTS as u32 - 1;
    pub const MOD_KNOB: u32 = 50;
    pub const MOD_INPUT: u32 = 80;
    pub const MOD_STEP: u32 = 100;
    pub const MOD_CHANNEL: u32 = 170;
    pub const MOD_TIME: u32 = 250;
    pub const MOD_SEED: u32 = 251;
    pub const MOD_GEN_INPUT: u32 = 252;
    pub const MOD_ROOT: u32 = 256;
    pub const MOD_SCALE: u32 = 257;
    pub const MOD_EXTRA_KNOB: u32 = 300;
    pub const MOD_EXTRA_INPUT: u32 = 330;
    pub const MOD_VOLTAGE: u32 = 324;
    pub const MOD_UTILITY_INPUT: u32 = 348;
    pub const MOD_SAMPLE_INPUT: u32 = 356;
    pub const MOD_SAMPLE_LOOP: u32 = 358;
    pub const MOD_SAMPLE_FIRE: u32 = 360;
    // drums
    pub const ACCENT_LEVEL: u32 = 3;
    // chord unit sequencing
    pub const ARP: u32 = 3; // 0 off, 1 up, 2 down, 3 up-down, 4 random
    pub const GATE: u32 = 4;
    // bass synth (10 + the spike's ids)
    pub const SQ_CUTOFF: u32 = 10;
    pub const SQ_RESONANCE: u32 = 11;
    pub const SQ_ENV_MOD: u32 = 12;
    pub const SQ_DECAY: u32 = 13;
    pub const SQ_ACCENT: u32 = 14;
    pub const SQ_DRIVE: u32 = 15;
    pub const SQ_VOLUME: u32 = 16;
    pub const SQ_SQUARE: u32 = 17;
    pub const SQ_TUNE: u32 = 18;
    // chord synth
    pub const NV_LFO_RATE: u32 = 10;
    pub const NV_LFO_DELAY: u32 = 11;
    pub const NV_DCO_LFO: u32 = 12;
    pub const NV_PWM: u32 = 13;
    pub const NV_SAW: u32 = 14;
    pub const NV_PULSE: u32 = 15;
    pub const NV_SUB: u32 = 16;
    pub const NV_NOISE: u32 = 17;
    pub const NV_HPF: u32 = 18;
    pub const NV_CUTOFF: u32 = 19;
    pub const NV_RESONANCE: u32 = 20;
    pub const NV_ENV: u32 = 21;
    pub const NV_VCF_LFO: u32 = 22;
    pub const NV_KYBD: u32 = 23;
    pub const NV_VCA_GATE: u32 = 24;
    pub const NV_LEVEL: u32 = 25;
    pub const NV_ATTACK: u32 = 26;
    pub const NV_DECAY: u32 = 27;
    pub const NV_SUSTAIN: u32 = 28;
    pub const NV_RELEASE: u32 = 29;
    pub const NV_CHORUS: u32 = 30;
    // Orbit-1 (monosynth); GATE (4) is its step gate length
    pub const OB_RANGE: u32 = 10;
    pub const OB_TUNE: u32 = 11;
    pub const OB_LFO_RATE: u32 = 12;
    pub const OB_LFO_WAVE: u32 = 13;
    pub const OB_VIBRATO: u32 = 14;
    pub const OB_PW: u32 = 15;
    pub const OB_PWM_SRC: u32 = 16;
    pub const OB_PULSE: u32 = 17;
    pub const OB_SAW: u32 = 18;
    pub const OB_SUB: u32 = 19;
    pub const OB_SUB_MODE: u32 = 20;
    pub const OB_NOISE: u32 = 21;
    pub const OB_CUTOFF: u32 = 22;
    pub const OB_RESONANCE: u32 = 23;
    pub const OB_ENV: u32 = 24;
    pub const OB_VCF_LFO: u32 = 25;
    pub const OB_KYBD: u32 = 26;
    pub const OB_ATTACK: u32 = 27;
    pub const OB_DECAY: u32 = 28;
    pub const OB_SUSTAIN: u32 = 29;
    pub const OB_RELEASE: u32 = 30;
    pub const OB_VCA_GATE: u32 = 31;
    pub const OB_PORTA: u32 = 32;
    pub const OB_PORTA_MODE: u32 = 33;
    pub const OB_VOLUME: u32 = 34;
    /// 0 off, 1 up, 2 down, 3 up and down, 4 random (as Nova-6's arp).
    pub const OB_ARP: u32 = 35;
    /// 0 = 1/4, 1 = 1/8, 2 = 1/16, 3 = 1/32.
    pub const OB_ARP_RATE: u32 = 36;
    /// 1..3 octaves.
    pub const OB_ARP_OCT: u32 = 37;
    pub const OB_HOLD: u32 = 38;
    /// Semitones added to the pattern, -24..24.
    pub const OB_TRANSPOSE: u32 = 39;
    // global
    pub const TEMPO: u32 = 0;
    pub const SWING: u32 = 1;
    pub const MASTER: u32 = 2;
    // send pedals
    pub const ECHO_ON: u32 = 10;
    /// Echo time in 16th-note steps (1 = 1/16, 3 = dotted 1/8, 4 = 1/4 ...).
    pub const ECHO_STEPS: u32 = 11;
    pub const ECHO_FEEDBACK: u32 = 12;
    pub const ECHO_TONE: u32 = 13;
    pub const ECHO_WOW: u32 = 14;
    pub const ECHO_RETURN: u32 = 15;
    pub const HALL_ON: u32 = 20;
    pub const HALL_SIZE: u32 = 21;
    pub const HALL_DAMP: u32 = 22;
    pub const HALL_RETURN: u32 = 23;
    // master pedals
    pub const GLUE_ON: u32 = 30;
    pub const GLUE_SQUASH: u32 = 31;
    pub const GLUE_RELEASE: u32 = 32;
    /// Index into `pulsar_dsp::fx::GLUE_ATTACKS` (0.1 .. 30 ms; 4 = 10 ms).
    pub const GLUE_ATTACK: u32 = 33;
    /// Index into `GLUE_RATIOS` (2, 4, 10:1).
    pub const GLUE_RATIO: u32 = 34;
    /// Detector high-pass at 100 Hz, on/off.
    pub const GLUE_HPF: u32 = 35;
    /// Wet/dry 0..1 (parallel compression).
    pub const GLUE_MIX: u32 = 36;
    /// Automatic (program-dependent) release, on/off.
    pub const GLUE_AUTO: u32 = 37;
    pub const WALL_ON: u32 = 40;
    pub const WALL_CEILING: u32 = 41;
    /// Gain into Wall in dB (-24..24). Set by the export's loudness target;
    /// the UI never sends it and songs don't save it.
    pub const WALL_PUSH: u32 = 42;
}

pub struct Engine {
    sr: f32,
    clock: Clock,
    pub p16: DrumUnit,
    pub v9: DrumUnit,
    pub sq: BassUnit,
    pub nv: ChordUnit,
    pub ob: OrbitUnit,
    case: modular::Case,
    pub mix: Mixer,
    pub song: Song,
    current_step: i64,
    /// Stop when the clock reaches this step, before it plays (-1: never).
    stop_at: i64,
    /// Calls waiting for a position in the song (take playback).
    timed: timed::Queue,
    /// Controls the player has taken over from the take.
    hands: hands::Hands,
}

impl Engine {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            clock: Clock::new(),
            p16: DrumUnit::new(&KIT_808, 1000),
            v9: DrumUnit::new(&KIT_909, 2000),
            sq: BassUnit::new(),
            nv: ChordUnit::new(),
            ob: OrbitUnit::new(),
            case: modular::Case::new(),
            mix: Mixer::new(),
            song: Song::new(),
            current_step: -1,
            stop_at: -1,
            timed: timed::Queue::new(),
            hands: hands::Hands::new(),
        }
    }

    /// Initialise in place (no stack copy of the large mixer buffers).
    /// Used for the WebAssembly static; equivalent to `Engine::new()`.
    ///
    /// # Safety
    /// `p` must be valid for writes and properly aligned.
    pub unsafe fn init_at(p: *mut Self) {
        use core::ptr::addr_of_mut;
        addr_of_mut!((*p).sr).write(48_000.0);
        addr_of_mut!((*p).clock).write(Clock::new());
        addr_of_mut!((*p).p16).write(DrumUnit::new(&KIT_808, 1000));
        addr_of_mut!((*p).v9).write(DrumUnit::new(&KIT_909, 2000));
        addr_of_mut!((*p).sq).write(BassUnit::new());
        addr_of_mut!((*p).nv).write(ChordUnit::new());
        addr_of_mut!((*p).ob).write(OrbitUnit::new());
        addr_of_mut!((*p).case).write(modular::Case::new());
        Mixer::init_at(addr_of_mut!((*p).mix));
        addr_of_mut!((*p).song).write(Song::new());
        addr_of_mut!((*p).current_step).write(-1);
        addr_of_mut!((*p).stop_at).write(-1);
        timed::Queue::init_at(addr_of_mut!((*p).timed));
        // Zeroes are what `Hands::new` holds.
        addr_of_mut!((*p).hands).write_bytes(0, 1);
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate;
        self.clock.prepare(sample_rate);
        self.p16.prepare(sample_rate);
        self.v9.prepare(sample_rate);
        self.sq.prepare(sample_rate);
        self.nv.prepare(sample_rate);
        self.ob.prepare(sample_rate);
        self.case.prepare(sample_rate);
        self.mix.prepare(sample_rate);
        self.sync_echo(true);
    }

    /// Set the echo time from the tempo; `snap` skips the tape-speed glide.
    fn sync_echo(&mut self, snap: bool) {
        let secs = self.clock.step_samples() * self.mix.echo_steps as f64 / self.sr as f64;
        self.mix.echo.set_time(secs as f32);
        if snap {
            self.mix.echo.snap_time();
        }
    }

    fn drums(&mut self, u: u32) -> Option<&mut DrumUnit> {
        match u {
            unit::P16 => Some(&mut self.p16),
            unit::V9 => Some(&mut self.v9),
            _ => None,
        }
    }

    pub fn set_param(&mut self, u: u32, id: u32, v: f32) {
        // One NaN or infinity in a filter, envelope or delay line would
        // silence the whole output for good, so they never get in.
        if !v.is_finite() {
            return;
        }
        if u == unit::GLOBAL {
            let on = v >= 0.5;
            let m = &mut self.mix;
            match id {
                param::TEMPO => self.clock.set_tempo(v),
                param::SWING => self.clock.set_swing(v),
                param::MASTER => m.master.set(clamp(v, 0.0, 1.0)),
                param::ECHO_ON => m.echo_on = on,
                param::ECHO_STEPS => m.echo_steps = clamp(v, 0.25, 16.0),
                param::ECHO_FEEDBACK => m.echo.feedback = clamp(v, 0.0, 1.0) * 0.95,
                param::ECHO_TONE => m.echo.set_tone(v),
                param::ECHO_WOW => m.echo.set_wow(v),
                param::ECHO_RETURN => m.echo_return = clamp(v, 0.0, 1.0),
                param::HALL_ON => m.hall_on = on,
                param::HALL_SIZE => m.set_hall(Some(v), None),
                param::HALL_DAMP => m.set_hall(None, Some(v)),
                param::HALL_RETURN => m.hall_return = clamp(v, 0.0, 1.0),
                param::GLUE_ON => m.glue_on = on,
                param::GLUE_SQUASH => m.set_glue(Some(v), None),
                param::GLUE_RELEASE => m.set_glue(None, Some(v)),
                param::GLUE_ATTACK => m.glue.set_attack(v),
                param::GLUE_RATIO => m.glue.set_ratio(v),
                param::GLUE_HPF => m.glue.set_hpf(on),
                param::GLUE_MIX => m.glue.set_mix(v),
                param::GLUE_AUTO => m.glue.set_auto(on),
                param::WALL_ON => m.wall_on = on,
                param::WALL_CEILING => m.wall.set_ceiling(v),
                param::WALL_PUSH => m.wall.set_push(v),
                _ => {}
            }
            return;
        }
        // Mixer strip ids
        if (u as usize) < mixer::STRIPS && (id < 2 || (param::PAN..=param::DUCK_KEY).contains(&id) || (param::DRIVE..=param::PEDAL_LAST).contains(&id)) {
            let st = &mut self.mix.strips[u as usize];
            match id {
                param::LEVEL => st.level = clamp(v, 0.0, 1.0),
                param::MUTE => st.muted = v >= 0.5,
                param::PAN => st.set_pan(v),
                param::EQ_LOW => st.set_eq(0, v),
                param::EQ_MID => st.set_eq(1, v),
                param::EQ_HIGH => st.set_eq(2, v),
                param::SEND_ECHO => st.send_a = clamp(v, 0.0, 1.0),
                param::SEND_HALL => st.send_b = clamp(v, 0.0, 1.0),
                param::SOLO => st.solo = v >= 0.5,
                param::DUCK_DEPTH => st.set_duck_depth(v),
                param::DUCK_TIME => st.set_duck_time(v),
                param::DUCK_KEY => st.set_key(v),
                param::DRIVE..=param::PEDAL_LAST => st.board.set(id, v),
                _ => {}
            }
            return;
        }
        if id == param::LENGTH {
            // Length of the bank selected on the unit's panel.
            if (u as usize) < song::UNITS {
                let b = self.song.panel_banks[u as usize] as usize;
                self.set_length(u, b, v as usize);
            }
            return;
        }
        match u {
            unit::MOD => self.case.set(id, v),
            unit::P16 | unit::V9 => {
                if id == param::ACCENT_LEVEL {
                    if let Some(d) = self.drums(u) {
                        d.accent_level = clamp(v, 0.0, 1.0);
                    }
                }
            }
            unit::SQ => {
                let v = if id == param::SQ_TUNE { clamp(v, -12., 12.) } else { clamp(v, 0., 1.) };
                let mut p = self.sq.voice.params();
                match id {
                    param::SQ_CUTOFF => p.cutoff = v,
                    param::SQ_RESONANCE => p.resonance = v,
                    param::SQ_ENV_MOD => p.env_mod = v,
                    param::SQ_DECAY => p.decay = v,
                    param::SQ_ACCENT => p.accent = v,
                    param::SQ_DRIVE => p.drive = v,
                    param::SQ_VOLUME => p.volume = v,
                    param::SQ_SQUARE => p.square = v >= 0.5,
                    param::SQ_TUNE => p.tune = v,
                    _ => return,
                }
                self.sq.voice.set_params(p);
            }
            unit::NV => {
                match id {
                    param::ARP => {
                        self.nv.arp = match v as u32 {
                            1 => ArpMode::Up,
                            2 => ArpMode::Down,
                            3 => ArpMode::UpDown,
                            4 => ArpMode::Random,
                            _ => ArpMode::Off,
                        };
                        return;
                    }
                    param::GATE => {
                        self.nv.gate = clamp(v, 0.05, 1.0);
                        return;
                    }
                    _ => {}
                }
                let v = clamp(v, 0., if id == param::NV_CHORUS { 3. } else { 1. });
                let mut p = self.nv.synth.params();
                let on = v >= 0.5;
                match id {
                    param::NV_LFO_RATE => p.lfo_rate = v,
                    param::NV_LFO_DELAY => p.lfo_delay = v,
                    param::NV_DCO_LFO => p.dco_lfo = v,
                    param::NV_PWM => p.pwm = v,
                    param::NV_SAW => p.saw = on,
                    param::NV_PULSE => p.pulse = on,
                    param::NV_SUB => p.sub = v,
                    param::NV_NOISE => p.noise = v,
                    param::NV_HPF => p.hpf = v,
                    param::NV_CUTOFF => p.cutoff = v,
                    param::NV_RESONANCE => p.resonance = v,
                    param::NV_ENV => p.env = v,
                    param::NV_VCF_LFO => p.vcf_lfo = v,
                    param::NV_KYBD => p.kybd = v,
                    param::NV_VCA_GATE => p.vca_gate = on,
                    param::NV_LEVEL => p.level = v,
                    param::NV_ATTACK => p.attack = v,
                    param::NV_DECAY => p.decay = v,
                    param::NV_SUSTAIN => p.sustain = v,
                    param::NV_RELEASE => p.release = v,
                    param::NV_CHORUS => p.chorus = v as u8,
                    _ => return,
                }
                self.nv.synth.set_params(p);
            }
            unit::OB => {
                match id {
                    param::GATE => return self.ob.gate = clamp(v, 0.05, 1.0),
                    param::OB_ARP => {
                        return self.ob.set_arp(match v as i32 {
                            1 => ArpMode::Up,
                            2 => ArpMode::Down,
                            3 => ArpMode::UpDown,
                            4 => ArpMode::Random,
                            _ => ArpMode::Off,
                        })
                    }
                    param::OB_ARP_RATE => return self.ob.arp_rate = (v.max(0.0) as u8).min(3),
                    param::OB_ARP_OCT => return self.ob.arp_oct = (v.max(1.0) as u8).min(3),
                    param::OB_HOLD => return self.ob.set_hold(v >= 0.5),
                    param::OB_TRANSPOSE => return self.ob.transpose = { let t = clamp(v, -24.0, 24.0); (if t < 0.0 { t - 0.5 } else { t + 0.5 }) as i8 },
                    _ => {}
                }
                // Keep switch positions and semitones out of the normalised range.
                let v = match id {
                    param::OB_TUNE => clamp(v, -12., 12.),
                    param::OB_RANGE | param::OB_LFO_WAVE => clamp(v, 0., 3.),
                    param::OB_PWM_SRC | param::OB_SUB_MODE | param::OB_PORTA_MODE => clamp(v, 0., 2.),
                    _ => clamp(v, 0., 1.),
                };
                let mut p = self.ob.voice.params();
                let on = v >= 0.5;
                match id {
                    param::OB_RANGE => p.range = v as u8,
                    param::OB_TUNE => p.tune = v,
                    param::OB_LFO_RATE => p.lfo_rate = v,
                    param::OB_LFO_WAVE => p.lfo_wave = v as u8,
                    param::OB_VIBRATO => p.vibrato = v,
                    param::OB_PW => p.pw = v,
                    param::OB_PWM_SRC => p.pwm_src = v as u8,
                    param::OB_PULSE => p.pulse = v,
                    param::OB_SAW => p.saw = v,
                    param::OB_SUB => p.sub = v,
                    param::OB_SUB_MODE => p.sub_mode = v as u8,
                    param::OB_NOISE => p.noise = v,
                    param::OB_CUTOFF => p.cutoff = v,
                    param::OB_RESONANCE => p.resonance = v,
                    param::OB_ENV => p.env_amt = v,
                    param::OB_VCF_LFO => p.vcf_lfo = v,
                    param::OB_KYBD => p.kybd = v,
                    param::OB_ATTACK => p.attack = v,
                    param::OB_DECAY => p.decay = v,
                    param::OB_SUSTAIN => p.sustain = v,
                    param::OB_RELEASE => p.release = v,
                    param::OB_VCA_GATE => p.gate_vca = on,
                    param::OB_PORTA => p.porta = v,
                    param::OB_PORTA_MODE => p.porta_mode = v as u8,
                    param::OB_VOLUME => p.volume = v,
                    _ => return,
                }
                self.ob.voice.set_params(p);
            }
            _ => {}
        }
    }

    /// Per-voice knobs on a drum unit (all 0..1).
    pub fn set_drum_voice(&mut self, u: u32, voice: usize, level: f32, tune: f32, decay: f32) {
        if let Some(d) = self.drums(u) {
            if voice < KIT_VOICES {
                d.knobs[voice] = units::VoiceKnobs { level: clamp(level, 0.0, 1.0), tune: clamp(tune, 0.0, 1.0), decay: clamp(decay, 0.0, 1.0) };
            }
        }
    }

    /// `row == KIT_VOICES` is the accent row.
    pub fn set_drum_step(&mut self, u: u32, bank: usize, row: usize, step: usize, on: bool) {
        if let Some(d) = self.drums(u) {
            if step < MAX_STEPS && bank < BANKS {
                if row < KIT_VOICES {
                    d.banks[bank].rows[row][step] = on;
                } else if row == KIT_VOICES {
                    d.banks[bank].accent[step] = on;
                }
            }
        }
    }

    /// Pattern length of one bank of one unit.
    pub fn set_length(&mut self, u: u32, bank: usize, len: usize) {
        if bank >= BANKS {
            return;
        }
        let n = clamp_len(len);
        match u {
            unit::P16 => self.p16.banks[bank].len = n,
            unit::V9 => self.v9.banks[bank].len = n,
            unit::SQ => self.sq.banks[bank].len = n,
            unit::NV => self.nv.banks[bank].len = n,
            unit::OB => self.ob.banks[bank].len = n,
            _ => {}
        }
    }

    /// Choose the bank a unit plays in Pattern mode (from the next bar line).
    pub fn select_bank(&mut self, u: u32, bank: usize) {
        if (u as usize) < song::UNITS && bank < BANKS {
            self.song.panel_banks[u as usize] = bank as u8;
            if !self.is_playing() && self.song.mode == Mode::Pattern {
                self.apply(self.song_cue_now());
            }
        }
    }

    fn song_cue_now(&self) -> Cue {
        Cue { banks: self.song.panel_banks.map(|b| Some(b as usize)), mutes: 0, fx: 0b11, tempo: None }
    }

    /// Apply a cue from the song at a bar line.
    fn apply(&mut self, c: Cue) {
        self.p16.bank = c.banks[0];
        self.v9.bank = c.banks[1];
        self.sq.set_bank(c.banks[2]);
        self.nv.set_bank(c.banks[3]);
        self.ob.set_bank(c.banks[4]);
        self.case.set_bank(c.banks[5]);
        for (i, s) in self.mix.strips.iter_mut().enumerate() {
            // The case's second output follows the case's section mute.
            let u = if i as u32 == unit::MOD2 { unit::MOD as usize } else { i };
            s.section_muted = c.mutes & (1 << u) != 0;
        }
        self.mix.section_echo = c.fx & 1 != 0;
        self.mix.section_hall = c.fx & 2 != 0;
        if let Some(t) = c.tempo {
            self.clock.set_bar_tempo(t);
        }
    }

    /// 0 Pattern, 1 Song, 2 Live.
    pub fn set_mode(&mut self, mode: u32) {
        self.song.set_mode(match mode {
            1 => Mode::Song,
            2 => Mode::Live,
            _ => Mode::Pattern,
        });
    }

    #[allow(clippy::too_many_arguments)]
    pub fn set_section(&mut self, i: usize, bars: u32, tempo: f32, banks: [u8; song::UNITS], fills: [u8; song::UNITS], mutes: u32, fx: u32) {
        if i < song::SECTIONS {
            let clean = |b: u8| if (b as usize) < BANKS { b } else { NONE };
            self.song.sections[i] = Section {
                bars: bars.clamp(1, 64) as u8,
                tempo: if tempo > 0.0 { clamp(tempo, 20.0, 300.0) } else { 0.0 },
                banks: banks.map(clean),
                fills: fills.map(clean),
                mutes: (mutes & ((1 << song::UNITS) - 1)) as u8,
                fx: (fx & 0b11) as u8,
            };
        }
    }

    pub fn set_song_length(&mut self, n: usize) {
        self.song.order_len = n.min(song::ORDER);
    }

    pub fn set_song_entry(&mut self, i: usize, section: usize) {
        if i < song::ORDER {
            self.song.order[i] = (section % song::SECTIONS) as u8;
        }
    }

    /// Live mode: play `section` from the next bar line.
    pub fn trigger_section(&mut self, section: usize) {
        self.song.trigger(section);
    }

    /// Packed song position (see `Song::position`), -1 if none.
    pub fn song_position(&self) -> i32 {
        self.song.position()
    }

    /// Section queued in Live mode, or -1.
    pub fn queued_section(&self) -> i32 {
        self.song.queued().map_or(-1, |q| q as i32)
    }

    /// The bank each unit is playing, packed four bits per unit in rack
    /// order (unit `u` at bits `4u..4u+4`; 15 = none).
    pub fn playing_banks(&self) -> u32 {
        let b = |x: Option<usize>| x.map_or(15, |v| (v as u32).min(14));
        b(self.p16.bank) | b(self.v9.bank) << 4 | b(self.sq.bank) << 8 | b(self.nv.bank) << 12 | b(self.ob.bank) << 16 | b(self.case.bank) << 20
    }

    /// Orbit-1 step `i` of `bank` (64 steps; `slide` = tie).
    pub fn set_orbit_step(&mut self, bank: usize, i: usize, step: NoteStep) {
        if i < MAX_STEPS && bank < BANKS {
            self.ob.banks[bank].steps[i] = step;
        }
    }

    /// Play Orbit-1 live from the keyboard (MIDI note).
    pub fn orbit_key_on(&mut self, note: i32, velocity: f32) {
        self.ob.key_on(note, clamp(velocity, 0.0, 1.0));
    }

    pub fn orbit_key_off(&mut self, note: i32) {
        self.ob.key_off(note);
    }

    pub fn tempo(&self) -> f32 {
        self.clock.tempo()
    }

    pub fn drum_trigger(&mut self, u: u32, voice: usize, accent: bool) {
        if let Some(d) = self.drums(u) {
            d.trigger(voice, accent);
            if voice == KICK {
                self.mix.kick(u as usize);
            }
        }
    }

    pub fn set_bass_step(&mut self, bank: usize, i: usize, step: NoteStep) {
        if i < MAX_STEPS && bank < BANKS {
            self.sq.banks[bank].steps[i] = step;
        }
    }

    pub fn bass_audition(&mut self, step: NoteStep) {
        let sr = self.sr;
        self.sq.audition(step, 0.22, sr);
    }

    pub fn set_chord_step(&mut self, bank: usize, i: usize, step: ChordStep) {
        if i < MAX_STEPS && bank < BANKS {
            self.nv.banks[bank].steps[i] = step;
        }
    }

    /// Helper for the exports: build a chord step from loose arguments.
    /// `kind`: 0 rest, 1 hold, 2 chord.
    pub fn chord_step_from(kind: u32, notes: [u8; CHORD_NOTES], count: u32) -> ChordStep {
        match kind {
            1 => ChordStep::Hold,
            2 => ChordStep::Chord { notes, count: count.min(CHORD_NOTES as u32) as u8 },
            _ => ChordStep::Rest,
        }
    }

    pub fn chord_note_on(&mut self, note: i32, vel: f32) {
        self.nv.synth.note_on(note.clamp(0, 127), clamp(vel, 0.0, 1.0));
    }

    pub fn chord_note_off(&mut self, note: i32) {
        self.nv.synth.note_off(note.clamp(0, 127));
    }

    pub fn start(&mut self) {
        // A new play is a new loudness measurement.
        self.mix.loudness.reset();
        self.mix.restart();
        self.mix.case_keys(None);
        self.timed.clear();
        self.hands.clear();
        self.clock.start();
        self.case.reset();
        self.song.start();
        self.sync_echo(true);
    }

    /// Start on the first frame of an occurrence, even for repeated sections.
    pub fn start_order(&mut self, entry: usize) {
        self.start();
        if entry >= self.song.order_len || entry >= self.song.order.len() { return; }
        let bars: u64 = self.song.order[..entry].iter()
            .map(|&i| self.song.sections[i as usize % song::SECTIONS].bars.max(1) as u64)
            .sum();
        self.clock.start_at(bars * STEPS_PER_BAR);
        self.song.seek(entry);
    }

    pub fn stop(&mut self) {
        self.timed.clear();
        self.hands.clear();
        self.clock.stop();
        self.song.stop();
        self.sq.stop();
        self.nv.stop();
        self.ob.stop();
        self.current_step = -1;
        // Back to the panel banks with no section mutes, ready for editing.
        self.apply(self.song_cue_now());
    }

    pub fn is_playing(&self) -> bool {
        self.clock.is_playing()
    }

    /// Global step count since Start (-1 when stopped). Each unit's own
    /// position is this modulo its pattern length.
    /// Stop exactly when the clock reaches global step `step`, before that
    /// step plays (for rendering a whole number of bars). -1 cancels.
    pub fn stop_at(&mut self, step: i64) {
        self.stop_at = step;
    }

    /// Where the song is, in 16th steps since Start (unswung grid), or -1
    /// when stopped.
    pub fn position(&self) -> f64 {
        self.clock.position()
    }

    /// Apply `call` when the song reaches position `at` (see `position`).
    /// Start and Stop are not scheduled. False if the queue is full.
    pub fn schedule(&mut self, at: f64, call: calls::Call) -> bool {
        if matches!(call, calls::Call::Start | calls::Call::Stop) {
            return false;
        }
        self.timed.push(at, call)
    }

    /// Skip scheduled moves of one control (see `hands`), for a number of steps or, with
    /// 0, until the next start or stop.
    pub fn hold(&mut self, control: usize, steps: f32) {
        if self.clock.is_playing() {
            let until = if steps > 0.0 { self.clock.position() + steps as f64 } else { f64::INFINITY };
            self.hands.take(control, until);
        }
    }

    /// Scheduled calls still waiting.
    pub fn scheduled(&self) -> usize {
        self.timed.waiting()
    }

    pub fn current_step(&self) -> i64 {
        self.current_step
    }

    /// Peak levels since the last call; layout in `mixer::METERS`.
    pub fn take_meters(&mut self) -> &[f32; METERS] {
        let out = self.mix.take_meters();
        self.case.report(&mut out[mixer::AUDIO_METERS..mixer::AUDIO_METERS + conductor::REPORT], self.clock.is_playing());
        out
    }

    /// Render stereo audio.
    pub fn process(&mut self, left: &mut [f32], right: &mut [f32]) {
        self.process_with_samples(left, right, [&[], &[]]);
    }

    pub fn sample_changed(&mut self, slot: usize) {
        self.case.sample_changed(slot);
    }

    pub fn process_with_samples(&mut self, left: &mut [f32], right: &mut [f32], pcm: [&[i16]; 2]) {
        let mut step_samples = self.clock.step_samples();
        self.ob.set_clock(step_samples, self.clock.is_playing());
        self.sync_echo(false);
        for (l, r) in left.iter_mut().zip(right.iter_mut()) {
            if self.timed.waiting() > 0 {
                let pos = self.clock.position();
                while let Some(c) = self.timed.due(pos) {
                    if !self.hands.holds(&c, pos) {
                        c.apply(self);
                    }
                }
            }
            let beat = self.clock.swung_beats();
            self.mix.beat = Beat { position: self.clock.position(), step: self.clock.step_samples() };
            let pulse = self.clock.tick();
            if let Some(n) = pulse {
                if n as i64 == self.stop_at {
                    self.stop_at = -1;
                    self.stop();
                    let d1 = self.p16.tick();
                    let d2 = self.v9.tick();
                    let b = self.sq.tick();
                    let c = self.nv.tick();
                    let o = self.ob.tick();
                    (*l, *r) = self.mix.tick([(d1, d1), (d2, d2), (b, b), c, (o, o), (0.0, 0.0), (0.0, 0.0)]);
                    continue;
                }
                self.current_step = n as i64;
                let bar = n % STEPS_PER_BAR == 0;
                if bar {
                    let cue = self.song.bar_line(n);
                    self.apply(cue);
                    step_samples = self.clock.step_samples();
                    self.ob.set_clock(step_samples, true);
                }
                self.p16.on_step(n);
                self.v9.on_step(n);
                self.sq.on_step(n, step_samples);
                self.nv.on_step(n, step_samples);
                self.ob.on_step(n, step_samples);
                // Kicks duck the other strips (Duck on the Mixer).
                if self.p16.struck & (1 << KICK) != 0 {
                    self.mix.kick(unit::P16 as usize);
                }
                if self.v9.struck & (1 << KICK) != 0 {
                    self.mix.kick(unit::V9 as usize);
                }
                self.case.studio_step(
                    [(self.p16.struck, self.p16.struck_accent), (self.v9.struck, self.v9.struck_accent)],
                    bar,
                    bar && self.song.section_started(),
                    step_samples,
                );
            }
            let d1 = self.p16.tick();
            let d2 = self.v9.tick();
            let b = self.sq.tick();
            let c = self.nv.tick();
            let o = self.ob.tick();
            let (m1, m2) = if self.clock.is_playing() {
                let studio = modular::Studio {
                    sq_note: self.sq.cv_note,
                    sq_gate: self.sq.gate_cv(),
                    sq_accent: self.sq.cv_accent,
                    sq_slide: self.sq.slide_cv(),
                    nv_note: self.nv.cv_note as f32,
                    nv_gate: self.nv.gate_cv(),
                };
                self.case.tick(&self.ob.voice, &studio, beat, pulse, self.clock.step_samples(), pcm)
            } else {
                (0.0, 0.0)
            };
            self.mix.case_keys(self.clock.is_playing().then_some(&self.case));
            (*l, *r) = self.mix.tick([(d1, d1), (d2, d2), (b, b), c, (o, o), (m1, m1), (m2, m2)]);
        }
    }
}

impl Default for Engine {
    fn default() -> Self {
        Self::new()
    }
}
