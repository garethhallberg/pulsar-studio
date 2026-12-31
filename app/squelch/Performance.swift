import SwiftUI

// Song files use named calls. Only performance calls cross the bridge,
// using the stable IDs in pulsar_engine::calls::NAMES.
private let takeCalls: [UInt32: (String, Int)] = [
    0: ("set_param", 3), 1: ("set_drum_voice", 5), 4: ("select_bank", 2),
    5: ("set_mode", 1), 9: ("trigger_section", 1), 10: ("drum_trigger", 3),
    14: ("chord_note_on", 2), 15: ("chord_note_off", 1),
    19: ("orbit_key_on", 2), 20: ("orbit_key_off", 1)
]

private func takeNumber(_ value: Any?) -> Double? {
    guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
          n.doubleValue.isFinite else { return nil }
    return n.doubleValue
}

/// One row of recorded moves. The mixer's row also holds levels, mutes, tempo and song sections.
enum Lane: Int, CaseIterable, Sendable {
    case pulsar, vector, squelch, nova, orbit, modular, mixer
    var title: String { ["Pulsar-16", "Vector-9", "Squelch-03", "Nova-6", "Orbit-1", "Modular", "Mixer"][rawValue] }
    /// Used in song files, so never rename these.
    var key: String { ["p16", "v9", "sq", "nv", "ob", "mod", "mix"][rawValue] }
}

struct ControlKey: Hashable {
    let kind: UInt32
    let unit: Double
    let parameter: Double
}

extension TakeRow {
    private var unitLane: Lane { Lane(rawValue: min(5, max(0, Int(args.0)))) ?? .mixer }
    /// A level or mute can come from the instrument's panel or the mixer. The call is the same.
    var setsLevel: Bool { kind == 0 && args.0 <= 6 && (args.1 == 0 || args.1 == 1) }
    var setsTempo: Bool { kind == 0 && args.0 == 255 && args.1 == 0 }
    var setsSection: Bool { kind == 5 || kind == 9 }

    var lane: Lane {
        switch kind {
        case 0:
            // Strip settings are 40 to 49 and 400 upwards. The modular case uses the numbers between.
            if args.0 > 6 || setsLevel || (40...49).contains(args.1) || args.1 >= 400 { return .mixer }
            return unitLane
        case 1, 4, 10: return unitLane
        case 14, 15: return .nova
        case 19, 20: return .orbit
        default: return .mixer
        }
    }

    /// The mixer's row draws every level and mute, but an armed instrument owns its own as well.
    /// Recording and replacing must agree on this, or an old fade fights the new one.
    func belongs(to lanes: Set<Lane>) -> Bool {
        lanes.contains(lane) || (setsLevel && lanes.contains(unitLane))
    }

    /// The key a live note was played on, and whether it went down or up.
    var note: (key: ControlKey, down: Bool)? {
        switch kind {
        case 14, 19: (key: ControlKey(kind: kind, unit: args.0, parameter: 0), down: true)
        case 15, 20: (key: ControlKey(kind: kind - 1, unit: args.0, parameter: 0), down: false)
        default: nil
        }
    }

    /// Identifies a control that holds its value. Notes, drum hits and section changes have none.
    var control: ControlKey? {
        switch kind {
        case 0, 1: ControlKey(kind: kind, unit: args.0, parameter: args.1)
        case 4: ControlKey(kind: kind, unit: args.0, parameter: 0)
        default: nil
        }
    }
}

struct Performance: Sendable {
    let id = UUID()
    var enabled = true
    /// Rows that stay on their panel settings during playback.
    var off: Set<Lane> = []
    var passes = 1
    let initial: [TakeRow]
    let events: [TakeRow]
    let end: Double
    /// Steps between repeats when a song plays round again, or 0 to play once.
    private(set) var period = 0.0
    /// What puts the moved controls back for each repeat.
    private(set) var home: [TakeRow] = []
    var bars: Int { max(1, Int(ceil(end / 16))) }

    init(initial: [TakeRow], events: [TakeRow], end: Double) {
        self.initial = initial
        self.events = events
        self.end = end
    }

    init?(_ raw: Any?) {
        guard let object = raw as? [String: Any] else { return nil }
        func rows(_ key: String, opening: Bool) -> [TakeRow]? {
            guard let list = object[key] as? [Any], list.count <= (opening ? 2048 : 100_000) else { return nil }
            var result = [TakeRow]()
            let offset = opening ? 0 : 1
            for item in list {
                guard let row = item as? [Any], row.count > offset, row.count <= 7,
                      let name = row[offset] as? String,
                      let (id, spec) = takeCalls.first(where: { $0.value.0 == name }),
                      row.count == offset + 1 + spec.1 else { return nil }
                var args = row.dropFirst(offset + 1).compactMap { takeNumber($0) }
                guard args.count == spec.1 else { return nil }
                args += Array(repeating: 0, count: 5 - args.count)
                let move = TakeRow(at: opening ? 0 : (takeNumber(row[0]) ?? -1), kind: id,
                                   args: (args[0], args[1], args[2], args[3], args[4]))
                guard take_valid(move, opening) else { return nil }
                result.append(move)
            }
            return result
        }
        guard let start = rows("initial", opening: true), let moves = rows("events", opening: false),
              !moves.isEmpty else { return nil }
        let sorted = moves.sorted { $0.at < $1.at }
        let last = sorted.last?.at ?? 0
        let end = takeNumber(object["end"]) ?? last
        guard (0...1_000_000).contains(end) else { return nil }
        self.init(initial: start, events: sorted, end: max(end, last))
        enabled = object["on"] as? Bool ?? true
        let silent = object["off"] as? [String] ?? []
        off = Set(Lane.allCases.filter { silent.contains($0.key) })
        passes = Int(min(9999, max(1, takeNumber(object["passes"]) ?? 1)))
    }

    var fields: [String: Any] {
        func row(_ move: TakeRow) -> [Any] {
            guard let (name, count) = takeCalls[move.kind] else { return [] }
            let (a,b,c,d,e) = move.args
            return [name as Any] + [a,b,c,d,e].prefix(count).map { $0 as Any }
        }
        // Versions before 0.5.0 refuse a take that mentions the new pedals, so leave out empty slots.
        func pedal(_ move: TakeRow) -> Int? {
            let id = Int(move.args.1) - MixStrip.pedalBase
            guard move.kind == 0, move.args.0 <= 6, (0..<4 * MixStrip.pedalWidth).contains(id) else { return nil }
            return Int(move.args.0) * 4 + id / MixStrip.pedalWidth
        }
        var used = Set(events.compactMap(pedal))
        for move in initial where Int(move.args.1) >= MixStrip.pedalBase && move.args.2 != 0 {
            if let slot = pedal(move), (Int(move.args.1) - MixStrip.pedalBase) % MixStrip.pedalWidth == MixStrip.pedalWidth - 1 { used.insert(slot) }
        }
        let opening = initial.filter { move in pedal(move).map(used.contains) ?? true }
        return ["on": enabled, "initial": opening.map(row), "end": end, "passes": passes,
                "off": Lane.allCases.filter { off.contains($0) }.map(\.key),
                "events": events.map { [$0.at as Any] + row($0) }]
    }

    /// What playback hears. Rows switched off keep their panel settings.
    var sounding: Performance? {
        guard !off.isEmpty else { return self }
        let kept = events.filter { !off.contains($0.lane) }
        guard !kept.isEmpty else { return nil }
        return Performance(initial: initial.filter { !off.contains($0.lane) }, events: kept, end: end)
    }

    /// The moves as Start and an export play them. A take also remembers the mode it was recorded
    /// in, but the key lit on the panel decides whether you hear the pattern, the song or a cue.
    func starting(in song: Arrangement) -> Performance {
        var opening = initial.filter { !$0.setsSection }
        opening.append(TakeRow(at: 0, kind: 5, args: (Double(song.mode.id), 0, 0, 0, 0)))
        if song.mode == .live && !song.sections.isEmpty {
            opening.append(TakeRow(at: 0, kind: 9, args: (Double(song.cue), 0, 0, 0, 0)))
        }
        var result = Performance(initial: opening, events: events, end: end)
        if song.mode == .song && song.bars > 0 { result.repeatEvery(Double(song.bars * 16)) }
        return result
    }

    /// Start again with the song. A take recorded over several times round repeats after the last.
    private mutating func repeatEvery(_ steps: Double) {
        let moved = Set(events.compactMap(\.control))
        var held = [ControlKey: Double]()
        for move in events {
            if let note = move.note { held[note.key] = note.down ? move.args.0 : nil }
        }
        let releases = held.sorted { ($0.key.kind, $0.value) < ($1.key.kind, $1.value) }
        home = initial.filter { $0.control.map(moved.contains) ?? false }
            + releases.map { TakeRow(at: 0, kind: $0.key.kind + 1, args: ($0.value, 0, 0, 0, 0)) }
        // The engine takes no more moves than this, so a take that full plays once.
        guard home.count + events.count <= 100_000 else { home = []; return }
        period = max(1, ((events.last?.at ?? 0) / steps).rounded(.up)) * steps
    }

    /// The same moves from different starting settings.
    func opening(with rows: [TakeRow]) -> Performance {
        var result = Performance(initial: rows, events: events, end: end)
        result.period = period
        result.home = home
        return result
    }

    /// While recording, the earlier passes play once, because that is how the new one joins them.
    var once: Performance {
        var result = self
        result.period = 0
        result.home = []
        return result
    }

    /// The earlier moves to play while `recorded` rows are being recorded. Rows without
    /// moves stay on their panels, so an instrument starts a pass the way it is set up now.
    func backing(recording recorded: Set<Lane>, replacing: Bool) -> Performance? {
        let kept = events.filter { !off.contains($0.lane) && !(replacing && $0.belongs(to: recorded)) }
        guard !kept.isEmpty else { return nil }
        let lanes = Set(kept.map(\.lane))
        return Performance(initial: initial.filter { lanes.contains($0.lane) && !$0.setsSection }, events: kept, end: end)
    }

    /// The moves left after wiping some rows between two points. A note held into the gap is
    /// let go where the gap starts. A note that began inside it loses its release too.
    private func wiping(_ lanes: Set<Lane>, from start: Double, to stop: Double) -> [TakeRow] {
        var kept = [TakeRow]()
        var held = [ControlKey: Double](), struck = Set<ControlKey>()
        for old in events {
            guard old.belongs(to: lanes) else { kept.append(old); continue }
            if old.at < start {
                if let note = old.note { held[note.key] = note.down ? old.args.0 : nil }
                kept.append(old)
            } else if old.at > stop {
                if let note = old.note {
                    if note.down { struck.insert(note.key) }
                    else if struck.remove(note.key) == nil { continue }
                }
                kept.append(old)
            }
        }
        let releases = held.sorted { ($0.key.kind, $0.value) < ($1.key.kind, $1.value) }
        return kept + releases.map { TakeRow(at: start, kind: $0.key.kind + 1, args: ($0.value, 0, 0, 0, 0)) }
    }

    /// Adds a pass. Replacing works like tape: it wipes the recorded rows from where the
    /// pass started to where it stopped and leaves the rest. An armed instrument's own level
    /// and mute moves go with it. Adding keeps the old moves,
    /// except that a control takes its new moves for as long as you were moving it.
    func adding(_ moves: [TakeRow], opening: [TakeRow], from start: Double, to stop: Double,
                recording recorded: Set<Lane>, replacing: Bool) -> Performance {
        var gestures = [ControlKey: [ClosedRange<Double>]]()
        for move in moves {
            guard let control = move.control else { continue }
            var spans = gestures[control] ?? []
            // A pause of more than a beat ends one movement and starts another.
            if let last = spans.last, move.at - last.upperBound <= 4 {
                spans[spans.count - 1] = last.lowerBound...max(last.upperBound, move.at)
            } else {
                spans.append(move.at...move.at)
            }
            gestures[control] = spans
        }
        let kept = (replacing ? wiping(recorded, from: start, to: stop) : events).filter { old in
            guard let control = old.control, let touched = gestures[control] else { return true }
            return !touched.contains { $0.contains(old.at) }
        }
        // Old moves need the settings they started from. Other rows start as the panels are now.
        let lanes = Set(kept.map(\.lane))
        let fresh = opening.filter { !lanes.contains($0.lane) || $0.setsSection }
        let earlier = initial.filter { lanes.contains($0.lane) && !$0.setsSection }
        var result = Performance(initial: fresh + earlier, events: (kept + moves).sorted { $0.at < $1.at },
                                 end: max(end, stop))
        result.passes = passes + 1
        result.off = off.subtracting(moves.map(\.lane))
        return result
    }

    func play(exporting: Bool, entry: Int32 = -1) -> Bool {
        initial.withUnsafeBufferPointer { start in
            (exporting ? events : home + events).withUnsafeBufferPointer { moves in
                take_play(start.baseAddress, start.count, moves.baseAddress, moves.count, exporting, entry,
                          exporting ? 0 : period)
            }
        }
    }
}

@Observable @MainActor final class TakeDeck {
    var take: Performance?
    var playing = false
    var notice: String?
    /// Rows to record. With none armed, a pass records everything.
    var armed: Set<Lane> = []
    var replacing = false
    /// Where the current pass started, in sixteenth steps.
    private(set) var start = 0.0
    private var opening: [TakeRow]?
    private var history: [Performance?] = []
    @ObservationIgnored private var drawn: (id: UUID, sketches: [LaneSketch])?
    var recording: Bool { opening != nil }
    var canUndo: Bool { !history.isEmpty }
    /// The next pass would wipe moves on every row, so ask first.
    var replacesEverything: Bool { take != nil && replacing && recorded.count == Lane.allCases.count }
    var recorded: Set<Lane> { armed.isEmpty ? Set(Lane.allCases) : armed }
    var backing: Performance? { take?.backing(recording: recorded, replacing: replacing) }

    private func read(opening: Bool) -> [TakeRow]? {
        var rows = Array(repeating: TakeRow(), count: take_count())
        let ok = rows.withUnsafeMutableBufferPointer { take_read($0.baseAddress, $0.count, opening) }
        return ok ? rows : nil
    }

    func begin(at step: Double = 0, _ sync: () -> Void) -> Bool {
        notice = nil
        start = step
        take_begin()
        sync()
        opening = read(opening: true)
        if opening == nil { notice = "Couldn’t prepare take" }
        return recording
    }

    func discardRecording() {
        if recording { _ = read(opening: false) }
        opening = nil
    }

    func finish(end: Double) -> Bool {
        guard let opening else { return false }
        self.opening = nil
        guard let events = read(opening: false) else {
            notice = "Take too long · not saved"
            return false
        }
        // The first moves can arrive just before the clock reports where it started.
        let moves = events.filter { $0.belongs(to: recorded) }.map { move in
            var move = move
            move.at = max(start, move.at)
            return move
        }
        guard let last = moves.last else {
            notice = events.isEmpty ? "No moves recorded" : "No moves on an armed row"
            return false
        }
        let stop = max(end, last.at)
        let next = take?.adding(moves, opening: opening, from: start, to: stop, recording: recorded, replacing: replacing)
            ?? Performance(initial: opening, events: moves, end: stop)
        guard next.events.count <= 100_000 else {
            notice = "Take full · pass not saved"
            return false
        }
        remember()
        take = next
        return true
    }

    private func remember() {
        history.append(take)
        if history.count > 30 { history.removeFirst() }
    }

    func clear() {
        remember()
        take = nil
    }

    func undo() {
        guard let previous = history.popLast() else { return }
        take = previous
    }

    /// Studio-wide undo and redo move the take too. Keep Undo Pass in step with them.
    func restore(_ next: Performance?) {
        if let last = history.last, last?.id == next?.id { history.removeLast() } else { remember() }
        take = next
    }

    /// Another session's passes must not come back through Undo, or be wiped by a Replace
    /// chosen for the last one.
    func load(_ take: Performance?) {
        self.take = take
        history = []
        armed = []
        replacing = false
        notice = nil
    }

    var sketches: [LaneSketch] {
        guard let take else { return [] }
        if let drawn, drawn.id == take.id { return drawn.sketches }
        let sketches = Lane.allCases.map { LaneSketch(take.events, lane: $0) }
        drawn = (take.id, sketches)
        return sketches
    }
}

extension Studio {
    /// What both Record keys do. The build's checks pass `ask` to answer the question themselves.
    func pressRecord(ask: (() -> Bool)? = nil) {
        if deck.recording { transport(); return }
        if deck.replacesEverything {
            let agreed = if let ask { ask() } else { confirm("Record over every instrument’s moves?", "Record") }
            guard agreed else { return }
        }
        recordTake()
    }

    /// Records a pass. Earlier moves play back while it records, and it starts at the cued part if there is one.
    func recordTake() {
        guard !running, error == nil else { return }
        let entry = arrangement.mode == .song ? playback.cuedEntry : nil
        let cued = entry.flatMap { arrangement.order.indices.contains($0) ? $0 : nil }
        playback.cuedEntry = nil
        releaseOrbit()
        releaseNova()
        send(studio_control(0, value(.tempo)))
        syncMode()
        let backing = deck.backing
        let plan = cued.map { arrangement.startPlan(at: $0, tempo: value(.tempo), take: backing).once }
        let start = cued.map { arrangement.downbeat(at: $0, tempo: value(.tempo), take: backing).step } ?? 0
        guard deck.begin(at: start, { syncSession(samples: false) }) else { return }
        let started: Bool
        if let plan, let cued { started = plan.play(exporting: false, entry: Int32(cued)) }
        else if let backing { started = backing.play(exporting: false) }
        else { started = studio_play(true) }
        guard started else { deck.discardRecording(); send(false); return }
        // The earlier passes move the panels too, except on the rows being replaced.
        if backing != nil, let playing = plan ?? backing { startFollowing(playing) }
        // Playing back leaves the engine on recorded settings. Stop puts the panels back.
        deck.playing = backing != nil || plan != nil
        playback.reset(running: true, offline: offline)
    }

    func toggleTake() {
        guard !running, deck.take != nil else { return }
        deck.notice = nil
        deck.take?.enabled.toggle()
        changed()
    }

    func toggleLane(_ lane: Lane) {
        guard !running, let take = deck.take else { return }
        deck.notice = nil
        deck.take?.off = take.off.symmetricDifference([lane])
        changed()
    }

    func arm(_ lane: Lane) {
        guard !deck.recording else { return }
        deck.armed.formSymmetricDifference([lane])
    }

    func undoPass() {
        guard !running, deck.canUndo else { return }
        deck.notice = nil
        deck.undo()
        changed()
    }

    func clearTake() {
        guard !running, deck.take != nil else { return }
        deck.notice = nil
        deck.clear()
        changed()
    }
}

/// Turns song steps into seconds, following section tempos and recorded tempo moves.
struct TempoMap {
    private let changes: [(step: Double, bpm: Double)]

    init(_ song: Arrangement, tempo: Double, take: Performance?) {
        var list = [(step: 0.0, bpm: take?.initial.last(where: { $0.setsTempo })?.args.2 ?? tempo)]
        var step = 0.0
        for index in song.order {
            let part = song.sections[index]
            if part.tempo > 0 { list.append((step: step, bpm: part.tempo)) }
            step += Double(part.bars * 16)
        }
        // A stable sort keeps a move after the section change on the same step.
        list += (take?.events ?? []).filter(\.setsTempo).map { (step: $0.at, bpm: $0.args.2) }
        changes = list.enumerated().sorted { ($0.element.step, $0.offset) < ($1.element.step, $1.offset) }.map(\.element)
    }

    func seconds(to step: Double) -> Double {
        var total = 0.0
        for (i, change) in changes.enumerated() where change.step < step {
            let end = i + 1 < changes.count ? min(step, changes[i + 1].step) : step
            total += (end - change.step) * 15 / max(1, change.bpm)
        }
        return total
    }

    static func clock(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds) + 0.0001)
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }
}

/// The shape of one row's moves: its busiest controls as lines, everything else as marks.
struct LaneSketch: Sendable {
    /// Step and height, from 0 to 1.
    private(set) var lines: [[(step: Double, value: Double)]] = []
    private(set) var marks: [Double] = []
    var isEmpty: Bool { lines.isEmpty && marks.isEmpty }

    init(_ events: [TakeRow], lane: Lane) {
        var controls = [ControlKey: [TakeRow]]()
        for move in events where move.lane == lane {
            if move.kind != 4, let control = move.control { controls[control, default: []].append(move) }
            else if move.kind != 15 && move.kind != 20 { marks.append(move.at) } // Note-offs would double every note.
        }
        var sweeps = [[TakeRow]]()
        for moves in controls.values {
            if moves.count >= 6 { sweeps.append(moves) } else { marks += moves.map(\.at) }
        }
        sweeps.sort { ($0.count, $1[0].at) > ($1.count, $0[0].at) }
        marks += sweeps.dropFirst(3).compactMap(\.first?.at)
        lines = sweeps.prefix(3).map(Self.line)
    }

    private static func line(_ moves: [TakeRow]) -> [(step: Double, value: Double)] {
        // A drum voice sends level, tune and decay together. Draw the one that moved most.
        let readings: [(TakeRow) -> Double] = moves[0].kind == 1 ? [{ $0.args.2 }, { $0.args.3 }, { $0.args.4 }] : [{ $0.args.2 }]
        func range(_ read: (TakeRow) -> Double) -> ClosedRange<Double> {
            let values = moves.map(read)
            return (values.min() ?? 0)...(values.max() ?? 1)
        }
        let read = readings.max { a, b in
            let x = range(a), y = range(b)
            return x.upperBound - x.lowerBound < y.upperBound - y.lowerBound
        } ?? readings[0]
        let span = range(read)
        let low = min(0, span.lowerBound), high = max(1, span.upperBound)
        var points = [(step: Double, value: Double)]()
        for i in stride(from: 0, to: moves.count, by: max(1, moves.count / 600)) {
            let value = (read(moves[i]) - low) / (high - low)
            // A knob left alone holds its value until the next move.
            if let last = points.last, moves[i].at - last.step > 4 { points.append((step: moves[i].at, value: last.value)) }
            points.append((step: moves[i].at, value: value))
        }
        return points
    }
}

extension Arrangement {
    // A section without a tempo inherits the most recent change, including
    // tempo moves recorded after the preceding override.
    func downbeat(at entry: Int, tempo: Double, take: Performance?) -> (step: Double, bpm: Double) {
        var step = 0.0
        var overrideStep = 0.0
        var bpm = take?.initial.last(where: { $0.setsTempo })?.args.2 ?? tempo
        for index in order.prefix(entry) {
            let part = sections[index]
            if part.tempo > 0 { bpm = part.tempo; overrideStep = step }
            step += Double(part.bars * 16)
        }
        let target = sections[order[entry]]
        if target.tempo > 0 { bpm = target.tempo }
        else if let move = take?.events.last(where: { $0.at >= overrideStep && $0.at < step && $0.setsTempo }) {
            bpm = move.args.2
        }
        return (step, bpm)
    }

    // Restore persistent controls up to the downbeat. Replaying earlier
    // drum hits or note-ons here would make them all sound at once.
    func startPlan(at entry: Int, tempo: Double, take: Performance?) -> Performance {
        let start = downbeat(at: entry, tempo: tempo, take: take)
        let playing = take?.starting(in: self)
        var opening = playing?.initial ?? []
        let events = playing?.events ?? []
        let split = events.firstIndex { $0.at >= start.step } ?? events.endIndex
        var latest = [ControlKey: Int]()
        for i in 0..<split {
            if let control = events[i].control { latest[control] = i }
        }
        opening += latest.values.sorted().map { events[$0] }
        opening.append(TakeRow(at: 0, kind: 0, args: (255, 0, start.bpm, 0, 0)))
        // The player skips the moves before the entry the first time round.
        return (playing ?? Performance(initial: [], events: [], end: 0)).opening(with: opening)
    }
}
