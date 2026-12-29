import Foundation

@MainActor func checkSongs(_ directory: URL) async throws {
    let fm = FileManager.default
    let fixtures = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.lastPathComponent.hasSuffix(".pulsar.json") }
    try requireCheck(!fixtures.isEmpty, "No example songs in \(directory.path)")
    let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: temp) }
    let studio = Studio(testRate: 48000)
    studio.connect()
    defer { studio.shutdown() }
    let local = studio.snapshot
    for path in fixtures {
        let data = try SongFile.read(path)
        let file = try SongFile(data: data)
        studio.loadSession(file.initial, document: file, url: nil)
        if path.lastPathComponent == "Roadside.pulsar.json" {
            try requireCheck(studio.rack.wires[.sampleATrig] == .clock4)
            try requireCheck(studio.rack.wires[.first] == .sampleAOut && studio.rack.wires[.second] == .sampleBOut)
            try requireCheck([Module.sampleA, .sampleB, .clock].allSatisfy(studio.rack.order.contains))
            try requireCheck(studio.recordings.allSatisfy { $0 != nil })
        }
        let unchanged = try file.encode(studio.snapshot)
        try requireCheck(data == unchanged)
        studio.transport()
        let rms = studio_test_rms(48000)
        try requireCheck(rms.isFinite && rms >= 0 && studio.error == nil)
        if path.lastPathComponent == "Roadside.pulsar.json" {
            var levels = [rms]
            for _ in 1..<12 { levels.append(studio_test_rms(48000)) }
            // Wind continues between the two five-second car passes.
            let wind = levels[5...7].max()!
            try requireCheck(levels.allSatisfy { $0.isFinite && $0 > 0.0001 })
            try requireCheck(levels[2] > wind * 2 && levels[10] > wind * 2)
            print("Roadside restored both samples, wind between passes and the second car.")
        }
        if path.lastPathComponent == "Seven Steps.pulsar.json" {
            try requireCheck(studio.rack.wires[.gate] == .euclidGate && rms > 0.001)
        }
        studio.transport()
        _ = studio_test_rms(4800)
        let target = temp.appendingPathComponent(path.lastPathComponent)
        let copy = try file.write(studio.snapshot, to: target, replacing: false)
        if path.lastPathComponent == "Roadside.pulsar.json" {
            try requireCheck(copy.initial.rack.wires == studio.rack.wires)
            for slot in 0..<2 {
                try requireCheck(copy.initial.recordings[slot]?.pcm == studio.recordings[slot]?.pcm)
            }
        }
        studio.set(.tempo, file.initial.patch.values[0] == 137 ? 138 : 137)
        studio.toggle(0, 0)
        studio.edit { $0.accent.toggle() }
        studio.adjust(.cutoff, 0.73)
        _ = try copy.write(studio.snapshot, to: target, replacing: true)
        let edited = try SongFile.read(target)
        try SongJSON(edited).checkEdits(to: SongJSON(data))
        let reopened = try SongFile(data: edited)
        try requireCheck(reopened.initial.orbit == studio.orbit)
        try requireCheck(reopened.initial.nova == studio.nova)
        try requireCheck(reopened.initial.vectorKit == studio.vectorKit)
        try requireCheck(reopened.initial.kit.banks == studio.kit.banks)
        try requireCheck(reopened.initial.patch.banks == studio.patch.banks)
        try requireCheck(reopened.initial.rack.knobs[.cutoff] == 0.73)
        try requireCheck(reopened.initial.patch.values[0] == studio.value(.tempo))
    }
    await studio.returnToLocal()
    try requireCheck(studio.files.document == nil && studio.patch.banks == local.patch.banks && studio.kit.banks == local.kit.banks)
    try requireCheck(studio.rack.wires == local.rack.wires && !studio.running)
    let legacy = Data("""
    {"format":"pulsar-song","version":1,"tempo":true,"units":{"sq":{"len":7,"notes":[{"n":5,"g":true}]},
    "p16":{"pat":{"BD":[true]}},"mod":{"mute":false,"mute2":true,"inputs":[999,-3,25]}}}
    """.utf8)
    let old = try SongFile(data: legacy)
    try requireCheck(old.initial.patch.values[0] == 120 && old.initial.patch.banks[0].length == 7)
    try requireCheck(old.initial.patch.banks[0].notes[0].note == 5 && old.initial.kit.banks[0].on(0,0))
    try requireCheck(old.initial.rack.wires == [.pitch: .note] && old.initial.rack.secondMuted == true)
    var edit = old.initial
    edit.patch.banks[0].notes[0].note = 8
    let backup = temp.appendingPathComponent("Recovery/Recovery.pulsar.json")
    try SongFile.writeRecovery(old.encode(edit), to: backup)
    let restored = try SongFile(data: SongFile.read(backup))
    try requireCheck(restored.initial.patch.banks[0].notes[0].note == 8 && restored.initial.rack.secondMuted == true)
    let target = temp.appendingPathComponent("Test.pulsar.json")
    try legacy.write(to: target)
    try Data("external edit".utf8).write(to: target)
    do {
        _ = try old.write(old.initial, to: target, replacing: true)
        throw CheckFailure("Overwrote an external edit")
    } catch SongError.conflict {}
    let external = try Data(contentsOf: target)
    try requireCheck(external == Data("external edit".utf8))
    for bad in ["{}", "broken", #"{"format":"pulsar-song","version":true}"#,
                #"{"format":"pulsar-song","version":2}"#,
                #"{"format":"pulsar-song","version":1,"units":{"mod":{"samples":[{"data":"AQ=="}]}}}"#] {
        try requireCheck((try? SongFile(data: Data(bad.utf8))) == nil)
    }
    let future = Data(#"{"format":"pulsar-song","version":2}"#.utf8)
    try future.write(to: target)
    do {
        _ = try old.write(old.initial, to: target, replacing: false)
        throw CheckFailure("Replaced a newer song")
    } catch SongError.newer {}
    let nested = Data("""
    {"format":"pulsar-song","version":1,"units":{"sq":{"banks":[{"notes":[{"n":1,"future":"kept"}]}]},
    "other":{"opaque":42}},"unknown":[1,2,3]}
    """.utf8)
    let custom = try SongFile(data: nested)
    var modified = custom.initial
    modified.patch.banks[0].notes[0].note = 4
    let output = try custom.encode(modified)
    let text = String(decoding: output, as: UTF8.self)
    try requireCheck(text.contains(#""future":"kept""#) && text.contains(#""opaque":42"#) && text.contains(#""unknown":[1,2,3]"#))
    var state = SongState()
    state.recordings[1] = Recording(name: "Test", pcm: Data([1,2,3,4]))
    state.rack.settings = [359: 1, 250: 3]
    state.rack.columns = 3
    state.rack.order.swapAt(1,2)
    let fresh = SongFile(name: "Test", state: state)
    state.vectorKit.banks[3] = vectorBeat
    state.vectorKit.banks[3].rows[10] = 64
    state.vectorKit.bank = 3
    state.nova.set = 1
    state.nova.banks[0].steps[2] = 0
    state.nova.banks[0].steps[3] = -2
    state.nova.values[14] = 1
    state.nova.arp = true
    state.nova.direction = 2
    state.orbit.banks[7].length = 64
    state.orbit.banks[7].notes[63] = Step(note: 9, octave: -1, accent: true, slide: true, gate: true)
    state.orbit.mode = 3
    state.orbit.transpose = -7
    state.orbit.keyTranspose = true
    state.mixer.strips[6].pan = 0.25
    state.mixer.strips[6].order = [2,1,0,3]
    state.mixer.strips[6].slots[2] = Squeeze(present: true, on: false)
    state.mixer.fx[2][7] = 1
    state.mixer.fx[3][1] = -2.5
    let song = try fresh.write(state, to: temp.appendingPathComponent("Native.pulsar.json"), replacing: false)
    try requireCheck(song.initial.recordings[1]?.pcm == state.recordings[1]?.pcm && song.initial.rack.setting(359) == 1)
    try requireCheck(song.initial.rack.columns == 3 && song.initial.rack.order.prefix(5).elementsEqual(state.rack.order))
    try checkEditor(studio, temp)
    try SongJSON(SongFile.read(temp.appendingPathComponent("Native.pulsar.json"))).checkNewSong()
    try SongJSON(SongFile.read(temp.appendingPathComponent("ArrangerCheck.pulsar.json"))).checkArrangement()
    print("Passed \(fixtures.count) song imports, edits and round trips, legacy banks, samples and conflict checks.")
}

@MainActor func checkArrangement() throws {
    let song = try SongFile(data: Data("""
    {"format":"pulsar-song","version":1,"tempo":120,
     "song":{"mode":"song","order":[0,1,1,200,-1],"sections":[
        {"name":"Intro","bars":2,"banks":[0,-1,1],"fills":[2,-1,3]},
        {"name":"Verse","bars":1,"tempo":150,"banks":[-1,-1,0,-1,-1,4]}
     ]}}
    """.utf8))
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    s.loadSession(song.initial, document: song, url: nil)
    try requireCheck(s.arrangement.order == [0,1,1] && s.arrangement.mode == .song)
    s.transport()
    func advance(_ frames: UInt32) {
        // The offline bridge caps each render at 192,000 frames.
        for start in stride(from: UInt32(0), to: frames, by: 96000) {
            _ = studio_test_rms(min(96000, frames - start))
        }
        s.poll()
    }
    advance(200)
    try requireCheck(s.hasPart && s.orderIndex == 0 && s.sectionIndex == 0 && s.barIndex == 0)
    try requireCheck(s.playingDrums == 0 && s.sounding == 1 && s.playingRack == 15)
    advance(96000)
    try requireCheck(s.barIndex == 1 && s.playingDrums == 2 && s.sounding == 3)
    advance(96000)
    try requireCheck(s.orderIndex == 1 && s.sectionIndex == 1 && s.currentBPM == 150)
    try requireCheck(s.playingDrums == 15 && s.sounding == 0 && s.playingRack == 4)
    advance(76800)
    try requireCheck(s.orderIndex == 2 && s.sectionIndex == 1)
    advance(76800)
    try requireCheck(s.orderIndex == 0 && s.barIndex == 0 && s.sounding == 1)
    s.mode(.live, cue: 1)
    advance(38000)
    try requireCheck(s.sounding == 1)
    advance(38800)
    try requireCheck(s.sectionIndex == 1 && s.playingRack == 4)
    s.mode(.pattern)
    advance(96000)
    try requireCheck(!s.hasPart && s.sounding == 0 && s.currentBPM == 120)
    s.mode(.song)
    advance(96000)
    try requireCheck(s.hasPart && s.sectionIndex == 0 && s.playingDrums == 0)
    s.transport()
    s.mode(.live, cue: 1)
    s.seekSong(to: 2)
    try requireCheck(s.playback.cuedEntry == nil)
    s.mode(.song)
    s.seekSong(to: 2)
    try requireCheck(!s.running && s.orderIndex == 2 && s.currentBPM == 150)
    try requireCheck(roadside().downbeat(at: 2, tempo: 124, take: nil).bpm == 132)
    s.transport()
    advance(1)
    try requireCheck(s.orderIndex == 2 && s.globalStep == 48 && s.barIndex == 0 && s.currentBPM == 150)
    advance(76800)
    try requireCheck(s.orderIndex == 0 && s.playingDrums == 0)
    s.seekSong(to: 1)
    advance(1)
    try requireCheck(s.orderIndex == 1 && s.globalStep == 32 && s.playingRack == 4)
    advance(76800)
    try requireCheck(s.orderIndex == 2 && s.barIndex == 0)
    s.seekSong(to: 0)
    advance(1)
    try requireCheck(s.globalStep == 0 && s.currentBPM == 120 && s.playingDrums == 0)
    advance(96000)
    try requireCheck(s.barIndex == 1 && s.playingDrums == 2)
    s.seekSong(to: 0)
    advance(1)
    try requireCheck(s.barIndex == 0 && s.playingDrums == 0)
    s.transport()
    s.seekSong(to: 2)
    s.mode(.live, cue: 1)
    try requireCheck(s.playback.cuedEntry == nil)
    let reloaded = try SongFile(data: song.encode(s.snapshot))
    try requireCheck(reloaded.initial.arrangement.mode == .live && reloaded.initial.arrangement.cue == 1)
    try requireCheck(s.error == nil)
    print("Song order, repeated sections, fills, tempo, loop, Live cues and mode changes passed.")
}

func roadside() -> Arrangement {
    var song = Arrangement()
    song.add(banks: [-1,-1,-1,-1,-1,0])
    song.sections[0].name = "Roadside"
    song.sections[0].bars = 8
    song.duplicate(0)
    song.sections[1].name = "Passing cars"
    song.sections[1].bars = 4
    song.sections[1].tempo = 132
    song.sections[1].fills[5] = 1
    song.sections[1].mutes[2] = true
    song.sections[1].echo = false
    song.insert(0, at: 0)
    song.insert(1, at: 1)
    song.insert(0, at: 2)
    song.mode = .song
    return song
}

@MainActor private func checkEditor(_ studio: Studio, _ temp: URL) throws {
    let base = try SongFile(data: Data("""
    {"format":"pulsar-song","version":1,"song":{"cue":1,"mode":"live","order":[0,1,0],
    "sections":[{"name":"Drop","extra":123},{"name":"Keep","extra":456,"banks":[0,3]}]}}
    """.utf8))
    studio.loadSession(base.initial, document: base, url: nil)
    studio.arrange { $0.delete(0) }
    try requireCheck(studio.arrangement.cue == 0 && studio.arrangement.order == [0])
    studio.arrange { $0.sections[0].banks[5] = 2 }
    let data = try base.encode(studio.snapshot)
    let text = String(decoding: data, as: UTF8.self)
    try requireCheck(text.contains(#""extra":456"#) && !text.contains(#""extra":123"#))
    let reopened = try SongFile(data: data).initial.arrangement
    try requireCheck(reopened.order == [0] && reopened.sections.count == 1 && reopened.sections[0].banks == [0,3,-1,-1,-1,2])
    studio.arrange { $0.delete(0) }
    let empty = try SongFile(data: base.encode(studio.snapshot)).initial.arrangement
    try requireCheck(empty.sections.isEmpty && empty.order.isEmpty && empty.mode == .pattern)

    _ = studio_test_rms(256)
    let blank = SongState()
    let file = SongFile(name: "Roadside", state: blank)
    studio.loadSession(blank, document: file, url: nil)
    studio.arrange { $0 = roadside() }
    studio.syncMode()
    try requireCheck(studio.arrangement.bars == 20)
    studio.transport()
    func advance(_ frames: UInt32) {
        // The offline bridge caps each render at 192,000 frames.
        for start in stride(from: UInt32(0), to: frames, by: 96000) {
            _ = studio_test_rms(min(96000, frames - start))
        }
        studio.poll()
    }
    advance(200)
    try requireCheck(studio.playingRack == 0 && studio.playingDrums == 15 && studio.sounding == 15)
    studio.arrange { $0.move(2, to: 1) }
    try requireCheck(!studio.running && studio.arrangement.order == [0,0,1])
    studio.arrange { $0.order.remove(at: 0) }
    try requireCheck(studio.arrangement.bars == 12)
    studio.set(.tempo, 120)
    studio.transport()
    advance(8 * 96000 + 200)
    try requireCheck(studio.sectionIndex == 1 && studio.currentBPM == 132)
    advance(262000)
    try requireCheck(studio.barIndex == 3 && studio.playingRack == 1)
    advance(88000)
    try requireCheck(studio.sectionIndex == 0 && studio.playingRack == 0)
    studio.transport()
    let saved = try file.write(studio.snapshot, to: temp.appendingPathComponent("ArrangerCheck.pulsar.json"), replacing: false)
    let recoveryURL = temp.appendingPathComponent("EditorRecovery.json")
    try SongFile.writeRecovery(file.encode(studio.snapshot), to: recoveryURL)
    let recovered = try SongFile(data: SongFile.read(recoveryURL))
    try requireCheck(recovered.initial.arrangement.sections == saved.initial.arrangement.sections)
    try requireCheck(recovered.initial.arrangement.order == [0,1])
    guard let data = studio.arrangement.localData else { throw CheckFailure("No local arrangement") }
    let local = try Arrangement(localData: data)
    try requireCheck(local.bars == 12 && saved.initial.arrangement.order == [0,1])
    try requireCheck(saved.initial.arrangement.sections == local.sections && studio.error == nil)
    print("Roadside playback, arrangement edits, metadata, local restore and save passed.")
}

let vectorBeat = Rhythm(rows: [0x1111, 0x1010, 0, 0, 0, 0, 0, 0x1111, 0x4444, 1, 0, 0x0101])

@MainActor func checkVector() throws {
    let studio = Studio(testRate: 48000)
    studio.connect()
    studio.bypassSendsForTest()
    defer { studio.shutdown() }
    studio.muteDrums()
    studio.mute()
    let other = studio.kit
    for row in 0..<11 {
        studio.hit(row, machine: .vector)
        let rms = studio_test_rms(6000)
        try requireCheck(rms.isFinite && rms > 0.0001, "Silent Vector voice")
        _ = studio_test_rms(96000)
    }
    studio.chooseDrums(3, machine: .vector)
    studio.replaceDrums(vectorBeat, machine: .vector)
    studio.toggle(10, 6, machine: .vector)
    studio.drumLength(13, machine: .vector)
    studio.voice(9, \.tune, 0.66, machine: .vector)
    studio.voice(11, \.level, 0.8, machine: .vector)
    studio.drumLevel(0.7, machine: .vector)
    try requireCheck(studio.kit == other)
    let state = studio.snapshot
    let encoded = try SongFile(name: "Vector", state: state).encode(state)
    let file = try SongFile(data: encoded)
    try requireCheck(file.initial.vectorKit == studio.vectorKit)
    studio.transport()
    let beat = studio_test_rms(48000)
    studio.poll()
    try requireCheck(beat > 0.001 && studio.playingVector == 3)
    studio.muteDrums(machine: .vector)
    _ = studio_test_rms(96000)
    let quiet = studio_test_rms(48000)
    try requireCheck(quiet < 0.0001 && studio.error == nil)
    let muted = try SongFile(data: file.encode(studio.snapshot))
    try requireCheck(muted.initial.vectorMuted && muted.initial.vectorKit.current.on(10, 6))
    print("Vector-9 audition, independent patterns, song edits and mute passed. RMS", beat, quiet)
}

// Optional read-only comparison with a constant 120 BPM arrangement.
@MainActor func checkVectorSong(_ url: URL) throws {
    let data = try SongFile.read(url)
    let file = try SongFile(data: data)
    let studio = Studio(testRate: 48000)
    studio.connect()
    defer { studio.shutdown() }
    studio.loadSession(file.initial, document: file, url: nil)
    let song = studio.arrangement
    guard !song.order.isEmpty, studio.value(.tempo) == 120,
          song.sections.allSatisfy({ $0.tempo == 0 || $0.tempo == 120 }) else {
        throw SongError.invalid("benchmark tempo or order")
    }
    let unchanged = try file.encode(studio.snapshot)
    try requireCheck(unchanged == data)
    if let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any],
       let performance = raw["take"] as? [String: Any],
       let moves = performance["events"] as? [Any], !moves.isEmpty {
        try requireCheck(file.initial.take?.events.count == moves.count, "Missing legacy performance")
    }
    if let take = file.initial.take {
        print("Loaded \(take.events.count) moves. First event at step \(take.events[0].at).")
        if !take.enabled { studio.toggleTake() }
    }
    // The benchmark follows the order even if the last performance used Live.
    if song.mode != .song { studio.mode(.song) }
    studio.transport()
    var novaBars = 0
    var soloBars = 0
    var played = Set<Int>()
    for (position, index) in song.order.enumerated() {
        let section = song.sections[index]
        for bar in 0..<section.bars {
            let rms = studio_test_rms(96000)
            studio.poll()
            let fill = section.fills[1]
            let bank = bar == section.bars-1 && fill >= 0 ? fill : section.banks[1]
            try requireCheck(studio.orderIndex == position && studio.barIndex == bar && studio.sectionIndex == index)
            try requireCheck(studio.playingVector == (bank < 0 ? 15 : bank) && rms.isFinite)
            let novaFill = section.fills[3]
            let nv = bar == section.bars-1 && novaFill >= 0 ? novaFill : section.banks[3]
            try requireCheck(studio.playingNova == (nv < 0 ? 15 : nv))
            if nv >= 0 { novaBars += 1 }
            if bank >= 0 { played.insert(bank) }
            if bank >= 0 && nv < 0 && studio.playingOrbit == 15 && studio.playingDrums == 15 && studio.sounding == 15 && studio.playingRack == 15 {
                try requireCheck(rms > 0.0001)
                soloBars += 1
            }
        }
    }
    _ = studio_test_rms(1024)
    studio.poll()
    try requireCheck(studio.orderIndex == 0 && studio.barIndex == 0 && studio.error == nil)
    if novaBars > 0 {
        studio.transport()
        var isolated = file.initial
        isolated.take = nil
        isolated.arrangement = Arrangement()
        isolated.orbit.muted = true
        isolated.muted = true
        isolated.drumMuted = true
        isolated.vectorMuted = true
        isolated.rack.muted = true
        isolated.rack.secondMuted = true
        studio.loadSession(isolated, document: file, url: nil)
        // Silence wet returns from the previous section for the isolated attack test.
        studio.editMix { $0.fx[0][5] = 0; $0.fx[1][3] = 0 }
        _ = studio_test_rms(96000)
        studio.transport()
        let levels = (0..<16).map { _ in studio_test_rms(6000) }
        let attacks = isolated.nova.current.steps.indices.filter { isolated.nova.current.steps[$0] >= 0 }
        if attacks == [2,10] && !isolated.nova.muted && isolated.nova.patch == 0 {
            try requireCheck(levels[0] < 0.0001 && levels[2] > 0.001 && levels[10] > 0.001)
        }
        print("Nova-6 active bars", novaBars, "isolated attacks", attacks.map { ($0+1, levels[$0]) })
    }
    print("Vector-9 checked", song.bars, "bars, banks", played.sorted().map { letters[$0] }, "and loop. Audible solo bars", soloBars)
}

@MainActor func checkNova() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    s.bypassSendsForTest()
    defer { s.shutdown() }
    s.muteDrums()
    s.mute()
    s.set(.tempo, 120)
    s.novaKey("a", note: 60)
    s.novaKey("d", note: 64)
    let live = studio_test_rms(6000)
    s.releaseNova()
    _ = studio_test_rms(96000)
    let quiet = studio_test_rms(6000)
    try requireCheck(live > 0.001 && quiet < 0.0001 && s.novaEditor.held.isEmpty)
    s.editNova { $0.set = 1; $0.bank = 2; $0.gate = 0.18 }
    for c in [-1,-1,0,-2,-1,-1,-1,-1,-1,-1,0,-1,-1,-1,-1,-1] { s.enterChord(c) }
    try requireCheck(s.novaEditor.step == 0 && s.nova.pads[0].1 == [48,55,58,62,65])
    let local = Nova.restore(s.nova.data)
    try requireCheck(local == s.nova)
    let file = SongFile(name: "Chords", state: s.snapshot)
    let saved = try SongFile(data: file.encode(s.snapshot))
    try requireCheck(saved.initial.nova == local)
    s.transport()
    let levels = (0..<16).map { _ in studio_test_rms(6000) }
    s.poll()
    try requireCheck(s.playingNova == 2 && levels[0] < 0.0001 && levels[2] > 0.001 && levels[3] > 0.001 && levels[10] > 0.001)
    for direction in Nova.directions.indices {
        s.editNova { $0.arp = true; $0.direction = direction }
        let rms = studio_test_rms(96000)
        try requireCheck(rms > 0.001 && rms.isFinite)
    }
    s.editNova { $0.muted = true }
    _ = studio_test_rms(96000)
    let muted = studio_test_rms(96000)
    try requireCheck(muted < 0.0001 && s.error == nil)
    let bad = Nova.restore(Data("""
    {"bank":500,"patch":"bad","set":"bad","gate":-400,"p":{"chorus":999},"banks":[{"len":-7,"steps":[90]}]}
    """.utf8))
    try requireCheck(bad.bank == 7 && bad.patch == 0 && bad.set == 0 && bad.gate == 0.05 && bad.values[20] == 3)
    print("Nova-6 live notes, release, chord timing, hold, four arps, mute and restore passed.")
}

@MainActor func checkOrbit() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    s.bypassSendsForTest()
    defer { s.shutdown() }
    s.muteDrums()
    s.mute()
    s.set(.tempo, 120)
    s.editOrbit { $0.bank = 7 }
    s.orbitLength(64)
    for i in [0,16,32,48,63] {
        s.orbitEditor.step = i
        s.editOrbitStep { $0 = Step(note: i%12, accent: true, slide: i == 63, gate: true) }
    }
    let local = Orbit.restore(s.orbit.data)
    try requireCheck(local == s.orbit)
    s.transport()
    for i in 0..<65 {
        let rms = studio_test_rms(6000)
        s.poll()
        try requireCheck(s.orbitHead == i%64 && s.playingOrbit == 7)
        if i%16 == 0 || i == 63 { try requireCheck(rms > 0.0001) }
    }
    s.transport()
    s.editOrbit { $0.keyTranspose = true }
    s.orbitKey("g", note: 67)
    try requireCheck(s.orbit.transpose == 7 && s.orbitEditor.held.isEmpty)
    s.editOrbit { $0.keyTranspose = false; $0.hold = true; $0.mode = 1; $0.octaves = 2 }
    s.orbitKey("a", note: 60)
    s.orbitKey("g", note: 67)
    s.orbitKey("a", note: nil)
    s.orbitKey("g", note: nil)
    _ = studio_test_rms(48000)
    let held = studio_test_rms(48000)
    s.releaseOrbit()
    _ = studio_test_rms(144000)
    let quiet = studio_test_rms(48000)
    try requireCheck(held > 0.001 && quiet < 0.0001 && s.error == nil)
    let file = SongFile(name: "Orbit", state: s.snapshot)
    let copy = try SongFile(data: file.encode(s.snapshot))
    try requireCheck(copy.initial.orbit == s.orbit)
    let hostile = Orbit.restore(Data("""
    {"bank":99,"banks":[{"len":999,"notes":[{"n":999,"o":-123}]}],"arp":{"mode":42,"tr":999},"p":{"tune":-100,"cut":20}}
    """.utf8))
    try requireCheck(hostile.bank == 7 && hostile.banks[0].length == 64 && hostile.banks[0].notes[0].note == 12)
    try requireCheck(hostile.mode == 0 && hostile.transpose == 24 && hostile.values[1] == -12 && hostile.values[12] == 1)
    print("Orbit-1 passed four pages, step 64, wrap, transpose, latched arp, release and song restore.")
}

@MainActor func checkGlassHarbour(_ url: URL) throws {
    let file = try SongFile(data: SongFile.read(url))
    var state = file.initial
    state.muted = true
    state.drumMuted = true
    state.vectorMuted = true
    state.nova.muted = true
    state.rack.muted = true
    state.rack.secondMuted = true
    let s = Studio(testRate: 48000)
    s.loadSession(state, document: file, url: nil)
    s.connect()
    defer { s.shutdown() }
    s.transport()
    var levels = [Double]()
    for (i, bank) in [15,0,0,1,1,0].enumerated() {
        for bar in 0..<8 {
            let rms = studio_test_rms(144000)
            s.poll()
            try requireCheck(s.orderIndex == i && s.barIndex == bar && s.playingOrbit == bank)
            if bar == 4 { levels.append(rms) }
        }
    }
    _ = studio_test_rms(512)
    s.poll()
    print("Glass Harbour, isolated Orbit-1 levels by section", levels)
    try requireCheck(s.orderIndex == 0 && s.playingOrbit == 15 && s.error == nil)
    for i in levels.indices {
        try requireCheck((2...4).contains(i) ? levels[i] > 0.0001 : levels[i] < 0.0001)
    }
}

// Check the on-disk fields independently of SongFile. A matching change to the
// reader and writer could otherwise hide a break in the version 1 format.
private struct SongJSON {
    let root: [String: Any]

    init(_ data: Data) throws {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SongError.invalid("test document")
        }
        root = object
    }

    subscript(path: String) -> Any? {
        var value: Any? = root
        for key in path.split(separator: ".") {
            if let index = Int(key), let list = value as? [Any], list.indices.contains(index) {
                value = list[index]
            } else {
                value = (value as? [String: Any])?[String(key)]
            }
        }
        return value
    }

    func expect(_ path: String, _ expected: Any?) throws {
        // Arrays distinguish a missing field from an explicit JSON null.
        func canonical(_ value: Any?) throws -> Data {
            try JSONSerialization.data(withJSONObject: value.map { [$0] } ?? [], options: .sortedKeys)
        }
        let matches = try canonical(self[path]) == canonical(expected)
        try requireCheck(matches, "Unexpected song field at \(path)")
    }

    func checkEdits(to original: SongJSON) throws {
        for path in ["mixer", "song", "take", "units.v9", "units.nv", "units.ob"] {
            try expect(path, original[path])
        }
        if original["units.mod"] != nil {
            for key in ["layout", "samples", "inputs", "conductor"] {
                try expect("units.mod." + key, original["units.mod." + key])
            }
        }
        try expect("tempo", original["tempo"] as? Int == 137 ? 138 : 137)
        try expect("units.mod.knobs.11", 0.73)
    }

    func checkNewSong() throws {
        try expect("format", "pulsar-song")
        try expect("version", 1)
        try expect("mixer.strips.mod2.pan", 0.25)
        try expect("mixer.strips.mod2.order", [2,1,0,3])
        try expect("mixer.strips.mod2.slots.2.present", true)
        try expect("mixer.strips.mod2.slots.2.on", false)
        try expect("mixer.glue.auto", true)
        try expect("mixer.wall.ceiling", -2.5)
        try expect("units.mod.samples.1.data", "AQIDBA==")
        try expect("units.mod.samples.1.loop", true)
        for key in ["sq", "p16"] {
            try requireCheck((self["units." + key + ".banks"] as? [Any])?.count == 8)
        }
        try expect("units.v9.bank", 3)
        for hit in ["CR.0", "RD.6", "OH.2", "CH.4", "AC.8"] {
            try expect("units.v9.banks.3.pat." + hit, true)
        }
        try expect("units.v9.banks.3.pat.CB", nil)
        try expect("units.nv.set", "Detroit stabs")
        try expect("units.nv.mode", "arp")
        try expect("units.nv.arp", "up-down")
        try expect("units.nv.p.vca", "gate")
        for (index, note) in [-1,-1,0,-2].enumerated() {
            try expect("units.nv.banks.0.steps.\(index)", note)
        }
        try expect("units.ob.banks.7.len", 64)
        try expect("units.ob.banks.7.notes.63", ["n": 9, "o": -1, "a": true, "s": true, "g": true] as [String: Any])
        try expect("units.ob.arp.mode", 3)
        try expect("units.ob.arp.tr", -7)
        try expect("units.ob.keyTr", true)
    }

    func checkArrangement() throws {
        try expect("song.mode", "song")
        try expect("song.order", [0,1])
        try expect("song.sections.0.name", "Roadside")
        try expect("song.sections.0.bars", 8)
        try expect("song.sections.0.banks", [-1,-1,-1,-1,-1,0])
        try expect("song.sections.1.tempo", 132)
        try expect("song.sections.1.fills.5", 1)
        try expect("song.sections.1.mutes.2", true)
        try expect("song.sections.1.echo", false)
    }
}
