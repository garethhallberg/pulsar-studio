import Foundation
import Observation

struct ChordLine: Equatable, Sendable {
    var steps = Array(repeating: -1, count: 16)
    var length = 16
}

struct Nova: Equatable, Sendable {
    // Match the original song indices and the engine parameter order starting at 10.
    static let keys = ["lfoRate","lfoDelay","dcoLfo","pwm","saw","pulse","sub","noise","hpf","cut","res","env","vcfLfo","kbd","vca","level","A","D","S","R","chorus"]
    static let patches = ["House stab","Soft pad","PWM strings","Brass","Hoover-ish","Organ"]
    static let sounds: [[Double]] = [
        [0.5,0,0,0,1,0,0.35,0,0.15,0.42,0.25,0.55,0,0.5,0,0.8,0,0.3,0,0.18,1],
        [0.3,0.3,0,0.5,1,1,0.2,0,0.1,0.36,0.15,0.2,0.05,0.4,0,0.7,0.55,0.5,0.8,0.6,2],
        [0.35,0.4,0.03,0.75,0,1,0,0,0.25,0.6,0.1,0.15,0,0.6,0,0.75,0.35,0.4,0.9,0.45,2],
        [0.5,0.5,0,0,1,0,0.3,0,0.1,0.24,0.2,0.7,0,0.5,0,0.8,0.12,0.45,0.55,0.25,1],
        [0.6,0.2,0.12,0.9,1,1,0.6,0,0,0.7,0.3,0.2,0,0.3,0,0.7,0.08,0.4,1,0.4,3],
        [0.5,0,0,0,0,1,0.7,0,0.2,0.55,0,0,0,0.5,1,0.7,0,0.3,1,0.1,3],
    ]
    static let sets = ["Deep house","Detroit stabs","Garage organ","Pop chords"]
    static let chords: [[(String, [Int])]] = [
        [
            ("Cm9", [48,55,58,62,63]),
            ("Fm9", [53,56,60,63,67]),
            ("Abmaj7", [56,60,63,67]),
            ("Gm7", [55,58,62,65]),
            ("Ebmaj9", [51,55,58,62,65]),
            ("Bbsus2", [46,58,60,65]),
            ("Dbmaj7", [49,56,60,65]),
            ("Gsus4", [55,60,62,67])
        ],
        [
            ("Cm11", [48,55,58,62,65]),
            ("D#m11", [51,58,61,65,68]),
            ("Fm11", [53,60,63,67,70]),
            ("Gm11", [55,62,65,69,72]),
            ("G#m11", [56,63,66,70,73]),
            ("A#m11", [58,65,68,72,75]),
            ("Dm11", [50,57,60,64,67]),
            ("Am11", [45,52,55,59,62])
        ],
        [
            ("Fmaj7", [53,57,60,64]),
            ("Em7", [52,55,59,62]),
            ("Dm9", [50,57,60,64,65]),
            ("Cmaj9", [48,52,55,59,62]),
            ("Am9", [45,52,55,59,60]),
            ("G6", [55,59,62,64]),
            ("Bbmaj7", [46,57,58,62,65]),
            ("E7#9", [52,56,62,67])
        ],
        [
            ("C", [48,55,60,64]),
            ("G", [43,55,59,62]),
            ("Am", [45,57,60,64]),
            ("F", [41,57,60,65]),
            ("Dm", [50,57,62,65]),
            ("Em", [52,55,59,64]),
            ("Bb", [46,58,62,65]),
            ("Gsus4", [43,55,60,62])
        ],
    ]
    static let directions = ["up", "down", "up-down", "random"]
    var banks = Array(repeating: ChordLine(), count: 8)
    var bank = 0, set = 0, patch = 0, direction = 0
    var arp = false, muted = false
    var gate = 0.5, volume = 0.6
    var values = sounds[0]
    var current: ChordLine { banks[bank] }
    var pads: [(String, [Int])] { Self.chords[set] }
}

@Observable @MainActor final class NovaEditor {
    var step = 0
    var clipboard: ChordLine?
    var held: [String: Int] = [:]
    var preview: [Int] = []
    @ObservationIgnored var previewTask: Task<Void, Never>?
}

extension Studio {
    func syncNova() {
        send(nova_control(0, nova.volume))
        send(nova_control(1, nova.muted ? 1 : 0))
        send(nova_control(3, nova.arp ? Double(nova.direction+1) : 0))
        send(nova_control(4, nova.gate))
        for i in nova.values.indices { send(nova_control(UInt32(i+10), nova.values[i])) }
        for b in nova.banks.indices { syncChords(b) }
        send(nova_bank(UInt32(nova.bank)))
    }

    private func syncChords(_ b: Int) {
        send(nova_length(UInt32(b), UInt32(nova.banks[b].length)))
        for i in 0..<16 { syncChord(b, i) }
    }

    private func syncChord(_ b: Int, _ i: Int) {
        let c = nova.banks[b].steps[i]
        let notes = c < 0 ? [] : nova.pads[c].1
        let packed = notes.enumerated().reduce(UInt64(0)) { $0 | UInt64($1.element) << ($1.offset * 8) }
        send(nova_step(UInt32(b), UInt32(i), Int32(c < 0 ? c : notes.count), packed))
    }

    func editNova(_ edit: (inout Nova) -> Void) {
        let old = nova
        edit(&nova)
        if old.volume != nova.volume { send(nova_control(0, nova.volume)) }
        if old.muted != nova.muted { send(nova_control(1, nova.muted ? 1 : 0)) }
        if old.gate != nova.gate { send(nova_control(4, nova.gate)) }
        if old.arp != nova.arp || old.direction != nova.direction {
            send(nova_control(3, nova.arp ? Double(nova.direction+1) : 0))
        }
        for i in nova.values.indices where old.values[i] != nova.values[i] {
            send(nova_control(UInt32(i+10), nova.values[i]))
        }
        for b in nova.banks.indices where old.set != nova.set || old.banks[b] != nova.banks[b] {
            syncChords(b)
        }
        if nova.bank != old.bank { send(nova_bank(UInt32(nova.bank))) }
        novaEditor.step = min(novaEditor.step, nova.current.length-1)
        changed()
    }

    func pasteNova(_ line: ChordLine) {
        let b = nova.bank
        editNova { $0.banks[b] = line }
    }

    func enterChord(_ c: Int) {
        guard (-2...7).contains(c) else { return }
        let b = nova.bank
        nova.banks[b].steps[novaEditor.step] = c
        syncChord(b, novaEditor.step)
        novaEditor.step = (novaEditor.step+1) % nova.current.length
        previewChord(c)
        changed()
    }

    func previewChord(_ c: Int) {
        guard !running, novaEditor.held.isEmpty else { return }
        releasePreview()
        guard nova.pads.indices.contains(c) else { return }
        novaEditor.preview = nova.pads[c].1
        for n in novaEditor.preview { send(nova_note(UInt32(n), true)) }
        novaEditor.previewTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            self?.releasePreview()
        }
    }

    private func releasePreview() {
        novaEditor.previewTask?.cancel()
        for n in novaEditor.preview { send(nova_note(UInt32(n), false)) }
        novaEditor.preview.removeAll()
    }

    func novaKey(_ key: String, note: Int?) {
        if let note {
            guard novaEditor.held[key] == nil, (0...127).contains(note) else { return }
            releasePreview()
            if !novaEditor.held.values.contains(note) { send(nova_note(UInt32(note), true)) }
            novaEditor.held[key] = note
        } else if let n = novaEditor.held.removeValue(forKey: key), !novaEditor.held.values.contains(n) {
            send(nova_note(UInt32(n), false))
        }
    }

    func releaseNova() {
        releasePreview()
        for key in Array(novaEditor.held.keys) { novaKey(key, note: nil) }
    }
}
