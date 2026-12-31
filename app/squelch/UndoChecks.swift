import Foundation

/// Every kind of edit goes back and forward, in the panels and in the sound.
@MainActor func checkUndo() async throws {
    try checkSteps()
    try await checkUndoKinds()
    try checkUndoSound()
    try checkUndoTake()
    try await checkUndoAfterSave()
    print("Undo passed for every kind of edit, the sound, takes and saved songs.")
}

@MainActor private func checkUndoKinds() async throws {
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    s.bypassSendsForTest()
    s.history.reset(s.edits)

    let changes: [(String, () -> Void)] = [
        ("Pulsar-16 Pattern", { s.toggle(1, 3) }),
        ("Pulsar-16 Sound", { s.voice(0, \.tune, 0.9) }),
        ("Pulsar-16 Mute", { s.muteDrums() }),
        ("Vector-9 Level", { s.drumLevel(0.31, machine: .vector) }),
        ("Vector-9 Pattern", { s.replaceDrums(.four, machine: .vector) }),
        ("Squelch-03 Cutoff", { s.set(.cutoff, 0.8) }),
        ("Tempo", { s.set(.tempo, 98) }),
        ("Squelch-03 Pattern", { s.replace(Pattern()) }),
        ("Squelch-03 Mute", { s.mute() }),
        ("Nova-6 Pattern", { s.enterChord(3) }),
        ("Nova-6 Chord Set", { s.editNova { $0.set = 2 } }),
        ("Orbit-1 Pattern", { s.editOrbitStep { $0.note = 5; $0.gate = true } }),
        ("Orbit-1 Arpeggio", { s.editOrbit { $0.mode = 2 } }),
        ("Modular Leads", { s.loadWires([.filter: .noiseWhite, .first: .low]) }),
        ("Modular Knob", { s.adjust(.resonance, 0.9) }),
        ("Modular Notes", { s.setRack(103, 7) }),
        ("Modular Layout", { s.rack.columns = 4; s.changed() }),
        ("Modular Changes", { s.replaceCase(with: CasePatch.Contents.starters[4].rack) }),
        ("Nova-6 Channel", { s.editMix { $0.strips[3].pedals[0] = Pedal(.swirl) } }),
        ("Glue", { s.editMix { $0.fx[2][1] = 0.8 } }),
        ("Sections", { s.arrange { $0.add(banks: [0,0,0,0,0,0]) } }),
        ("Song Order", { s.arrange { $0.order = [0, 0] } }),
        (Edits.sectionName, { s.arrange { $0.sections[0].name = "Dawn" } }),
        ("Section", { s.arrange { $0.sections[0].bars = 7 } }),
        ("Master Level", { s.setMaster(0.4) })
    ]
    var states = [s.edits.work]
    for (name, change) in changes {
        s.history.press()
        change()
        try requireCheck(s.history.undoName == name, "\(name) was called \(s.history.undoName ?? "nothing")")
        states.append(s.edits.work)
    }
    try requireCheck(s.history.count == changes.count)
    for state in states.dropLast().reversed() {
        let name = s.history.undoName ?? "Nothing"
        try requireCheck(s.undo() && s.edits.work == state, "Undo " + name)
    }
    try requireCheck(!s.undo() && s.history.undoName == nil)
    for state in states.dropFirst() {
        let name = s.history.redoName ?? "Nothing"
        try requireCheck(s.redo() && s.edits.work == state, "Redo " + name)
    }
    try requireCheck(!s.redo() && s.error == nil)

    // A drag is one step.
    let count = s.history.count
    s.history.press()
    for i in 0..<30 {
        s.set(.decay, 0.4 + Double(i) / 100)
        await Task.yield()
    }
    try requireCheck(s.history.count == count + 1)

    // Choosing a bank is not an edit and keeps Redo. Undo shows you the notes it puts back.
    s.history.reset(s.edits)
    s.choose(0)
    s.history.press()
    s.edit { $0.note = 9; $0.gate = true }
    let edited = s.patch.banks[0]
    s.history.press()
    s.set(.cutoff, 0.11)
    s.choose(5)
    s.mode(.pattern)
    try requireCheck(s.history.count == 2)
    s.undo()
    try requireCheck(s.bank == 5 && s.value(.cutoff) != 0.11, "Undoing a knob changed the bank")
    s.choose(6)
    try requireCheck(s.history.redoName == "Squelch-03 Cutoff")
    s.undo()
    try requireCheck(s.bank == 0 && s.patch.banks[0] != edited)
    s.redo()
    try requireCheck(s.patch.banks[0] == edited)
    s.history.press()
    s.setMaster(0.7)
    try requireCheck(s.history.redoName == nil, "A new edit should clear Redo")
}

/// How edits join into steps, with the clock and the mouse under control.
@MainActor private func checkSteps() throws {
    let history = EditHistory()
    let s = Studio(testRate: 48000) // Never connected. It only holds the settings.
    var now = s.edits
    history.reset(now)
    func turn(_ master: Double, held: Bool = false, at time: Double) {
        now.master = master
        history.note(now, held: held, at: time)
    }
    history.press()
    turn(0.1, held: true, at: 0)
    turn(0.2, held: true, at: 0.01)
    try requireCheck(history.count == 1)
    history.press()
    turn(0.3, at: 0.1)
    try requireCheck(history.count == 2, "Two clicks are two steps, however fast")
    history.press()
    turn(0.5, held: true, at: 1)
    turn(0.3, held: true, at: 2)
    try requireCheck(history.count == 2, "A knob put back should leave no step")
    // Typing a name is one step until you pause.
    now.arrangement.add(banks: [0,0,0,0,0,0])
    history.press()
    history.note(now, held: false, at: 3)
    let base = history.count
    for (i, name) in ["N", "Ni", "Nig", "Night"].enumerated() {
        history.press(typing: 4 + Double(i) / 4)
        now.arrangement.sections[0].name = name
        history.note(now, held: false, at: 4 + Double(i) / 4)
    }
    try requireCheck(history.count == base + 1)
    history.press()
    now.arrangement.sections[0].name = "Nights"
    history.note(now, held: false, at: 20)
    try requireCheck(history.count == base + 2)
    for i in 0..<EditHistory.limit + 20 {
        history.press()
        turn(Double(i % 2), at: 30 + Double(i))
    }
    try requireCheck(history.count == EditHistory.limit)
}

/// The engine has to follow, not only the panels.
@MainActor private func checkUndoSound() throws {
    func level() -> Double {
        _ = studio_test_rms(48000)
        return studio_test_rms(96000)
    }
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    s.bypassSendsForTest()
    s.set(.tempo, 120)
    s.transport()
    let silencers: [(String, () -> Void)] = [
        ("master", { s.setMaster(0) }),
        ("mutes", { s.muteDrums(); s.mute() }),
        ("patterns", { s.replace(Pattern()); s.replaceDrums(Rhythm()) }),
        ("levels", { s.set(.level, 0); s.drumLevel(0) })
    ]
    for (name, silence) in silencers {
        let before = level()
        s.history.press()
        silence()
        let quiet = level()
        try requireCheck(before > 0.001 && quiet < 0.0005, "\(name): \(before) then \(quiet)")
        try requireCheck(s.undo() && s.running && level() > 0.001, "Undoing \(name) stayed silent")
        try requireCheck(s.redo() && level() < 0.0005, "Redoing \(name) kept playing")
        s.undo()
    }
    s.muteDrums()
    s.mute()
    s.muteRack()
    s.history.press()
    s.loadWires([.filter: .saw, .first: .low])
    try requireCheck(level() > 0.001)
    s.history.press()
    s.loadWires([:])
    try requireCheck(level() < 0.0005)
    s.undo()
    try requireCheck(level() > 0.001, "The leads came back without their sound")
}

/// A pass is a step like any other, and Undo Pass still works beside it.
@MainActor private func checkUndoTake() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    func pass(_ master: Double) {
        s.history.press()
        s.recordTake()
        _ = studio_test_rms(6000)
        s.history.press()
        s.setMaster(master)
        s.history.press()
        s.transport()
        _ = studio_test_rms(512)
    }
    pass(0.5)
    pass(0.6)
    let second = s.deck.take
    try requireCheck(s.history.undoName == "Take" && second?.passes == 2)
    s.undo()
    try requireCheck(s.deck.take?.passes == 1 && s.master == 0.6)
    s.undo()
    try requireCheck(s.master == 0.5 && s.deck.take?.passes == 1)
    s.redo()
    s.redo()
    try requireCheck(s.deck.take == second)
    s.undoPass()
    try requireCheck(s.deck.take?.passes == 1)
    s.undoPass()
    try requireCheck(s.deck.take == nil && !s.deck.canUndo)
    s.recordTake()
    try requireCheck(!s.undo() && s.deck.recording, "Undo should wait until recording stops")
    s.transport()
}

/// Saving renumbers sections. Undoing past a save mustn't mix up what the file says about them.
@MainActor private func checkUndoAfterSave() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pulsar.json")
    defer { try? FileManager.default.removeItem(at: url) }
    try Data("""
    {"format":"pulsar-song","version":1,"song":{"sections":[{"name":"One","extra":1},{"name":"Two","extra":2},{"name":"Three","extra":3}],"order":[0,1,2]}}
    """.utf8).write(to: url)
    let file = try SongFile(data: SongFile.read(url))
    let s = Studio(testRate: 48000)
    s.loadSession(file.initial, document: file, url: url)
    s.history.press()
    s.arrange { $0.sections[2].bars = 9 }
    s.history.press()
    s.arrange { $0.delete(0) }
    try await s.startWrite(to: url).value
    try requireCheck(!s.files.dirty)
    s.undo()
    try requireCheck(s.arrangement.sections.map(\.name) == ["One", "Two", "Three"])
    try requireCheck(s.arrangement.sections.map(\.sourceIndex) == [nil, 0, 1])
    try await s.startWrite(to: url).value
    guard let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
          let song = root["song"] as? [String: Any], let parts = song["sections"] as? [[String: Any]] else {
        throw CheckFailure("The saved song can't be read")
    }
    try requireCheck(parts.map { $0["extra"] as? Int } == [nil, 2, 3])
    s.loadSession(SongState(), document: nil, url: nil)
    try requireCheck(!s.undo(), "Undo reached into the last song")
}
