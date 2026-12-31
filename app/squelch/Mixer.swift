import Foundation

struct Squeeze: Sendable, Equatable {
    var present = false, on = true
    var sustain = 0.4, attack = 4.0, release = 0.4, mix = 1.0, level = 0.5

    var controls: [Double] { [present && on ? 1 : 0, sustain, attack, release, mix, level] }
}

/// A pedal added after Squeeze. Each slot can hold one of these or a Squeeze.
struct Pedal: Sendable, Equatable {
    /// The names are saved in songs and the numbers go to the engine, so never change either.
    enum Kind: Int, CaseIterable, Sendable {
        case none, scorch, swirl
        var key: String { ["none", "scorch", "swirl"][rawValue] }
        var fields: [String] {
            switch self {
            case .none: []
            case .scorch: ["drive", "tone", "mix", "level"]
            case .swirl: ["rate", "depth", "feedback", "mix"]
            }
        }
    }
    var kind = Kind.none, on = true
    /// In the order of `Kind.fields`.
    var knobs = [0.5, 0.5, 1, 0.5]
    /// Swirl keeps time with the song.
    var follow = true

    init(_ kind: Kind = .none) {
        self.kind = kind
        if kind == .swirl { knobs = [3.0 / 7, 0.7, 0.3, 0.5] }
    }

    // The kind goes last, so the engine has the knobs before the pedal is heard.
    var controls: [Double] { knobs + [follow ? 1 : 0, on ? 1 : 0, Double(kind.rawValue)] }

    /// Swirl's speeds with the tempo, matching SWIRL_STEPS in pulsar-dsp.
    static let speeds = ["8 BARS", "4 BARS", "2 BARS", "1 BAR", "1/2", "1/4", "1/8", "1/16"]
    var rate: String {
        follow ? Self.speeds[Int((min(1, max(0, knobs[0])) * 7).rounded())]
            : String(format: "%.2f Hz", 0.05 * pow(160, knobs[0]))
    }
}

struct MixStrip: Sendable, Equatable {
    var pan = 0.5, eq = [0.5, 0.5, 0.5]
    var echo: Double, hall: Double
    var solo = false, duck = 0.0, duckTime = 0.35, key = 0, drive = 0.0
    var order = [0,1,2,3]
    var slots = Array(repeating: Squeeze(), count: 4)
    var pedals = Array(repeating: Pedal(), count: 4)

    static let keys: [(Int,String)] = {
        var list = [(0,"Kicks"),(2,"Sequencer"),(3,"Euclidean"),(5,"Orbit gate")]
        for i in 0..<8 { list.append((17+i,"Conductor \(i+1)")) }
        list += [(26,"Squelch gate"),(27,"Accent"),(28,"Slide"),(30,"Nova gate")]
        for (kit,box) in ["P16","V9"].enumerated() {
            for (row,voice) in ["BD","SD","CP","CH","OH","Acc"].enumerated() {
                list.append((31+6*kit+row,box+" "+voice))
            }
        }
        return list + [(43,"Bar"),(44,"Section"),(65,"AND"),(66,"OR"),(67,"XOR"),(71,"Switch B")]
    }()

    // Keep the two disjoint parameter ranges in engine order.
    var controls: [Double] { [pan, eq[0], eq[1], eq[2], echo, hall, solo ? 1 : 0, duck, duckTime, Double(key)] }
    var inserts: [Double] {
        let packed = order.enumerated().reduce(0) { $0 | ($1.element << (2 * $1.offset)) }
        return [drive, Double(packed)] + slots.flatMap(\.controls) + pedals.flatMap(\.controls)
    }
    /// The first engine parameter for `pedals`, and how many each slot has.
    static let pedalBase = 426, pedalWidth = 7

    /// The pedal in a slot, and whether it is switched on.
    func pedal(_ i: Int) -> (name: String, on: Bool)? {
        if slots[i].present { return ("Squeeze", slots[i].on) }
        return pedals[i].kind == .none ? nil : (pedals[i].kind.key.capitalized, pedals[i].on)
    }
}

struct Mix: Sendable, Equatable {
    static let names = ["p16","v9","sq","nv","ob","mod","mod2"]
    var strips = [MixStrip(echo: 0, hall: 0.1), MixStrip(echo: 0, hall: 0.08),
                  MixStrip(echo: 0.2, hall: 0), MixStrip(echo: 0.15, hall: 0.35),
                  MixStrip(echo: 0.25, hall: 0.3), MixStrip(echo: 0, hall: 0), MixStrip(echo: 0, hall: 0.2)]

    // File names, defaults and engine IDs share one definition. Echo time is
    // stored as a menu position in songs and sent as a count of sixteenths.
    enum Kind: Sendable {
        case toggle, amount, steps([String]), ceiling
    }
    struct Effect: Sendable {
        let name: String, base: Int
        let settings: [(String,Double,Kind)]
    }
    static let times = [1.0,2,3,4,6,8]
    static let attacks = ["0.1 ms","0.3 ms","1 ms","3 ms","10 ms","30 ms"]
    static let effects = [
        Effect(name: "echo", base: 10, settings: [
            ("on",1,.toggle),("time",2,.steps(["1/16","1/8","3/16","1/4","3/8","1/2"])),
            ("feedback",0.45,.amount),("tone",0.5,.amount),("wow",0.3,.amount),("ret",0.6,.amount)]),
        Effect(name: "hall", base: 20, settings: [
            ("on",1,.toggle),("size",0.6,.amount),("damp",0.5,.amount),("ret",0.5,.amount)]),
        Effect(name: "glue", base: 30, settings: [
            ("on",1,.toggle),("squash",0.35,.amount),("release",0.4,.amount),("attack",4,.steps(attacks)),
            ("ratio",1,.steps(["2:1","4:1","10:1"])),("hpf",1,.toggle),("mix",1,.amount),("auto",0,.toggle)]),
        Effect(name: "wall", base: 40, settings: [("on",1,.toggle),("ceiling",-1,.ceiling)])
    ]
    var fx = effects.map { $0.settings.map { $0.1 } }
    var data: Data? { try? JSONSerialization.data(withJSONObject: fields) }
    static func restore(_ data: Data?) -> Mix {
        guard let data, let raw = try? JSONSerialization.jsonObject(with: data) as? [String:Any] else { return Mix() }
        return Mix(raw)
    }
}

extension Studio {
    func editMix(_ edit: (inout Mix) -> Void) {
        // Edit what you see. While a take plays, a switch has to flip from where the take
        // has it, and only the controls you change become yours.
        let seen = shownMixer
        var next = seen
        edit(&next)
        guard next != seen else { return }
        if follow.active {
            var own = mixer
            edit(&own)
            next.changes(since: seen) { own.set($0, $1, $2) }
            mixer = own
        } else { mixer = next }
        next.changes(since: seen) { channel, id, value in
            send(mixer_control(UInt32(channel), UInt32(id), value))
            follow.touched(channel, id)
        }
        changed()
    }

    /// Works from your own settings, not the ones a take is showing, so undoing one change
    /// takes over nothing else.
    func restoreMixer(_ next: Mix) {
        let old = mixer
        mixer = next
        next.changes(since: old) { channel, id, value in
            send(mixer_control(UInt32(channel), UInt32(id), value))
            follow.touched(channel, id)
        }
        changed()
    }

    func syncMix() {
        mixer.changes(since: nil) { send(mixer_control(UInt32($0), UInt32($1), $2)) }
    }

    /// What a fader shows, which is the take's level while one plays. `ownLevel` is yours.
    func mixLevel(_ i: Int) -> Double { follow.value(i < 7 ? i : 255, i < 7 ? 0 : 2) ?? ownLevel(i) }

    func ownLevel(_ i: Int) -> Double {
        switch i {
        case 0: kit.level
        case 1: vectorKit.level
        case 2: value(.level)
        case 3: nova.volume
        case 4: orbit.volume
        case 5: rack.knobs[.one] ?? RackDial.one.initial
        case 6: rack.knobs[.two] ?? RackDial.two.initial
        default: master
        }
    }

    func setMixLevel(_ i: Int, _ v: Double) {
        guard v.isFinite else { return }
        switch i {
        case 0: drumLevel(v)
        case 1: drumLevel(v, machine: .vector)
        case 2: set(.level, v)
        // Send these even when they match your own setting, because a take may have them elsewhere.
        case 3: nova.volume = v; send(nova_control(0, v)); changed()
        case 4: orbit.volume = v; send(orbit_control(0, v)); changed()
        case 5: adjust(.one,v)
        case 6: adjust(.two,v)
        default: setMaster(v)
        }
        follow.touched(i < 7 ? i : 255, i < 7 ? 0 : 2)
    }

    func mixMuted(_ i: Int) -> Bool { follow.value(i, 1).map { $0 >= 0.5 } ?? ownMute(i) }

    func ownMute(_ i: Int) -> Bool {
        [drumMuted, vectorMuted, muted, nova.muted, orbit.muted, rack.muted, rack.secondMuted ?? rack.muted][i]
    }

    func toggleMixMute(_ i: Int) { setMixMute(i, !mixMuted(i)) }

    func setMixMute(_ i: Int, _ on: Bool) {
        let v = on ? 1.0 : 0
        switch i {
        case 0: drumMuted = on; send(studio_control(15, v)); changed()
        case 1: vectorMuted = on; send(studio_control(22, v)); changed()
        case 2: setMuted(on)
        case 3: nova.muted = on; send(nova_control(1, v)); changed()
        case 4: orbit.muted = on; send(orbit_control(1, v)); changed()
        default:
            // The rack button links both outputs until one is muted separately.
            let second = rack.secondMuted ?? rack.muted
            rack.secondMuted = i == 6 ? on : second
            if i == 5 { rack.muted = on }
            send(studio_control(i == 5 ? 19 : 20, v))
            changed()
        }
        follow.touched(i, 1)
    }

    /// Modular's own mute key works both outputs together.
    var modularMuted: Bool { mixMuted(5) && mixMuted(6) }
    func toggleModularMute() {
        let on = !modularMuted
        setMixMute(5, on)
        setMixMute(6, on)
        rack.secondMuted = nil
        changed()
    }
}
