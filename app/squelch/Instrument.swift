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

struct Patch: Codable, Equatable {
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

@Observable @MainActor final class SquelchEditor {
    fileprivate(set) var patch = Patch()
    fileprivate(set) var selected = 0
    fileprivate(set) var muted = false
    fileprivate(set) var clipboard: Pattern?

    func restore(_ patch: Patch, muted: Bool) {
        self.patch = patch
        self.muted = muted
        selected = 0
    }
}

extension Studio {
    var patch: Patch { squelch.patch }
    var selected: Int { squelch.selected }
    var muted: Bool { squelch.muted }
    var clipboard: Pattern? { squelch.clipboard }
    var bank: Int { patch.bank }
    var pattern: Pattern { patch.banks[bank] }
    var note: Step { pattern.notes[selected] }
    var head: Int { sounding == bank ? globalStep % pattern.length : -1 }

    func syncSquelch() {
        for c in Control.allCases { send(studio_control(UInt32(c.rawValue), value(c))) }
        send(studio_control(10, patch.square ? 1 : 0))
        send(studio_control(11, muted ? 1 : 0))
        send(studio_control(12, 0.8))
        for b in patch.banks.indices { sync(b) }
        send(sq_bank(UInt32(bank)))
    }

    /// Send only what differs, so a playing line carries on.
    func restoreSquelch(_ next: Patch) {
        let old = patch
        squelch.patch = next
        squelch.selected = min(selected, pattern.length - 1)
        for c in Control.allCases where old.values[c.rawValue] != value(c) { send(studio_control(UInt32(c.rawValue), value(c))) }
        if old.square != next.square { send(studio_control(10, next.square ? 1 : 0)) }
        for b in next.banks.indices where old.banks[b] != next.banks[b] { sync(b) }
        if old.bank != next.bank { send(sq_bank(UInt32(bank))) }
        changed()
    }

    func value(_ c: Control) -> Double { patch.values[c.rawValue] }
    func set(_ c: Control, _ v: Double) {
        let x = c.bounded(v)
        guard x != shown(c) else { return }
        squelch.patch.values[c.rawValue] = x
        send(studio_control(UInt32(c.rawValue), x))
        follow.touched(c.address.unit, c.address.id)
        changed()
    }

    func wave(_ square: Bool) {
        squelch.patch.square = square
        send(studio_control(10, square ? 1 : 0))
        follow.touched(2, 17)
        changed()
    }
    func setMuted(_ on: Bool) {
        squelch.muted = on
        send(studio_control(11, on ? 1 : 0))
        changed()
    }
    func mute() { squelch.muted.toggle(); send(studio_control(11, muted ? 1 : 0)); changed() }

    private func sync(_ b: Int) {
        send(sq_length(UInt32(b), UInt32(patch.banks[b].length)))
        for i in 0..<16 { sync(b, i) }
    }
    private func sync(_ b: Int, _ i: Int) {
        let s = patch.banks[b].notes[i]
        send(sq_step(UInt32(b), UInt32(i), UInt32(s.note), Int32(s.octave), s.accent, s.slide, s.gate))
    }

    func choose(_ b: Int) {
        squelch.patch.bank = b
        squelch.selected = min(selected, pattern.length - 1)
        send(sq_bank(UInt32(b)))
        changed()
    }
    func length(_ n: Int) {
        guard (1...16).contains(n) else { return }
        squelch.patch.banks[bank].length = n
        squelch.selected = min(selected, n - 1)
        send(sq_length(UInt32(bank), UInt32(n)))
        changed()
    }
    func copy() { squelch.clipboard = pattern }
    func replace(_ line: Pattern) {
        squelch.patch.banks[bank] = line
        squelch.selected = 0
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
        squelch.selected = (i + pattern.length) % pattern.length
        audition()
    }
    func edit(_ update: (inout Step) -> Void) {
        var s = note
        update(&s)
        squelch.patch.banks[bank].notes[selected] = s
        sync(bank, selected)
        audition()
        changed()
    }
    func enter(_ pitch: Int) {
        edit { $0.note = pitch; $0.gate = true }
        squelch.selected = (selected + 1) % pattern.length
    }
}
