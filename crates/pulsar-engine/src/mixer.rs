//! The mixer: a strip per unit (EQ, pan, fader, mute, solo, two post-fader
//! sends, meter), two send pedals (tape echo and hall reverb) and the master
//! chain (glue compressor and limiter), with meters for the UI.

use pulsar_dsp::fx::{Eq3, Glue, Hall, PeakMeter, TapeEcho, Wall};
use pulsar_dsp::loudness::LoudnessMeter;
use pulsar_dsp::math::{clamp, sinf, PI};
use pulsar_dsp::pedals::Beat;
use pulsar_dsp::smooth::Smoothed;
use core::f32::consts::{FRAC_1_SQRT_2, SQRT_2};

pub const STRIPS: usize = 7;
/// Meter slots: L/R per strip, then master L/R, compressor and limiter
/// gain reduction (dB), then a display for each strip's four inserts.
pub const AUDIO_METERS: usize = STRIPS * 2 + 4 + STRIPS * crate::inserts::SLOTS;
/// Loudness of the master, after Wall: momentary, short-term and integrated
/// LUFS, true peak dBTP and loudness range LU. Last in the report.
pub const LOUDNESS: usize = 5;
/// Audio meters, then the case's report (jack voltages, both playheads and
/// the scope), then loudness.
pub const METERS: usize = AUDIO_METERS + crate::conductor::REPORT + LOUDNESS;

/// Fader position 0..1 to gain: 0.8 is unity, 1.0 is about +4 dB.
#[inline]
pub fn fader_gain(v: f32) -> f32 {
    let x = clamp(v, 0.0, 1.0) * 1.25;
    x * x
}

pub struct Strip {
    pub level: f32,
    pub muted: bool,
    /// Muted by the playing section (separate from the user's mute).
    pub section_muted: bool,
    pub solo: bool,
    pub pan: f32,
    pub send_a: f32,
    pub send_b: f32,
    pub(crate) board: crate::inserts::Board,
    key: usize,
    high: bool,
    eq: Eq3,
    gain: Smoothed,
    pan_l: Smoothed,
    pan_r: Smoothed,
    meter: [PeakMeter; 2],
    // Duck: kicks on the drum strips push this strip down, then it recovers.
    duck_floor: f32,
    duck_release: f32,
    duck_time: f32,
    duck_env: f32,
    duck_rise: u32,
    rise_len: u32,
    sr: f32,
}

impl Strip {
    pub const fn new(level: f32) -> Self {
        Self {
            level,
            muted: false,
            section_muted: false,
            solo: false,
            pan: 0.5,
            send_a: 0.0,
            send_b: 0.0,
            board: crate::inserts::Board::new(),
            key: 0,
            high: false,
            eq: Eq3::new(),
            gain: Smoothed::new(1.0),
            pan_l: Smoothed::new(FRAC_1_SQRT_2),
            pan_r: Smoothed::new(FRAC_1_SQRT_2),
            meter: [PeakMeter::new(), PeakMeter::new()],
            duck_floor: 1.0,
            duck_release: 0.0,
            duck_time: 0.35,
            duck_env: 0.0,
            duck_rise: 0,
            rise_len: 144,
            sr: 48_000.0,
        }
    }

    pub fn prepare(&mut self, sr: f32) {
        self.sr = sr;
        self.rise_len = ((0.003 * sr) as u32).max(1);
        self.set_duck_time(self.duck_time);
        self.duck_env = 0.0;
        self.duck_rise = 0;
        self.board.prepare(sr);
        self.eq.prepare(sr);
        self.gain.prepare(sr, 0.01);
        self.pan_l.prepare(sr, 0.01);
        self.pan_r.prepare(sr, 0.01);
        // Start at the set values rather than gliding up from silence.
        self.gain.reset(if self.muted { 0.0 } else { fader_gain(self.level) });
        let (pl, pr) = Self::pan_gains(self.pan);
        self.pan_l.reset(pl);
        self.pan_r.reset(pr);
    }

    /// Constant-power pan law.
    fn pan_gains(p: f32) -> (f32, f32) {
        let a = p * PI * 0.5;
        (sinf(PI * 0.5 - a), sinf(a))
    }

    pub fn set_pan(&mut self, p: f32) {
        self.pan = clamp(p, 0.0, 1.0);
        let (pl, pr) = Self::pan_gains(self.pan);
        self.pan_l.set(pl);
        self.pan_r.set(pr);
    }

    pub(crate) fn set_key(&mut self, v: f32) {
        let key = clamp(v, 0., crate::modular::OUTS as f32) as usize;
        if key != self.key {
            self.key = key;
            self.high = false;
        }
    }

    /// Duck depth, 0..1 = 0..24 dB (0 = off).
    pub fn set_duck_depth(&mut self, v: f32) {
        self.duck_floor = pulsar_dsp::fx::db_to_gain(-24.0 * clamp(v, 0.0, 1.0));
    }

    /// Duck recovery, 0..1 = 40..600 ms (time constant).
    pub fn set_duck_time(&mut self, v: f32) {
        self.duck_time = clamp(v, 0.0, 1.0);
        self.duck_release = pulsar_dsp::math::expf(-1.0 / ((0.04 + 0.56 * self.duck_time) * self.sr));
    }

    /// A kick: dip over 3 ms (no click), then recover.
    fn duck(&mut self) {
        if self.duck_floor < 1.0 {
            self.duck_rise = self.rise_len;
        }
    }

    /// The duck gain for this sample.
    #[inline]
    fn duck_gain(&mut self) -> f32 {
        if self.duck_rise > 0 {
            self.duck_env += (1.0 - self.duck_env) / self.duck_rise as f32;
            self.duck_rise -= 1;
        } else {
            self.duck_env *= self.duck_release;
        }
        1.0 - (1.0 - self.duck_floor) * self.duck_env
    }

    /// `band` 0..2; `v` 0..1 maps to -12..+12 dB.
    pub fn set_eq(&mut self, band: usize, v: f32) {
        self.eq.set_gain(band, (clamp(v, 0.0, 1.0) - 0.5) * 24.0);
    }

    /// Process one stereo sample. Returns (left, right, send A, send B).
    #[inline]
    fn tick(&mut self, l: f32, r: f32, audible: bool, beat: Beat) -> (f32, f32, f32, f32) {
        self.gain.set(if audible { fader_gain(self.level) } else { 0.0 });
        let (l, r) = self.board.tick(l, r, beat);
        let (l, r) = self.eq.tick(l, r);
        let g = self.gain.tick() * self.duck_gain();
        // Equal-power pan is 1/√2 at centre, so rescale to unity there.
        let ol = l * self.pan_l.tick() * SQRT_2 * g;
        let or = r * self.pan_r.tick() * SQRT_2 * g;
        self.meter[0].feed(ol);
        self.meter[1].feed(or);
        let mono = (ol + or) * 0.5;
        (ol, or, mono * self.send_a, mono * self.send_b)
    }
}

#[derive(Clone, Copy)]
pub struct Stem {
    pub strip: usize,
    pub dry: bool,
}

pub struct Mixer {
    /// Where the song is, for inserts that keep time.
    pub beat: Beat,
    pub stem: Option<Stem>,
    pub strips: [Strip; STRIPS],
    pub echo: TapeEcho,
    pub echo_on: bool,
    /// Pedal gates from the playing section (both on outside songs).
    pub section_echo: bool,
    pub section_hall: bool,
    pub echo_return: f32,
    /// Echo time as a number of 16th-note steps.
    pub echo_steps: f32,
    pub hall: Hall,
    pub hall_on: bool,
    pub hall_return: f32,
    hall_size: f32,
    hall_damp: f32,
    pub glue: Glue,
    pub glue_on: bool,
    glue_squash: f32,
    glue_release: f32,
    pub wall: Wall,
    pub wall_on: bool,
    /// Measures the master after Wall; reset on Start.
    pub loudness: LoudnessMeter,
    pub master: Smoothed,
    echo_mix: Smoothed,
    hall_mix: Smoothed,
    meters: [PeakMeter; 2],
    meter_out: [f32; METERS],
}

impl Mixer {
    pub const fn new() -> Self {
        Self {
            beat: Beat::STOPPED,
            stem: None,
            strips: [Strip::new(0.8), Strip::new(0.8), Strip::new(0.7), Strip::new(0.6), Strip::new(0.6), Strip::new(0.6), Strip::new(0.6)],
            echo: TapeEcho::new(),
            echo_on: true,
            section_echo: true,
            section_hall: true,
            echo_return: 0.6,
            echo_steps: 3.0,
            hall: Hall::new(),
            hall_on: true,
            hall_return: 0.5,
            hall_size: 0.6,
            hall_damp: 0.5,
            glue: Glue::new(),
            glue_on: true,
            glue_squash: 0.35,
            glue_release: 0.4,
            wall: Wall::new(),
            wall_on: true,
            loudness: LoudnessMeter::new(),
            master: Smoothed::new(0.85),
            echo_mix: Smoothed::new(0.6),
            hall_mix: Smoothed::new(0.5),
            meters: [PeakMeter::new(), PeakMeter::new()],
            meter_out: [0.0; METERS],
        }
    }

    /// Initialise in place, so the echo and reverb buffers are never built on
    /// the stack or stored as literal zeros in the WebAssembly binary.
    ///
    /// # Safety
    /// `p` must be valid for writes and properly aligned.
    pub unsafe fn init_at(p: *mut Self) {
        use core::ptr::addr_of_mut;
        addr_of_mut!((*p).beat).write(Beat::STOPPED);
        addr_of_mut!((*p).stem).write(None);
        TapeEcho::init_at(addr_of_mut!((*p).echo));
        Hall::init_at(addr_of_mut!((*p).hall));
        addr_of_mut!((*p).strips).write([Strip::new(0.8), Strip::new(0.8), Strip::new(0.7), Strip::new(0.6), Strip::new(0.6), Strip::new(0.6), Strip::new(0.6)]);
        addr_of_mut!((*p).echo_on).write(true);
        addr_of_mut!((*p).section_echo).write(true);
        addr_of_mut!((*p).section_hall).write(true);
        addr_of_mut!((*p).echo_return).write(0.6);
        addr_of_mut!((*p).echo_steps).write(3.0);
        addr_of_mut!((*p).hall_on).write(true);
        addr_of_mut!((*p).hall_return).write(0.5);
        addr_of_mut!((*p).hall_size).write(0.6);
        addr_of_mut!((*p).hall_damp).write(0.5);
        addr_of_mut!((*p).glue).write(Glue::new());
        addr_of_mut!((*p).glue_on).write(true);
        addr_of_mut!((*p).glue_squash).write(0.35);
        addr_of_mut!((*p).glue_release).write(0.4);
        addr_of_mut!((*p).wall).write(Wall::new());
        addr_of_mut!((*p).wall_on).write(true);
        addr_of_mut!((*p).loudness).write(LoudnessMeter::new());
        addr_of_mut!((*p).master).write(Smoothed::new(0.85));
        addr_of_mut!((*p).echo_mix).write(Smoothed::new(0.6));
        addr_of_mut!((*p).hall_mix).write(Smoothed::new(0.5));
        addr_of_mut!((*p).meters).write([PeakMeter::new(), PeakMeter::new()]);
        addr_of_mut!((*p).meter_out).write([0.0; METERS]);
    }

    pub fn prepare(&mut self, sr: f32) {
        for s in self.strips.iter_mut() {
            s.prepare(sr);
        }
        self.echo.prepare(sr);
        self.hall.prepare(sr);
        self.hall.set(self.hall_size, self.hall_damp);
        self.glue.prepare(sr);
        self.glue.set(self.glue_squash, self.glue_release);
        self.wall.prepare(sr);
        self.loudness.prepare(sr);
        self.master.prepare(sr, 0.01);
        self.echo_mix.prepare(sr, 0.02);
        self.hall_mix.prepare(sr, 0.02);
    }

    /// Playback has started, so sweeps begin again with it.
    pub fn restart(&mut self) {
        for s in &mut self.strips {
            s.board.restart();
        }
    }

    pub fn set_hall(&mut self, size: Option<f32>, damp: Option<f32>) {
        if let Some(s) = size {
            self.hall_size = s;
        }
        if let Some(d) = damp {
            self.hall_damp = d;
        }
        self.hall.set(self.hall_size, self.hall_damp);
    }

    /// A kick on strip `from` (a drum box): every other strip with Duck
    /// set dips. A muted or soloed-out drum box doesn't duck anything.
    pub fn kick(&mut self, from: usize) {
        let any_solo = self.strips.iter().any(|s| s.solo);
        let Some(src) = self.strips.get(from) else { return };
        if src.muted || src.section_muted || (any_solo && !src.solo) {
            return;
        }
        for (i, s) in self.strips.iter_mut().enumerate() {
            if i != from && s.key == 0 {
                s.duck();
            }
        }
    }

    pub(crate) fn case_keys(&mut self, case: Option<&crate::modular::Case>) {
        for s in &mut self.strips {
            if s.key != 0 {
                let high = case.is_some_and(|c| c.gate(s.key));
                if high && !s.high {
                    s.duck();
                }
                s.high = high;
            }
        }
    }

    pub fn set_glue(&mut self, squash: Option<f32>, release: Option<f32>) {
        if let Some(s) = squash {
            self.glue_squash = s;
        }
        if let Some(r) = release {
            self.glue_release = r;
        }
        self.glue.set(self.glue_squash, self.glue_release);
    }

    /// Mix one sample. `inputs` are each unit's stereo output, pre-fader.
    #[inline]
    pub fn tick(&mut self, inputs: [(f32, f32); STRIPS]) -> (f32, f32) {
        let beat = self.beat;
        let any_solo = self.strips.iter().any(|s| s.solo);
        let (mut l, mut r, mut a, mut b) = (0.0, 0.0, 0.0, 0.0);
        for (i, (s, (il, ir))) in self.strips.iter_mut().zip(inputs).enumerate() {
            // Isolate here, after all voices and trigger sources have run.
            if self.stem.is_some_and(|route| route.strip != i) {
                continue;
            }
            let audible = !s.muted && !s.section_muted && (!any_solo || s.solo);
            if self.stem.is_some_and(|route| route.dry) {
                return if audible { (il, ir) } else { (0., 0.) };
            }
            let (ol, or, sa, sb) = s.tick(il, ir, audible, beat);
            l += ol;
            r += or;
            a += sa;
            b += sb;
        }
        // Send effects. Their tails keep ringing when switched off; only the
        // input is cut, like a stompbox with trails.
        let (el, er) = self.echo.tick(if self.echo_on && self.section_echo { a } else { 0.0 });
        let em = self.echo_mix.tick();
        self.echo_mix.set(self.echo_return);
        let (hl, hr) = self.hall.tick(if self.hall_on && self.section_hall { b } else { 0.0 });
        let hm = self.hall_mix.tick();
        self.hall_mix.set(self.hall_return);
        l += el * em + hl * hm;
        r += er * em + hr * hm;

        let m = self.master.tick();
        let (mut l, mut r) = (l * m, r * m);
        if self.glue_on {
            (l, r) = self.glue.tick(l, r);
        }
        // Wall always runs, so switching it never shifts the timing; off, it
        // only clamps overs at 0 dBFS.
        (l, r) = self.wall.tick(l, r, self.wall_on);
        self.loudness.feed(l, r);
        self.meters[0].feed(l);
        self.meters[1].feed(r);
        (l, r)
    }

    /// Peaks since the last call, then reset: see `METERS` for the layout.
    pub fn take_meters(&mut self) -> &mut [f32; METERS] {
        for (i, s) in self.strips.iter_mut().enumerate() {
            let start = STRIPS * 2 + 4 + i * crate::inserts::SLOTS;
            self.meter_out[start..start + crate::inserts::SLOTS].copy_from_slice(&s.board.displays());
            self.meter_out[i * 2] = s.meter[0].take();
            self.meter_out[i * 2 + 1] = s.meter[1].take();
        }
        self.meter_out[STRIPS * 2] = self.meters[0].take();
        self.meter_out[STRIPS * 2 + 1] = self.meters[1].take();
        self.meter_out[STRIPS * 2 + 2] = if self.glue_on { self.glue.reduction() } else { 0.0 };
        self.meter_out[STRIPS * 2 + 3] = if self.wall_on { self.wall.reduction() } else { 0.0 };
        let lo = &self.loudness;
        self.meter_out[METERS - LOUDNESS..].copy_from_slice(&[lo.momentary(), lo.short_term(), lo.integrated(), lo.true_peak_db(), lo.range()]);
        &mut self.meter_out
    }
}

impl Default for Mixer {
    fn default() -> Self {
        Self::new()
    }
}
