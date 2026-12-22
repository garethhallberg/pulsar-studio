//! A single-window SwiftUI front end to the same host used by Pulsar Studio.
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
        let bank = (pb >> (4 * unit::SQ)) & 15;
        POSITION.store(
            if n < 0 { -1 } else { n * 16 + i64::from(bank) },
            Ordering::Relaxed,
        );
    }
}

#[no_mangle]
pub extern "C" fn sq_open(offline: bool) -> bool {
    let Ok(mut host) = HOST.lock() else {
        return false;
    };
    if host.is_some() {
        return false;
    }
    POSITION.store(-1, Ordering::Relaxed);
    *host = Some(if offline {
        Host::Offline(Box::new(Renderer::new(48000.)))
    } else {
        let Ok(native) = Native::start(report) else {
            return false;
        };
        Host::Live(native)
    });
    true
}

#[no_mangle]
pub extern "C" fn sq_close() {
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
pub extern "C" fn sq_play(running: bool) -> bool {
    send(if running { "start" } else { "stop" }, &[])
}

#[no_mangle]
pub extern "C" fn sq_control(control: u32, value: f64) -> bool {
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
pub extern "C" fn sq_position() -> i64 {
    POSITION.load(Ordering::Relaxed)
}

#[no_mangle]
pub extern "C" fn sq_test_rms(frames: u32) -> f64 {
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
