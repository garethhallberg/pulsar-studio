import Foundation

/// Controls follow a take, let go when you take hold, and leave your own settings alone.
@MainActor func checkFollowing() throws {
    // Every mixer setting survives the trip to the engine's numbers and back.
    var mix = Mix()
    mix.strips[1].eq = [0.1, 0.2, 0.3]
    mix.strips[1].solo = true
    mix.strips[1].key = 17
    mix.strips[1].order = [2, 0, 3, 1]
    mix.strips[2].slots[1] = Squeeze(present: true, on: true, sustain: 0.9, attack: 2, release: 0.1, mix: 0.3, level: 0.8)
    mix.strips[3].pedals[2] = Pedal(.swirl)
    mix.strips[3].pedals[2].follow = false
    mix.strips[4].pedals[0] = Pedal(.scorch)
    mix.fx[0][1] = 5
    mix.fx[3][1] = -3
    var copy = Mix()
    mix.changes(since: copy) { copy.set($0, $1, $2) }
    try requireCheck(copy == mix, "A mixer setting got lost")

    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    s.set(.tempo, 120) // 6,000 frames to a step.
    s.bypassSendsForTest()
    func play(_ steps: Double) {
        _ = studio_test_rms(UInt32(steps * 6000))
        s.poll()
    }
    func knob(_ at: Double, _ unit: Double, _ id: Double, _ v: Double) -> TakeRow { TakeRow(at: at, kind: 0, args: (unit, id, v, 0, 0)) }

    // Record from one set of panel settings and play back over another.
    s.set(.cutoff, 0.2)
    s.setMixLevel(3, 0.3)
    s.recordTake()
    play(4)
    s.set(.cutoff, 0.5)
    s.toggleMixMute(0)
    s.editMix { $0.strips[2].pan = 0.9 }
    play(4)
    s.set(.cutoff, 0.6)
    s.setMixLevel(3, 0.1)
    s.setMaster(0.5)
    play(4)
    s.set(.cutoff, 0.7)
    s.toggleMixMute(0)
    s.editMix { $0.strips[2].pan = 0.8; $0.fx[0][1] = 4 }
    s.transport()
    play(0.1)
    s.set(.cutoff, 0.95)
    s.setMixLevel(3, 0.9)
    s.editMix { $0.strips[2].pan = 0.4; $0.fx[0][1] = 0 }

    let recorded = s.deck.take
    let own = s.edits, revision = s.files.revision, steps = s.history.count
    s.transport()
    s.poll()
    try requireCheck(s.follow.active && s.shown(.cutoff) == 0.2 && s.mixLevel(3) == 0.3, "The opening settings aren't shown")
    play(5)
    try requireCheck(s.shown(.cutoff) == 0.5 && s.mixMuted(0) && s.shownStrip(2).pan == 0.9 && s.shownMixer.strips[2].pan == 0.9)
    play(4)
    try requireCheck(s.shown(.cutoff) == 0.6 && s.mixLevel(3) == 0.1 && s.mixLevel(7) == 0.5)
    play(4)
    try requireCheck(s.shown(.cutoff) == 0.7 && !s.mixMuted(0) && s.shownStrip(2).pan == 0.8 && s.shownEffect(0, 1) == 4)
    try requireCheck(s.edits == own && s.files.revision == revision && s.history.count == steps, "Following changed the song")
    s.transport()
    try requireCheck(!s.follow.active && s.shown(.cutoff) == 0.95 && s.mixLevel(3) == 0.9 && s.shownStrip(2).pan == 0.4)

    // Take hold of some controls. The take keeps the rest.
    s.transport()
    play(5)
    s.set(.cutoff, 0.95) // The panel's own setting, but not what the take is playing.
    s.toggleMixMute(0) // It shows as muted, so this lets it sound.
    s.editMix { $0.strips[2].pan += 0.05 }
    try requireCheck(s.shown(.cutoff) == 0.95 && !s.mixMuted(0) && abs(s.shownStrip(2).pan - 0.95) < 0.0001)
    play(4)
    try requireCheck(s.shown(.cutoff) == 0.95 && s.mixLevel(3) == 0.1, "The take pulled a control back")
    play(4)
    try requireCheck(!s.mixMuted(0) && abs(s.shownStrip(2).pan - 0.95) < 0.0001 && s.shownEffect(0, 1) == 4)
    s.transport()
    try requireCheck(!s.mixMuted(0) && abs(s.mixer.strips[2].pan - 0.95) < 0.0001 && s.mixLevel(3) == 0.9 && s.mixer.fx[0][1] == 0)
    try requireCheck(s.error == nil)

    // Undoing one change during a take leaves the take's other moves alone.
    s.editMix { $0.strips[4].duck = 0.6 }
    s.history.press()
    s.editMix { $0.strips[4].duck = 0.1 }
    s.transport()
    play(5)
    s.undo()
    try requireCheck(s.mixer.strips[4].duck == 0.6 && s.shownStrip(2).pan == 0.9)
    play(8)
    try requireCheck(s.shownStrip(2).pan == 0.8 && s.shownEffect(0, 1) == 4, "Undo took over the whole mixer")
    s.transport()

    // In Song mode the take starts again with the song, for the panels and the sound.
    s.arrange {
        $0.add(banks: [0, 0, 0, 0, 0, 0])
        $0.sections[0].bars = 1
        $0.order = [0]
    }
    s.mode(.song)
    s.transport()
    for lap in 0..<3 {
        play(2)
        try requireCheck(s.shown(.cutoff) == 0.2 && s.mixLevel(3) == 0.3 && !s.mixMuted(0), "Opening settings, time \(lap + 1)")
        play(4)
        try requireCheck(s.shown(.cutoff) == 0.5 && s.mixMuted(0), "Moves, time \(lap + 1)")
        play(4)
        try requireCheck(s.mixLevel(3) == 0.1 && s.mixLevel(7) == 0.5)
        play(6)
    }
    play(6)
    s.setMixLevel(3, 0.8)
    play(16)
    try requireCheck(s.mixLevel(3) == 0.8 && s.shown(.cutoff) == 0.5, "Going round again took a control back")
    // Changing how long the song is stops it, because the moves would no longer line up.
    s.arrange { $0.sections[0].bars = 2 }
    try requireCheck(!s.running)
    s.mode(.pattern)
    s.arrange { $0.delete(0) }

    // The master comes back each time a fade starts again.
    s.deck.load(Performance(initial: [knob(0, 255, 2, 0.7)], events: [knob(8, 255, 2, 0)], end: 16))
    s.arrange {
        $0.add(banks: [0, 0, 0, 0, 0, 0])
        $0.sections[0].bars = 1
        $0.order = [0]
    }
    s.mode(.song)
    s.transport()
    for _ in 0..<3 {
        try requireCheck(studio_test_rms(42000) > 0.001)
        _ = studio_test_rms(24000)
        try requireCheck(studio_test_rms(24000) < 0.0001, "The fade didn't repeat")
        _ = studio_test_rms(6000)
    }
    s.transport()
    s.mode(.pattern)
    s.deck.load(recorded)

    // A row that's switched off stays on its panel.
    s.toggleLane(.squelch)
    s.transport()
    play(5)
    try requireCheck(s.shown(.cutoff) == 0.95 && s.follow.active)
    s.transport()
    s.toggleLane(.squelch)

    // While recording, a control goes back to the earlier pass a beat after you let go.
    s.deck.load(Performance(initial: [knob(0, 2, 10, 0.1)], events: [knob(2, 2, 10, 0.2), knob(4, 2, 10, 0.3), knob(12, 2, 10, 0.4)], end: 16))
    s.recordTake()
    play(3)
    try requireCheck(s.shown(.cutoff) == 0.2)
    s.set(.cutoff, 0.8)
    play(2)
    try requireCheck(s.shown(.cutoff) == 0.8)
    play(4)
    try requireCheck(s.shown(.cutoff) == 0.8, "It should wait for the take's next move")
    play(4)
    try requireCheck(s.shown(.cutoff) == 0.4)
    s.transport()
    try requireCheck(s.shown(.cutoff) == 0.8 && s.deck.take?.passes == 2)
    print("Following passed. Panels track the take, your hand wins and the song is untouched.")
}
