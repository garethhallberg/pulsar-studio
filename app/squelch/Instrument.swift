import SwiftUI

let pitches = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B", "C"]
let letters = Array("ABCDEFGH").map(String.init)

struct Step: Codable, Equatable {
    var note = 0, octave = 0
    var accent = false, slide = false, gate = false
    var label: String { gate ? pitches[note] + (note == 12 ? "⁺" : "") : "–" }
}

struct Pattern: Codable, Equatable {
    var notes = Array(repeating: Step(), count: 16)
    var length = 16

    // The line in Tutorial 3. Start stopped so the first sound is deliberate.
    static let lesson = Pattern(notes: [0,0,-1,0,3,5,-1,0,0,-1,7,10,0,-1,3,5].enumerated().map { i,n in
        Step(note: max(0,n), octave: [1,7,12].contains(i) ? 1 : 0,
             accent: [0,7,12].contains(i), slide: [4,10,15].contains(i), gate: n >= 0)
    })
}

enum Control: Int, CaseIterable {
    case tempo, swing, tune, cutoff, resonance, envelope, decay, accent, drive, level
    var name: String { ["Tempo","Swing","Tune","Cutoff","Resonance","Env mod","Decay","Accent","Drive","Level"][rawValue] }
    var initial: Double { [124,0,0,0.32,0.7,0.55,0.35,0.6,0.35,0.7][rawValue] }
    var range: ClosedRange<Double> {
        switch self {
        case .tempo: 60...180
        case .swing: 0...0.6
        case .tune: -12...12
        default: 0...1
        }
    }
    var increment: Double { self == .tempo || self == .tune ? 1 : 0.01 }
    func bounded(_ v: Double) -> Double {
        guard v.isFinite else { return initial }
        let n = min(range.upperBound, max(range.lowerBound, v))
        return increment == 1 ? n.rounded() : n
    }
    func display(_ v: Double) -> String {
        switch self {
        case .tempo: String(Int(v))
        case .tune: String(format: "%+d", Int(v))
        default: "\(Int((v * 100).rounded()))%"
        }
    }
}

struct Patch: Codable {
    var banks = [Pattern.lesson] + Array(repeating: Pattern(), count: 7)
    var bank = 0
    var values = Control.allCases.map(\.initial)
    var square = false

    static func restore(_ data: Data?) -> Patch {
        guard let data, let p = try? JSONDecoder().decode(Self.self, from: data),
              p.banks.count == 8, p.banks.indices.contains(p.bank),
              p.values.count == Control.allCases.count,
              Control.allCases.allSatisfy({ p.values[$0.rawValue] == $0.bounded(p.values[$0.rawValue]) }),
              p.banks.allSatisfy({ b in
                  (1...16).contains(b.length) && b.notes.count == 16 &&
                  b.notes.allSatisfy { (0...12).contains($0.note) && (-1...1).contains($0.octave) }
              }) else { return Patch() }
        return p
    }
}

@Observable @MainActor final class Studio {
    var arrangement = Arrangement()
    var document: SongFile?
    var songURL: URL?
    var localSession: SongState?
    var dirty = false
    var recoveryError: String?
    var sessionID = UUID()
    var importCount = 0
    @ObservationIgnored var recoveryTask: Task<Void, Never>?
    private(set) var patch: Patch
    private(set) var selected = 0
    private(set) var running = false
    private(set) var muted = false
    private(set) var clipboard: Pattern?
    private(set) var position: Int64 = -1
    private(set) var error: String?
    private let testRate: UInt32
    private var offline: Bool { testRate != 0 }
    private(set) var sampleRate: UInt32 = 0
    private(set) var master: Double = 0.75
    var recordings = [Recording?](repeating: nil, count: 2)
    var mixer = Mix()
    var rack: Rack
    var orbit = Orbit()
    var orbitStep = 0
    var orbitClipboard: OrbitLine?
    var orbitHeld: [String: Int] = [:]
    @ObservationIgnored var orbitPreview: Task<Void, Never>?
    var nova = Nova()
    var novaStep = 0
    var novaClipboard: ChordLine?
    var novaHeld: [String: Int] = [:]
    var novaPreview: [Int] = []
    @ObservationIgnored var novaTask: Task<Void, Never>?
    var vectorKit = Kit.vector
    var vectorMuted = false
    var vectorClipboard: Rhythm?
    var kit: Kit
    var drumMuted = false
    var drumClipboard: Rhythm?
    @ObservationIgnored private var monitor: Task<Void, Never>?
    private let key = "squelch.patch.v1"
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    var bank: Int { patch.bank }
    var pattern: Pattern { patch.banks[bank] }
    var note: Step { pattern.notes[selected] }
    // The bridge packs six base-nine digits, with 8 for a silent part.
    private func playingBank(_ divisor: Int) -> Int {
        guard running && position >= 0 else { return -1 }
        let bank = Int(position & 0xfffff) / divisor % 9
        return bank == 8 ? 15 : bank
    }
    var playingDrums: Int { playingBank(1) }
    var playingVector: Int { playingBank(9) }
    var sounding: Int { playingBank(81) }
    var playingNova: Int { playingBank(729) }
    var playingRack: Int { playingBank(6561) }
    var head: Int { sounding == bank ? globalStep % pattern.length : -1 }

    var playingOrbit: Int { playingBank(59049) }
    private var stepBase = 0
    var globalStep: Int { position < 0 ? -1 : stepBase + Int(position >> 45) }
    var hasPart: Bool { position >= 0 && (position & (1 << 36)) != 0 }
    var orderIndex: Int { hasPart ? Int(position >> 30) & 63 : 0 }
    var sectionIndex: Int { hasPart ? Int(position >> 26) & 15 : -1 }
    var barIndex: Int { hasPart ? Int(position >> 20) & 63 : 0 }
    var currentBPM: Int { position >= 0 ? Int(position >> 37) & 255 : Int(value(.tempo)) }
    var drumHead: Int { playingDrums == kit.bank ? globalStep % kit.current.length : -1 }

    init(testRate: UInt32 = 0) {
        self.testRate = testRate
        let defaults = UserDefaults.standard
        rack = testRate == 0 ? Rack.restore(defaults.data(forKey: "rack.v1")) : Rack()
        if testRate == 0 {
            orbit = Orbit.restore(defaults.data(forKey: "orbit1.v1"))
            mixer = Mix.restore(defaults.data(forKey: "mix.v1"))
            muted = defaults.bool(forKey: "squelch.muted")
            drumMuted = defaults.bool(forKey: "pulsar16.muted")
            nova = Nova.restore(defaults.data(forKey: "nova6.v1"))
            vectorKit = Kit.restore(defaults.data(forKey: "vector9.v1"), fallback: .vector)
            vectorMuted = defaults.bool(forKey: "vector9.muted")
        }
        kit = testRate == 0 ? Kit.restore(defaults.data(forKey: "pulsar16.v1")) : Kit()
        patch = testRate == 0 ? Patch.restore(defaults.data(forKey: "squelch.patch.v1")) : Patch()
        if testRate == 0, let data = defaults.data(forKey: "arrangement.v1"),
           let saved = try? Arrangement(localData: data) { arrangement = saved }
        if testRate == 0, let v = defaults.object(forKey: "master") as? Double, (0...1).contains(v) {
            master = v
        }
    }

    // Connect once, after SwiftUI has established the app's model identity.
    func connect() {
        guard sampleRate == 0 else { return }
        guard studio_open(testRate) else { error = "Audio unavailable"; return }
        sampleRate = studio_rate()
        error = nil
        if !offline && document == nil {
            for slot in recordings.indices {
                if let data = try? Data(contentsOf: Recording.location(slot)),
                   let sample = try? PropertyListDecoder().decode(Recording.self, from: data) {
                    recordings[slot] = sample
                }
            }
        }
        syncSession()
    }

    var snapshot: SongState {
        var state = SongState()
        state.arrangement = arrangement
        state.patch = patch
        state.orbit = orbit
        state.mixer = mixer
        state.nova = nova
        state.vectorKit = vectorKit
        state.vectorMuted = vectorMuted
        state.kit = kit
        state.rack = rack
        state.master = master
        state.muted = muted
        state.drumMuted = drumMuted
        state.recordings = recordings
        return state
    }

    func loadSession(_ state: SongState, document file: SongFile?, url: URL?) {
        if running { transport() }
        saveTask?.cancel()
        if document == nil && file != nil {
            save()
            localSession = snapshot
        }
        releaseOrbit()
        releaseNova()
        sessionID = UUID()
        document = file
        songURL = url
        dirty = false
        if file == nil { localSession = nil }
        arrangement = state.arrangement
        patch = state.patch
        selected = 0
        orbit = state.orbit
        orbitStep = 0
        mixer = state.mixer
        nova = state.nova
        novaStep = 0
        vectorKit = state.vectorKit
        vectorMuted = state.vectorMuted
        kit = state.kit
        rack = state.rack
        master = state.master
        muted = state.muted
        drumMuted = state.drumMuted
        recordings = state.recordings
        if sampleRate != 0 { syncSession() }
    }

    private func syncSession() {
        send(studio_mode(0))
        for c in Control.allCases { send(studio_control(UInt32(c.rawValue), value(c))) }
        send(studio_control(10, patch.square ? 1 : 0))
        send(studio_control(11, muted ? 1 : 0))
        send(studio_control(12, 0.8))
        for b in patch.banks.indices { sync(b) }
        send(sq_bank(UInt32(bank)))
        send(studio_control(13, master))
        syncDrums(.pulsar)
        syncDrums(.vector)
        syncNova()
        syncOrbit()
        syncRack()
        syncMix()
        syncArrangement()
        syncMode()
        for slot in recordings.indices {
            send(recordings[slot]?.upload(slot) ?? rack_sample(UInt32(slot), nil, 0))
        }
    }

    private func syncArrangement() {
        for (i,part) in arrangement.sections.enumerated() { send(part.sendToEngine(i)) }
        for (i,part) in arrangement.order.enumerated() { send(studio_entry(UInt32(i), UInt32(part))) }
        send(studio_order_length(UInt32(arrangement.order.count)))
    }

    func arrange(_ edit: (inout Arrangement) -> Void) {
        var next = arrangement
        edit(&next)
        let reindexed = next.sections.count < arrangement.sections.count
        let reordered = next.order != arrangement.order
        // A playing order position may no longer exist after a structural edit.
        if running && (reindexed || (reordered && arrangement.mode == .song)) { transport() }
        let previous = arrangement
        arrangement = next
        if reindexed || reordered {
            syncArrangement()
            if reindexed { syncMode() }
        } else {
            for (i, part) in next.sections.enumerated() {
                if !previous.sections.indices.contains(i) || previous.sections[i] != part {
                    send(part.sendToEngine(i))
                }
            }
        }
        changed()
    }

    func setMaster(_ v: Double) {
        guard v.isFinite else { return }
        master = min(1, max(0, v))
        send(studio_control(13, master))
        changed()
    }

    func shutdown() {
        releaseOrbit()
        releaseNova()
        monitor?.cancel()
        save()
        studio_close()
        sampleRate = 0
        running = false
        position = -1
        stepBase = 0
    }

    func send(_ ok: Bool) {
        if !ok && error == nil { error = "Audio queue unavailable" }
    }

    func retry() {
        shutdown()
        connect()
    }

    func poll() {
        guard running else { return }
        let next = studio_position()
        // Unwrap the 18-bit display counter during long sessions.
        if next >= 0 && position >= 0 && (position >> 45) - (next >> 45) > 131072 {
            stepBase += 1 << 18
        }
        if next != position { position = next }
    }

    func save() {
        guard !offline, document == nil else { return }
        if let data = try? JSONEncoder().encode(rack) { UserDefaults.standard.set(data, forKey: "rack.v1") }
        if let data = arrangement.localData { UserDefaults.standard.set(data, forKey: "arrangement.v1") }
        UserDefaults.standard.set(mixer.data, forKey: "mix.v1")
        UserDefaults.standard.set(muted, forKey: "squelch.muted")
        UserDefaults.standard.set(drumMuted, forKey: "pulsar16.muted")
        UserDefaults.standard.set(master, forKey: "master")
        UserDefaults.standard.set(orbit.data, forKey: "orbit1.v1")
        UserDefaults.standard.set(nova.data, forKey: "nova6.v1")
        if let data = try? JSONEncoder().encode(vectorKit) { UserDefaults.standard.set(data, forKey: "vector9.v1") }
        UserDefaults.standard.set(vectorMuted, forKey: "vector9.muted")
        if let data = try? JSONEncoder().encode(kit) { UserDefaults.standard.set(data, forKey: "pulsar16.v1") }
        if let data = try? JSONEncoder().encode(patch) { UserDefaults.standard.set(data, forKey: key) }
    }

    func changed() {
        guard !offline else { return }
        if document != nil {
            dirty = true
            scheduleRecovery()
            return
        }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            self?.save()
        }
    }

    func value(_ c: Control) -> Double { patch.values[c.rawValue] }
    func set(_ c: Control, _ v: Double) {
        let x = c.bounded(v)
        guard x != value(c) else { return }
        patch.values[c.rawValue] = x
        send(studio_control(UInt32(c.rawValue), x))
        changed()
    }

    func transport() {
        if running { releaseOrbit() }
        else { orbitKey("preview", note: nil) }
        releaseNova()
        if !running {
            send(studio_control(0, value(.tempo)))
            syncMode()
        }
        guard studio_play(!running) else { send(false); return }
        running.toggle()
        position = -1
        stepBase = 0
        monitor?.cancel()
        guard running && !offline else { return }
        // The display follows the engine even when every instrument is closed.
        monitor = Task { [weak self] in
            while !Task.isCancelled {
                self?.poll()
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
        }
    }

    func wave(_ square: Bool) {
        patch.square = square
        send(studio_control(10, square ? 1 : 0))
        changed()
    }
    func mute() { muted.toggle(); send(studio_control(11, muted ? 1 : 0)); changed() }

    private func sync(_ b: Int) {
        send(sq_length(UInt32(b), UInt32(patch.banks[b].length)))
        for i in 0..<16 { sync(b, i) }
    }
    private func sync(_ b: Int, _ i: Int) {
        let s = patch.banks[b].notes[i]
        send(sq_step(UInt32(b), UInt32(i), UInt32(s.note), Int32(s.octave), s.accent, s.slide, s.gate))
    }

    func choose(_ b: Int) {
        patch.bank = b
        selected = min(selected, pattern.length - 1)
        send(sq_bank(UInt32(b)))
        changed()
    }
    func length(_ n: Int) {
        guard (1...16).contains(n) else { return }
        patch.banks[bank].length = n
        selected = min(selected, n - 1)
        send(sq_length(UInt32(bank), UInt32(n)))
        changed()
    }
    func copy() { clipboard = pattern }
    func replace(_ line: Pattern) {
        patch.banks[bank] = line
        selected = 0
        sync(bank)
        changed()
    }
    func randomise() {
        var line = pattern
        let scale = [0,0,3,5,7,10,12]
        for i in 0..<line.length {
            line.notes[i] = Step(note: scale.randomElement()!, octave: [-1,0,0,0,0,1].randomElement()!,
                                 accent: Int.random(in: 0..<4) == 0, slide: Int.random(in: 0..<5) == 0,
                                 gate: i == 0 || Int.random(in: 0..<5) != 0)
        }
        replace(line)
    }

    private func audition() {
        if !running && note.gate { send(sq_audition(UInt32(note.note), Int32(note.octave), note.accent)) }
    }
    func select(_ i: Int) {
        selected = (i + pattern.length) % pattern.length
        audition()
    }
    func edit(_ update: (inout Step) -> Void) {
        var s = note
        update(&s)
        patch.banks[bank].notes[selected] = s
        sync(bank, selected)
        audition()
        changed()
    }
    func enter(_ pitch: Int) {
        edit { $0.note = pitch; $0.gate = true }
        selected = (selected + 1) % pattern.length
    }
}
