import SwiftUI

// Match the Rust kit order. The final row controls emphasis across the kit.
enum DrumMachine {
    case pulsar, vector

    var voices: [String] {
        let common = ["Bass drum", "Snare", "Low tom", "Mid tom", "High tom", "Rimshot", "Clap"]
        return common + (self == .vector ? ["Closed hat", "Open hat", "Crash", "Ride", "Accent"]
                                          : ["Cowbell", "Cymbal", "Open hat", "Closed hat", "Accent"])
    }

    var ids: [String] {
        let common = ["BD", "SD", "LT", "MT", "HT", "RS", "CP"]
        return common + (self == .vector ? ["CH", "OH", "CR", "RD", "AC"] : ["CB", "CY", "OH", "CH", "AC"])
    }

    var levelControl: UInt32 { self == .vector ? 21 : 14 }
    /// The engine's number for it.
    var unit: Int { self == .vector ? 1 : 0 }
}

struct Rhythm: Codable, Equatable {
    var rows = Array(repeating: UInt16(0), count: 12)
    var length = 16
    func on(_ row: Int, _ i: Int) -> Bool { rows[row] & (1 << i) != 0 }

    static let four = Rhythm(rows: [0x1111, 0x1010, 0, 0, 0, 0, 0x1000, 0, 0, 0x4444, 0x1111, 0x0101])
}

struct Voice: Codable, Equatable {
    var level: Double
    var tune = 0.5, decay = 0.5
}

struct Kit: Codable, Equatable {
    var banks = [Rhythm.four] + Array(repeating: Rhythm(), count: 7)
    var bank = 0
    var level = 0.8
    var settings = [0.9,0.7,0.7,0.7,0.7,0.6,0.7,0.5,0.45,0.45,0.5,0.6].map { Voice(level: $0) }
    var current: Rhythm { banks[bank] }

    // A new kit must leave existing local grooves unchanged.
    static let vector = Kit(banks: Array(repeating: Rhythm(), count: 8),
        settings: [0.95,0.7,0.7,0.7,0.7,0.55,0.7,0.5,0.45,0.4,0.4,0.6].map { Voice(level: $0) })

    static func restore(_ data: Data?, fallback: Kit = Kit()) -> Kit {
        guard let data, let k = try? JSONDecoder().decode(Self.self, from: data),
              k.banks.count == 8, k.banks.indices.contains(k.bank),
              k.banks.allSatisfy({ $0.rows.count == 12 && (1...16).contains($0.length) }),
              k.settings.count == 12, (0...1).contains(k.level),
              k.settings.allSatisfy({ v in [v.level,v.tune,v.decay].allSatisfy { (0...1).contains($0) } })
        else { return fallback }
        return k
    }
}

extension Studio {
    subscript(machine: DrumMachine) -> Kit {
        get { machine == .vector ? vectorKit : kit }
        set { if machine == .vector { vectorKit = newValue } else { kit = newValue } }
    }

    func syncDrums(_ machine: DrumMachine) {
        send(studio_control(machine.levelControl, self[machine].level))
        send(studio_control(machine.levelControl + 1, (machine == .vector ? vectorMuted : drumMuted) ? 1 : 0))
        for r in self[machine].settings.indices { sendVoice(r, machine: machine) }
        for b in self[machine].banks.indices { sendRhythm(b, machine: machine) }
        send(drum_bank(machine == .vector, UInt32(self[machine].bank)))
    }

    /// Send only what differs, so a playing beat carries on.
    func restoreDrums(_ kit: Kit, keepBank: Bool, machine: DrumMachine) {
        let old = self[machine]
        var next = kit
        if keepBank { next.bank = old.bank }
        self[machine] = next
        if old.level != next.level { send(studio_control(machine.levelControl, next.level)) }
        for r in next.settings.indices where old.settings[r] != next.settings[r] { sendVoice(r, machine: machine) }
        for b in next.banks.indices where old.banks[b] != next.banks[b] { sendRhythm(b, machine: machine) }
        if old.bank != next.bank { send(drum_bank(machine == .vector, UInt32(next.bank))) }
        changed()
    }

    private func sendVoice(_ row: Int, machine: DrumMachine) {
        let v = self[machine].settings[row]
        if row == 11 { send(studio_control(machine.levelControl + 2, v.level)) }
        else { send(drum_voice(machine == .vector, UInt32(row), v.level, v.tune, v.decay)) }
    }

    func voice(_ row: Int, _ field: WritableKeyPath<Voice, Double>, _ value: Double, machine: DrumMachine = .pulsar) {
        guard value.isFinite else { return }
        // A voice sends its three knobs together, so holding one while a take plays takes all three.
        var next = shownVoice(row, machine)
        next[keyPath: field] = min(1, max(0, value))
        self[machine].settings[row] = next
        sendVoice(row, machine: machine)
        follow.touched(row == 11 ? Follower.key(machine.unit, 3) : Follower.voice(machine.unit, row))
        changed()
    }

    func drumLevel(_ value: Double, machine: DrumMachine = .pulsar) {
        guard value.isFinite else { return }
        self[machine].level = min(1, max(0, value))
        send(studio_control(machine.levelControl, self[machine].level))
        changed()
    }

    func muteDrums(machine: DrumMachine = .pulsar) {
        if machine == .vector { vectorMuted.toggle() } else { drumMuted.toggle() }
        send(studio_control(machine.levelControl + 1, (machine == .vector ? vectorMuted : drumMuted) ? 1 : 0))
        changed()
    }

    private func sendRhythm(_ b: Int, machine: DrumMachine) {
        let rhythm = self[machine].banks[b]
        send(drum_length(machine == .vector, UInt32(b), UInt32(rhythm.length)))
        for r in self[machine].settings.indices {
            for i in 0..<16 { send(drum_step(machine == .vector, UInt32(b), UInt32(r), UInt32(i), rhythm.on(r, i))) }
        }
    }

    func chooseDrums(_ b: Int, machine: DrumMachine = .pulsar) {
        self[machine].bank = b
        send(drum_bank(machine == .vector, UInt32(b)))
        changed()
    }

    func drumLength(_ n: Int, machine: DrumMachine = .pulsar) {
        guard (1...16).contains(n) else { return }
        let b = self[machine].bank
        self[machine].banks[b].length = n
        send(drum_length(machine == .vector, UInt32(b), UInt32(n)))
        changed()
    }

    func replaceDrums(_ line: Rhythm, machine: DrumMachine = .pulsar) {
        let b = self[machine].bank
        self[machine].banks[b] = line
        sendRhythm(b, machine: machine)
        changed()
    }

    /// `audition` plays a step that is switched on while stopped. A slide only plays its first.
    func toggle(_ row: Int, _ i: Int, audition: Bool = true, machine: DrumMachine = .pulsar) {
        guard i < self[machine].current.length else { return }
        let b = self[machine].bank
        self[machine].banks[b].rows[row] ^= 1 << i
        let on = self[machine].current.on(row, i)
        send(drum_step(machine == .vector, UInt32(b), UInt32(row), UInt32(i), on))
        if on && audition && !running { hit(row, accent: self[machine].current.on(11, i), machine: machine) }
        changed()
    }

    func hit(_ row: Int, accent: Bool = false, machine: DrumMachine = .pulsar) {
        if row != 11 { send(drum_hit(machine == .vector, UInt32(row), accent)) }
    }
}
