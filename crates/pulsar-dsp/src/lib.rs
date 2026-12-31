//! Pulsar Studio sound engines.
//!
//! Everything here is `no_std` and allocation-free so it can run on the
//! browser's audio thread (via WebAssembly in an AudioWorklet) today and inside
//! a native app or plugin later, unchanged.
//!
//! Conventions:
//! - Every processor is created with `new()` and then `prepare(sample_rate)`.
//! - `tick()` produces one sample. No block-level state, so voices can be
//!   driven from a sample-accurate sequencer without splitting blocks.
//! - Parameters arrive normalised (0..1) where they come from the UI, and are
//!   smoothed inside the processor to avoid zipper noise.

#![no_std]

pub mod chorus;
pub mod drums;
pub mod env;
pub mod filter;
pub mod fx;
pub mod juno;
pub mod kits;
pub mod loudness;
pub mod math;
pub mod noise;
pub mod orbit;
pub mod osc;
pub mod pedals;
pub mod smooth;
pub mod voice303;

pub use drums::{DrumSpec, Hit};
pub use juno::{Juno, JunoParams};
pub use kits::{KitDef, KIT_808, KIT_909, KIT_VOICES};
pub use orbit::{Orbit, OrbitParams};
pub use voice303::{Voice303, Voice303Params};
