//! A shared SwiftUI front end to the same host used by Pulsar Studio.
//! Only UI calls take the lock. Core Audio never enters this bridge.
use pulsar_engine::{param, unit};
use pulsar_native::{Ends, Msg, Native, Renderer, Status};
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

fn report(status: Status) {
    if let Status::Step { n, pb, .. } = status {
        // Keep the sounding bank and global step in a single coherent snapshot.
        let banks = ((pb >> (4 * unit::SQ)) & 15) | ((pb & 15) << 4);
        POSITION.store(
            if n < 0 {
                -1
            } else {
                n * 256 + i64::from(banks)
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

fn send(name: &str, args: &[f64]) -> bool {
    let Ok(mut host) = HOST.lock() else {
        return false;
    };
    match host.as_mut() {
        Some(Host::Live(native)) => native.call(name, args).is_ok(),
        Some(Host::Offline(pair)) => {
            Msg::parse(name, args).is_some_and(|m| pair.1.calls.push(m).is_ok())
        }
        None => false,
    }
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
    while let Ok(status) = pair.1.status.pop() {
        report(status);
    }
    (samples.iter().map(|&x| f64::from(x).powi(2)).sum::<f64>() / samples.len() as f64).sqrt()
}

#[no_mangle]
pub extern "C" fn drum_voice(row: u32, level: f64, tune: f64, decay: f64) -> bool {
    row < 11
        && send(
            "set_drum_voice",
            &[unit::P16 as f64, row as f64, level, tune, decay],
        )
}

#[no_mangle]
pub extern "C" fn drum_hit(row: u32, accent: bool) -> bool {
    row < 11
        && send(
            "drum_trigger",
            &[unit::P16 as f64, row as f64, accent as u8 as f64],
        )
}

#[no_mangle]
pub extern "C" fn drum_step(bank: u32, row: u32, index: u32, on: bool) -> bool {
    bank < 8
        && row < 12
        && index < 16
        && send(
            "set_drum_step",
            &[
                unit::P16 as f64,
                bank as f64,
                row as f64,
                index as f64,
                on as u8 as f64,
            ],
        )
}

#[no_mangle]
pub extern "C" fn drum_bank(bank: u32) -> bool {
    bank < 8 && send("select_bank", &[unit::P16 as f64, bank as f64])
}

#[no_mangle]
pub extern "C" fn drum_length(bank: u32, length: u32) -> bool {
    bank < 8
        && (1..=16).contains(&length)
        && send(
            "set_length",
            &[unit::P16 as f64, bank as f64, length as f64],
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
    matches!(input, 0 | 2 | 6..=9 | 12 | 18)
        && matches!(source, 0 | 6 | 7 | 9 | 10 | 14 | 15 | 25 | 26 | 31)
        && send(
            "set_param",
            &[
                unit::MOD as f64,
                (param::MOD_INPUT + input) as f64,
                source as f64,
            ],
        )
}

#[no_mangle]
pub extern "C" fn rack_knob(index: u32, value: f64) -> bool {
    matches!(index, 0..=4 | 9 | 11 | 12)
        && (0.0..=1.0).contains(&value)
        && send(
            "set_param",
            &[unit::MOD as f64, (param::MOD_KNOB + index) as f64, value],
        )
}
