import Foundation

@MainActor func checkExport(_ songs: URL) async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Stereo mix 🎛.wav")
    let studio = Studio(testRate: 48000)
    studio.connect()
    defer { studio.shutdown() }
    studio.set(.tempo, 120)
    studio.transport()
    let job = studio.audioExport
    var options = ExportOptions(tail: false)

    func verify(_ frames: Int) async throws -> WavSummary {
        await job.worker?.value
        guard case .complete(let file, let report) = job.outcome else {
            throw CheckFailure("Expected a WAV, got \(String(describing: job.outcome))")
        }
        let data = try Data(contentsOf: file)
        let width = Int(options.bits) / 8
        try requireCheck(data.count == 44 + frames * 2 * width, "Expected \(frames) frames, got \((data.count - 44) / (2 * width))")
        func number(_ offset: Int, _ count: Int) -> Int {
            data[offset..<(offset + count)].reversed().reduce(0) { ($0 << 8) | Int($1) }
        }
        try requireCheck(file == url && wav_progress() == 1 && !job.busy)
        try requireCheck(data.starts(with: "RIFF".utf8) && data[8..<16].elementsEqual("WAVEfmt ".utf8))
        try requireCheck(number(20, 2) == 1 && number(22, 2) == 2 && number(24, 4) == options.rate)
        try requireCheck(number(34, 2) == options.bits && number(40, 4) == data.count - 44)
        try requireCheck(report.peak > -80 && report.lufs.isFinite && report.true_peak.isFinite)
        return report
    }

    job.start(studio.snapshot, options: options, url: url)
    studio.set(.tempo, 60)
    try requireCheck(studio_test_rms(24000) > 0.0001)
    let loop = try await verify(96000)
    try requireCheck(loop.seconds == 2 && loop.tail == 0)
    studio.poll()
    try requireCheck(studio.running && studio.globalStep == 1 && studio.error == nil)
    studio.transport()

    var state = studio.snapshot
    state.arrangement.add(banks: [0,0,0,0,0,0])
    state.arrangement.sections[0].bars = 1
    state.arrangement.sections[0].tempo = 120
    state.arrangement.order = [0,0]
    options = ExportOptions(source: .song, rate: 44100, bits: 16, tail: false, target: -14)
    job.start(state, options: options, url: url)
    let song = try await verify(176400)
    try requireCheck(abs(song.lufs + 14) < 0.5, "Song loudness was \(song.lufs) LUFS")

    var long = state
    long.arrangement.sections[0].bars = 64
    long.arrangement.order = Array(repeating: 0, count: 64)
    job.start(long, options: options, url: url)
    guard !job.busy, case .failed = job.outcome else { throw CheckFailure("Overlong song started rendering") }

    var road = try SongFile(data: SongFile.read(songs.appendingPathComponent("Roadside.pulsar.json"))).initial
    road.arrangement.mode = .live
    road.arrangement.cue = 0
    road.arrangement.sections[0].tempo = 120
    options = ExportOptions(source: .bars, tail: false)
    job.start(road, options: options, url: url)
    _ = try await verify(96000)

    options.tail = true
    job.start(studio.snapshot, options: options, url: url)
    await job.worker?.value
    guard case .complete(_, let full) = job.outcome else { throw CheckFailure("Missing effects tail") }
    try requireCheck(full.tail > 0 && full.tail <= 10 && abs(full.seconds - full.tail - 4) < 0.0001)

    let original = try Data(contentsOf: url)
    options.bars = 512
    job.start(state, options: options, url: url)
    job.cancel()
    await job.worker?.value
    guard case .cancelled = job.outcome else { throw CheckFailure("Export did not cancel") }
    options.target = .nan
    job.start(state, options: options, url: url)
    await job.worker?.value
    guard case .failed = job.outcome else { throw CheckFailure("Accepted a non-finite target") }
    try requireCheck(try Data(contentsOf: url) == original)
    try requireCheck(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)
}
