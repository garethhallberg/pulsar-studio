//! Sections and songs.
//!
//! A **section** is a named scene: a length in bars, a bank for each unit (or
//! none, to sit it out), an optional fill bank each unit plays on the
//! section's last bar, mutes, which send pedals are on, and an optional tempo.
//! A **song** is an ordered list of sections.
//!
//! Three modes decide what plays:
//! - **Pattern**: each unit loops the bank selected on its panel; changes of
//!   bank wait for the next bar line.
//! - **Song**: sections play in order, each for its bars, then the song loops.
//! - **Live**: a section loops until another is triggered; the switch happens
//!   on the next bar line.
//!
//! Bar lines are every 16 steps of the global clock. Pattern positions keep
//! counting from the global step, so odd-length patterns phase on across
//! section changes.

pub const SECTIONS: usize = 16;
pub const ORDER: usize = 64;
pub const UNITS: usize = 6;
pub const STEPS_PER_BAR: u64 = 16;
/// "No bank": the unit sits the section out, or (for fills) no fill.
pub const NONE: u8 = 255;

#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Section {
    pub bars: u8,
    /// Tempo in BPM at the start of the section; 0 keeps the current tempo.
    pub tempo: f32,
    pub banks: [u8; UNITS],
    pub fills: [u8; UNITS],
    /// Bit `u` set mutes unit `u` for this section.
    pub mutes: u8,
    /// Bit 0: tape echo on; bit 1: hall on.
    pub fx: u8,
}

impl Section {
    pub const DEFAULT: Self = Self { bars: 4, tempo: 0.0, banks: [0; UNITS], fills: [NONE; UNITS], mutes: 0, fx: 0b11 };

    /// The bank unit `u` plays on bar `bar` of this section.
    pub fn bank_for(&self, u: usize, bar: u32) -> Option<usize> {
        let last = bar + 1 >= self.bars.max(1) as u32;
        let b = if last && self.fills[u] != NONE { self.fills[u] } else { self.banks[u] };
        if b == NONE { None } else { Some(b as usize) }
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mode {
    Pattern,
    Song,
    Live,
}

/// What the song wants applied at a bar line.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Cue {
    pub banks: [Option<usize>; UNITS],
    pub mutes: u8,
    pub fx: u8,
    pub tempo: Option<f32>,
}

pub struct Song {
    pub mode: Mode,
    pub sections: [Section; SECTIONS],
    pub order: [u8; ORDER],
    pub order_len: usize,
    /// Banks chosen on the unit panels, used in Pattern mode.
    pub panel_banks: [u8; UNITS],
    order_pos: usize,
    section: usize,
    bar: u32,
    queued: Option<usize>,
    playing: bool,
    /// Enter this occurrence on the next downbeat without advancing a bar.
    restart: Option<usize>,
}

impl Song {
    pub const fn new() -> Self {
        Self {
            mode: Mode::Pattern,
            sections: [Section::DEFAULT; SECTIONS],
            order: [0; ORDER],
            order_len: 0,
            panel_banks: [0; UNITS],
            order_pos: 0,
            section: 0,
            bar: 0,
            queued: None,
            playing: false,
            restart: None,
        }
    }

    /// True straight after a bar line that started a section (Song mode with
    /// an order, or Live mode). For Studio In's section pulse.
    pub fn section_started(&self) -> bool {
        self.bar == 0 && match self.mode {
            Mode::Pattern => false,
            Mode::Song => self.order_len > 0,
            _ => true,
        }
    }

    pub fn start(&mut self) {
        self.playing = true;
        self.restart = None;
        self.order_pos = 0;
        self.bar = 0;
        if self.mode == Mode::Song && self.order_len > 0 {
            self.section = self.order[0] as usize % SECTIONS;
        }
    }

    pub fn seek(&mut self, entry: usize) {
        self.mode = Mode::Song;
        self.queued = None;
        self.restart = Some(entry);
    }

    /// Change mode; a switch to Song mode starts the song from the top at
    /// the next bar line.
    pub fn set_mode(&mut self, mode: Mode) {
        if mode == Mode::Song && self.mode != Mode::Song {
            self.restart = Some(0);
        }
        self.mode = mode;
    }

    pub fn stop(&mut self) {
        // The most recently tapped Live pad becomes the stopped cue.
        if let Some(next) = self.queued.take() {
            if self.mode == Mode::Live {
                self.section = next;
            }
        }
        self.playing = false;
    }

    /// Queue a section for Live mode (takes over at the next bar line), or
    /// pick the starting section if stopped.
    pub fn trigger(&mut self, section: usize) {
        let s = section % SECTIONS;
        if self.playing {
            self.queued = Some(s);
        } else {
            self.section = s;
            self.queued = None;
        }
    }

    pub fn queued(&self) -> Option<usize> {
        self.queued
    }

    fn pattern_cue(&self) -> Cue {
        Cue { banks: self.panel_banks.map(|b| Some(b as usize)), mutes: 0, fx: 0b11, tempo: None }
    }

    fn section_cue(&self) -> Cue {
        let s = &self.sections[self.section];
        let mut banks = [None; UNITS];
        for (u, b) in banks.iter_mut().enumerate() {
            *b = s.bank_for(u, self.bar);
        }
        Cue { banks, mutes: s.mutes, fx: s.fx, tempo: if self.bar == 0 && s.tempo > 0.0 { Some(s.tempo) } else { None } }
    }

    /// Called at each bar line (global step `n`, a multiple of 16) before
    /// the units step. Returns what to apply.
    pub fn bar_line(&mut self, n: u64) -> Cue {
        let first = n == 0;
        match self.mode {
            Mode::Pattern => self.pattern_cue(),
            Mode::Song if self.order_len == 0 => self.pattern_cue(),
            Mode::Song => {
                if let Some(entry) = self.restart.take() {
                    self.order_pos = entry.min(self.order_len - 1);
                    self.bar = 0;
                    self.section = self.order[self.order_pos] as usize % SECTIONS;
                } else if !first {
                    self.bar += 1;
                    if self.bar >= self.sections[self.section].bars.max(1) as u32 {
                        self.bar = 0;
                        self.order_pos = (self.order_pos + 1) % self.order_len;
                        self.section = self.order[self.order_pos] as usize % SECTIONS;
                    }
                }
                self.section_cue()
            }
            Mode::Live => {
                if let Some(q) = self.queued.take() {
                    self.section = q;
                    self.bar = 0;
                } else if !first {
                    self.bar += 1;
                    if self.bar >= self.sections[self.section].bars.max(1) as u32 {
                        self.bar = 0;
                    }
                }
                self.section_cue()
            }
        }
    }

    /// Packed position for the UI: `order_pos << 16 | section << 8 | bar`,
    /// or -1 in Pattern mode or when stopped.
    pub fn position(&self) -> i32 {
        if !self.playing || self.mode == Mode::Pattern || (self.mode == Mode::Song && self.order_len == 0) {
            return -1;
        }
        ((self.order_pos as i32 & 0xff) << 16) | ((self.section as i32 & 0xff) << 8) | (self.bar as i32 & 0xff)
    }
}

impl Default for Song {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    extern crate std;
    use super::*;
    use std::vec::Vec;

    fn song_with(order: &[u8], bars: &[u8]) -> Song {
        let mut s = Song::new();
        s.mode = Mode::Song;
        for (i, b) in bars.iter().enumerate() {
            s.sections[i].bars = *b;
            s.sections[i].banks = [i as u8; UNITS];
        }
        s.order[..order.len()].copy_from_slice(order);
        s.order_len = order.len();
        s
    }

    #[test]
    fn song_walks_sections_for_their_bars_and_loops() {
        let mut s = song_with(&[0, 1, 0], &[2, 1]);
        s.start();
        let seq: Vec<Option<usize>> = (0..6).map(|bar| s.bar_line(bar * 16).banks[0]).collect();
        // section 0 for 2 bars, section 1 for 1, section 0 for 2, then loop to section 0
        assert_eq!(seq, [Some(0), Some(0), Some(1), Some(0), Some(0), Some(0)]);
    }

    #[test]
    fn switching_to_song_mid_play_starts_from_the_top() {
        let mut s = song_with(&[1, 0], &[1, 2]);
        s.mode = Mode::Pattern;
        s.start();
        s.bar_line(0);
        s.bar_line(16);
        s.set_mode(Mode::Song);
        assert_eq!(s.bar_line(32).banks[0], Some(1));
        assert_eq!(s.position() >> 16, 0);
    }

    #[test]
    fn fill_plays_on_the_last_bar_only() {
        let mut s = song_with(&[0], &[4]);
        s.sections[0].fills[2] = 7;
        s.start();
        let seq: Vec<Option<usize>> = (0..4).map(|bar| s.bar_line(bar * 16).banks[2]).collect();
        assert_eq!(seq, [Some(0), Some(0), Some(0), Some(7)]);
    }

    #[test]
    fn stop_turns_pending_live_pad_into_a_replaceable_cue() {
        let mut s = song_with(&[], &[4, 4]);
        s.mode = Mode::Live;
        s.start();
        s.trigger(1);
        s.stop();
        assert_eq!(s.queued(), None);
        s.start();
        assert_eq!(s.bar_line(0).banks[0], Some(1));
        s.trigger(0);
        s.stop();
        s.trigger(1);
        s.start();
        assert_eq!(s.bar_line(0).banks[0], Some(1));
    }

    #[test]
    fn live_trigger_waits_for_the_bar_line() {
        let mut s = song_with(&[], &[4, 4]);
        s.mode = Mode::Live;
        s.start();
        assert_eq!(s.bar_line(0).banks[0], Some(0));
        s.trigger(1);
        assert_eq!(s.queued(), Some(1));
        assert_eq!(s.bar_line(16).banks[0], Some(1));
        assert_eq!(s.queued(), None);
    }

    #[test]
    fn none_bank_sits_a_unit_out_and_tempo_applies_at_section_start() {
        let mut s = song_with(&[0], &[2]);
        s.sections[0].banks[1] = NONE;
        s.sections[0].tempo = 100.0;
        s.start();
        let c = s.bar_line(0);
        assert_eq!(c.banks[1], None);
        assert_eq!(c.tempo, Some(100.0));
        assert_eq!(s.bar_line(16).tempo, None);
    }
}
