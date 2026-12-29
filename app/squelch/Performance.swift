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

struct Performance: Sendable {
    var enabled = true
    let initial: [TakeRow]
    let events: [TakeRow]
    let end: Double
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
    }

    var fields: [String: Any] {
        func row(_ move: TakeRow) -> [Any] {
            guard let (name, count) = takeCalls[move.kind] else { return [] }
            let (a,b,c,d,e) = move.args
            return [name as Any] + [a,b,c,d,e].prefix(count).map { $0 as Any }
        }
        return ["on": enabled, "initial": initial.map(row), "end": end,
                "events": events.map { [$0.at as Any] + row($0) }]
    }

    func play(exporting: Bool, entry: Int32 = -1) -> Bool {
        initial.withUnsafeBufferPointer { start in
            events.withUnsafeBufferPointer { moves in
                take_play(start.baseAddress, start.count, moves.baseAddress, moves.count, exporting, entry)
            }
        }
    }
}

@Observable @MainActor final class TakeDeck {
    var take: Performance?
    var playing = false
    var notice: String?
    private var opening: [TakeRow]?
    var recording: Bool { opening != nil }

    private func read(opening: Bool) -> [TakeRow]? {
        var rows = Array(repeating: TakeRow(), count: take_count())
        let ok = rows.withUnsafeMutableBufferPointer { take_read($0.baseAddress, $0.count, opening) }
        return ok ? rows : nil
    }

    func begin(_ sync: () -> Void) -> Bool {
        notice = nil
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
        guard let last = events.last else {
            notice = "No moves recorded"
            return false
        }
        take = Performance(initial: opening, events: events, end: max(end, last.at))
        return true
    }
}

extension Studio {
    func recordTake() {
        guard !running, error == nil else { return }
        playback.cuedEntry = nil
        releaseOrbit()
        releaseNova()
        send(studio_control(0, value(.tempo)))
        syncMode()
        guard deck.begin({ syncSession(samples: false) }) else { return }
        guard studio_play(true) else { deck.discardRecording(); send(false); return }
        playback.reset(running: true, offline: offline)
    }

    func toggleTake() {
        guard !running, deck.take != nil else { return }
        deck.notice = nil
        deck.take?.enabled.toggle()
        changed()
    }

    func clearTake() {
        guard !running, deck.take != nil else { return }
        deck.notice = nil
        deck.take = nil
        changed()
    }
}

private extension TakeRow {
    var setsTempo: Bool { kind == 0 && args.0 == 255 && args.1 == 0 }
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
        var opening = take?.initial ?? []
        let events = take?.events ?? []
        let split = events.firstIndex { $0.at >= start.step } ?? events.endIndex
        struct ControlKey: Hashable {
            let kind: UInt32
            let unit: Double
            let parameter: Double
        }
        var latest = [ControlKey: Int]()
        for i in 0..<split {
            let move = events[i]
            switch move.kind {
            case 0, 1, 4:
                let key = ControlKey(kind: move.kind, unit: move.args.0, parameter: move.kind == 4 ? 0 : move.args.1)
                latest[key] = i
            default: break
            }
        }
        opening += latest.values.sorted().map { events[$0] }
        opening.append(TakeRow(at: 0, kind: 0, args: (255, 0, start.bpm, 0, 0)))
        return Performance(initial: opening, events: Array(events[split...]), end: take?.end ?? 0)
    }
}
