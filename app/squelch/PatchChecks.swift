import Foundation

/// The shelf keeps patches as they were, refuses damaged ones and leaves the mix alone.
@MainActor func checkPatches() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "Patches-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let s = Studio(testRate: 48000)
    s.patches = PatchLibrary(folder: folder)
    s.connect()
    defer { s.shutdown() }
    s.bypassSendsForTest()
    let library = s.patches
    try library.open()
    try requireCheck(library.patches.map(\.name) == CasePatch.Contents.starters.map(\.name) && library.unreadable == 0)

    // Every starter makes a sound at the levels already set.
    s.muteDrums()
    s.mute()
    s.muteRack()
    s.adjust(.one, 0.3)
    s.adjust(.two, 0.2)
    s.transport()
    for patch in library.patches {
        s.replaceCase(with: patch.rack)
        _ = studio_test_rms(48000)
        try requireCheck(studio_test_rms(96000) > 0.0003 && s.error == nil, patch.name + " is silent")
        try requireCheck(s.rack.order == patch.rack.order && s.rack.wires == patch.rack.wires)
        try requireCheck(s.rack.knobs[.one] == 0.3 && s.rack.knobs[.two] == 0.2 && !s.rack.bothMuted, "Loading changed the mix")
    }

    // Everything in the case comes back, and so does the one it replaced.
    s.loadWires([.first: .square])
    s.showModule(.noise)
    s.rack.order.swapAt(0, 3)
    s.rack.columns = 4
    s.rack.bank = 6
    s.adjust(.resonance, 0.77)
    s.setRack(151, 9)
    s.setRack(251, 1234)
    s.recordings[0] = Recording(name: "Night bus.wav", pcm: Data(count: 4))
    let mine = s.rack
    let saved = try s.savePatch("  Night\nbus ")
    try requireCheck(saved.name == "Night bus" && s.missingRecordings(for: saved).isEmpty)
    s.recordings[0] = nil
    try requireCheck(s.missingRecordings(for: saved) == ["Night bus.wav in Sample A"])
    s.replaceCase(with: library.patches[0].rack)
    let other = s.rack
    s.putBackCase()
    try requireCheck(s.rack.wires == mine.wires && s.rack.order == mine.order)
    s.putBackCase()
    try requireCheck(s.rack.wires == other.wires, "Put back should swap the two cases")

    let again = PatchLibrary(folder: folder)
    try again.open()
    guard let read = again.named("night BUS") else { throw CheckFailure("The saved patch is missing") }
    try requireCheck(again.patches.last == read && again.patches.count == library.patches.count)
    try requireCheck(read.rack.wires == mine.wires && read.rack.order == mine.order && read.rack.columns == 4 && read.rack.bank == 6)
    try requireCheck(read.rack.knobs == mine.knobs && read.rack.settings == mine.settings)
    try requireCheck(read.contents.recordings == ["Night bus.wav", ""])

    // The same name replaces. Renaming keeps the place on the shelf.
    let count = library.patches.count
    try requireCheck(s.savePatch("NIGHT BUS").id == saved.id && library.patches.count == count)
    try library.rename(library.patches[1], to: "Dawn")
    try again.open()
    try requireCheck(again.patches[1].name == "Dawn")
    try library.delete(library.patches[1])
    try requireCheck(library.named("Dawn") == nil && library.patches.count == count - 1)

    // Damaged and unfamiliar files are counted, kept and never offered.
    var strange = CasePatch.Contents(name: "Odd", rack: Rack())
    strange.version = 2
    var broken = CasePatch.Contents(name: "Odd", rack: Rack())
    broken.rack.wires[.sampleATrig] = .kick // Its module isn't in the case.
    var loud = CasePatch.Contents(name: "Odd", rack: Rack())
    loud.rack.settings = [21: 40]
    var bad = try [strange, broken, loud].map { try JSONEncoder().encode($0) }
    bad += [Data("{}".utf8), Data(count: 40), Data(repeating: 32, count: PatchLibrary.largest + 1)]
    for (i, data) in bad.enumerated() { try data.write(to: folder.appending(path: "bad\(i).json")) }
    try again.open()
    try requireCheck(again.unreadable == bad.count && again.patches.count == count - 1)
    try requireCheck(FileManager.default.fileExists(atPath: folder.appending(path: "bad3.json").path))

    // An empty shelf stays empty, and a patch can't be loaded into a recording.
    for patch in again.patches { try again.delete(patch) }
    try again.open()
    try requireCheck(again.patches.isEmpty)
    s.transport()
    s.recordTake()
    let before = s.rack.wires
    s.replaceCase(with: mine)
    try requireCheck(s.deck.recording && s.rack.wires == before)
    s.transport()
    s.loadSession(SongState(), document: nil, url: nil)
    try requireCheck(s.lastCase == nil, "Another song's case came back")
    print("Patches passed. Starters sound, damaged files are refused and levels stay put.")
}
