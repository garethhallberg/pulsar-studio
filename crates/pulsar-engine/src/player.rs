//! The host owns the PCM. Borrowing it per block keeps the case allocation-free.
pub const RATE: usize = 24_000;
pub const MAX_FRAMES: usize = 15 * 60 * RATE;

#[derive(Clone, Copy)]
pub(crate) struct Player {
    position: f64,
    playing: bool,
    high: bool,
    looping: bool,
    first: bool,
    // A short ramp from the last value softens manual stops and retriggers.
    last: f32,
    from: f32,
    blend: f32,
}

impl Player {
    pub const NEW: Self = Self {
        position: 0.,
        playing: false,
        high: false,
        looping: false,
        first: true,
        last: 0.,
        from: 0.,
        blend: 1.,
    };

    pub fn reset(&mut self) {
        *self = Self {
            looping: self.looping,
            ..Self::NEW
        };
    }

    pub fn set_loop(&mut self, on: bool) {
        if on && !self.looping && !self.playing {
            self.first = true;
        }
        self.looping = on;
    }

    pub fn trigger(&mut self, play: bool) {
        self.first = false;
        self.playing = play;
        self.position = 0.;
        self.from = self.last;
        self.blend = 0.;
    }

    pub fn tick(&mut self, pcm: &[i16], gate: Option<f32>, sr: f32) -> f32 {
        let high = gate.is_some_and(|v| v >= 1.);
        if (high && !self.high) || (self.first && self.looping && gate.is_none()) {
            self.trigger(true);
        }
        self.first = false;
        self.high = high;
        let len = pcm.len() as f64;
        let mut y = 0.;
        if self.playing && self.position < len {
            let read = |p: f64| {
                let i = p as usize;
                let a = pcm[i] as f32;
                let b = pcm[(i + 1).min(pcm.len() - 1)] as f32;
                (a + (b - a) * (p - i as f64) as f32) * (5. / 32768.)
            };
            y = read(self.position);
            let remaining = len - self.position;
            // Overlap up to 20 ms of field recordings at the loop seam.
            let overlap = (len / 4.).min(480.);
            if self.looping && remaining < overlap {
                let p = overlap - remaining;
                y += (read(p) - y) * (p / overlap) as f32;
            } else if !self.looping {
                y *= (remaining / 48.).min(1.) as f32;
            }
            self.position += RATE as f64 / sr as f64;
            if self.position >= len {
                if self.looping {
                    self.position = overlap + (self.position - len) % (len - overlap);
                } else {
                    self.playing = false;
                }
            }
        }
        self.blend = (self.blend + 500. / sr).min(1.);
        self.last = self.from + (y - self.from) * self.blend;
        self.last
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn one_shot_reaches_the_tail_of_a_long_recording() {
        extern crate std;
        let mut pcm = std::vec![0; 21 * RATE];
        pcm[20 * RATE..].fill(16384);
        let mut p = Player::NEW;
        p.trigger(true);
        let mut sounding = 0;
        for _ in 0..22 * 48000 {
            sounding += (p.tick(&pcm, None, 48000.) > 0.) as usize;
        }
        // At double rate, interpolation starts half a source frame before the step.
        assert_eq!(sounding, 48001);
        assert!(!p.playing);
    }

    #[test]
    fn a_held_gate_plays_once_at_the_original_speed() {
        let pcm = [16384; 2400];
        for sr in [44100, 48000, 96000] {
            let mut p = Player::NEW;
            let mut sounding = 0;
            for _ in 0..sr / 5 {
                sounding += (p.tick(&pcm, Some(5.), sr as f32) > 0.001) as usize;
            }
            assert!(sounding.abs_diff(sr / 10) <= 1);
            assert_eq!(p.tick(&pcm, Some(0.), sr as f32), 0.);
            assert!(p.tick(&pcm, Some(1.), sr as f32) > 0.);
        }
    }

    #[test]
    fn loop_waits_for_patched_gate_and_survives_the_seam() {
        let mut p = Player::NEW;
        p.set_loop(true);
        let pcm = [16384; 2400];
        assert_eq!(p.tick(&pcm, Some(0.), 48000.), 0.);
        p.tick(&pcm, Some(5.), 48000.);
        for i in 0..16000 {
            let y = p.tick(&pcm, Some(0.), 48000.);
            if i > 100 {
                assert_eq!(y, 2.5);
            }
        }
        p.trigger(false);
        for _ in 0..128 {
            p.tick(&pcm, None, 48000.);
        }
        assert_eq!(p.tick(&pcm, None, 48000.), 0.);
        p.reset();
        assert!(p.tick(&pcm, None, 48000.) > 0.);
    }
}
