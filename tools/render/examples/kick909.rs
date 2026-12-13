//! Measure the Vector-9 kick: the voice alone, then through the mixer.
use pulsar_dsp::{Hit, KIT_909};
use pulsar_engine::{param, unit};
use pulsar_render::*;

fn main() {
    let sr = 48_000.0;
    let mut h = Hit::new(1);
    h.prepare(sr);
    h.trigger(&KIT_909.specs[0], 0.95, 1.0, 0.5);
    let v: Vec<f32> = (0..(sr as usize / 2)).map(|_| h.tick()).collect();
    let peak = v.iter().fold(0f32, |m, x| m.max(x.abs()));
    // fraction of the first 100 ms within 5% of the peak = how flat-topped it is
    let first = &v[..4800];
    let flat = first.iter().filter(|x| x.abs() > 0.95 * peak).count() as f32 / first.len() as f32;
    println!("voice peak {peak:.3}, share of first 100 ms within 5% of peak {:.1}%", flat * 100.0);
    write_wav_stereo("/tmp/kick909_voice.wav", &v, &v, 48_000).unwrap();

    let mut e = new_engine();
    e.prepare(48_000.0);
    for u in [unit::P16, unit::SQ, unit::NV] { e.set_param(u, param::MUTE, 1.0); }
    load_drums(&mut e, unit::V9, &[("BD", "x...x...x...x..."), ("AC", "x.......x.......")]);
    e.start();
    let mut gr = 0f32; let mut glue = 0f32; let mut pk = 0f32;
    let (l, r) = (0..40).fold((vec![], vec![]), |(mut l, mut r), _| {
        let (a, b) = render(&mut e, 0.05, 48_000);
        let m = e.take_meters();
        glue = glue.max(m[10]); gr = gr.max(m[11]); pk = pk.max(m[8]);
        l.extend(a); r.extend(b); (l, r)
    });
    let peak = l.iter().fold(0f32, |m, x| m.max(x.abs()));
    println!("engine out peak {peak:.3}; strip peak meter {pk:.3}; glue GR {glue:.3}; wall GR {gr:.3}");
    write_wav_stereo("/tmp/kick909_mix.wav", &l, &r, 48_000).unwrap();
}
