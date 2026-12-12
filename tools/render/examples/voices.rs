//! Render every drum voice of both kits to /tmp/voices/<kit>_<id>.wav, one hit each.
use pulsar_engine::unit;
use pulsar_render::write_wav_stereo;
fn main() {
    std::fs::create_dir_all("/tmp/voices").unwrap();
    for (u, kit, name) in [(unit::P16, &pulsar_dsp::KIT_808, "808"), (unit::V9, &pulsar_dsp::KIT_909, "909")] {
        for (v, id) in kit.ids.iter().enumerate() {
            let mut e = pulsar_render::new_engine();
            e.prepare(48_000.0);
            e.drum_trigger(u, v, false);
            let (l, r) = pulsar_render::render(&mut e, 2.5, 48_000);
            write_wav_stereo(&format!("/tmp/voices/{name}_{id}.wav"), &l, &r, 48_000).unwrap();
        }
    }
}
