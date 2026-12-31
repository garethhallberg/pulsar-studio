import SwiftUI
import AppKit

@MainActor func checkSquelch() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    s.bypassSendsForTest()
    defer { s.shutdown() }
    try requireCheck(s.error == nil)
    s.muteDrums()
    s.set(.tempo, 120)
    s.set(.cutoff, 1e38)
    try requireCheck(s.value(.cutoff) == 1)
    s.set(.cutoff, 0.45)
    s.transport()
    let first = studio_test_rms(4800)
    s.poll()
    try requireCheck(first > 0.001 && first < 1 && s.head == 0)
    s.choose(1)
    _ = studio_test_rms(12000)
    s.poll()
    try requireCheck(s.sounding == 0 && s.head == -1)
    _ = studio_test_rms(84000)
    s.poll()
    try requireCheck(s.sounding == 1 && s.head == 0)
    s.transport()
    _ = studio_test_rms(48000)
    let rest = studio_test_rms(4800)
    s.edit { $0.accent = true; $0.slide = true }
    s.enter(7)
    let hit = studio_test_rms(4800)
    try requireCheck(hit > rest + 0.001 && s.selected == 1)
    s.length(7)
    s.copy()
    s.choose(7)
    guard let copy = s.clipboard else { throw CheckFailure("Missing bass clipboard") }
    s.replace(copy)
    try requireCheck(s.note.note == 7 && s.note.slide && s.note.accent && s.pattern.length == 7)
    s.wave(true)
    let data = try JSONEncoder().encode(s.patch)
    let p = Patch.restore(data)
    try requireCheck(p.banks == s.patch.banks && p.bank == 7 && p.square)
    s.transport()
    _ = studio_test_rms(42500)
    s.poll()
    try requireCheck(s.head == 0 && s.sounding == 7 && s.error == nil)
    s.mute()
    _ = studio_test_rms(48000)
    let muted = studio_test_rms(12000)
    try requireCheck(muted < 0.0001)
    print("Passed. Lesson RMS \(first), audition \(hit), muted \(muted). Bank and length changes follow Rust.")
}

@MainActor func checkClock(rate: UInt32) throws {
    let s = Studio(testRate: rate)
    s.connect()
    defer { s.shutdown() }
    try requireCheck(s.sampleRate == rate && !studio_open(rate))
    s.set(.tempo, 120)
    s.length(7)
    s.transport()
    // Split the render so the status queue is drained regularly.
    for second in 0..<14 {
        let rms = studio_test_rms(second == 13 ? rate - 1 : rate)
        try requireCheck(rms.isFinite && rms > 0.0001)
    }
    s.poll()
    try requireCheck(s.globalStep == 111 && s.head == 6 && s.drumHead == 15)
    _ = studio_test_rms(4)
    s.poll()
    try requireCheck(s.globalStep == 112 && s.head == 0 && s.drumHead == 0)
    s.chooseDrums(2)
    s.chooseDrums(5, machine: .vector)
    s.choose(3)
    s.set(.tempo, 90)
    s.set(.swing, 0.2)
    _ = studio_test_rms(rate * 2)
    s.poll()
    try requireCheck(s.sounding == 0 && s.playingDrums == 0 && s.globalStep == 124)
    _ = studio_test_rms(rate * 2 / 3 - 64)
    s.poll()
    try requireCheck(s.globalStep == 127 && s.playingVector == 0 && s.sounding == 0 && s.playingDrums == 0)
    _ = studio_test_rms(128)
    s.poll()
    try requireCheck(s.globalStep == 128 && s.playingVector == 5 && s.sounding == 3 && s.playingDrums == 2)
    s.transport()
    s.toggle(0, 0)
    s.toggle(11, 0)
    s.voice(0, \.level, 0.9)
    s.drumLength(9)
    let data = try JSONEncoder().encode(s.kit)
    try requireCheck(Kit.restore(data) == s.kit)
    // Allow the audition to decay before measuring the sequenced drum.
    _ = studio_test_rms(rate * 2)
    let quiet = studio_test_rms(rate / 8)
    s.transport()
    let hit = studio_test_rms(rate / 8)
    try requireCheck(hit > quiet + 0.001 && s.error == nil)
    print("Passed at \(rate) Hz. Both downbeats on step 112, both bank changes on step 128, isolated drum RMS \(hit).")
}

// Follow the native Modular lessons with the same blank banks as File → New Song.
@MainActor func checkFirstLeads() throws {
    let s = Studio(testRate: 48000)
    var state = SongState()
    state.kit.banks[0] = Rhythm()
    state.patch.banks[0] = Pattern()
    s.loadSession(state, document: nil, url: nil)
    s.connect()
    defer { s.shutdown() }
    s.set(.tempo, 120)
    s.setMaster(0.25)
    s.loadWires([:])
    s.adjust(.one, 0.2)
    s.muteRack()
    s.transport()
    func measure() throws -> Double {
        _ = studio_test_rms(48000)
        let rms = studio_test_rms(48000)
        try requireCheck(rms.isFinite && rms >= 0 && s.error == nil)
        return rms
    }
    try requireCheck(measure() < 0.0001)
    s.wire(.first, to: .saw)
    let direct = try measure()
    try requireCheck(direct > 0.001)
    for (i,n) in [13,0,20,0,25,0,20,0].enumerated() { s.setRack(UInt32(100+i), Double(n)) }
    s.wire(.pitch, to: .sequencePitch)
    try requireCheck(measure() > 0.001)
    s.wire(.pitch, to: nil)
    s.wire(.audio, to: .saw)
    s.wire(.first, to: .amp)
    try requireCheck(measure() < 0.0001, "The amplifier should be closed without CV")
    s.wire(.gain, to: .sequenceGate)
    s.wire(.pitch, to: .sequencePitch)
    let pulses = try measure()
    try requireCheck(pulses > 0.001 && pulses < direct)
    s.wire(.gate, to: .sequenceGate)
    s.wire(.gain, to: .envelope)
    try requireCheck(measure() > 0.001)
    s.wire(.gate, to: nil)
    try requireCheck(measure() < 0.0001)
    s.loadWires([.filter: .saw, .first: .low])
    s.adjust(.cutoff, 0.25)
    try requireCheck(measure() > 0.0001)
    s.wire(.filter, to: nil)
    s.wire(.cutoff, to: .saw)
    try requireCheck(measure() < 0.0001, "CV alone should not feed the filter audio input")
    s.wire(.filter, to: .saw)
    s.wire(.cutoff, to: .envelope)
    s.wire(.gate, to: .sequenceGate)
    try requireCheck(measure() > 0.001)
    s.wire(.cutoff, to: .sine)
    s.adjust(.two, 0)
    s.wire(.second, to: .saw)
    s.setMixLevel(6,0.1)
    // At the bottom of the sweep the filter can close almost completely.
    // Compare both channels over a complete cycle instead of one meter frame.
    var peaks: [Float] = []
    var dry: [Float] = []
    for _ in 0..<40 {
        _ = studio_test_rms(4800)
        peaks.append(mixer_meter(10))
        dry.append(mixer_meter(12))
    }
    guard let high = peaks.max(), let low = peaks.min(), let second = dry.min() else {
        throw CheckFailure("Missing mixer peaks")
    }
    try requireCheck(s.rack.knobs[.two] == 0.1 && high > 0.001 && high > 2*low && second > 0.001,
                 "Filter range \(low)…\(high), dry minimum \(second)")
    print("Modular sweep range",low,high,"dry minimum",second)
    print("Modular lessons passed. Direct saw RMS",direct,"gated RMS",pulses)
}

@MainActor func checkRack() throws {
    try requireCheck(Rack.starter.map(\.family) == [.io, .source, .filter, .amplifier, .io])
    try requireCheck(Module.studio.controlFamily == .modulation)
    for module in [Module.amp, .ampB, .ampC, .ampD] {
        try requireCheck(module.family == .amplifier && module.controlFamily == .envelope)
    }
    let s = Studio(testRate: 48000)
    s.connect()
    s.bypassSendsForTest()
    defer { s.shutdown() }
    s.muteDrums()
    s.mute()
    s.transport()
    _ = studio_test_rms(48000)
    try requireCheck(studio_test_rms(12000) < 0.0001)
    s.muteRack()
    let follow = studio_test_rms(48000)
    try requireCheck(follow > 0.001 && follow < 1, "Follow SQ silent")
    try requireCheck(!rack_wire(12, 99) && !rack_wire(99, 9) && !rack_knob(11, .nan))
    try requireCheck(Jack.input(.audio).connection(with: .input(.pitch)) == nil)
    try requireCheck(Jack.output(.note).connection(with: .output(.gate)) == nil)
    try requireCheck(Jack.output(.low).connection(with: .input(.audio))?.0 == .audio)
    s.loadWires([.filter: .saw, .first: .low, .second: .low])
    try requireCheck(Set(Inlet.allCases.map(\.rawValue)) == Set(0..<51))
    try requireCheck(Set(Outlet.allCases.map(\.rawValue)) == Set(1...73))
    let saved = s.rack.wires
    s.rack.order.swapAt(0, 2)
    for width: CGFloat in [1060, 1250, 1960] {
        let layout = RackLayout(order: Module.allCases, width: width)
        for jack in Jack.all { try requireCheck(layout.hit(layout.point(jack)) == jack) }
        try requireCheck(layout.hit(.zero) == nil)
    }
    // The leads must land on the sockets painted on each module.
    let drawn = RackLayout(order: Module.allCases, width: 5 * RackLayout.modulePitch)
    for jack in Jack.all {
        let centre = drawn.centre(jack.details.module), at = drawn.point(jack), spot = Module.spot(jack)
        try requireCheck(abs(centre.x - Module.size.width / 2 + spot.x - at.x) < 0.5
                         && abs(centre.y - Module.size.height / 2 + spot.y - at.y) < 0.5, "Socket and lead apart: " + jack.label)
    }
    let data = try JSONEncoder().encode(s.rack)
    let copy = Rack.restore(data)
    try requireCheck(copy.wires == saved && copy.order == s.rack.order && !copy.muted)
    var bad = copy
    bad.knobs[.one] = -1
    let invalid = try JSONEncoder().encode(bad)
    try requireCheck(Rack.restore(invalid).muted)
    _ = studio_test_rms(48000)
    let both = studio_test_rms(12000)
    s.wire(.first, to: nil)
    _ = studio_test_rms(48000)
    let single = studio_test_rms(12000)
    s.wire(.second, to: nil)
    _ = studio_test_rms(48000)
    let quiet = studio_test_rms(12000)
    try requireCheck(both > single && single > 0.001 && quiet < 0.0001 && s.error == nil)
    try checkPlayers(s)
    print("Modular RMS: Follow SQ \(follow), two outputs \(both), second only \(single), unplugged \(quiet).")
}

// Stereo WAV longer than the old 15-second limit, decoded by the same importer as Load.
@MainActor func checkPlayers(_ s: Studio) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
    defer { try? FileManager.default.removeItem(at: url) }
    let bytes: UInt32 = 17 * 44100 * 4
    var wav = Data("RIFF".utf8)
    func put<T: FixedWidthInteger>(_ n: T) {
        withUnsafeBytes(of: n.littleEndian) { wav.append(contentsOf: $0) }
    }
    put(bytes+36)
    wav.append(Data("WAVEfmt ".utf8))
    put(UInt32(16)); put(UInt16(1)); put(UInt16(2)); put(UInt32(44100))
    put(UInt32(176400)); put(UInt16(4)); put(UInt16(16))
    wav.append(Data("data".utf8))
    put(bytes)
    for frame in 0..<(bytes/4) {
        let y: Int16 = frame % 100 < 50 ? 8000 : -8000
        put(y); put(y)
    }
    try wav.write(to: url)
    let clip = try Recording.decode(url)
    try requireCheck(abs(clip.pcm.count - 17*48000) < 512)
    try requireCheck(clip.upload(0) && clip.upload(1))
    s.loadWires([.first: .sampleAOut, .scopeIn: .sampleAOut])
    try requireCheck(rack_setting(360, 1))
    for _ in 0..<16 { try requireCheck(studio_test_rms(48000) > 0.001) }
    try requireCheck((0..<320).contains { abs(rack_trace(UInt32($0))) > 0.01 })
    s.loadWires([.second: .sampleBOut])
    s.setRack(359, 1)
    try requireCheck(rack_setting(361, 1))
    for _ in 0..<18 { try requireCheck(studio_test_rms(48000) > 0.001) }
    try requireCheck(rack_setting(361, 0))
    _ = studio_test_rms(48000)
    try requireCheck(studio_test_rms(48000) < 0.0001)
    print("Stereo WAV passed 15 seconds. Scope, second player, loop and cut passed.")
}

extension Studio {
    // A muted voice can leave several seconds of wet signal at the master.
    // Measure the dry signal in tests of note releases and disconnected leads.
    func bypassSendsForTest() {
        editMix { $0.fx[0][0] = 0; $0.fx[1][0] = 0 }
    }
}

@MainActor func checkMixer() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    try requireCheck(!mixer_control(0, 40, .nan) && !mixer_control(5, 50, 1) && !mixer_control(255,42,1))
    s.toggleMixMute(5)
    try requireCheck(!s.rack.muted && s.mixMuted(6))
    s.toggleMixMute(5)
    s.setMixLevel(0,0.7)
    s.editMix {
        $0.strips[0].hall = 0
        $0.strips[0].pan = 0
        $0.strips[0].solo = true
    }
    s.transport()
    _ = studio_test_rms(48000)
    let left = studio_test_rms(48000)
    try requireCheck(s.kit.level == 0.7 && left > 0.001 && mixer_meter(0) > 0.01 && mixer_meter(1) < 0.0001)
    try requireCheck(mixer_meter(4) < 0.0001 && mixer_meter(14) > 0.01 && mixer_meter(49) > -100)
    s.toggleMixMute(0)
    _ = studio_test_rms(48000)
    let quiet = studio_test_rms(12000)
    try requireCheck(s.drumMuted && quiet < 0.0001)
    s.editMix {
        $0.strips[0].pan = 1
        $0.strips[0].echo = 0.9
        $0.strips[0].order = [2,0,1,3]
        $0.strips[0].slots[2] = Squeeze(present: true,sustain: 0.7)
        $0.fx[0][1] = 3
        $0.fx[3][1] = -4
    }
    s.toggleMixMute(0)
    _ = studio_test_rms(96000)
    _ = studio_test_rms(48000)
    try requireCheck(mixer_meter(1) > 0.01 && mixer_meter(0) < 0.0001)
    s.toggleMixMute(0)
    _ = studio_test_rms(12000)
    let tail = studio_test_rms(24000)
    try requireCheck(tail > 0.0001 && s.error == nil)
    let file = SongFile(name: "Mixer", state: s.snapshot)
    let copy = try SongFile(data: file.encode(s.snapshot))
    try requireCheck(copy.initial.mixer == s.mixer && Mix.restore(s.mixer.data) == s.mixer)
    let bad = Mix(["strips":["p16":["key":72,"pan":true,"order":[1,1,2,3],"eq":[2,-1,false]]],
                   "wall":["ceiling":12],"echo":["time":100,"on":0]])
    try requireCheck(bad.strips[0].order == [0,1,2,3] && bad.strips[0].key == 0 && bad.strips[0].pan == 0.5)
    try requireCheck(bad.strips[0].eq == [1,0,0.5] && bad.fx[3][1] == 0 && bad.fx[0][1] == 5 && bad.fx[0][0] == 1)
    print("Mixer solo, pan, mute, meters, echo tail and restore passed.",left,quiet,tail)
}


/// The pedals reach the engine, change the sound and travel with songs and takes.
@MainActor func checkPedals() throws {
    var mix = Mix()
    mix.strips[2].pedals[1] = Pedal(.scorch)
    mix.strips[2].pedals[1].knobs = [0.8, 0.3, 0.9, 0.6]
    mix.strips[3].pedals[0] = Pedal(.swirl)
    mix.strips[3].pedals[0].follow = false
    mix.strips[3].pedals[0].on = false
    mix.strips[4].slots[2].present = true
    try requireCheck(Mix.restore(mix.data) == mix, "Pedals changed on the way through a song")
    try requireCheck(mix.strips[2].inserts.count == 2 + 4 * 6 + 4 * MixStrip.pedalWidth)
    try requireCheck(400 + 2 + 4 * 6 == MixStrip.pedalBase)
    try requireCheck(mix.strips[2].pedal(1)?.name == "Scorch" && mix.strips[2].pedal(0) == nil && mix.strips[4].pedal(2)?.name == "Squeeze")
    // An older version sees an empty slot where a new pedal is, and its own Squeeze where that is.
    func slot(_ strip: String, _ i: Int) -> [String: Any]? {
        (((mix.fields["strips"] as? [String: Any])?[strip] as? [String: Any])?["slots"] as? [[String: Any]])?[i]
    }
    try requireCheck(slot("sq", 1)?["present"] as? Bool == false && slot("ob", 2)?["present"] as? Bool == true)
    let odd = Mix(["strips": ["sq": ["slots": [["pedal": ["kind": "scorch", "drive": 7, "tone": "loud"]], ["pedal": ["kind": "unknown"]],
                                               ["present": true, "pedal": ["kind": "swirl"]]]]]])
    try requireCheck(odd.strips[2].pedals[0].knobs == [1, 0.5, 1, 0.5])
    try requireCheck(odd.strips[2].pedals[1].kind == .none && odd.strips[2].pedals[2].kind == .none && odd.strips[2].slots[2].present)
    var speed = Pedal(.swirl)
    try requireCheck(speed.rate == "1 BAR")
    speed.follow = false
    speed.knobs[0] = 0
    try requireCheck(speed.rate == "0.05 Hz")

    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    s.bypassSendsForTest()
    s.muteDrums()
    try requireCheck(mixer_control(2, 426, 0.5) && mixer_control(2, 453, 0) && !mixer_control(2, 454, 0))
    s.editMix { $0.strips[2].pedals[1] = Pedal(.scorch) }
    s.recordTake()
    _ = studio_test_rms(96000)
    try requireCheck(mixer_meter(18 + 2 * 4 + 1) > 0.05, "The valves are cold")
    s.editMix { $0.strips[2].pedals[1].knobs[0] = 0.9 }
    _ = studio_test_rms(12000)
    s.transport()
    _ = studio_test_rms(512)
    guard let take = s.deck.take else { throw CheckFailure("No pedal moves recorded") }
    try requireCheck(take.events.contains { $0.args.1 == Double(MixStrip.pedalBase + MixStrip.pedalWidth) && $0.lane == .mixer })
    let rows = take.fields["initial"] as? [[Any]] ?? []
    let mentions = rows.filter { ($0[0] as? String) == "set_param" && (($0[2] as? Double) ?? 0) >= 426 }
    try requireCheck(mentions.count == MixStrip.pedalWidth, "Empty slots were saved in the take")
    try requireCheck(Performance(take.fields)?.events.count == take.events.count)
}

/// Displays redraw while there is sound and leave the app idle once it has died away.
@MainActor func checkMeters() throws {
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown(); Meters.shared.forget() }
    let meters = Meters.shared
    meters.forget()
    s.editMix {
        $0.strips[0].slots[0].present = true
        $0.strips[2].pedals[0] = Pedal(.scorch)
        $0.strips[3].pedals[0] = Pedal(.swirl)
    }
    // Everything the Mixer and Studio windows show.
    for channel in 0..<8 {
        _ = meters(.needle(channel))
        for side in 0..<2 { _ = meters(.ladder(channel: channel, side: side)) }
    }
    for i in 0..<5 { _ = meters(.loudness(i)) }
    for index in [16, 17, 18] { _ = meters(.reduction(index)) }
    _ = meters(.heat(26))
    _ = meters(.sweep(30))
    func run(_ ticks: Int) -> Int {
        (0..<ticks).reduce(0) { sum, _ in
            _ = studio_test_rms(2400)
            return sum + meters.tick()
        }
    }
    s.transport()
    try requireCheck(run(40) > 40 && meters(.needle(7)) > 0.05 && meters(.ladder(channel: 0, side: 0)) > 4)
    s.transport()
    for _ in 0..<12 { _ = studio_test_rms(192000) } // Echo, hall and the loudness windows run out.
    _ = run(60)
    try requireCheck(run(40) == 0, "A silent studio is still redrawing")
    try requireCheck(meters(.needle(7)) == 0 && meters(.ladder(channel: 7, side: 1)) == 0)
}

@MainActor func checkSnapshots(_ url: URL) throws {
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    try requireCheck(s.error == nil)
    s.bypassSendsForTest()
    _ = NSApplication.shared
    func draw<V: View>(_ view: V, to file: URL) throws {
        Meters.shared.forget()
        let renderer = ImageRenderer(content: view.environment(s).preferredColorScheme(.dark))
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CheckFailure("Could not draw the panel")
        }
        try png.write(to: file)
    }
    try draw(Panel(synth: s), to: url)
    try draw(PulsarPanel(), to: url.deletingLastPathComponent().appendingPathComponent("pulsar16-panel.png"))
    s.vectorKit.banks[0] = vectorBeat
    try draw(VectorPanel(), to: url.deletingLastPathComponent().appendingPathComponent("vector9-panel.png"))
    s.vectorKit = .vector
    s.nova.banks[0].steps = [0,-2,-1,-1,1,-2,-1,-1,2,-2,-1,-1,3,-2,-1,-1]
    try draw(NovaPanel(), to: url.deletingLastPathComponent().appendingPathComponent("nova6-panel.png"))
    s.nova = Nova()
    for (i,n) in [0,-1,3,7,10,-1,7,-1,0,3,-1,7,5,-1,3,-1].enumerated() where n >= 0 {
        s.orbit.banks[0].notes[i] = Step(note: n, accent: i % 4 == 0, slide: i == 3, gate: true)
    }
    try draw(OrbitPanel(), to: url.deletingLastPathComponent().appendingPathComponent("orbit1-panel.png"))
    s.editMix { $0 = Mix(); $0.strips[0].slots[0].present = true }
    s.transport()
    _ = studio_test_rms(96000)
    try draw(MixerPanel(), to: url.deletingLastPathComponent().appendingPathComponent("mixer-panel.png"))
    try draw(MixerPanel(selection: 7), to: url.deletingLastPathComponent().appendingPathComponent("effects-panel.png"))
    // One picture for each pedal lesson.
    s.editMix {
        $0.strips[2].pedals[0] = Pedal(.scorch)
        $0.strips[2].pedals[0].knobs[0] = 0.62
        $0.strips[3].pedals[0] = Pedal(.swirl)
    }
    _ = studio_test_rms(96000)
    try draw(MixerPanel(selection: 2), to: url.deletingLastPathComponent().appendingPathComponent("scorch-panel.png"))
    try draw(MixerPanel(selection: 3), to: url.deletingLastPathComponent().appendingPathComponent("swirl-panel.png"))
    try draw(MixerPanel(selection: 4), to: url.deletingLastPathComponent().appendingPathComponent("pedal-shelf.png"))
    s.transport()
    s.editMix { $0 = Mix() }
    s.bypassSendsForTest()
    _ = studio_test_rms(192000)
    s.orbit = Orbit()
    try draw(ModuleLibrary(installed: Rack.starter, add: { _ in }), to: url.deletingLastPathComponent().appendingPathComponent("module-library.png"))
    try draw(ModularPanel(preview: true), to: url.deletingLastPathComponent().appendingPathComponent("modular-panel.png"))
    let starter = s.rack
    s.rack.order += [.sampleA, .sampleB, .sequence, .clock, .scope, .quant, .ampB, .euclid, .vcoC, .toggle]
    try draw(ModularPanel(preview: true), to: url.deletingLastPathComponent().appendingPathComponent("expanded-panel.png"))
    // Every module at once, to look over the artwork.
    s.rack.order = Module.allCases
    s.rack.columns = 8
    try draw(ModularPanel(preview: true), to: url.deletingLastPathComponent().appendingPathComponent("all-modules.png"))
    s.rack = starter
    try draw(ExportPanel(), to: url.deletingLastPathComponent().appendingPathComponent("export-panel.png"))
    try draw(Launcher(), to: url.deletingLastPathComponent().appendingPathComponent("studio-launcher.png"))
    // ImageRenderer cannot capture AppKit text fields, steppers and scroll views.
    func capture<V: View>(_ view: V, _ size: CGSize, to name: String) throws {
        let host = NSHostingView(rootView: view.environment(s).preferredColorScheme(.dark))
        host.frame = NSRect(origin: .zero, size: size)
        host.appearance = NSAppearance(named: .darkAqua)
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw CheckFailure("Could not capture " + name) }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CheckFailure("Could not encode " + name) }
        try png.write(to: url.deletingLastPathComponent().appendingPathComponent(name))
    }
    let folder = FileManager.default.temporaryDirectory.appending(path: "Shelf-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    s.patches = PatchLibrary(folder: folder)
    try s.patches.open()
    ModulePictures.paint(s.patches.patches.flatMap(\.rack.order))
    try capture(ModularPanel(shelf: true), CGSize(width: 1136, height: 700), to: "patch-shelf.png")
    s.arrangement = roadside()
    // Two passes of moves for the picture: a filter sweep, drum mutes and a fade.
    func sweep(_ unit: Double, _ id: Double, _ steps: ClosedRange<Int>, _ value: (Double) -> Double) -> [TakeRow] {
        steps.map { TakeRow(at: Double($0), kind: 0, args: (unit, id, value(Double($0)), 0, 0)) }
    }
    var moves = sweep(2, 10, 32...250) { 0.45 + 0.3 * sin($0 / 22) } + sweep(3, 19, 128...300) { ($0 - 128) / 200 }
    moves += sweep(255, 2, 270...318) { 0.75 - ($0 - 270) / 70 }
    moves += [0, 64, 128, 136, 144, 192, 256].map { TakeRow(at: $0, kind: 10, args: (1, 9, 0, 0, 0)) }
    s.deck.take = Performance(initial: [], events: moves.sorted { $0.at < $1.at }, end: 320)
    s.deck.armed = [.orbit]
    defer { s.deck.load(nil) }
    try capture(SongPanel(), Desk.song.canvas, to: "song-panel.png")
    s.arrangement = Arrangement()
}
