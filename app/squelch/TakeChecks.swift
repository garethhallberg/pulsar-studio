import Foundation

@MainActor func checkTakes() async throws {
    let studio = Studio(testRate: 48000)
    studio.connect()
    defer { studio.shutdown() }
    studio.set(.tempo, 120)
    studio.bypassSendsForTest()
    studio.recordTake()
    try requireCheck(studio.running && studio.deck.recording)
    try requireCheck(studio_test_rms(48123) > 0.001)
    studio.setMaster(0)
    _ = studio_test_rms(24000)
    try requireCheck(studio_test_rms(20000) < 0.0001)
    studio.transport()
    guard let take = studio.deck.take else { throw CheckFailure("No recorded take") }
    try requireCheck(take.enabled && take.events.count == 1 && take.bars == 1)
    try requireCheck(abs(take.events[0].at - 48123.0 / 6000) < 0.000001)
    let file = SongFile(name: "Fade", state: studio.snapshot)
    let data = try file.encode(studio.snapshot)
    let loaded = try SongFile(data: data)
    try requireCheck(try loaded.encode(loaded.initial) == data)
    let suite = UUID().uuidString
    guard let prefs = UserDefaults(suiteName: suite) else { throw CheckFailure("No temporary preferences") }
    defer { prefs.removePersistentDomain(forName: suite) }
    studio.snapshot.saveLocal(to: prefs)
    try requireCheck(SongState.local(from: prefs).take?.events.count == 1)
    studio.loadSession(loaded.initial, document: loaded, url: nil)
    for _ in 0..<2 {
        studio.transport()
        try requireCheck(studio.deck.playing && studio_test_rms(46000) > 0.001)
        _ = studio_test_rms(26000)
        try requireCheck(studio_test_rms(20000) < 0.0001)
        studio.transport()
        _ = studio_test_rms(512)
        try requireCheck(!studio.deck.playing && studio.master == 0)
    }

    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
    defer { try? FileManager.default.removeItem(at: url) }
    let job = studio.audioExport
    job.start(studio.snapshot, options: ExportOptions(source: .take, tail: false), url: url)
    await job.worker?.value
    guard case .complete(_, let summary) = job.outcome else { throw CheckFailure("Take export failed") }
    let wav = try Data(contentsOf: url)
    try requireCheck(summary.seconds == 2 && wav.count == 44 + 96000 * 6)
    try requireCheck(wav[44..<(44 + 46000 * 6)].contains { $0 != 0 })
    try requireCheck(wav.suffix(16000 * 6).allSatisfy { $0 == 0 }, "WAV missed the recorded fade")

    // The second occurrence starts after the recorded master fade.
    studio.arrange {
        $0.add(banks: [0,0,0,0,0,0])
        $0.sections[0].bars = 1
        $0.order = [0,0]
    }
    studio.mode(.song)
    studio.seekSong(to: 1)
    studio.transport()
    _ = studio_test_rms(24000)
    try requireCheck(studio.deck.playing && studio_test_rms(12000) < 0.0001)
    studio.seekSong(to: 0)
    try requireCheck(studio_test_rms(24000) > 0.001)
    _ = studio_test_rms(48000)
    try requireCheck(studio_test_rms(12000) < 0.0001)
    studio.transport()
    studio.mode(.pattern)
    studio.toggleTake()
    studio.transport()
    _ = studio_test_rms(24000)
    try requireCheck(!studio.deck.playing && studio_test_rms(12000) < 0.0001)
    studio.transport()
    _ = studio_test_rms(128)
    studio.editOrbit { $0.hold = true }
    studio.recordTake()
    _ = studio_test_rms(500)
    studio.transport()
    try requireCheck(studio.deck.take?.events.count == 1 && studio.deck.take?.enabled == false)
    studio.clearTake()
    try requireCheck(try SongFile(data: loaded.encode(studio.snapshot)).initial.take == nil)
    studio.recordTake()
    _ = studio_test_rms(12000)
    studio.setMixLevel(0, 0.4)
    studio.toggleMixMute(2)
    studio.choose(1)
    studio.novaKey("test", note: 60)
    studio.orbitKey("test", note: 64)
    _ = studio_test_rms(6000)
    studio.transport()
    let kinds = Set(studio.deck.take?.events.map(\.kind) ?? [])
    try requireCheck(kinds.isSuperset(of: [0,4,14,15,19,20]) && studio.error == nil)
    let legacy: [String: Any] = ["initial": [["set_mode", 0] as [Any]], "events": [[2.5,"set_param",2,10,0.2] as [Any]]]
    try requireCheck(Performance(legacy)?.events.first?.at == 2.5)
    for bad in [[1, "start"], [-1, "set_mode", 0], [0, "set_mode", true],
                [0, "set_param", 5, 100, 1], [0, "set_param", 255, 0, Double.nan],
                [0, "select_bank", 1, 8], [0, "orbit_key_on", 220, 1]] as [[Any]] {
        try requireCheck(Performance(["initial": [], "events": [bad]]) == nil)
    }
}

/// One instrument at a time, with the earlier passes playing back underneath.
@MainActor func checkPasses() throws {
    let studio = Studio(testRate: 48000)
    studio.connect()
    defer { studio.shutdown() }
    studio.set(.tempo, 120) // 6,000 frames to a step.
    studio.bypassSendsForTest()
    let deck = studio.deck
    func moves(_ lane: Lane) -> [TakeRow] { deck.take?.events.filter { $0.lane == lane } ?? [] }
    func pass(_ lanes: Set<Lane>, replacing: Bool = false, _ perform: () -> Void) {
        deck.armed = lanes
        deck.replacing = replacing
        studio.recordTake()
        perform()
        studio.transport()
        _ = studio_test_rms(512)
    }

    pass([.squelch]) {
        _ = studio_test_rms(24000)
        studio.set(.cutoff, 0.21)
        studio.editNova { $0.gate = 0.9 } // Not armed, so it stays out.
        _ = studio_test_rms(24000)
        studio.set(.cutoff, 0.22)
    }
    try requireCheck(deck.take?.events.count == 2 && moves(.squelch).count == 2 && deck.take?.passes == 1)

    // The second pass hears the first and keeps it.
    deck.armed = [.nova]
    studio.recordTake()
    try requireCheck(deck.recording && deck.playing)
    _ = studio_test_rms(12000)
    studio.editNova { $0.gate = 0.3 }
    studio.editNova { $0.volume = 0.2 } // An armed instrument may be faded from its panel.
    studio.set(.cutoff, 0.7)
    studio.transport()
    _ = studio_test_rms(512)
    try requireCheck(!deck.playing && moves(.nova).count == 1 && moves(.mixer).count == 1)
    try requireCheck(moves(.squelch).map { $0.args.2 } == [0.21, 0.22] && deck.take?.passes == 2)
    try requireCheck(deck.take?.initial.contains { $0.kind == 5 } == true)

    // Replace wipes the armed row up to the stop and leaves the rest alone.
    pass([.squelch], replacing: true) {
        _ = studio_test_rms(6000)
        studio.set(.cutoff, 0.6)
        _ = studio_test_rms(24000)
    }
    try requireCheck(moves(.squelch).map { $0.args.2 } == [0.6, 0.22] && moves(.nova).count == 1)
    studio.undoPass()
    try requireCheck(moves(.squelch).map { $0.args.2 } == [0.21, 0.22] && deck.take?.passes == 2)

    // A pass that records nothing changes nothing.
    pass([.orbit], replacing: true) { studio.setMaster(0.5) }
    try requireCheck(deck.take?.passes == 2 && deck.notice != nil && !deck.recording)

    studio.toggleLane(.squelch)
    try requireCheck(deck.take?.sounding?.events.contains { $0.lane == .squelch } == false)
    try requireCheck(deck.take?.sounding?.initial.contains { $0.lane == .squelch } == false)
    let saved = Performance(deck.take?.fields)
    try requireCheck(saved?.off == [.squelch] && saved?.passes == 2 && saved?.events.count == 4)
    studio.clearTake()
    try requireCheck(deck.take == nil)
    studio.undoPass()
    try requireCheck(deck.take?.events.count == 4)

    // Start at the second part: the moves land there, not at the top of the song.
    studio.clearTake()
    studio.arrange {
        $0.add(banks: [0,0,0,0,0,0])
        $0.add(banks: [0,0,0,0,0,0])
        $0.sections[0].bars = 2
        $0.sections[1].bars = 1
        $0.sections[1].tempo = 60
        $0.order = [0, 1, 0]
    }
    studio.mode(.song)
    studio.seekSong(to: 1)
    pass([]) {
        _ = studio_test_rms(12000)
        studio.setMaster(0.3)
    }
    try requireCheck((moves(.mixer).first?.at ?? 0) >= 32 && (moves(.mixer).first?.at ?? 99) < 36)

    // Two bars at 120, one at 60, then two that keep 60.
    let map = TempoMap(studio.arrangement, tempo: 120, take: nil)
    try requireCheck(abs(map.seconds(to: 32) - 4) < 0.0001 && abs(map.seconds(to: 48) - 8) < 0.0001)
    try requireCheck(abs(map.seconds(to: 80) - 16) < 0.0001 && TempoMap.clock(75.2) == "1:15")

    // A control being moved takes its new moves. Before and after, the old ones stay.
    func turn(_ at: Double, _ value: Double) -> TakeRow { TakeRow(at: at, kind: 0, args: (2, 10, value, 0, 0)) }
    let old = Performance(initial: [], events: [2, 5, 7, 20].map { turn($0, 0.1) }, end: 32)
    let both = old.adding([turn(4, 0.8), turn(6, 0.8), turn(8, 0.8)], opening: [], from: 0, to: 10, recording: [.squelch], replacing: false)
    try requireCheck(both.events.map { $0.at } == [2, 4, 6, 8, 20] && both.end == 32)
}
