//! The Pulsar engine as seen from the browser.
//!
//! `Engine` ties the clock, a pattern and a voice together and renders audio.
//! It's plain Rust, so the native renderer and tests use it directly. On
//! `wasm32` the `extern "C"` functions below expose it to an AudioWorklet with
//! no binding generator: the worklet calls `process(128)` and copies 128
//! floats out of linear memory at `out_ptr()`.
//!
//! The worklet is single-threaded and owns the one engine instance, so a
//! `static mut` behind these functions is sound in practice.

#![cfg_attr(target_arch = "wasm32", no_std)]

use pulsar_dsp::{Voice303, Voice303Params};
use pulsar_seq::{Clock, NotePattern, NoteStep, MAX_STEPS};

pub const BLOCK: usize = 128;
const BASE_NOTE: i32 = 36; // C2
const GATE_FRACTION: f64 = 0.55;

pub mod param {
    pub const CUTOFF: u32 = 0;
    pub const RESONANCE: u32 = 1;
    pub const ENV_MOD: u32 = 2;
    pub const DECAY: u32 = 3;
    pub const ACCENT: u32 = 4;
    pub const DRIVE: u32 = 5;
    pub const VOLUME: u32 = 6;
    pub const SQUARE: u32 = 7;
    pub const TUNE: u32 = 8;
    pub const TEMPO: u32 = 9;
    pub const SWING: u32 = 10;
}

pub struct Engine {
    clock: Clock,
    voice: Voice303,
    pattern: NotePattern,
    /// Samples until the current note's gate closes; `u32::MAX` = held (slide).
    gate_left: u32,
    current_step: i32,
}

impl Engine {
    pub const fn new() -> Self {
        Self { clock: Clock::new(), voice: Voice303::new(), pattern: NotePattern::empty(), gate_left: 0, current_step: -1 }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.clock.prepare(sample_rate);
        self.voice.prepare(sample_rate);
    }

    pub fn set_param(&mut self, id: u32, v: f32) {
        let mut p: Voice303Params = self.voice.params();
        match id {
            param::CUTOFF => p.cutoff = v,
            param::RESONANCE => p.resonance = v,
            param::ENV_MOD => p.env_mod = v,
            param::DECAY => p.decay = v,
            param::ACCENT => p.accent = v,
            param::DRIVE => p.drive = v,
            param::VOLUME => p.volume = v,
            param::SQUARE => p.square = v >= 0.5,
            param::TUNE => p.tune = v,
            param::TEMPO => return self.clock.set_tempo(v),
            param::SWING => return self.clock.set_swing(v),
            _ => return,
        }
        self.voice.set_params(p);
    }

    pub fn set_step(&mut self, i: usize, step: NoteStep) {
        if i < MAX_STEPS {
            self.pattern.steps[i] = step;
        }
    }

    pub fn set_length(&mut self, len: usize) {
        self.pattern.len = len.clamp(1, MAX_STEPS);
    }

    pub fn start(&mut self) {
        self.clock.start();
    }

    pub fn stop(&mut self) {
        self.clock.stop();
        self.voice.silence();
        self.gate_left = 0;
        self.current_step = -1;
    }

    pub fn current_step(&self) -> i32 {
        self.current_step
    }

    fn on_step(&mut self, n: u64) {
        let len = self.pattern.len.max(1);
        let i = (n % len as u64) as usize;
        self.current_step = i as i32;
        let st = self.pattern.step(i);
        if !st.gate {
            return;
        }
        let prev = self.pattern.step((i + len - 1) % len);
        let next = self.pattern.step(i + 1);
        let slide_in = n > 0 && prev.gate && prev.slide;
        self.voice.note_on(st.midi(BASE_NOTE), st.accent, slide_in);
        self.gate_left = if st.slide && next.gate {
            u32::MAX
        } else {
            (self.clock.step_samples() * GATE_FRACTION) as u32
        };
    }

    /// Render `out.len()` samples.
    pub fn process(&mut self, out: &mut [f32]) {
        for o in out.iter_mut() {
            if let Some(n) = self.clock.tick() {
                self.on_step(n);
            }
            if self.gate_left != 0 && self.gate_left != u32::MAX {
                self.gate_left -= 1;
                if self.gate_left == 0 {
                    self.voice.gate_off();
                }
            }
            *o = self.voice.tick();
        }
    }
}

impl Default for Engine {
    fn default() -> Self {
        Self::new()
    }
}

// ---------------------------------------------------------------------------
// WebAssembly exports
// ---------------------------------------------------------------------------

#[cfg(target_arch = "wasm32")]
mod exports {
    use super::*;
    use core::ptr::addr_of_mut;

    static mut ENGINE: Engine = Engine::new();
    static mut OUT: [f32; BLOCK] = [0.0; BLOCK];

    #[inline]
    fn engine() -> &'static mut Engine {
        // SAFETY: the AudioWorklet is single-threaded and owns the only instance.
        unsafe { &mut *addr_of_mut!(ENGINE) }
    }

    #[no_mangle]
    pub extern "C" fn init(sample_rate: f32) {
        engine().prepare(sample_rate);
    }

    #[no_mangle]
    pub extern "C" fn out_ptr() -> *const f32 {
        addr_of_mut!(OUT) as *const f32
    }

    #[no_mangle]
    pub extern "C" fn process(frames: u32) {
        let n = (frames as usize).min(BLOCK);
        let out = unsafe { &mut *addr_of_mut!(OUT) };
        engine().process(&mut out[..n]);
    }

    #[no_mangle]
    pub extern "C" fn set_param(id: u32, value: f32) {
        engine().set_param(id, value);
    }

    #[no_mangle]
    pub extern "C" fn set_step(i: u32, note: u32, octave: i32, accent: u32, slide: u32, gate: u32) {
        engine().set_step(
            i as usize,
            NoteStep { note: note.min(12) as u8, octave: octave.clamp(-1, 1) as i8, accent: accent != 0, slide: slide != 0, gate: gate != 0 },
        );
    }

    #[no_mangle]
    pub extern "C" fn set_length(len: u32) {
        engine().set_length(len as usize);
    }

    #[no_mangle]
    pub extern "C" fn start() {
        engine().start();
    }

    #[no_mangle]
    pub extern "C" fn stop() {
        engine().stop();
    }

    #[no_mangle]
    pub extern "C" fn current_step() -> i32 {
        engine().current_step()
    }

    #[panic_handler]
    fn panic(_: &core::panic::PanicInfo) -> ! {
        core::arch::wasm32::unreachable()
    }
}
