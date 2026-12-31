//! The control thread collects accepted moves. No recording buffers or
//! file data are managed by the real-time callback.
use super::{export, Host, HOST};
use pulsar_engine::{calls::NAMES, hands::{Hands, CONTROLS}, param, unit};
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
                    && index(b, param::PEDAL_LAST)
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

// The step each control goes back to the take, as in `pulsar_engine::hands`. Only the
// UI thread keeps this copy, so the panels can ask who is moving a control. None when
// no take is playing.
thread_local! { static HANDS: RefCell<Option<Vec<f64>>> = const { RefCell::new(None) }; }

/// While recording, a control you let go of returns to the earlier passes after a beat,
/// the same gap that ends a movement when the passes are joined.
const RECORDING_HOLD: f64 = 4.;

/// Note that a call from the panels moves a control, and say how to hold it.
pub(super) fn hand(host: &Host, name: &str, args: &[f64]) -> Option<[f64; 2]> {
    HANDS.with_borrow_mut(|hands| {
        if matches!(name, "start" | "stop") {
            *hands = None;
        }
        let hands = hands.as_mut()?;
        let control = Hands::control(&Call::parse(name, args)?)?;
        let recording = CAPTURE.with_borrow(|c| matches!(c, Capture::Recording(_)));
        let steps = if recording { RECORDING_HOLD } else { 0. };
        hands[control] = if recording { position(host) + steps } else { f64::INFINITY };
        Some([control as f64, steps])
    })
}

/// The step a control goes back to the take. Zero if you haven't moved it, infinity if
/// it is yours until Stop.
#[no_mangle]
pub extern "C" fn take_hand(kind: u32, a: f64, b: f64) -> f64 {
    let control = Call::from_id(kind, &[a, b, 0., 0., 0.]).and_then(|c| Hands::control(&c));
    HANDS.with_borrow(|hands| match (hands, control) {
        (Some(hands), Some(c)) => hands[c],
        _ => 0.,
    })
}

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
    period: f64,
) -> bool {
    if !(0.0..=1_000_000.).contains(&period) || (exporting && period != 0.) || !(-1..64).contains(&entry) || (exporting && entry != -1) {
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
    let playing = match host.as_mut() {
        Some(Host::Live(native)) => native.performance(initial, events, entry, period),
        Some(Host::Offline(pair)) => pair
            .1
            .calls
            .push(Msg::Performance(initial, events, entry, period))
            .is_ok(),
        None => false,
    };
    if playing {
        HANDS.set(Some(vec![0.; CONTROLS]));
    }
    playing
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{mixer_control, studio_control, studio_open, studio_play, studio_test_rms};

    fn row(at: f64, kind: u32, args: [f64; 5]) -> TakeRow {
        TakeRow { at, kind, args }
    }

    // One test, because every call shares the same host.
    #[test]
    fn a_control_you_move_is_yours() {
        const MASTER: f64 = param::MASTER as f64;
        let global = unit::GLOBAL as f64;
        assert!(studio_open(48000));
        assert!(studio_control(0, 120.)); // 6,000 frames to a step.
        assert!(crate::drum_step(false, 0, 0, 0, true) && studio_control(13, 0.5));
        for step in [4, 8, 12] {
            assert!(crate::drum_step(false, 0, 0, step, true));
        }
        let opening = [row(0., 0, [global, MASTER, 0.5, 0., 0.])];
        let fade = [row(8., 0, [global, MASTER, 0., 0., 0.]), row(24., 0, [global, MASTER, 0.5, 0., 0.])];
        let play = || unsafe { take_play(opening.as_ptr(), 1, fade.as_ptr(), 2, false, -1, 0.) };
        let hand = || take_hand(0, global, MASTER);
        let quiet = |rms: f64| rms < 0.0001;

        // Left alone, the take fades the master and brings it back.
        assert!(play());
        assert!(!quiet(studio_test_rms(24_000)) && hand() == 0.);
        studio_test_rms(48_000);
        assert!(quiet(studio_test_rms(48_000)));
        studio_test_rms(48_000);
        assert!(!quiet(studio_test_rms(48_000)));
        assert!(studio_play(false));
        studio_test_rms(48_000);

        // Move it, and the fade never comes. Other controls still belong to the take.
        assert!(play());
        studio_test_rms(24_000);
        assert!(studio_control(13, 0.4) && hand() == f64::INFINITY);
        assert_eq!(take_hand(0, 0., param::PAN as f64), 0.);
        studio_test_rms(48_000);
        assert!(!quiet(studio_test_rms(48_000)));

        // Playing again hands it back.
        assert!(studio_play(false) && hand() == 0.);
        assert!(play());
        studio_test_rms(72_000);
        assert!(quiet(studio_test_rms(48_000)));
        assert!(studio_play(false));

        // While recording it goes back a beat after you let go.
        take_begin();
        assert!(unsafe { take_read(std::ptr::null_mut(), 0, true) });
        assert!(play());
        studio_test_rms(12_000);
        assert!(studio_control(13, 0.4));
        assert!((hand() - 6.).abs() < 0.1, "{}", hand());
        studio_test_rms(60_000);
        assert!(quiet(studio_test_rms(48_000)));
        assert!(mixer_control(2, param::PAN, 0.2));
        assert_eq!(take_count(), 2, "holds must stay out of the take");
        assert!(studio_play(false));
        crate::studio_close();
    }
}
