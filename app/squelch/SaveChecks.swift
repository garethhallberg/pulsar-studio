import Foundation

func checkRackLayout() throws {
    var state = SongState()
    state.rack.order += [.noise, .logic, .scope, .euclid, .vcoB]
    let fresh = SongFile(name: "Layout", state: state)
    let file = try SongFile(data: fresh.encode(state))
    for removed in [[Module.vcoB, .euclid], [.logic, .scope]] {
        var edited = file.initial
        edited.rack.order.removeAll { removed.contains($0) }
        let reopened = try SongFile(data: file.encode(edited))
        try requireCheck(reopened.initial.rack.order == edited.rack.order, "Removed panels returned")
        try requireCheck(reopened.initial.rack.wires == edited.rack.wires)
    }
    // A fixed-size editor must leave an extra slot from a future writer intact.
    let extended = try SongFile(data: Data("""
    {"format":"pulsar-song","version":1,"units":{"sq":{"banks":[{},{},{},{},{},{},{},{},{"extra":42}]}}}
    """.utf8))
    var edit = extended.initial
    edit.patch.banks[0].length = 7
    let encoded = try extended.encode(edit)
    try requireCheck(String(decoding: encoded, as: UTF8.self).contains(#""extra":42"#))
}

@MainActor func checkBackgroundSave() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pulsar.json")
    defer { try? FileManager.default.removeItem(at: url) }
    let file = try SongFile(data: Data("""
    {"format":"pulsar-song","version":1,"song":{"sections":[
    {"name":"Drop","extra":1},{"name":"Keep","extra":2},{"name":"Last","extra":3}],"order":[0,1,2]}}
    """.utf8))
    let studio = Studio(testRate: 48000)
    studio.loadSession(file.initial, document: file, url: nil)
    studio.connect()
    defer { studio.shutdown() }
    studio.arrange { $0.delete(0) }
    let write = try studio.startWrite(to: url)
    try requireCheck(studio.files.saving)
    do {
        _ = try studio.startWrite(to: url)
        throw CheckFailure("Accepted an overlapping save")
    } catch SongError.conflict {}
    studio.arrange { $0.delete(0) }
    studio.set(.tempo, 147)
    try await write.value
    try requireCheck(!studio.files.saving && studio.files.dirty)
    try requireCheck(studio.arrangement.sections.map(\.name) == ["Last"])
    let first = try SongFile(data: SongFile.read(url))
    try requireCheck(first.initial.arrangement.sections.map(\.name) == ["Keep","Last"])
    try requireCheck(first.initial.patch.values[0] != 147)
    try await studio.startWrite(to: url).value
    let second = try SongFile.read(url)
    let restored = try SongFile(data: second)
    try requireCheck(!studio.files.dirty && restored.initial.patch.values[0] == 147)
    try requireCheck(restored.initial.arrangement.sections.map(\.name) == ["Last"])
    let text = String(decoding: second, as: UTF8.self)
    try requireCheck(text.contains(#""extra":3"#) && !text.contains(#""extra":2"#))
    let outside = Data("external edit".utf8)
    try outside.write(to: url)
    studio.files.dirty = true
    do {
        try await studio.startWrite(to: url).value
        throw CheckFailure("Replaced a concurrent edit")
    } catch SongError.conflict {}
    try requireCheck(!studio.files.saving && studio.files.dirty && studio.error == nil)
    let untouched = try Data(contentsOf: url)
    try requireCheck(untouched == outside)
}

// Keep the test independent of the user's local preferences and recovery copy.
// The optional live clock runs with no notes and no sample triggers.
@MainActor func checkLargeSave(live: Bool) async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pulsar.json")
    defer { try? FileManager.default.removeItem(at: url) }
    var state = SongState()
    let sample = Recording(name: "Silent", pcm: Data(count: Recording.limit * 2))
    state.recordings = [sample, sample]
    state.rack.order += [.sampleA, .sampleB]
    let studio = Studio(testRate: 48000)
    studio.loadSession(state, document: nil, url: nil)
    if live {
        try requireCheck(studio_open(0), "No Core Audio output")
    }
    defer { if live { studio_close() } }
    if live {
        try requireCheck(studio_control(13, 0) && sample.upload(0) && sample.upload(1))
        try requireCheck(studio_play(true))
    }
    let write = try studio.startWrite(to: url)
    var ticks = 0
    while studio.files.saving {
        try await Task.sleep(for: .milliseconds(10))
        ticks += 1
    }
    try await write.value
    try requireCheck(ticks > 1, "Main actor did not run during the write")
    if live {
        try requireCheck((studio_position() >> 45) > 0 && studio_play(false), "Live clock did not advance")
    }
    guard let saved = studio.files.document, let bytes = saved.original else {
        throw CheckFailure("Missing saved song")
    }
    try requireCheck(bytes.count > 100 * 1024 * 1024 && saved.initial.recordings.allSatisfy { $0?.pcm == sample.pcm })
    let copy = try SongFile.read(url)
    try requireCheck(copy == bytes)
    print("Saved \(bytes.count) bytes with \(ticks) main actor updates. Live audio: \(live).")
}
