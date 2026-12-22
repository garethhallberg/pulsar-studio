import Foundation

// The engine numbers inputs and outputs independently. Zero is a valid input.
enum Inlet: UInt32, Codable, CaseIterable {
    case gate = 0, pitch = 2, filter = 6, cutoff, audio, gain, first = 12, second = 18
}
enum Outlet: UInt32, Codable, CaseIterable {
    case sine = 6, envelope, saw = 9, square, low = 14, amp, note = 25, gate, kick = 31
}
enum Module: String, Codable, CaseIterable {
    case studio = "Studio CV", oscillator = "VCO A", filter = "Filter", amp = "Env + VCA", output = "Output"
}
enum RackDial: UInt32, Codable, CaseIterable {
    case rate, attack, decay, sustain, release, tune = 9, cutoff = 11, resonance, one, two
    var initial: Double {
        switch self {
        case .rate: 0.18
        case .attack: 0.04
        case .decay, .resonance: 0.16
        case .sustain: 0.65
        case .release: 0.08
        case .tune: 0.5
        case .cutoff: 0.54
        case .one, .two: 0.42
        }
    }
}

struct Rack: Codable {
    static let follow: [Inlet: Outlet] = [.pitch: .note, .filter: .saw, .audio: .low, .gate: .gate,
                                          .gain: .envelope, .first: .amp]
    var wires = follow
    var order = Module.allCases
    var knobs = Dictionary(uniqueKeysWithValues: RackDial.allCases.map { ($0, $0.initial) })
    var muted = true

    static func restore(_ data: Data?) -> Rack {
        guard let data, let rack = try? JSONDecoder().decode(Rack.self, from: data),
              rack.order.count == Module.allCases.count, Set(rack.order) == Set(Module.allCases),
              RackDial.allCases.allSatisfy({ (0...1).contains(rack.knobs[$0] ?? -1) }) else { return Rack() }
        return rack
    }
}

extension Studio {
    func syncRack() {
        for dial in RackDial.allCases { sendDial(dial) }
        sendRackMute()
        for input in Inlet.allCases { sendWire(input) }
    }

    private func sendDial(_ dial: RackDial) {
        let value = rack.knobs[dial] ?? dial.initial
        switch dial {
        case .one, .two: send(studio_control(dial == .one ? 17 : 18, value))
        default: send(rack_knob(dial.rawValue, value))
        }
    }

    func adjust(_ dial: RackDial, _ value: Double) {
        guard value.isFinite else { return }
        rack.knobs[dial] = min(1, max(0, value))
        sendDial(dial)
        changed()
    }

    private func sendRackMute() {
        for id: UInt32 in [19, 20] { send(studio_control(id, rack.muted ? 1 : 0)) }
    }

    func muteRack() {
        rack.muted.toggle()
        sendRackMute()
        changed()
    }

    private func sendWire(_ input: Inlet) {
        send(rack_wire(input.rawValue, rack.wires[input]?.rawValue ?? 0))
    }

    func wire(_ input: Inlet, to source: Outlet?) {
        rack.wires[input] = source
        sendWire(input)
        changed()
    }

    func loadWires(_ wires: [Inlet: Outlet]) {
        for input in Inlet.allCases where rack.wires[input] != wires[input] {
            wire(input, to: wires[input])
        }
    }
}
