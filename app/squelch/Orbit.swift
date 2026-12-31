import Foundation
import Observation

struct OrbitLine: Equatable, Sendable {
    var notes = Array(repeating: Step(), count: 64)
    var length = 16
}

struct Orbit: Equatable, Sendable {
    // Parameter order matches OB_RANGE through OB_PORTA_MODE.
    static let keys = ["range","tune","lfoRate","lfoWave","vib","pw","pwmSrc","pulse","saw","sub","subMode","noise","cut","res","env","vcfLfo","kbd","A","D","S","R","vca","porta","portaMode"]
    static let patches = ["Classic lead","Square lead","PWM lead","Acid lead","Sub bass","Noise sweep"]
    static let sounds: [[Double]] = [
        [1,0,0.45,0,0.12,0.3,1,0,0.8,0.3,0,0,0.55,0.35,0.4,0,0.5,0.05,0.45,0.6,0.3,0,0.25,2],
        [1,0,0.5,0,0.16,0.25,0,0.9,0,0.2,0,0,0.6,0.25,0.3,0,0.5,0.05,0.45,0.6,0.3,0,0.25,2],
        [1,0,0.35,0,0.08,0.65,1,1,0.3,0.3,0,0,0.65,0.2,0.25,0,0.5,0.25,0.45,0.6,0.45,0,0.25,2],
        [1,0,0.45,0,0,0.3,1,0,1,0,0,0,0.3,0.75,0.65,0,0.5,0.05,0.3,0.15,0.3,0,0.2,2],
        [0,0,0.45,0,0,0.3,1,0,0.4,1,1,0,0.35,0.2,0.3,0,0.5,0.05,0.3,0.5,0.3,0,0.1,2],
        [1,0,0.7,2,0,0.3,1,0,0,0,0,1,0.2,0.85,0.9,0.35,1,0,0.7,0,0.5,0,0.25,2],
    ]
    var banks = Array(repeating: OrbitLine(), count: 8)
    var bank = 0, patch = 0
    var volume = 0.6, gate = 0.5
    var muted = false, keyTranspose = false
    var mode = 0, rate = 2, octaves = 1, transpose = 0
    var hold = false
    var values = sounds[0]
    var current: OrbitLine { banks[bank] }
    var arpeggio: [Double] { [Double(mode), Double(rate), Double(octaves), Double(transpose), gate, hold ? 1 : 0, keyTranspose ? 1 : 0] }

}

@Observable @MainActor final class OrbitEditor {
    var step = 0
    var clipboard: OrbitLine?
    var held: [String: Int] = [:]
    @ObservationIgnored var previewTask: Task<Void, Never>?
}

extension Studio {
    var orbitHead: Int { playingOrbit == orbit.bank ? globalStep % orbit.current.length : -1 }

    private func orbitControls(since old: Orbit? = nil) {
        func update(_ id: UInt32, _ v: Double, _ previous: Double?) {
            if previous != v { send(orbit_control(id, v)) }
        }
        update(0, orbit.volume, old?.volume)
        update(1, orbit.muted ? 1 : 0, old.map { $0.muted ? 1 : 0 })
        update(4, orbit.gate, old?.gate)
        for i in orbit.values.indices { update(UInt32(i+10), orbit.values[i], old?.values[i]) }
        if old == nil { send(orbit_control(34, 0.8)) }
        update(35, Double(orbit.mode), old.map { Double($0.mode) })
        update(36, Double(orbit.rate), old.map { Double($0.rate) })
        update(37, Double(orbit.octaves), old.map { Double($0.octaves) })
        update(38, orbit.hold ? 1 : 0, old.map { $0.hold ? 1 : 0 })
        update(39, Double(orbit.transpose), old.map { Double($0.transpose) })
    }

    func syncOrbit() {
        orbitControls()
        for b in orbit.banks.indices { syncOrbitBank(b) }
        send(orbit_bank(UInt32(orbit.bank)))
    }

    private func syncOrbitBank(_ b: Int) {
        send(orbit_length(UInt32(b), UInt32(orbit.banks[b].length)))
        for i in 0..<64 { syncOrbitStep(b, i) }
    }

    private func syncOrbitStep(_ b: Int, _ i: Int) {
        let s = orbit.banks[b].notes[i]
        send(orbit_step(UInt32(b), UInt32(i), UInt32(s.note), Int32(s.octave), s.accent, s.slide, s.gate))
    }

    func editOrbit(_ edit: (inout Orbit) -> Void) {
        let old = orbit
        edit(&orbit)
        if orbit.keyTranspose != old.keyTranspose { releaseOrbit() }
        orbitControls(since: old)
        for b in orbit.banks.indices where orbit.banks[b] != old.banks[b] { syncOrbitBank(b) }
        if orbit.bank != old.bank { send(orbit_bank(UInt32(orbit.bank))) }
        orbitEditor.step = min(orbitEditor.step, orbit.current.length-1)
        changed()
    }

    func orbitLength(_ n: Int) {
        guard (1...64).contains(n) else { return }
        let b = orbit.bank
        orbit.banks[b].length = n
        orbitEditor.step = min(orbitEditor.step, n-1)
        send(orbit_length(UInt32(b), UInt32(n)))
        changed()
    }

    func pasteOrbit(_ line: OrbitLine) {
        let b = orbit.bank
        orbit.banks[b] = line
        orbitEditor.step = 0
        syncOrbitBank(b)
        changed()
    }

    func editOrbitStep(_ edit: (inout Step) -> Void) {
        let b = orbit.bank
        edit(&orbit.banks[b].notes[orbitEditor.step])
        syncOrbitStep(b, orbitEditor.step)
        changed()
    }

    func orbitKey(_ key: String, note: Int?) {
        if let note {
            guard orbitEditor.held[key] == nil, (0...127).contains(note) else { return }
            if key != "preview" && orbit.keyTranspose {
                editOrbit { $0.transpose = min(24, max(-24, note-60)) }
                return
            }
            if !orbitEditor.held.values.contains(note) { send(orbit_key(UInt32(note), true)) }
            orbitEditor.held[key] = note
        } else if let n = orbitEditor.held.removeValue(forKey: key), !orbitEditor.held.values.contains(n) {
            send(orbit_key(UInt32(n), false))
        }
    }

    func previewOrbit(_ step: Step) {
        guard !running && !orbit.hold else { return }
        orbitEditor.previewTask?.cancel()
        orbitKey("preview", note: nil)
        guard step.gate && orbitEditor.held.isEmpty else { return }
        orbitKey("preview", note: 60 + step.note + step.octave*12)
        orbitEditor.previewTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
            self?.orbitKey("preview", note: nil)
        }
    }

    func releaseOrbit(stopping: Bool = false) {
        orbitEditor.previewTask?.cancel()
        for key in Array(orbitEditor.held.keys) { orbitKey(key, note: nil) }
        // Empty the latched key set without changing the saved Hold switch.
        // The engine clears held keys on Stop. Avoid recording two artificial moves.
        if !stopping && orbit.hold && sampleRate != 0 {
            send(orbit_control(38, 0))
            send(orbit_control(38, 1))
        }
    }
}
