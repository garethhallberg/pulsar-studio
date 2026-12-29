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
