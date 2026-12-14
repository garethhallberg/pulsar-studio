//! The Pulsar engine for the browser: `extern "C"` exports over
//! `pulsar_engine::Engine`, for an AudioWorklet to call without any binding
//! generator. The worklet calls `process(128)` and copies 128 floats per
//! channel out of linear memory at `out_l_ptr()` / `out_r_ptr()`.
//!
//! The worklet is single-threaded and owns the one engine instance, so the
//! `static mut` behind these functions is sound in practice.

#![cfg_attr(target_arch = "wasm32", no_std)]

pub use pulsar_engine::{param, unit, Engine};

pub const BLOCK: usize = 128;

#[cfg(target_arch = "wasm32")]
mod exports {
    use super::*;
    use core::ptr::addr_of_mut;
    use pulsar_seq::NoteStep;

    use core::mem::MaybeUninit;

    // Uninitialised (so it costs nothing in the binary) until `init`.
    static mut ENGINE: MaybeUninit<Engine> = MaybeUninit::uninit();
    static mut OUT_L: [f32; BLOCK] = [0.0; BLOCK];
    static mut OUT_R: [f32; BLOCK] = [0.0; BLOCK];

    #[inline]
    fn engine() -> &'static mut Engine {
        // SAFETY: the AudioWorklet is single-threaded, owns the only instance,
        // and calls `init` before anything else.
        unsafe { (*addr_of_mut!(ENGINE)).assume_init_mut() }
    }

    fn step(note: u32, octave: i32, accent: u32, slide: u32, gate: u32) -> NoteStep {
        NoteStep { note: note.min(12) as u8, octave: octave.clamp(-1, 1) as i8, accent: accent != 0, slide: slide != 0, gate: gate != 0 }
    }

    #[no_mangle]
    pub extern "C" fn init(sample_rate: f32) {
        unsafe { Engine::init_at((*addr_of_mut!(ENGINE)).as_mut_ptr()) };
        engine().prepare(sample_rate);
    }

    #[no_mangle]
    pub extern "C" fn out_l_ptr() -> *const f32 {
        addr_of_mut!(OUT_L) as *const f32
    }

    #[no_mangle]
    pub extern "C" fn out_r_ptr() -> *const f32 {
        addr_of_mut!(OUT_R) as *const f32
    }

    #[no_mangle]
    pub extern "C" fn process(frames: u32) {
        let n = (frames as usize).min(BLOCK);
        let (l, r) = unsafe { (&mut *addr_of_mut!(OUT_L), &mut *addr_of_mut!(OUT_R)) };
        engine().process(&mut l[..n], &mut r[..n]);
    }

    #[no_mangle]
    pub extern "C" fn set_param(unit: u32, id: u32, value: f32) {
        engine().set_param(unit, id, value);
    }

    #[no_mangle]
    pub extern "C" fn set_drum_voice(unit: u32, voice: u32, level: f32, tune: f32, decay: f32) {
        engine().set_drum_voice(unit, voice as usize, level, tune, decay);
    }

    #[no_mangle]
    pub extern "C" fn set_drum_step(unit: u32, bank: u32, row: u32, step: u32, on: u32) {
        engine().set_drum_step(unit, bank as usize, row as usize, step as usize, on != 0);
    }

    #[no_mangle]
    pub extern "C" fn set_length(unit: u32, bank: u32, len: u32) {
        engine().set_length(unit, bank as usize, len as usize);
    }

    #[no_mangle]
    pub extern "C" fn select_bank(unit: u32, bank: u32) {
        engine().select_bank(unit, bank as usize);
    }

    #[no_mangle]
    pub extern "C" fn set_mode(mode: u32) {
        engine().set_mode(mode);
    }

    /// Banks and fills are 0..7, or 255 for none.
    #[allow(clippy::too_many_arguments)]
    #[no_mangle]
    pub extern "C" fn set_section(
        i: u32, bars: u32, tempo: f32,
        b0: u32, b1: u32, b2: u32, b3: u32, b4: u32, b5: u32,
        f0: u32, f1: u32, f2: u32, f3: u32, f4: u32, f5: u32,
        mutes: u32, fx: u32,
    ) {
        let b = [b0, b1, b2, b3, b4, b5].map(|x| x.min(255) as u8);
        let f = [f0, f1, f2, f3, f4, f5].map(|x| x.min(255) as u8);
        engine().set_section(i as usize, bars, tempo, b, f, mutes, fx);
    }

    #[no_mangle]
    pub extern "C" fn set_song_length(n: u32) {
        engine().set_song_length(n as usize);
    }

    #[no_mangle]
    pub extern "C" fn set_song_entry(i: u32, section: u32) {
        engine().set_song_entry(i as usize, section as usize);
    }

    #[no_mangle]
    pub extern "C" fn trigger_section(section: u32) {
        engine().trigger_section(section as usize);
    }

    /// Schedule call number `id` (see `pulsar_engine::calls::NAMES`) for
    /// song position `at` (16th steps since Start). Unused arguments are 0.
    /// Returns 1 if queued.
    #[allow(clippy::too_many_arguments)]
    #[no_mangle]
    pub extern "C" fn schedule(
        at: f64, id: u32,
        a0: f64, a1: f64, a2: f64, a3: f64, a4: f64, a5: f64, a6: f64,
        a7: f64, a8: f64, a9: f64, a10: f64, a11: f64, a12: f64,
    ) -> u32 {
        let a = [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12];
        match pulsar_engine::calls::Call::from_id(id, &a) {
            Some(c) => engine().schedule(at, c) as u32,
            None => 0,
        }
    }

    /// Song position in 16th steps since Start, or -1 when stopped.
    #[no_mangle]
    pub extern "C" fn position() -> f64 {
        engine().position()
    }

    #[no_mangle]
    pub extern "C" fn song_position() -> i32 {
        engine().song_position()
    }

    #[no_mangle]
    pub extern "C" fn queued_section() -> i32 {
        engine().queued_section()
    }

    #[no_mangle]
    pub extern "C" fn playing_banks() -> u32 {
        engine().playing_banks()
    }

    #[no_mangle]
    pub extern "C" fn tempo() -> f32 {
        engine().tempo()
    }

    #[no_mangle]
    pub extern "C" fn drum_trigger(unit: u32, voice: u32, accent: u32) {
        engine().drum_trigger(unit, voice as usize, accent != 0);
    }

    #[no_mangle]
    pub extern "C" fn set_bass_step(bank: u32, i: u32, note: u32, octave: i32, accent: u32, slide: u32, gate: u32) {
        engine().set_bass_step(bank as usize, i as usize, step(note, octave, accent, slide, gate));
    }

    #[no_mangle]
    pub extern "C" fn set_orbit_step(bank: u32, i: u32, note: u32, octave: i32, accent: u32, tie: u32, gate: u32) {
        engine().set_orbit_step(bank as usize, i as usize, step(note, octave, accent, tie, gate));
    }

    #[no_mangle]
    pub extern "C" fn orbit_key_on(note: i32, velocity: f32) {
        engine().orbit_key_on(note, velocity);
    }

    #[no_mangle]
    pub extern "C" fn orbit_key_off(note: i32) {
        engine().orbit_key_off(note);
    }

    #[no_mangle]
    pub extern "C" fn bass_audition(note: u32, octave: i32, accent: u32) {
        engine().bass_audition(step(note, octave, accent, 0, 1));
    }

    #[allow(clippy::too_many_arguments)]
    #[no_mangle]
    pub extern "C" fn set_chord_step(bank: u32, i: u32, kind: u32, count: u32, n0: u32, n1: u32, n2: u32, n3: u32, n4: u32, n5: u32) {
        let notes = [n0, n1, n2, n3, n4, n5].map(|n| n.min(127) as u8);
        engine().set_chord_step(bank as usize, i as usize, Engine::chord_step_from(kind, notes, count));
    }

    #[no_mangle]
    pub extern "C" fn chord_note_on(note: i32, velocity: f32) {
        engine().chord_note_on(note, velocity);
    }

    #[no_mangle]
    pub extern "C" fn chord_note_off(note: i32) {
        engine().chord_note_off(note);
    }

    #[no_mangle]
    pub extern "C" fn start() {
        engine().start();
    }

    #[no_mangle]
    pub extern "C" fn stop() {
        engine().stop();
    }

    static mut METER_OUT: [f32; pulsar_engine::mixer::METERS] = [0.0; pulsar_engine::mixer::METERS];

    /// Take the meter peaks since the last call into a buffer and return it:
    /// L/R per unit, master L/R, compressor and limiter reduction in dB.
    #[no_mangle]
    pub extern "C" fn take_meters() -> *const f32 {
        let m = *engine().take_meters();
        unsafe {
            *addr_of_mut!(METER_OUT) = m;
            addr_of_mut!(METER_OUT) as *const f32
        }
    }

    #[no_mangle]
    pub extern "C" fn meter_count() -> u32 {
        pulsar_engine::mixer::METERS as u32
    }

    #[no_mangle]
    pub extern "C" fn current_step() -> i32 {
        engine().current_step() as i32
    }

    #[panic_handler]
    fn panic(_: &core::panic::PanicInfo) -> ! {
        core::arch::wasm32::unreachable()
    }
}
