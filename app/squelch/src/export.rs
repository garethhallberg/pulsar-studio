//! Capture one synchronous session sync on the calling thread. The worker
//! owns the resulting calls and PCM, and never needs the live host lock.
use pulsar_native::{mixdown, Call};
use std::{
    cell::RefCell,
    ffi::{c_char, CStr},
    path::Path,
    sync::{
        atomic::{AtomicBool, AtomicU32, Ordering},
        Mutex,
    },
};

#[derive(Default)]
struct Snapshot {
    calls: Vec<Call>,
    events: Vec<(f64, Call)>,
    samples: [Vec<i16>; 2],
}
thread_local! {
    static CAPTURE: RefCell<Option<Snapshot>> = const { RefCell::new(None) };
}
static JOB: Mutex<Option<Snapshot>> = Mutex::new(None);
static CANCEL: AtomicBool = AtomicBool::new(false);
static PROGRESS: AtomicU32 = AtomicU32::new(0);

pub(super) fn capture_call(name: &str, args: &[f64]) -> Option<bool> {
    CAPTURE.with_borrow_mut(|slot| {
        let snapshot = slot.as_mut()?;
        Some(Call::parse(name, args).is_some_and(|call| {
            snapshot.calls.push(call);
            true
        }))
    })
}
pub(super) fn capture_sample(slot: usize, data: &mut Vec<i16>) -> bool {
    CAPTURE.with_borrow_mut(|job| {
        job.as_mut().is_some_and(|snapshot| {
            snapshot.samples[slot] = std::mem::take(data);
            true
        })
    })
}

#[no_mangle]
pub extern "C" fn wav_begin() -> bool {
    CAPTURE.with_borrow_mut(|slot| {
        if slot.is_some() || !JOB.try_lock().is_ok_and(|job| job.is_none()) {
            return false;
        }
        *slot = Some(Snapshot::default());
        true
    })
}

#[no_mangle]
pub extern "C" fn wav_finish(valid: bool) -> bool {
    let Some(snapshot) = CAPTURE.take() else {
        return false;
    };
    let Ok(mut job) = JOB.try_lock() else {
        return false;
    };
    if !valid || job.is_some() || snapshot.calls.is_empty() {
        return false;
    }
    CANCEL.store(false, Ordering::Relaxed);
    PROGRESS.store(0, Ordering::Relaxed);
    *job = Some(snapshot);
    true
}

#[no_mangle]
pub extern "C" fn wav_progress() -> f64 {
    PROGRESS.load(Ordering::Relaxed) as f64 / 1000.0
}
#[no_mangle]
pub extern "C" fn wav_cancel() {
    CANCEL.store(true, Ordering::Relaxed);
}

#[repr(C)]
pub struct WavSummary {
    seconds: f64,
    tail: f64,
    peak: f64,
    true_peak: f64,
    lufs: f64,
}

#[repr(i32)]
pub enum WavResult {
    Complete,
    Cancelled,
    TooLong,
    WriteFailed,
    Invalid,
}

/// # Safety
/// path must point to a NUL-terminated UTF-8 filename from the save panel.
/// out must be writable for one WavSummary until this returns.
#[no_mangle]
pub unsafe extern "C" fn wav_render(
    path: *const c_char,
    rate: u32,
    bits: u16,
    bars: u32,
    tail: bool,
    target: f64,
    out: *mut WavSummary,
) -> WavResult {
    use WavResult::*;
    // Keep this export-only lock until the file is published. A second
    // request cannot reset cancellation while the first is writing.
    let Ok(mut slot) = JOB.try_lock() else {
        return Invalid;
    };
    let Some(job) = slot.take() else {
        return Invalid;
    };
    if path.is_null()
        || out.is_null()
        || !matches!(rate, 44100 | 48000)
        || !matches!(bits, 16 | 24)
        || !(1..=4096).contains(&bars)
        || (target != 0. && !(-30.0..=-5.0).contains(&target))
    {
        return Invalid;
    }
    let Ok(path) = unsafe { CStr::from_ptr(path) }.to_str() else {
        return Invalid;
    };
    let path = Path::new(path);
    if !path
        .extension()
        .is_some_and(|ext| ext.eq_ignore_ascii_case("wav"))
    {
        return Invalid;
    }
    let spec = mixdown::Spec {
        sample_rate: rate,
        bars,
        bits,
        max_tail: if tail { 10. } else { 0. },
        target_lufs: (target != 0.).then_some(target as f32),
    };
    let Some((audio, s)) = mixdown::render_cancellable(
        &job.calls,
        &job.events,
        spec,
        None,
        [&job.samples[0], &job.samples[1]],
        &CANCEL,
        |p| PROGRESS.store((p * 950.) as u32, Ordering::Relaxed),
    ) else {
        return Cancelled;
    };
    if s.truncated {
        return TooLong;
    }
    if let Err(e) = mixdown::write_wav_cancellable(path, &audio, rate, bits, &CANCEL) {
        return if e.kind() == std::io::ErrorKind::Interrupted {
            Cancelled
        } else {
            WriteFailed
        };
    }
    unsafe {
        out.write(WavSummary {
            seconds: s.seconds,
            tail: s.tail,
            peak: s.peak_db.into(),
            true_peak: s.true_peak_db.into(),
            lufs: s.lufs.into(),
        })
    };
    PROGRESS.store(1000, Ordering::Relaxed);
    Complete
}

pub(super) fn performance(initial: Vec<Call>, events: Vec<(f64, Call)>) -> bool {
    CAPTURE.with_borrow_mut(|slot| {
        let Some(snapshot) = slot else { return false };
        snapshot.calls.extend(initial);
        snapshot.events = events;
        true
    })
}
