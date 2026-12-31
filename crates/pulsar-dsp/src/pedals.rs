//! Insert pedals: Scorch, a valve-style overdrive, and Swirl, a phaser.

use crate::fx::db_to_gain;
use crate::math::{clamp, expf, powf, sinf, sqrtf, tanf, PI};
use crate::smooth::Smoothed;

/// Where the song is, for pedals that keep time with it.
#[derive(Clone, Copy)]
pub struct Beat {
    /// Sixteenth notes since Start, or negative when stopped.
    pub position: f64,
    /// Samples in a sixteenth note.
    pub step: f64,
}

impl Beat {
    pub const STOPPED: Self = Self { position: -1.0, step: 6000.0 };
}

/// Keeps a pedal's numbers out of the denormal range while its input is silent.
const HUSH: f32 = 1e-18;

/// Overdrive. The clipper works on the area under its curve rather than on
/// single samples, which keeps hard settings from adding false high notes.
pub struct Scorch {
    sr: f32,
    drive: f32,
    gain: Smoothed,
    post: Smoothed,
    tone: Smoothed,
    bass: f32,
    last: [f32; 2],
    low: [f32; 2],
    fizz: [[f32; 2]; 2],
    dc: [f32; 2],
    dc_coef: f32,
    heat: f32,
}

impl Scorch {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            drive: 0.5,
            gain: Smoothed::new(1.0),
            post: Smoothed::new(1.0),
            tone: Smoothed::new(0.3),
            bass: 0.02,
            last: [0.0; 2],
            low: [0.0; 2],
            fizz: [[0.0; 2]; 2],
            dc: [0.0; 2],
            dc_coef: 0.001,
            heat: 0.0,
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        for s in [&mut self.gain, &mut self.post, &mut self.tone] {
            s.prepare(sr, 0.01);
        }
        self.bass = 1.0 - expf(-2.0 * PI * 120.0 / sr);
        self.dc_coef = 1.0 - expf(-2.0 * PI * 8.0 / sr);
        self.clear();
    }

    /// Forget the sound, so the pedal starts clean when it is switched on.
    pub fn clear(&mut self) {
        self.last = [0.0; 2];
        self.low = [0.0; 2];
        self.fizz = [[0.0; 2]; 2];
        self.dc = [0.0; 2];
        self.heat = 0.0;
        self.gain.reset(self.gain.target());
        self.post.reset(self.post.target());
        self.tone.reset(self.tone.target());
    }

    /// 0..1 is 0 to 42 dB into the clipper. The output is held at about the same loudness.
    pub fn set_drive(&mut self, v: f32) {
        self.drive = clamp(v, 0.0, 1.0);
        let g = db_to_gain(42.0 * self.drive);
        self.gain.set(g);
        self.post.set(0.5 + 0.5 / g);
    }

    /// 0..1 is 600 Hz to 12 kHz.
    pub fn set_tone(&mut self, v: f32) {
        let f = 600.0 * powf(20.0, clamp(v, 0.0, 1.0));
        self.tone.set(1.0 - expf(-2.0 * PI * f / self.sr));
    }

    /// How hard the valves are working, 0..1.
    pub fn heat(&self) -> f32 {
        self.heat
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32) -> (f32, f32) {
        let (g, post, tone) = (self.gain.tick(), self.post.tick(), self.tone.tick());
        // A little lopsided, like a valve, so even harmonics join the odd ones.
        const BIAS: f32 = 0.2;
        const REST: f32 = 0.196_116_14; // BIAS after the clipper.
        let mut out = [l, r];
        let mut push = 0.0f32;
        for (c, x) in out.iter_mut().enumerate() {
            // Ease the deep bass off before clipping, or it swamps the rest.
            self.low[c] += (*x - self.low[c]) * self.bass;
            let u = (*x - 0.5 * self.low[c]) * g + BIAS + HUSH;
            let was = self.last[c] + BIAS;
            self.last[c] = u - BIAS;
            // The mean of x / sqrt(1 + x²) between two samples, which never divides by zero.
            let y = (u + was) / (sqrtf(1.0 + u * u) + sqrtf(1.0 + was * was)) - REST;
            push = push.max(y.abs());
            let [a, b] = &mut self.fizz[c];
            *a += (y - *a) * tone;
            *b += (*a - *b) * tone;
            self.dc[c] += (*b - self.dc[c]) * self.dc_coef;
            *x = (*b - self.dc[c]) * post;
        }
        self.heat += (push.min(1.0) - self.heat) * if push > self.heat { 0.002 } else { 0.000_2 };
        (out[0], out[1])
    }
}

impl Default for Scorch {
    fn default() -> Self {
        Self::new()
    }
}

/// Swirl's speeds when it follows the tempo, in sixteenth notes: 8 bars down to one step.
pub const SWIRL_STEPS: [f64; 8] = [128.0, 64.0, 32.0, 16.0, 8.0, 4.0, 2.0, 1.0];
const STAGES: usize = 8;
/// Samples between new filter settings. They glide in between.
const HOP: u32 = 16;

/// Phaser: eight all-pass stages make four notches, swept a quarter turn apart on each side.
pub struct Swirl {
    sr: f32,
    rate: f32,
    follow: bool,
    phase: f64,
    /// Matched to the song since Start. Until then it jumps, and after that it leans.
    locked: bool,
    depth: Smoothed,
    feedback: Smoothed,
    coef: [f32; 2],
    slope: [f32; 2],
    hop: u32,
    state: [[f32; STAGES]; 2],
    last: [f32; 2],
}

impl Swirl {
    pub const fn new() -> Self {
        Self {
            sr: 48_000.0,
            rate: 0.43,
            follow: true,
            phase: 0.0,
            locked: false,
            depth: Smoothed::new(0.7),
            feedback: Smoothed::new(0.3),
            coef: [-0.9; 2],
            slope: [0.0; 2],
            hop: 0,
            state: [[0.0; STAGES]; 2],
            last: [0.0; 2],
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.depth.prepare(sr / HOP as f32, 0.03);
        self.feedback.prepare(sr, 0.01);
        self.clear();
    }

    pub fn clear(&mut self) {
        self.state = [[0.0; STAGES]; 2];
        self.last = [0.0; 2];
        self.depth.reset(self.depth.target());
        self.feedback.reset(self.feedback.target());
        self.coef = [0, 1].map(|c| self.aim(c, self.phase));
        self.slope = [0.0; 2];
        self.hop = 0;
        self.locked = false;
    }

    /// Begin the sweep again with the song, so a WAV matches what you heard.
    pub fn restart(&mut self) {
        self.phase = 0.0;
        self.locked = false;
    }

    /// With the tempo, 0..1 picks one of [`SWIRL_STEPS`]. Free, it is 0.05 to 8 Hz.
    pub fn set_rate(&mut self, v: f32) {
        self.rate = clamp(v, 0.0, 1.0);
    }

    pub fn set_follow(&mut self, on: bool) {
        self.follow = on;
    }

    pub fn set_depth(&mut self, v: f32) {
        self.depth.set(clamp(v, 0.0, 1.0));
    }

    /// 0..1 is none to 0.85, short of ringing by itself.
    pub fn set_feedback(&mut self, v: f32) {
        self.feedback.set(clamp(v, 0.0, 1.0) * 0.85);
    }

    /// Where the sweep is, 0..1.
    pub fn phase(&self) -> f32 {
        self.phase as f32
    }

    /// The all-pass setting for one side at a point in the sweep.
    fn aim(&self, side: usize, phase: f64) -> f32 {
        let turn = phase as f32 + 0.25 * side as f32;
        let f = 650.0 * powf(2.0, 2.6 * self.depth.value() * sinf(2.0 * PI * turn));
        let t = tanf(PI * clamp(f / self.sr, 0.0005, 0.45));
        (t - 1.0) / (t + 1.0)
    }

    fn advance(&mut self, beat: Beat) {
        let hop = HOP as f64;
        if self.follow {
            let steps = SWIRL_STEPS[(self.rate * 7.0 + 0.5) as usize];
            let turn = 1.0 / (steps * beat.step.max(1.0));
            if beat.position >= 0.0 {
                let mut off = beat.position / steps - self.phase;
                off -= libm::floor(off + 0.5);
                // Lean towards the song over about 50 ms, so changing speed never jumps.
                self.phase += if self.locked { off * (hop / (0.05 * self.sr as f64)).min(1.0) } else { off };
                self.locked = true;
            }
            self.phase += turn * hop;
        } else {
            self.phase += 0.05 * powf(160.0, self.rate) as f64 * hop / self.sr as f64;
        }
        self.phase -= libm::floor(self.phase);
        self.depth.tick();
        for c in 0..2 {
            self.slope[c] = (self.aim(c, self.phase) - self.coef[c]) / HOP as f32;
        }
    }

    #[inline]
    pub fn tick(&mut self, l: f32, r: f32, beat: Beat) -> (f32, f32) {
        if self.hop == 0 {
            self.advance(beat);
            self.hop = HOP;
        }
        self.hop -= 1;
        let feedback = self.feedback.tick();
        let mut out = [l, r];
        for (c, x) in out.iter_mut().enumerate() {
            self.coef[c] += self.slope[c];
            let a = self.coef[c];
            let mut y = *x + feedback * self.last[c] + HUSH;
            for z in &mut self.state[c] {
                let next = a * y + *z;
                *z = y - a * next;
                y = next;
            }
            self.last[c] = y;
            // Feedback adds peaks as well as deepening the notches.
            *x = y * (1.0 - 0.45 * feedback);
        }
        (out[0], out[1])
    }
}

impl Default for Swirl {
    fn default() -> Self {
        Self::new()
    }
}
