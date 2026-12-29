//! The control thread collects accepted moves. No recording buffers or
//! file data are managed by the real-time callback.
use super::{export, Host, HOST};
use pulsar_engine::{calls::NAMES, param, unit};
use pulsar_native::{Call, Msg};
use std::cell::RefCell;

const MAX_MOVES: usize = 100_000;
const MAX_INITIAL: usize = 2048;
#[repr(C)]
#[derive(Clone, Copy)]
pub struct TakeRow {
    at: f64,
    kind: u32,
    args: [f64; 5],
}

impl TakeRow {
    fn parse(self, initial: bool) -> Option<Call> {
        if !(0.0..=1_000_000.).contains(&self.at) || self.args.iter().any(|v| !v.is_finite()) {
            return None;
        }
        let [a, b, c, d, e] = self.args;
        let index = |x: f64, max: u32| x.fract() == 0. && (0.0..=max as f64).contains(&x);
        let normal = |x: f64| (0.0..=1.).contains(&x);
        let call = Call::from_id(self.kind, &self.args)?;
        let allowed = match call {
            Call::SetParam { unit: u, id, .. } => {
                (index(a, unit::MOD2) || a == 255.)
                    && index(b, param::INSERT_LAST)
                    && !(u == unit::MOD && (param::MOD_STEP..param::MOD_STEP + 64).contains(&id))
                    && (if u == unit::GLOBAL && id == param::TEMPO {
                        (20.0..=300.).contains(&c)
                    } else if u == unit::MOD && id == param::MOD_SEED {
                        index(c, u32::MAX)
                    } else {
                        c.abs() <= 100_000.
                    })
            }
            Call::SetDrumVoice { .. } => {
                index(a, 1) && index(b, 10) && normal(c) && normal(d) && normal(e)
            }
            Call::SelectBank { .. } => index(a, unit::MOD) && index(b, 7),
            Call::SetMode(_) => index(a, 2),
            Call::TriggerSection(_) => index(a, 15),
            Call::DrumTrigger { .. } => !initial && index(a, 1) && index(b, 10) && index(c, 1),
            Call::ChordNoteOn { .. } | Call::OrbitKeyOn { .. } => {
                !initial && index(a, 127) && normal(b)
            }
            Call::ChordNoteOff(_) | Call::OrbitKeyOff(_) => !initial && index(a, 127),
            _ => false,
        };
        allowed.then_some(call)
    }
}

#[no_mangle]
pub extern "C" fn take_valid(row: TakeRow, initial: bool) -> bool {
    row.parse(initial).is_some()
}

#[derive(Default)]
enum Capture {
    #[default]
    Idle,
    Opening(Vec<TakeRow>),
    Recording(Vec<TakeRow>),
}
thread_local! { static CAPTURE: RefCell<Capture> = const { RefCell::new(Capture::Idle) }; }

fn position(host: &Host) -> f64 {
    match host {
        Host::Live(native) => native.position(),
        Host::Offline(pair) => pair.1.position(),
    }
}
#[no_mangle]
pub extern "C" fn take_position() -> f64 {
    HOST.lock()
        .ok()
        .and_then(|h| h.as_ref().map(position))
        .unwrap_or(0.)
}

fn row(name: &str, args: &[f64], at: f64, initial: bool) -> Option<TakeRow> {
    let kind = NAMES.iter().position(|n| *n == name)? as u32;
    let mut r = TakeRow {
        at,
        kind,
        args: [0.; 5],
    };
    r.args.get_mut(..args.len())?.copy_from_slice(args);
    r.parse(initial)?;
    Some(r)
}

pub(super) fn opening(name: &str, args: &[f64]) -> bool {
    CAPTURE.with_borrow_mut(|capture| {
        let Capture::Opening(rows) = capture else {
            return false;
        };
        if let Some(r) = row(name, args, 0., true) {
            rows.push(r);
        }
        true
    })
}

pub(super) fn record(host: &Host, name: &str, args: &[f64]) {
    CAPTURE.with_borrow_mut(|capture| {
        let Capture::Recording(rows) = capture else {
            return;
        };
        // Keep one sentinel row so the UI can reject an overflowing take.
        if rows.len() <= MAX_MOVES {
            if let Some(r) = row(name, args, position(host), false) {
                rows.push(r);
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn take_begin() {
    CAPTURE.set(Capture::Opening(Vec::new()));
}

#[no_mangle]
pub extern "C" fn take_count() -> usize {
    CAPTURE.with_borrow(|c| match c {
        Capture::Idle => 0,
        Capture::Opening(v) | Capture::Recording(v) => v.len(),
    })
}

/// # Safety
/// out must be writable for count rows unless count is zero.
#[no_mangle]
pub unsafe extern "C" fn take_read(out: *mut TakeRow, count: usize, begin_events: bool) -> bool {
    let (rows, max) = match (CAPTURE.take(), begin_events) {
        (Capture::Opening(v), true) => (v, MAX_INITIAL),
        (Capture::Recording(v), false) => (v, MAX_MOVES),
        _ => return false,
    };
    if rows.len() != count || count > max || (count > 0 && out.is_null()) {
        return false;
    }
    if count > 0 {
        unsafe { std::ptr::copy_nonoverlapping(rows.as_ptr(), out, count) };
    }
    if begin_events {
        CAPTURE.set(Capture::Recording(Vec::new()));
    }
    true
}

/// # Safety
/// Both arrays must be readable for their declared lengths.
#[no_mangle]
pub unsafe extern "C" fn take_play(
    opening: *const TakeRow,
    n: usize,
    events: *const TakeRow,
    count: usize,
    exporting: bool,
    entry: i32,
) -> bool {
    if !(-1..64).contains(&entry) || (exporting && entry != -1) {
        return false;
    }
    let entry = (entry >= 0).then_some(entry as usize);
    if n > MAX_INITIAL
        || (count == 0 && entry.is_none())
        || count > MAX_MOVES
        || (count > 0 && events.is_null())
        || (n > 0 && opening.is_null())
    {
        return false;
    }
    let opening = if n == 0 {
        &[]
    } else {
        unsafe { std::slice::from_raw_parts(opening, n) }
    };
    let events = if count == 0 {
        &[]
    } else {
        unsafe { std::slice::from_raw_parts(events, count) }
    };
    let Some(initial) = opening
        .iter()
        .map(|r| r.parse(true))
        .collect::<Option<Vec<_>>>()
    else {
        return false;
    };
    let Some(events) = events
        .iter()
        .map(|r| Some((r.at, r.parse(false)?)))
        .collect::<Option<Vec<_>>>()
    else {
        return false;
    };
    if !events.windows(2).all(|pair| pair[0].0 <= pair[1].0) {
        return false;
    }
    if exporting {
        return export::performance(initial, events);
    }
    let Ok(mut host) = HOST.lock() else {
        return false;
    };
    match host.as_mut() {
        Some(Host::Live(native)) => native.performance(initial, events, entry),
        Some(Host::Offline(pair)) => pair
            .1
            .calls
            .push(Msg::Performance(initial, events, entry))
            .is_ok(),
        None => false,
    }
}
