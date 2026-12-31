//! A shared SwiftUI front end to the same host used by Pulsar Studio.
//! Only UI calls take the lock. Core Audio never enters this bridge.
mod export;
mod take;
use pulsar_engine::{mixer, modular, param, unit};
use pulsar_native::{Ends, Msg, Native, Renderer, Status};
use std::sync::atomic::AtomicU32;
use std::sync::{
    atomic::{AtomicI64, Ordering},
    Mutex,
};

enum Host {
    Live(Native),
    Offline(Box<(Renderer, Ends)>),
}
static HOST: Mutex<Option<Host>> = Mutex::new(None);
static POSITION: AtomicI64 = AtomicI64::new(-1);

// Only the status consumer publishes scope data. Exclude master loudness.
// The case report sits between the strip peaks and master loudness.
const MIX_LEN: usize = mixer::AUDIO_METERS + mixer::LOUDNESS;
static MIX: [AtomicU32; MIX_LEN] = [const { AtomicU32::new(0) }; MIX_LEN];

#[no_mangle]
pub extern "C" fn mixer_meter(index: u32) -> f32 {
    MIX.get(index as usize)
        .map_or(0., |x| f32::from_bits(x.load(Ordering::Relaxed)))
}

#[no_mangle]
pub extern "C" fn mixer_control(channel: u32, id: u32, value: f64) -> bool {
    let valid = if channel == unit::GLOBAL {
        matches!(id, param::ECHO_ON..=param::ECHO_RETURN | param::HALL_ON..=param::HALL_RETURN
            | param::GLUE_ON..=param::GLUE_AUTO | param::WALL_ON..=param::WALL_CEILING)
    } else {
        channel < mixer::STRIPS as u32
            && matches!(id, param::PAN..=param::DUCK_KEY | param::DRIVE..=param::PEDAL_LAST)
    };
    valid && value.is_finite() && send("set_param", &[channel as f64, id as f64, value])
}

const TRACE_LEN: usize = mixer::METERS - mixer::LOUDNESS - mixer::AUDIO_METERS - modular::OUTS - 2;
static TRACE: [AtomicU32; TRACE_LEN] = [const { AtomicU32::new(0) }; TRACE_LEN];

#[no_mangle]
pub extern "C" fn rack_trace(index: u32) -> f32 {
    TRACE
        .get(index as usize)
        .map_or(0., |x| f32::from_bits(x.load(Ordering::Relaxed)))
}

fn report(status: Status) {
    if let Status::Meters(m) = &status {
        let loud = mixer::METERS - mixer::LOUDNESS;
        let audio = m[..mixer::AUDIO_METERS]
            .iter()
            .chain(&m[loud..mixer::METERS]);
        for (dst, value) in MIX.iter().zip(audio) {
            dst.store(value.to_bits(), Ordering::Relaxed);
        }
        let start = mixer::AUDIO_METERS + modular::OUTS + 2;
        for (dst, value) in TRACE.iter().zip(&m[start..start + TRACE_LEN]) {
            dst.store(value.to_bits(), Ordering::Relaxed);
        }
    }
    if let Status::Step { n, pb, sp, bpm, .. } = status {
        // One atomic snapshot for all windows. See Studio.globalStep in Swift.
        // Eight banks plus silence. Six base-nine digits fit in 20 bits.
        let banks = [unit::OB, unit::MOD, unit::NV, unit::SQ, unit::V9, unit::P16]
            .into_iter()
            .fold(0, |acc, u| acc * 9 + ((pb >> (4 * u)) & 15).min(8));
        let part = if sp < 0 {
            0
        } else {
            (1 << 16) | (sp & 63) | (((sp >> 8) & 15) << 6) | (((sp >> 16) & 63) << 10)
        };
        POSITION.store(
            if n < 0 {
                -1
            } else {
                ((n & 0x3ffff) << 45)
                    | ((bpm.round() as i64 & 255) << 37)
                    | (i64::from(part) << 20)
                    | i64::from(banks)
            },
            Ordering::Relaxed,
        );
    }
}

#[no_mangle]
pub extern "C" fn studio_open(test_rate: u32) -> bool {
    let Ok(mut host) = HOST.lock() else {
        return false;
    };
    if host.is_some() {
        return false;
    }
    for (i, dst) in MIX.iter().enumerate() {
        let value: f32 = if i < mixer::AUDIO_METERS { 0. } else { -200. };
        dst.store(value.to_bits(), Ordering::Relaxed);
    }
    POSITION.store(-1, Ordering::Relaxed);
    *host = Some(if test_rate != 0 {
        if !matches!(test_rate, 44100 | 48000) {
            return false;
        }
        Host::Offline(Box::new(Renderer::new(test_rate as f32)))
    } else {
        let Ok(native) = Native::start(report) else {
            return false;
        };
        Host::Live(native)
    });
    true
}

#[no_mangle]
pub extern "C" fn studio_close() {
    if let Ok(mut host) = HOST.lock() {
        *host = None;
    }
}

fn push(host: &mut Host, name: &str, args: &[f64]) -> bool {
    match host {
        Host::Live(native) => native.call(name, args).is_ok(),
        Host::Offline(pair) => Msg::parse(name, args).is_some_and(|m| pair.1.calls.push(m).is_ok()),
    }
}

fn send(name: &str, args: &[f64]) -> bool {
    if let Some(ok) = export::capture_call(name, args) {
        return ok;
    }
    if take::opening(name, args) {
        return true;
    }
    let Ok(mut host) = HOST.lock() else { return false };
    let Some(host) = host.as_mut() else { return false };
    // The hold goes first, so the take can't move the control back in between.
    if let Some(hold) = take::hand(host, name, args) {
        push(host, "hold", &hold);
    }
    let ok = push(host, name, args);
    if ok { take::record(host, name, args); }
    ok
}

#[no_mangle]
pub extern "C" fn studio_play(running: bool) -> bool {
    send(if running { "start" } else { "stop" }, &[])
}

#[no_mangle]
pub extern "C" fn studio_control(control: u32, value: f64) -> bool {
    let (u, id) = match control {
        0 => (unit::GLOBAL, param::TEMPO),
        1 => (unit::GLOBAL, param::SWING),
        2 => (unit::SQ, param::SQ_TUNE),
        3 => (unit::SQ, param::SQ_CUTOFF),
        4 => (unit::SQ, param::SQ_RESONANCE),
        5 => (unit::SQ, param::SQ_ENV_MOD),
        6 => (unit::SQ, param::SQ_DECAY),
        7 => (unit::SQ, param::SQ_ACCENT),
        8 => (unit::SQ, param::SQ_DRIVE),
        9 => (unit::SQ, param::LEVEL),
        10 => (unit::SQ, param::SQ_SQUARE),
        11 => (unit::SQ, param::MUTE),
        12 => (unit::SQ, param::SQ_VOLUME),
        13 => (unit::GLOBAL, param::MASTER),
        14 => (unit::P16, param::LEVEL),
        15 => (unit::P16, param::MUTE),
        16 => (unit::P16, param::ACCENT_LEVEL),
        17 => (unit::MOD, param::LEVEL),
        18 => (unit::MOD2, param::LEVEL),
        19 => (unit::MOD, param::MUTE),
        20 => (unit::MOD2, param::MUTE),
        21 => (unit::V9, param::LEVEL),
        22 => (unit::V9, param::MUTE),
        23 => (unit::V9, param::ACCENT_LEVEL),
        _ => return false,
    };
    send("set_param", &[u as f64, id as f64, value])
}

#[no_mangle]
pub extern "C" fn sq_bank(bank: u32) -> bool {
    bank < 8 && send("select_bank", &[unit::SQ as f64, bank as f64])
}

#[no_mangle]
pub extern "C" fn sq_length(bank: u32, length: u32) -> bool {
    bank < 8
        && (1..=16).contains(&length)
        && send("set_length", &[unit::SQ as f64, bank as f64, length as f64])
}

#[no_mangle]
pub extern "C" fn sq_step(
    bank: u32,
    index: u32,
    note: u32,
    octave: i32,
    accent: bool,
    slide: bool,
    gate: bool,
) -> bool {
    bank < 8
        && index < 16
        && note <= 12
        && (-1..=1).contains(&octave)
        && send(
            "set_bass_step",
            &[
                bank as f64,
                index as f64,
                note as f64,
                octave as f64,
                accent as u8 as f64,
                slide as u8 as f64,
                gate as u8 as f64,
            ],
        )
}

#[no_mangle]
pub extern "C" fn sq_audition(note: u32, octave: i32, accent: bool) -> bool {
    note <= 12
        && (-1..=1).contains(&octave)
        && send(
            "bass_audition",
            &[note as f64, octave as f64, accent as u8 as f64],
        )
}

#[no_mangle]
pub extern "C" fn studio_position() -> i64 {
    POSITION.load(Ordering::Relaxed)
}

#[no_mangle]
pub extern "C" fn studio_test_rms(frames: u32) -> f64 {
    let Ok(mut host) = HOST.lock() else {
        return -1.;
    };
    let Some(Host::Offline(pair)) = host.as_mut() else {
        return -1.;
    };
    let mut samples = vec![0.; (frames.clamp(1, 192000) * 2) as usize];
    pair.0.render_interleaved(&mut samples, 2);
    pair.1.reclaim();
    while let Ok(status) = pair.1.status.pop() {
        report(status);
    }
    (samples.iter().map(|&x| f64::from(x).powi(2)).sum::<f64>() / samples.len() as f64).sqrt()
}

fn drum_unit(vector: bool) -> f64 {
    if vector {
        unit::V9 as f64
    } else {
        unit::P16 as f64
    }
}

#[no_mangle]
pub extern "C" fn drum_voice(vector: bool, row: u32, level: f64, tune: f64, decay: f64) -> bool {
    row < 11
        && send(
            "set_drum_voice",
            &[drum_unit(vector), row as f64, level, tune, decay],
        )
}

#[no_mangle]
pub extern "C" fn drum_hit(vector: bool, row: u32, accent: bool) -> bool {
    row < 11
        && send(
            "drum_trigger",
            &[drum_unit(vector), row as f64, accent as u8 as f64],
        )
}

#[no_mangle]
pub extern "C" fn drum_step(vector: bool, bank: u32, row: u32, index: u32, on: bool) -> bool {
    bank < 8
        && row < 12
        && index < 16
        && send(
            "set_drum_step",
            &[
                drum_unit(vector),
                bank as f64,
                row as f64,
                index as f64,
                on as u8 as f64,
            ],
        )
}

#[no_mangle]
pub extern "C" fn drum_bank(vector: bool, bank: u32) -> bool {
    bank < 8 && send("select_bank", &[drum_unit(vector), bank as f64])
}

#[no_mangle]
pub extern "C" fn drum_length(vector: bool, bank: u32, length: u32) -> bool {
    bank < 8
        && (1..=16).contains(&length)
        && send(
            "set_length",
            &[drum_unit(vector), bank as f64, length as f64],
        )
}

#[no_mangle]
pub extern "C" fn studio_rate() -> u32 {
    let Ok(host) = HOST.lock() else {
        return 0;
    };
    match host.as_ref() {
        Some(Host::Live(native)) => native.info().sample_rate,
        Some(Host::Offline(pair)) => pair.0.sample_rate() as u32,
        None => 0,
    }
}

#[no_mangle]
pub extern "C" fn rack_wire(input: u32, source: u32) -> bool {
    let id = match input {
        0..=18 => param::MOD_INPUT + input,
        19..=22 => param::MOD_GEN_INPUT + input - 19,
        23..=50 => param::MOD_EXTRA_INPUT + input - 23,
        _ => return false,
    };
    source <= modular::OUTS as u32
        && send("set_param", &[unit::MOD as f64, id as f64, source as f64])
}

#[no_mangle]
pub extern "C" fn rack_knob(index: u32, value: f64) -> bool {
    let id = match index {
        0..=20 => param::MOD_KNOB + index,
        21..=48 => param::MOD_EXTRA_KNOB + index - 21,
        _ => return false,
    };
    (0.0..=1.0).contains(&value) && send("set_param", &[unit::MOD as f64, id as f64, value])
}

#[no_mangle]
pub extern "C" fn rack_setting(id: u32, value: f64) -> bool {
    matches!(id, param::MOD_STEP..=163 | param::MOD_CHANNEL..=251 | param::MOD_ROOT..=257 | param::MOD_SAMPLE_LOOP..=361)
        && value.is_finite()
        && send("set_param", &[unit::MOD as f64, id as f64, value])
}

/// # Safety
/// The caller keeps the buffer readable for the duration of this call.
#[no_mangle]
pub unsafe extern "C" fn rack_sample(slot: u32, pcm: *const i16, frames: usize) -> bool {
    if slot >= 2 || frames > pulsar_native::MAX_FRAMES || (frames != 0 && pcm.is_null()) {
        return false;
    }
    let mut data = if frames == 0 {
        Vec::new()
    } else {
        unsafe { std::slice::from_raw_parts(pcm, frames) }.to_vec()
    };
    if export::capture_sample(slot as usize, &mut data) {
        return true;
    }
    let Ok(mut host) = HOST.lock() else {
        return false;
    };
    match host.as_mut() {
        Some(Host::Live(native)) => native.sample(slot as usize, data).is_ok(),
        Some(Host::Offline(pair)) => pair.1.calls.push(Msg::Sample(slot as usize, data)).is_ok(),
        None => false,
    }
}

#[no_mangle]
pub extern "C" fn rack_bank(bank: u32) -> bool {
    bank < 8 && send("select_bank", &[unit::MOD as f64, bank as f64])
}

// Use the engine's six-unit order. Each nibble is A–H or 15 for no bank.
#[no_mangle]
pub extern "C" fn studio_section(
    index: u32,
    bars: u32,
    tempo: f64,
    banks: u32,
    fills: u32,
    mutes: u32,
    effects: u32,
) -> bool {
    if index >= 16 || !(1..=64).contains(&bars) || (tempo != 0. && !(60.0..=200.0).contains(&tempo))
    {
        return false;
    }
    let mut args = [0.; 17];
    args[..3].copy_from_slice(&[index as f64, bars as f64, tempo]);
    for (part, packed) in [banks, fills].into_iter().enumerate() {
        for unit in 0..6 {
            let b = (packed >> (unit * 4)) & 15;
            args[3 + part * 6 + unit] = if b < 8 { b as f64 } else { 255. };
        }
    }
    args[15] = (mutes & 63) as f64;
    args[16] = (effects & 3) as f64;
    send("set_section", &args)
}

#[no_mangle]
pub extern "C" fn studio_entry(index: u32, section: u32) -> bool {
    index < 64 && section < 16 && send("set_song_entry", &[index as f64, section as f64])
}
#[no_mangle]
pub extern "C" fn studio_order_length(length: u32) -> bool {
    length <= 64 && send("set_song_length", &[length as f64])
}
#[no_mangle]
pub extern "C" fn studio_mode(mode: u32) -> bool {
    mode < 3 && send("set_mode", &[mode as f64])
}
#[no_mangle]
pub extern "C" fn studio_cue(index: u32) -> bool {
    index < 16 && send("trigger_section", &[index as f64])
}

#[no_mangle]
pub extern "C" fn nova_control(id: u32, value: f64) -> bool {
    matches!(
        id,
        param::LEVEL | param::MUTE | param::ARP | param::GATE | param::NV_LFO_RATE
            ..=param::NV_CHORUS
    ) && value.is_finite()
        && send("set_param", &[unit::NV as f64, id as f64, value])
}

#[no_mangle]
pub extern "C" fn nova_bank(bank: u32) -> bool {
    bank < 8 && send("select_bank", &[unit::NV as f64, bank as f64])
}

#[no_mangle]
pub extern "C" fn nova_length(bank: u32, length: u32) -> bool {
    bank < 8
        && (1..=16).contains(&length)
        && send("set_length", &[unit::NV as f64, bank as f64, length as f64])
}

#[no_mangle]
pub extern "C" fn nova_step(bank: u32, step: u32, count: i32, notes: u64) -> bool {
    if bank >= 8 || step >= 16 || !(-2..=6).contains(&count) || count == 0 {
        return false;
    }
    let mut args = [0.; 10];
    args[0] = bank as f64;
    args[1] = step as f64;
    args[2] = match count {
        -2 => 1.,
        -1 => 0.,
        _ => 2.,
    };
    args[3] = count.max(0) as f64;
    for (i, slot) in args[4..].iter_mut().enumerate() {
        *slot = ((notes >> (i * 8)) & 127) as f64;
    }
    send("set_chord_step", &args)
}

#[no_mangle]
pub extern "C" fn nova_note(note: u32, on: bool) -> bool {
    note < 128
        && if on {
            send("chord_note_on", &[note as f64, 0.8])
        } else {
            send("chord_note_off", &[note as f64])
        }
}

#[no_mangle]
pub extern "C" fn orbit_control(id: u32, value: f64) -> bool {
    matches!(
        id,
        param::LEVEL | param::MUTE | param::GATE | param::OB_RANGE..=param::OB_TRANSPOSE
    ) && value.is_finite()
        && send("set_param", &[unit::OB as f64, id as f64, value])
}

#[no_mangle]
pub extern "C" fn orbit_bank(bank: u32) -> bool {
    bank < 8 && send("select_bank", &[unit::OB as f64, bank as f64])
}

#[no_mangle]
pub extern "C" fn orbit_length(bank: u32, length: u32) -> bool {
    bank < 8
        && (1..=64).contains(&length)
        && send("set_length", &[unit::OB as f64, bank as f64, length as f64])
}

#[no_mangle]
pub extern "C" fn orbit_step(
    bank: u32,
    step: u32,
    note: u32,
    octave: i32,
    accent: bool,
    tie: bool,
    gate: bool,
) -> bool {
    bank < 8
        && step < 64
        && note <= 12
        && (-1..=1).contains(&octave)
        && send(
            "set_orbit_step",
            &[
                bank as f64,
                step as f64,
                note as f64,
                octave as f64,
                accent as u8 as f64,
                tie as u8 as f64,
                gate as u8 as f64,
            ],
        )
}

#[no_mangle]
pub extern "C" fn orbit_key(note: u32, on: bool) -> bool {
    note < 128
        && if on {
            send("orbit_key_on", &[note as f64, 0.85])
        } else {
            send("orbit_key_off", &[note as f64])
        }
}
