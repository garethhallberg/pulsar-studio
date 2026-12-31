import Foundation

// The engine numbers inputs and outputs independently. Zero is a valid input.
enum Inlet: UInt32, Codable, CaseIterable {
    case gate = 0, pitch = 2, filter = 6, cutoff, audio, gain, first = 12, second = 18
    case sampleATrig = 49
    case sampleBTrig = 50
    case sequenceClock = 13
    case sequenceReset = 14
    case euclidClock = 15
    case euclidReset = 16
    case scopeIn = 17
    case vcoBPitch = 3
    case ampBGate = 1
    case ampBAudio = 10
    case ampBCv = 11
    case mixA = 4
    case mixB = 5
    case holdSignal = 19
    case holdClock = 20
    case quantPitch = 21
    case slewIn = 22
    case logicA = 41
    case logicB = 42
    case toggleA = 43
    case toggleB = 44
    case toggleClock = 45
    case toggleReset = 46
    case voltageAIn = 47
    case vcoCPitch = 23
    case ampCGate = 24
    case ampCAudio = 25
    case ampCCv = 26
    case filterBSignal = 27
    case filterBCv = 28
    case mixBA = 29
    case mixBB = 30
    case slewBIn = 31
    case voltageBIn = 48
    case vcoDPitch = 32
    case ampDGate = 33
    case ampDAudio = 34
    case ampDCv = 35
    case filterCSignal = 36
    case filterCCv = 37
    case mixCA = 38
    case mixCB = 39
    case slewCIn = 40
}
enum Outlet: UInt32, Codable, CaseIterable {
    case sine = 6, envelope, saw = 9, square, low = 14, amp, note = 25, gate, kick = 31
    case sampleAOut = 72
    case sampleBOut = 73
    case sequencePitch = 1
    case sequenceGate = 2
    case euclidGate = 3
    case clock1 = 17
    case clock2 = 18
    case clock3 = 19
    case clock4 = 20
    case clockB5 = 21
    case clockB6 = 22
    case clockB7 = 23
    case clockB8 = 24
    case vcoBSaw = 11
    case vcoBSquare = 12
    case ampBEnv = 8
    case ampBVca = 16
    case mixOut = 13
    case noiseWhite = 45
    case holdHeld = 46
    case quantOut = 47
    case slewOut = 48
    case logicAnd = 65
    case logicOr = 66
    case logicXor = 67
    case toggleOut = 68
    case toggleBon = 71
    case voltageAOut = 69
    case vcoCSaw = 49
    case vcoCSquare = 50
    case ampCEnv = 51
    case ampCVca = 52
    case lfoBSine = 53
    case filterBLow = 54
    case mixBOut = 55
    case slewBOut = 56
    case voltageBOut = 70
    case vcoDSaw = 57
    case vcoDSquare = 58
    case ampDEnv = 59
    case ampDVca = 60
    case lfoCSine = 61
    case filterCLow = 62
    case mixCOut = 63
    case slewCOut = 64
    case drumsSd = 32
    case drumsCp = 33
    case drumsCh = 34
    case drumsOh = 35
    case accentsSqacc = 27
    case accentsSlide = 28
    case accentsDrum = 36
    case accentsBar = 43
    case externalOrbitp = 4
    case externalOrbitg = 5
    case externalNovap = 29
    case externalNovag = 30
    case vectorBd = 37
    case vectorSd = 38
    case vectorCp = 39
    case vectorCh = 40
    case songV9oh = 41
    case songV9acc = 42
    case songSection = 44
}
enum Module: String, Codable, CaseIterable {
    case studio = "Studio CV", oscillator = "VCO A", filter = "Filter", amp = "Env + VCA", output = "Output"
    case sampleA = "Sample A"
    case sampleB = "Sample B"
    case sequence = "Sequence"
    case euclid = "Euclidean"
    case clock = "Conductor 1–4"
    case clockB = "Conductor 5–8"
    case scope = "Scope"
    case vcoB = "VCO B"
    case ampB = "Env + VCA B"
    case mix = "Mix"
    case noise = "Noise"
    case hold = "Sample & Hold"
    case quant = "Quantiser"
    case slew = "Slew"
    case logic = "Logic"
    case toggle = "Seq Switch"
    case voltageA = "Voltage A"
    case vcoC = "VCO C"
    case ampC = "Env + VCA C"
    case lfoB = "LFO B"
    case filterB = "Filter B"
    case mixB = "Mix B"
    case slewB = "Slew B"
    case voltageB = "Voltage B"
    case vcoD = "VCO D"
    case ampD = "Env + VCA D"
    case lfoC = "LFO C"
    case filterC = "Filter C"
    case mixC = "Mix C"
    case slewC = "Slew C"
    case drums = "Pulsar-16"
    case accents = "Accents"
    case external = "Orbit + Nova"
    case vector = "Vector-9"
    case song = "Song + V9"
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

struct Rack: Codable, Equatable {
    static let follow: [Inlet: Outlet] = [.pitch: .note, .filter: .saw, .audio: .low, .gate: .gate,
                                          .gain: .envelope, .first: .amp]
    var wires = follow
    static let starter: [Module] = [.studio, .oscillator, .filter, .amp, .output]
    var order = starter
    var bank: UInt32?
    var columns: Int?
    var settings: [UInt32: Double]?
    var knobs = Dictionary(uniqueKeysWithValues: RackDial.allCases.map { ($0, $0.initial) })
    var muted = true
    var secondMuted: Bool?
    var bothMuted: Bool { muted && (secondMuted ?? muted) }

    static func restore(_ data: Data?) -> Rack {
        guard let data, let rack = try? JSONDecoder().decode(Rack.self, from: data), rack.isSound else { return Rack() }
        return rack
    }

    /// Whether everything read from a file is in range and every lead has both its modules.
    var isSound: Bool {
        Set(order).count == order.count && Set(Self.starter).isSubset(of: order) && (bank ?? 0) < 8
            && (settings ?? [:]).allSatisfy { Self.valid($0.key, $0.value) } && (3...8).contains(columns ?? 5)
            && wires.allSatisfy { order.contains(Jack.input($0.key).details.module) && order.contains(Jack.output($0.value).details.module) }
            && RackDial.allCases.allSatisfy { (0...1).contains(knobs[$0] ?? -1) }
    }
}

extension Studio {
    func syncRack() {
        for dial in RackDial.allCases { sendDial(dial) }
        sendRackMute()
        send(rack_bank(rack.bank ?? 0))
        for id in Rack.defaults.keys { sendSetting(id) }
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
        switch dial {
        case .one: follow.touched(5, 0)
        case .two: follow.touched(6, 0)
        default: follow.touched(5, Rack.engineID(dial.rawValue))
        }
        changed()
    }

    func sendRackMute() {
        send(studio_control(19, rack.muted ? 1 : 0))
        send(studio_control(20, (rack.secondMuted ?? rack.muted) ? 1 : 0))
    }

    /// Send only what differs, so a playing patch carries on.
    func restoreRack(_ next: Rack) {
        let old = rack
        rack = next
        for dial in RackDial.allCases where old.knobs[dial] != next.knobs[dial] { sendDial(dial) }
        for id in Rack.defaults.keys where old.setting(id) != next.setting(id) { sendSetting(id) }
        for input in Inlet.allCases where old.wires[input] != next.wires[input] { sendWire(input) }
        if old.bank != next.bank { send(rack_bank(next.bank ?? 0)) }
        if old.muted != next.muted || old.secondMuted != next.secondMuted { sendRackMute() }
        changed()
    }

    func muteRack() {
        rack.muted = !rack.bothMuted
        rack.secondMuted = nil
        sendRackMute()
        changed()
    }

    private func sendWire(_ input: Inlet) {
        send(rack_wire(input.rawValue, rack.wires[input]?.rawValue ?? 0))
    }

    func wire(_ input: Inlet, to source: Outlet?) {
        if let source {
            showModule(Jack.input(input).details.module)
            showModule(Jack.output(source).details.module)
        }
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

extension Rack {
    /// The Sequence module's notes, eight to a bank.
    static let notes: ClosedRange<UInt32> = 100...163
    // Below 49 these are knob indices. Above that they are engine parameter IDs.
    static let defaults: [UInt32: Double] = {
        var d: [UInt32: Double] = [5: 0.02, 6: 0.1, 7: 0.08, 8: 0.06, 10: 0.502,
            13: 7/31, 14: 3/32, 15: 0, 16: 1, 17: 1, 18: 0.2, 19: 0.35, 20: 0.15,
            45: 1, 46: 0.5, 47: 1, 48: 0.5, 250: 2, 251: 1, 256: 0, 257: 0, 358: 0, 359: 0]
        for start: UInt32 in [21, 33] {
            for (i,v) in [0.5,0.04,0.14,0.55,0.04,0.22,0.32,0.35,1,1,0.35,0.15].enumerated() {
                d[start + UInt32(i)] = v
            }
        }
        for i: UInt32 in 0..<64 { d[100+i] = i < 8 ? [1,13,8,11,1,16,8,13][Int(i)] : 0 }
        for (channel, pair) in [(9,0),(4,1),(10,0),(7,0),(6,2),(11,5),(9,3),(3,4)].enumerated() {
            let values: [Double] = [Double(pair.0),Double(pair.1),channel == 1 ? 0.4 : 1,0.5,0,1,8,3,0,0]
            for (i,v) in values.enumerated() { d[UInt32(170 + 10*channel + i)] = v }
        }
        return d
    }()

    static func valid(_ id: UInt32, _ value: Double) -> Bool {
        guard defaults[id] != nil, value.isFinite, value >= 0 else { return false }
        let maxValue: Double
        switch id {
        case 100...163: maxValue = 25
        case 170...249:
            let field = Int((id - 170) % 10)
            if (2...5).contains(field) { return field == 3 ? (0.01...0.99).contains(value) : value <= 1 }
            if field == 6 && value < 1 { return false }
            maxValue = [15,5,1,1,1,1,32,32,64,1][field]
        case 250: maxValue = 3
        case 251: maxValue = 65535
        case 256: maxValue = 11
        case 257: maxValue = 9
        case 358,359: maxValue = 1
        default: return value <= 1
        }
        return value.rounded() == value && value <= maxValue
    }

    /// The engine keeps the knobs in two groups. The other settings already use its numbers.
    static func engineID(_ id: UInt32) -> Int { Int(id < 21 ? 50 + id : id < 49 ? 279 + id : id) }

    func setting(_ id: UInt32) -> Double {
        settings?[id] ?? Self.defaults[id] ?? 0
    }
}

extension Studio {
    func showModule(_ module: Module) {
        if !rack.order.contains(module) { rack.order.append(module); changed() }
    }

    func sendSetting(_ id: UInt32) {
        let value = rack.setting(id)
        send(id < 49 ? rack_knob(id, value) : rack_setting(id, value))
    }

    func setRack(_ id: UInt32, _ value: Double) {
        guard value.isFinite else { return }
        let adjusted = id < 49 ? min(1, max(0, value)) : value
        guard Rack.valid(id, adjusted) else { return }
        if rack.settings == nil { rack.settings = [:] }
        rack.settings?[id] = adjusted
        sendSetting(id)
        follow.touched(5, Rack.engineID(id))
        changed()
    }
}
