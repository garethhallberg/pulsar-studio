//! Pulsar Studio sequencing: a sample-accurate clock and step patterns.
//!
//! The clock runs on the audio thread, counting samples, so every step lands
//! on an exact sample regardless of what the UI thread is doing. Patterns can
//! be any length from 1 to 64 steps; each box loops its own pattern length
//! against the shared clock, which is what makes Reich-style phasing possible.

#![no_std]

pub const MAX_STEPS: usize = 64;

/// One step of a 303-style bass line.
#[derive(Clone, Copy, Default, PartialEq, Debug)]
pub struct NoteStep {
    /// Semitone within the octave, 0..=12.
    pub note: u8,
    /// Octave offset: -1, 0 or +1.
    pub octave: i8,
    pub accent: bool,
    pub slide: bool,
    /// false = rest.
    pub gate: bool,
}

impl NoteStep {
    pub const REST: Self = Self { note: 0, octave: 0, accent: false, slide: false, gate: false };

    /// MIDI note, relative to a base note (36 = C2 for the bass line).
    pub fn midi(&self, base: i32) -> f32 {
        (base + 12 * self.octave as i32 + self.note as i32) as f32
    }
}

#[derive(Clone, Copy)]
pub struct NotePattern {
    pub steps: [NoteStep; MAX_STEPS],
    pub len: usize,
}

impl NotePattern {
    pub const fn empty() -> Self {
        Self { steps: [NoteStep::REST; MAX_STEPS], len: 16 }
    }

    pub fn step(&self, i: usize) -> NoteStep {
        self.steps[i % self.len.max(1)]
    }
}

/// Sample-accurate step clock with swing.
///
/// `tick()` is called once per sample and returns `Some(step_index)` on the
/// sample where a 16th-note step begins. The step index counts up forever;
/// each instrument takes it modulo its own pattern length.
pub struct Clock {
    sr: f64,
    tempo: f64,
    swing: f64,
    playing: bool,
    /// Samples since start.
    pos: f64,
    /// Sample position of the next unswung step boundary.
    next_grid: f64,
    /// Index of the next step to fire.
    next_step: u64,
    /// Whether the next step's (possibly swung) trigger has fired.
    fired: bool,
}

impl Clock {
    pub const fn new() -> Self {
        Self { sr: 48_000.0, tempo: 120.0, swing: 0.0, playing: false, pos: 0.0, next_grid: 0.0, next_step: 0, fired: false }
    }

    pub fn prepare(&mut self, sample_rate: f32) {
        self.sr = sample_rate as f64;
    }

    pub fn set_tempo(&mut self, bpm: f32) {
        self.tempo = (bpm as f64).clamp(20.0, 300.0);
    }

    /// 0 = straight, 1 = full triplet-ish shuffle (odd steps delayed by up to
    /// two thirds of a step).
    pub fn set_swing(&mut self, swing: f32) {
        self.swing = (swing as f64).clamp(0.0, 0.9);
    }

    pub fn tempo(&self) -> f32 {
        self.tempo as f32
    }

    /// Samples per 16th-note step at the current tempo.
    pub fn step_samples(&self) -> f64 {
        self.sr * 60.0 / self.tempo / 4.0
    }

    pub fn start(&mut self) {
        self.playing = true;
        self.pos = 0.0;
        self.next_grid = 0.0;
        self.next_step = 0;
        self.fired = false;
    }

    pub fn stop(&mut self) {
        self.playing = false;
    }

    pub fn is_playing(&self) -> bool {
        self.playing
    }

    #[inline]
    pub fn tick(&mut self) -> Option<u64> {
        if !self.playing {
            return None;
        }
        let mut out = None;
        let step_len = self.step_samples();
        let offset = if self.next_step % 2 == 1 { self.swing * step_len * 0.66 } else { 0.0 };
        if !self.fired && self.pos >= self.next_grid + offset {
            out = Some(self.next_step);
            self.fired = true;
        }
        self.pos += 1.0;
        // Move the grid on once this step's window has passed.
        if self.fired && self.pos >= self.next_grid + step_len {
            self.next_grid += step_len;
            self.next_step += 1;
            self.fired = false;
        }
        out
    }
}

impl Default for Clock {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn steps_land_on_exact_samples() {
        let mut c = Clock::new();
        c.prepare(48_000.0);
        c.set_tempo(120.0); // 6000 samples per 16th
        c.start();
        let mut hits = [0u64; 4];
        let mut n = 0;
        for s in 0..24_001u64 {
            if let Some(_) = c.tick() {
                hits[n] = s;
                n += 1;
                if n == 4 {
                    break;
                }
            }
        }
        assert_eq!(hits, [0, 6000, 12000, 18000]);
    }

    #[test]
    fn swing_delays_odd_steps_only() {
        let mut c = Clock::new();
        c.prepare(48_000.0);
        c.set_tempo(120.0);
        c.set_swing(0.5); // 0.5 * 6000 * 0.66 = 1980
        c.start();
        let mut hits = [0u64; 3];
        let mut n = 0;
        for s in 0..20_000u64 {
            if c.tick().is_some() {
                hits[n] = s;
                n += 1;
                if n == 3 {
                    break;
                }
            }
        }
        assert_eq!(hits, [0, 7980, 12000]);
    }

    #[test]
    fn odd_length_patterns_wrap() {
        let mut p = NotePattern::empty();
        p.len = 7;
        p.steps[0] = NoteStep { note: 3, octave: 0, accent: false, slide: false, gate: true };
        assert_eq!(p.step(7).note, 3);
        assert_eq!(p.step(14).note, 3);
        assert!(!p.step(8).gate);
    }
}
