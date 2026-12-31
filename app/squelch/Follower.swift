import SwiftUI

/// A control's value, or the level, tune and decay a drum voice sends together.
typealias ControlValue = SIMD3<Double>

/// What the panels show while a take plays. The take moves the engine by itself, so this reads
/// the same moves and works out where each control has got to. Your own settings stay as they
/// are, so nothing here can reach a song, Undo or the engine.
@Observable @MainActor final class Follower {
    /// One control's place in the take. Nil shows the panel's own setting. Each is watched
    /// separately, so a moving knob redraws nothing else.
    @Observable @MainActor final class Reading {
        fileprivate(set) var value: ControlValue?
    }

    private struct Track {
        var opening: ControlValue?
        /// Where it goes back to when the take starts again with its song.
        var home: ControlValue?
        var moves: [(at: Double, value: ControlValue)] = []
        var next = 0
    }

    private(set) var active = false
    /// Steps between repeats of the take, or 0 if it plays once.
    @ObservationIgnored private var period = 0.0
    @ObservationIgnored private var tracks: [ControlKey: Track] = [:]
    @ObservationIgnored private var readings: [ControlKey: Reading] = [:]
    /// Each channel's strip settings, or the master effects under 255.
    @ObservationIgnored private var strips: [Int: [(id: Int, reading: Reading)]] = [:]

    static func key(_ unit: Int, _ id: Int) -> ControlKey { ControlKey(kind: 0, unit: Double(unit), parameter: Double(id)) }
    static func voice(_ unit: Int, _ row: Int) -> ControlKey { ControlKey(kind: 1, unit: Double(unit), parameter: Double(row)) }

    /// `panel` holds the settings you have now, for every control that can follow. One that
    /// starts there and never moves needs no reading.
    func start(_ take: Performance, panel: [ControlKey: ControlValue]) {
        var found: [ControlKey: Track] = [:]
        for row in take.initial where row.kind <= 1 {
            if let key = row.control { found[key, default: Track()].opening = row.settings }
        }
        for move in take.events where move.kind <= 1 {
            if let key = move.control { found[key, default: Track()].moves.append((move.at, move.settings)) }
        }
        for row in take.home where row.kind <= 1 {
            if let key = row.control { found[key]?.home = row.settings }
        }
        period = take.period
        tracks = found.filter { key, track in panel[key] != nil && (!track.moves.isEmpty || track.opening != panel[key]) }
        readings = tracks.mapValues { _ in Reading() }
        strips = [:]
        for (key, reading) in readings where key.kind == 0 {
            let id = Int(key.parameter)
            if key.unit == 255 || (40...49).contains(id) || id >= 400 {
                strips[Int(key.unit), default: []].append((id, reading))
            }
        }
        tick()
        active = true
    }

    func stop() {
        guard active else { return }
        active = false
        tracks = [:]
        readings = [:]
        strips = [:]
    }

    func tick() {
        guard !tracks.isEmpty else { return }
        let position = take_position()
        for key in readings.keys { update(key, position) }
    }

    /// Call after sending a control you have moved, so its panel doesn't wait for the next tick.
    func touched(_ unit: Int, _ id: Int) { touched(Self.key(unit, id)) }
    func touched(_ key: ControlKey) {
        guard active else { return }
        update(key, take_position())
    }

    /// Where the take has this control, or nil if it is yours.
    func value(_ unit: Int, _ id: Int) -> Double? {
        active ? readings[Self.key(unit, id)]?.value?.x : nil
    }
    func voice(_ unit: Int, _ row: Int) -> ControlValue? {
        active ? readings[Self.voice(unit, row)]?.value : nil
    }

    func strip(_ unit: Int, reading wanted: (Int) -> Bool = { _ in true }) -> [(id: Int, value: Double)] {
        guard active else { return [] }
        return (strips[unit] ?? []).filter { wanted($0.id) }.compactMap { item in item.reading.value.map { (item.id, $0.x) } }
    }

    private func update(_ key: ControlKey, _ position: Double) {
        guard var track = tracks[key], let reading = readings[key] else { return }
        let lap = period > 0 ? max(0, (position / period).rounded(.down)) : 0
        let position = position - lap * period
        // Going round again, or double-clicking an earlier part of the song, jumps back.
        while track.next > 0, track.moves[track.next - 1].at > position { track.next -= 1 }
        while track.next < track.moves.count, track.moves[track.next].at <= position { track.next += 1 }
        tracks[key]?.next = track.next
        let last = track.next > 0 ? track.moves[track.next - 1] : nil
        let hand = take_hand(key.kind, key.unit, key.parameter)
        var value: ControlValue?
        if hand == 0 {
            value = last?.value ?? (lap > 0 ? track.home : nil) ?? track.opening
        } else if position >= hand, let last, last.at >= hand {
            // The engine skipped the moves before you let go, so this waited for a later one.
            value = last.value
        }
        if reading.value != value { reading.value = value }
    }
}

/// Keeps a moving control's redraws to itself. SwiftUI redraws the view that read a value, so
/// without this one knob would redraw its whole panel 30 times a second. Read the value
/// inside the braces.
struct Following<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View { content() }
}

extension TakeRow {
    fileprivate var settings: ControlValue {
        kind == 1 ? ControlValue(args.2, args.3, args.4) : ControlValue(args.2, 0, 0)
    }
}

/// An instrument whose controls can be read and set by the engine's numbers. A take can come
/// from a file, so setting one keeps it within the panel's range.
protocol Followable {
    static var controls: [Int] { get }
    subscript(control id: Int) -> Double { get set }
}

private func bounded(_ v: Double, _ range: ClosedRange<Double>, whole: Bool = false) -> Double {
    let v = min(range.upperBound, max(range.lowerBound, v))
    return whole ? v.rounded() : v
}

extension Nova: Followable {
    static let controls = [0, 1, 3, 4] + keys.indices.map { $0 + 10 }

    subscript(control id: Int) -> Double {
        get {
            switch id {
            case 0: volume
            case 1: muted ? 1 : 0
            case 3: arp ? Double(direction + 1) : 0
            case 4: gate
            default: values[id - 10]
            }
        }
        set {
            switch id {
            case 0: volume = bounded(newValue, 0...1)
            case 1: muted = newValue >= 0.5
            case 3:
                // One number says whether the arpeggio is on and which way it runs.
                let way = Int(bounded(newValue, 0...4, whole: true))
                arp = way > 0
                if way > 0 { direction = way - 1 }
            case 4: gate = bounded(newValue, 0.05...1)
            default:
                let i = id - 10
                values[i] = bounded(newValue, 0...(i == 20 ? 3 : 1), whole: [4, 5, 14, 20].contains(i))
            }
        }
    }
}

extension Orbit: Followable {
    static let controls = [0, 1, 4] + keys.indices.map { $0 + 10 } + [35, 36, 37, 38, 39]

    subscript(control id: Int) -> Double {
        get {
            switch id {
            case 0: volume
            case 1: muted ? 1 : 0
            case 4: gate
            case 35: Double(mode)
            case 36: Double(rate)
            case 37: Double(octaves)
            case 38: hold ? 1 : 0
            case 39: Double(transpose)
            default: values[id - 10]
            }
        }
        set {
            func whole(_ range: ClosedRange<Double>) -> Int { Int(bounded(newValue, range, whole: true)) }
            switch id {
            case 0: volume = bounded(newValue, 0...1)
            case 1: muted = newValue >= 0.5
            case 4: gate = bounded(newValue, 0.05...1)
            case 35: mode = whole(0...4)
            case 36: rate = whole(0...3)
            case 37: octaves = whole(1...3)
            case 38: hold = newValue >= 0.5
            case 39: transpose = whole(-24...24)
            case 10, 13: values[id - 10] = Double(whole(0...3))
            case 11: values[1] = bounded(newValue, -12...12)
            case 16, 20, 33: values[id - 10] = Double(whole(0...2))
            case 31: values[21] = Double(whole(0...1))
            default: values[id - 10] = bounded(newValue, 0...1)
            }
        }
    }
}

extension Control {
    /// The engine's unit and parameter for each control, as `studio_control` sends them.
    var address: (unit: Int, id: Int) {
        switch self {
        case .tempo: (255, 0)
        case .swing: (255, 1)
        case .cutoff: (2, 10)
        case .resonance: (2, 11)
        case .envelope: (2, 12)
        case .decay: (2, 13)
        case .accent: (2, 14)
        case .drive: (2, 15)
        case .tune: (2, 18)
        case .level: (2, 0)
        }
    }
}

extension MixStrip {
    /// Store a value the way the engine numbers it. The reverse of `controls` and `inserts`.
    mutating func set(_ id: Int, _ v: Double) {
        let on = v >= 0.5
        switch id {
        case 40: pan = v
        case 41...43: eq[id - 41] = v
        case 44: echo = v
        case 45: hall = v
        case 46: solo = on
        case 47: duck = v
        case 48: duckTime = v
        case 49: key = Int(v)
        case 400: drive = v
        case 401:
            let packed = Int(v), next = (0..<4).map { packed >> (2 * $0) & 3 }
            if next.sorted() == [0, 1, 2, 3] { order = next }
        case 402..<Self.pedalBase:
            let slot = (id - 402) / 6
            switch (id - 402) % 6 {
            case 0:
                // One number says both that a Squeeze is there and that it's on.
                if on { slots[slot].present = true }
                slots[slot].on = on
            case 1: slots[slot].sustain = v
            case 2: slots[slot].attack = v
            case 3: slots[slot].release = v
            case 4: slots[slot].mix = v
            default: slots[slot].level = v
            }
        case Self.pedalBase..<Self.pedalBase + 4 * Self.pedalWidth:
            let slot = (id - Self.pedalBase) / Self.pedalWidth
            switch (id - Self.pedalBase) % Self.pedalWidth {
            case 4: pedals[slot].follow = on
            case 5: pedals[slot].on = on
            case 6: pedals[slot].kind = Pedal.Kind(rawValue: Int(v)) ?? .none
            case let knob: pedals[slot].knobs[knob] = v
            }
        default: break
        }
    }
}

extension Mix {
    /// A channel's setting, or a master effect's under 255, as the engine numbers it.
    mutating func set(_ channel: Int, _ id: Int, _ v: Double) {
        if strips.indices.contains(channel) { strips[channel].set(id, v); return }
        for (i, effect) in Self.effects.enumerated() where fx[i].indices.contains(id - effect.base) {
            // Songs store the echo time as a place in a list. The engine counts sixteenths.
            fx[i][id - effect.base] = id == 11 ? Double(Self.times.firstIndex(of: v) ?? 2) : v
        }
    }

    /// Everything that differs from `old`, or everything, as the engine numbers it.
    func changes(since old: Mix?, _ found: (_ channel: Int, _ id: Int, _ value: Double) -> Void) {
        func compare(_ channel: Int, _ base: Int, _ values: [Double], _ previous: [Double]?) {
            for (i, v) in values.enumerated() where previous?[i] != v {
                found(channel, base + i, channel == 255 && base + i == 11 ? Self.times[Int(v)] : v)
            }
        }
        for (i, x) in strips.enumerated() where old?.strips[i] != x {
            compare(i, 40, x.controls, old?.strips[i].controls)
            compare(i, 400, x.inserts, old?.strips[i].inserts)
        }
        for (i, effect) in Self.effects.enumerated() { compare(255, effect.base, fx[i], old?.fx[i]) }
    }
}

extension Studio {
    /// Follow a take that has just started playing.
    func startFollowing(_ take: Performance) {
        var panel: [ControlKey: ControlValue] = [:]
        func add(_ unit: Int, _ id: Int, _ v: Double) { panel[Follower.key(unit, id)] = ControlValue(v, 0, 0) }
        for c in Control.allCases { add(c.address.unit, c.address.id, value(c)) }
        add(2, 17, patch.square ? 1 : 0)
        for i in 0..<7 {
            add(i, 0, ownLevel(i))
            add(i, 1, ownMute(i) ? 1 : 0)
        }
        add(255, 2, master)
        mixer.changes(since: nil) { add($0, $1, $2) }
        for machine in [DrumMachine.pulsar, .vector] {
            for (row, v) in self[machine].settings.enumerated() {
                if row == 11 { add(machine.unit, 3, v.level) }
                else { panel[Follower.voice(machine.unit, row)] = ControlValue(v.level, v.tune, v.decay) }
            }
        }
        for id in Nova.controls { add(3, id, nova[control: id]) }
        for id in Orbit.controls { add(4, id, orbit[control: id]) }
        for dial in RackDial.allCases where dial != .one && dial != .two { add(5, Rack.engineID(dial.rawValue), ownRack(.dial(dial))) }
        for id in Rack.defaults.keys where !Rack.notes.contains(id) { add(5, Rack.engineID(id), rack.setting(id)) }
        follow.start(take, panel: panel)
    }

    // What each control shows. While a take plays that is the take's setting, until you move it.

    func shown(_ c: Control) -> Double { follow.value(c.address.unit, c.address.id) ?? value(c) }
    var shownSquare: Bool { follow.value(2, 17).map { $0 >= 0.5 } ?? patch.square }

    /// One knob on a strip.
    func shown(strip i: Int, _ id: Int, _ own: KeyPath<MixStrip, Double>) -> Double {
        follow.value(i, id) ?? mixer.strips[i][keyPath: own]
    }

    /// A whole strip. `reading` picks out settings, so a view isn't redrawn by ones it doesn't show.
    func shownStrip(_ i: Int, reading wanted: (Int) -> Bool = { _ in true }) -> MixStrip {
        var strip = mixer.strips[i]
        for (id, value) in follow.strip(i, reading: wanted) { strip.set(id, value) }
        return strip
    }

    func soloed(_ i: Int) -> Bool { follow.value(i, 46).map { $0 >= 0.5 } ?? mixer.strips[i].solo }

    func shownEffect(_ i: Int, _ j: Int) -> Double {
        let id = Mix.effects[i].base + j
        guard let v = follow.value(255, id) else { return mixer.fx[i][j] }
        return id == 11 ? Double(Mix.times.firstIndex(of: v) ?? 2) : v
    }

    var shownMixer: Mix {
        var mix = mixer
        guard follow.active else { return mix }
        for channel in Array(0..<7) + [255] {
            for (id, value) in follow.strip(channel) { mix.set(channel, id, value) }
        }
        return mix
    }

    func shownVoice(_ row: Int, _ machine: DrumMachine = .pulsar) -> Voice {
        let own = self[machine].settings[row]
        if row == 11 { return Voice(level: follow.value(machine.unit, 3) ?? own.level, tune: own.tune, decay: own.decay) }
        guard let v = follow.voice(machine.unit, row) else { return own }
        return Voice(level: v.x, tune: v.y, decay: v.z)
    }

    private func shown<T: Followable>(_ own: T, _ unit: Int, _ id: Int) -> Double {
        guard let v = follow.value(unit, id) else { return own[control: id] }
        var copy = own
        copy[control: id] = v
        return copy[control: id]
    }
    /// By the engine's numbers, where an instrument's own sound settings start at 10.
    func shownNova(_ id: Int) -> Double { shown(nova, 3, id) }
    func shownOrbit(_ id: Int) -> Double { shown(orbit, 4, id) }

    /// Edit an instrument from what its panel shows. A switch flips from where the take has it,
    /// and only the controls you change become yours. Returns those, because they have to be
    /// sent even when they match your own setting.
    func editing<T: Followable>(_ own: T, _ unit: Int, _ edit: (inout T) -> Void) -> (next: T, taken: Set<Int>) {
        var next = own
        edit(&next)
        guard follow.active else { return (next, []) }
        var seen = own
        for id in T.controls {
            if let v = follow.value(unit, id) { seen[control: id] = v }
        }
        var after = seen
        edit(&after)
        let taken = T.controls.filter { after[control: $0] != seen[control: $0] }
        for id in taken { next[control: id] = after[control: id] }
        return (next, Set(taken))
    }

    /// One of Modular's settings.
    func shownRack(_ id: UInt32) -> Double {
        guard let v = follow.value(5, Rack.engineID(id)), Rack.valid(id, v) else { return rack.setting(id) }
        return v
    }
}
