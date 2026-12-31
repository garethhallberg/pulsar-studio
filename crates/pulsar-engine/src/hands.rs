//! Controls you take over while a take plays. A take must not pull a knob
//! out of your hand, so its later moves for that control are skipped.

use crate::calls::Call;
use crate::param::PEDAL_LAST;
use crate::unit;

/// After the parameters, each unit has a place for every drum voice and one for its bank.
const VOICES: usize = PEDAL_LAST as usize + 1;
const BANK: usize = VOICES + 16;
const WIDTH: usize = BANK + 1;
const UNITS: usize = 8;
/// How many controls there are, for callers that keep a copy.
pub const CONTROLS: usize = UNITS * WIDTH;

pub struct Hands {
    /// The step each control goes back to the take. Zero means nobody has touched it.
    until: [f64; CONTROLS],
}

impl Hands {
    pub const fn new() -> Self {
        Self { until: [0.0; CONTROLS] }
    }

    pub fn clear(&mut self) {
        self.until.fill(0.0);
    }

    /// The control a call moves. Notes, hits and pattern edits have none.
    pub fn control(call: &Call) -> Option<usize> {
        let (u, place) = match *call {
            Call::SetParam { unit, id, .. } if id <= PEDAL_LAST => (unit, id as usize),
            Call::SetDrumVoice { unit, voice, .. } if voice < BANK - VOICES => (unit, VOICES + voice),
            Call::SelectBank { unit, .. } => (unit, BANK),
            _ => return None,
        };
        let row = if u == unit::GLOBAL { UNITS - 1 } else { u as usize };
        (u == unit::GLOBAL || row < UNITS - 1).then_some(row * WIDTH + place)
    }

    pub fn take(&mut self, control: usize, until: f64) {
        if let Some(slot) = self.until.get_mut(control) {
            *slot = until;
        }
    }

    pub fn holds(&self, call: &Call, pos: f64) -> bool {
        Self::control(call).is_some_and(|c| pos < self.until[c])
    }
}

impl Default for Hands {
    fn default() -> Self {
        Self::new()
    }
}
