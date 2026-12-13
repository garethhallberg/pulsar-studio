//! Calls scheduled for a position in the song: how a recorded take plays
//! back sample-exactly.
//!
//! Positions are in 16th steps since Start on the unswung grid (see
//! `Clock::position`), so a take stays in time if the tempo changes. The
//! queue is a fixed-size sorted array: nothing here allocates. The player
//! keeps it topped up a little ahead of the playhead.

use core::ptr::addr_of_mut;

use crate::calls::Call;

/// Calls that can wait in the queue at once.
pub const CAPACITY: usize = 1024;

#[derive(Clone, Copy, Debug)]
pub struct Timed {
    pub at: f64,
    pub call: Call,
}

const EMPTY: Timed = Timed { at: f64::INFINITY, call: Call::Stop };

pub struct Queue {
    items: [Timed; CAPACITY],
    /// First waiting item.
    head: usize,
    /// One past the last waiting item.
    len: usize,
}

impl Queue {
    pub const fn new() -> Self {
        Self { items: [EMPTY; CAPACITY], head: 0, len: 0 }
    }

    /// Initialise in place, without building the array on the stack.
    ///
    /// # Safety
    /// `p` must be valid for writes and properly aligned.
    pub unsafe fn init_at(p: *mut Self) {
        let items = addr_of_mut!((*p).items) as *mut Timed;
        for i in 0..CAPACITY {
            items.add(i).write(EMPTY);
        }
        addr_of_mut!((*p).head).write(0);
        addr_of_mut!((*p).len).write(0);
    }

    pub fn clear(&mut self) {
        self.head = 0;
        self.len = 0;
    }

    /// Calls still waiting.
    pub fn waiting(&self) -> usize {
        self.len - self.head
    }

    /// Add a call, keeping the queue in order of position (calls at the same
    /// position keep the order they were added in). False if full.
    pub fn push(&mut self, at: f64, call: Call) -> bool {
        if !at.is_finite() {
            return false;
        }
        if self.len == CAPACITY {
            if self.head == 0 {
                return false;
            }
            self.items.copy_within(self.head..self.len, 0);
            self.len -= self.head;
            self.head = 0;
        }
        let mut i = self.len;
        while i > self.head && self.items[i - 1].at > at {
            self.items[i] = self.items[i - 1];
            i -= 1;
        }
        self.items[i] = Timed { at, call };
        self.len += 1;
        true
    }

    /// The next call due at or before `pos`, if any.
    #[inline]
    pub fn due(&mut self, pos: f64) -> Option<Call> {
        if self.head < self.len && self.items[self.head].at <= pos {
            let c = self.items[self.head].call;
            self.head += 1;
            if self.head == self.len {
                self.clear();
            }
            Some(c)
        } else {
            None
        }
    }
}

impl Default for Queue {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_order_and_ties() {
        let mut q = Queue::new();
        q.push(2.0, Call::SetMode(2));
        q.push(1.0, Call::SetMode(1));
        q.push(2.0, Call::SetMode(3));
        q.push(0.5, Call::SetMode(0));
        assert_eq!(q.waiting(), 4);
        assert_eq!(q.due(0.4), None);
        assert_eq!(q.due(1.0), Some(Call::SetMode(0)));
        assert_eq!(q.due(1.0), Some(Call::SetMode(1)));
        assert_eq!(q.due(1.0), None);
        assert_eq!(q.due(5.0), Some(Call::SetMode(2)));
        assert_eq!(q.due(5.0), Some(Call::SetMode(3)));
        assert_eq!(q.waiting(), 0);
    }

    #[test]
    fn fills_compacts_and_refuses_when_full() {
        let mut q = Queue::new();
        for i in 0..CAPACITY {
            assert!(q.push(i as f64, Call::SetMode(0)));
        }
        assert!(!q.push(9999.0, Call::SetMode(0)));
        assert!(q.due(0.0).is_some());
        assert!(q.push(9999.0, Call::SetMode(1)), "room after one was taken");
        assert!(!q.push(f64::NAN, Call::SetMode(1)));
    }
}
