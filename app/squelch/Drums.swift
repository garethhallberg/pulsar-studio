import SwiftUI

// Match the Rust kit order. The final row controls emphasis across the kit.
let voices = ["Bass drum", "Snare", "Low tom", "Mid tom", "High tom", "Rimshot",
              "Clap", "Cowbell", "Cymbal", "Open hat", "Closed hat", "Accent"]
let voiceIDs = ["BD", "SD", "LT", "MT", "HT", "RS", "CP", "CB", "CY", "OH", "CH", "AC"]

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

    static func restore(_ data: Data?) -> Kit {
        guard let data, let k = try? JSONDecoder().decode(Self.self, from: data),
              k.banks.count == 8, k.banks.indices.contains(k.bank),
              k.banks.allSatisfy({ $0.rows.count == 12 && (1...16).contains($0.length) }),
              k.settings.count == 12, (0...1).contains(k.level),
              k.settings.allSatisfy({ v in [v.level,v.tune,v.decay].allSatisfy { (0...1).contains($0) } })
        else { return Kit() }
        return k
    }
}

extension Studio {
    func syncDrums() {
        send(studio_control(14, kit.level))
        send(studio_control(15, drumMuted ? 1 : 0))
        for r in voices.indices { sendVoice(r) }
        for b in kit.banks.indices { sendRhythm(b) }
        send(drum_bank(UInt32(kit.bank)))
    }

    private func sendVoice(_ row: Int) {
        let v = kit.settings[row]
        if row == 11 { send(studio_control(16, v.level)) }
        else { send(drum_voice(UInt32(row), v.level, v.tune, v.decay)) }
    }

    func voice(_ row: Int, _ field: WritableKeyPath<Voice, Double>, _ value: Double) {
        guard value.isFinite else { return }
        kit.settings[row][keyPath: field] = min(1, max(0, value))
        sendVoice(row)
        changed()
    }

    func drumLevel(_ value: Double) {
        guard value.isFinite else { return }
        kit.level = min(1, max(0, value))
        send(studio_control(14, kit.level))
        changed()
    }

    func muteDrums() {
        drumMuted.toggle()
        send(studio_control(15, drumMuted ? 1 : 0))
    }

    private func sendRhythm(_ b: Int) {
        let rhythm = kit.banks[b]
        send(drum_length(UInt32(b), UInt32(rhythm.length)))
        for r in voices.indices {
            for i in 0..<16 { send(drum_step(UInt32(b), UInt32(r), UInt32(i), rhythm.on(r, i))) }
        }
    }

    func chooseDrums(_ b: Int) {
        kit.bank = b
        send(drum_bank(UInt32(b)))
        changed()
    }

    func drumLength(_ n: Int) {
        guard (1...16).contains(n) else { return }
        kit.banks[kit.bank].length = n
        send(drum_length(UInt32(kit.bank), UInt32(n)))
        changed()
    }

    func replaceDrums(_ line: Rhythm) {
        kit.banks[kit.bank] = line
        sendRhythm(kit.bank)
        changed()
    }

    func toggle(_ row: Int, _ i: Int) {
        guard i < kit.current.length else { return }
        kit.banks[kit.bank].rows[row] ^= 1 << i
        let on = kit.current.on(row, i)
        send(drum_step(UInt32(kit.bank), UInt32(row), UInt32(i), on))
        if on && !running { hit(row, accent: kit.current.on(11, i)) }
        changed()
    }

    func hit(_ row: Int, accent: Bool = false) {
        if row != 11 { send(drum_hit(UInt32(row), accent)) }
    }
}
