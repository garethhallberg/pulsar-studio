import Foundation

enum SongError: LocalizedError {
    case invalid(String), newer, tooLarge, conflict
    var errorDescription: String? {
        switch self {
        case .invalid(let part): "Cannot read this Pulsar song. Check the \(part)."
        case .newer: "This song requires a newer version of Pulsar Native."
        case .tooLarge: "This song exceeds the 128 MiB file limit."
        case .conflict: "The file has changed on disk. Use Save As to keep both versions."
        }
    }
}

private typealias Object = [String: Any]
private func number(_ raw: Any?, _ fallback: Double, _ range: ClosedRange<Double> = 0...1) -> Double {
    guard let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return fallback }
    return min(range.upperBound, max(range.lowerBound, n.doubleValue))
}
private func flag(_ raw: Any?) -> Bool {
    guard let n = raw as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID() && n.boolValue
}
private extension Dictionary where Key == String, Value == Any {
    func object(_ key: String) -> Object { self[key] as? Object ?? [:] }
    func item(_ key: String, _ index: Int) -> Any? {
        guard let a = self[key] as? [Any], a.indices.contains(index) else { return nil }
        return a[index]
    }
    func pattern(_ i: Int) -> Object {
        if self["banks"] == nil && i == 0 { return self }
        return item("banks", i) as? Object ?? [:]
    }
    var length: Int { Int(number(self["len"], 16, 1...16)) }
    var bankIndex: Int { Int(number(self["bank"], 0, 0...7)) }
}

private extension Kit {
    init(song: Object, machine: DrumMachine) {
        self = machine == .vector ? .vector : Kit()
        bank = song.bankIndex
        level = number(song["vol"], 0.8)
        let ids = machine.ids
        for row in ids.indices {
            let v = song.item("v", row) as? Object ?? [:]
            settings[row] = Voice(level: number(v["lv"], settings[row].level),
                                  tune: number(v["tu"], 0.5), decay: number(v["dc"], 0.5))
        }
        for b in banks.indices {
            let rhythm = song.pattern(b), rows = rhythm.object("pat")
            banks[b] = Rhythm(length: rhythm.length)
            for row in ids.indices {
                for i in 0..<16 where flag(rows.item(ids[row], i)) { banks[b].rows[row] |= 1 << i }
            }
        }
    }

    func fields(_ machine: DrumMachine, muted: Bool) -> Object {
        let ids = machine.ids
        let patterns: [Object] = banks.map { rhythm in
            var rows: Object = [:]
            for r in ids.indices { rows[ids[r]] = (0..<16).map { rhythm.on(r, $0) } }
            return ["len": rhythm.length, "pat": rows]
        }
        return ["banks": patterns, "bank": bank, "vol": level, "mute": muted,
                "v": settings.map { ["lv": $0.level, "tu": $0.tune, "dc": $0.decay] }]
    }
}

struct SongState: Sendable {
    var take: Performance?
    var mixer = Mix()
    var arrangement = Arrangement()
    var patch = Patch()
    var kit = Kit()
    var orbit = Orbit()
    var nova = Nova()
    var vectorKit = Kit.vector
    var vectorMuted = false
    var rack = Rack()
    var master = 0.75
    var muted = false
    var drumMuted = false
    var recordings = [Recording?](repeating: nil, count: 2)
    private static let synth: [(Control,String)] = [(.tune,"tune"),(.cutoff,"cut"),(.resonance,"res"),
        (.envelope,"env"),(.decay,"dec"),(.accent,"acc"),(.drive,"dist")]

    init() {}

    fileprivate init(_ root: Object) throws {
        take = Performance(root["take"])
        mixer = Mix(root.object("mixer"))
        arrangement = Arrangement(root.object("song"))
        let units = root.object("units")
        let sq = units.object("sq"), p = sq.object("p"), drums = units.object("p16")
        master = number(root["master"], 0.85)
        patch.values[Control.tempo.rawValue] = number(root["tempo"], 120, 60...180).rounded()
        patch.values[Control.swing.rawValue] = number(root["swing"], 0, 0...0.6)
        patch.values[Control.level.rawValue] = number(sq["vol"], 0.7)
        for (c,key) in Self.synth {
            patch.values[c.rawValue] = c.bounded(number(p[key], c.initial, c.range))
        }
        patch.square = p["wave"] as? String == "square"
        patch.bank = sq.bankIndex
        muted = flag(sq["mute"])
        orbit = Orbit(song: units.object("ob"))
        nova = Nova(song: units.object("nv"))
        kit = Kit(song: drums, machine: .pulsar)
        drumMuted = flag(drums["mute"])
        let vector = units.object("v9")
        vectorKit = Kit(song: vector, machine: .vector)
        vectorMuted = flag(vector["mute"])
        for b in 0..<8 {
            let bass = sq.pattern(b)
            patch.banks[b] = Pattern(length: bass.length)
            for i in 0..<16 {
                let step = bass.item("notes", i) as? Object ?? [:]
                patch.banks[b].notes[i] = Step(note: Int(number(step["n"], 0, 0...12)),
                    octave: Int(number(step["o"], 0, -1...1)), accent: flag(step["a"]),
                    slide: flag(step["s"]), gate: flag(step["g"]))
            }
        }
        try readRack(units.object("mod"), layout: root.object("nativeRack"))
    }

    private mutating func readRack(_ m: Object, layout: Object) throws {
        rack.wires = [:]
        rack.bank = UInt32(m.bankIndex)
        rack.muted = flag(m["mute"])
        rack.secondMuted = flag(m["mute2"])
        rack.knobs[.one] = number(m["vol"], 0.6)
        rack.knobs[.two] = number(m["vol2"], 0.6)
        if let labels = layout["order"] as? [String] {
            let order = labels.compactMap(Module.init(rawValue:))
            if Set(order).count == order.count && Set(Rack.starter).isSubset(of: order) { rack.order = order }
        }
        rack.columns = Int(number(layout["columns"], 5, 3...8))
        func include(_ module: Module) {
            if !rack.order.contains(module) { rack.order.append(module) }
        }
        for i in Inlet.allCases {
            let id = number(m.item("inputs", Int(i.rawValue)), 0, 0...Double(UInt32.max))
            guard id.rounded() == id, let o = Outlet(rawValue: UInt32(id)) else { continue }
            rack.wires[i] = o
            include(Jack.input(i).details.module)
            include(Jack.output(o).details.module)
        }
        let defaults: [Double] = [0.22,0.04,0.14,0.55,0.04,0.02,0.1,0.08,0.06,0.5,0.502,0.32,0.35]
        for d in RackDial.allCases where d.rawValue < 13 {
            let i = Int(d.rawValue)
            rack.knobs[d] = number(m.item("knobs", i), defaults[i])
        }
        let conductor = m.object("conductor")
        var settings = Rack.defaults
        for (id, initial) in Rack.defaults {
            let raw: Any?
            switch id {
            case 0...48: raw = m.item("knobs", Int(id))
            case 100...163: raw = m.item("notes", Int(id-100))
            case 170...249:
                let row = conductor.item("channels", Int(id-170)/10) as? [Any] ?? []
                let field = Int(id-170)%10
                raw = row.indices.contains(field) ? row[field] : nil
            case 250: raw = conductor["time"]
            case 251: raw = conductor["seed"]
            case 256: raw = m["root"]
            case 257: raw = m["scale"]
            default: continue
            }
            let v = number(raw, id >= 100 && id < 164 ? 0 : initial, 0...65535)
            if Rack.valid(id, v) { settings[id] = v }
        }
        for slot in 0..<2 {
            let sample = m.item("samples", slot) as? Object ?? [:]
            settings[358+UInt32(slot)] = flag(sample["loop"]) ? 1 : 0
            guard let text = sample["data"] as? String, !text.isEmpty else { continue }
            guard text.utf8.count <= Recording.limit*8/3, let pcm = Data(base64Encoded: text),
                  pcm.count.isMultiple(of: 2), pcm.count <= Recording.limit*2 else { throw SongError.invalid("sample data") }
            recordings[slot] = Recording(name: String((sample["name"] as? String ?? "Sample").prefix(120)), pcm: pcm)
            include(slot == 0 ? .sampleA : .sampleB)
        }
        rack.settings = settings
    }

    fileprivate func fields() -> Object {
        var p: Object = ["wave": patch.square ? "square" : "sawtooth"]
        for (c,key) in Self.synth { p[key] = patch.values[c.rawValue] }
        let bass: [Object] = patch.banks.map { b in
            let steps: [Object] = b.notes.map { ["n": $0.note, "o": $0.octave, "g": $0.gate, "a": $0.accent, "s": $0.slide] }
            return ["len": b.length, "notes": steps]
        }
        let sq: Object = ["banks": bass, "p": p, "bank": patch.bank, "mute": muted, "vol": patch.values[Control.level.rawValue]]
        return ["mixer": mixer.fields, "song": arrangement.fields, "tempo": patch.values[0], "swing": patch.values[1], "master": master,
                "units": ["sq": sq, "nv": nova.fields, "ob": orbit.fields, "p16": kit.fields(.pulsar, muted: drumMuted),
                          "v9": vectorKit.fields(.vector, muted: vectorMuted), "mod": rackFields()],
                "nativeRack": ["order": rack.order.map(\.rawValue), "columns": rack.columns ?? 5] as Object]
    }

    private func rackFields() -> Object {
        var inputs = [UInt32](repeating: 0, count: 51)
        for (i,o) in rack.wires { inputs[Int(i.rawValue)] = o.rawValue }
        var knobs = (0..<49).map { rack.setting(UInt32($0)) }
        for d in RackDial.allCases where d.rawValue < 13 { knobs[Int(d.rawValue)] = rack.knobs[d] ?? d.initial }
        let channels = (0..<8).map { i in (0..<10).map { rack.setting(UInt32(170 + i*10 + $0)) } }
        let conductor: Object = ["channels": channels, "seed": rack.setting(251), "time": rack.setting(250)]
        let samples: [Object] = recordings.enumerated().map { i,r in
            ["name": r?.name ?? "", "data": r?.pcm.base64EncodedString() ?? "", "loop": rack.setting(UInt32(358+i)) == 1]
        }
        return ["bank": rack.bank ?? 0, "vol": rack.knobs[.one] ?? 0.42, "vol2": rack.knobs[.two] ?? 0.42,
                "mute": rack.muted, "mute2": rack.secondMuted ?? rack.muted, "inputs": inputs, "knobs": knobs,
                "notes": (100..<164).map { rack.setting(UInt32($0)) }, "samples": samples, "conductor": conductor,
                "root": rack.setting(256), "scale": rack.setting(257)]
    }
}

// Preserve the original document, including fields that Native cannot yet play.
// Only overlay differences between the imported controls and their current values.
struct SongFile: Sendable {
    static let limit = 128 * 1024 * 1024
    let original: Data?
    let name: String
    let initial: SongState

    init(name: String, state: SongState) {
        self.name = name
        initial = state
        original = nil
    }

    init(data: Data) throws {
        guard data.count <= Self.limit else { throw SongError.tooLarge }
        guard let root = try JSONSerialization.jsonObject(with: data) as? Object,
              root["format"] as? String == "pulsar-song" else { throw SongError.invalid("file format") }
        let version = number(root["version"], 0, 0...65535)
        if version > 1 { throw SongError.newer }
        guard version == 1 else { throw SongError.invalid("version") }
        if let units = root["units"], !(units is Object) { throw SongError.invalid("instrument list") }
        let title = (root["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        name = title.isEmpty ? "Untitled" : title
        initial = try SongState(root)
        original = data
    }

    static func read(_ url: URL) throws -> Data {
        let f = try FileHandle(forReadingFrom: url)
        defer { try? f.close() }
        guard try f.seekToEnd() <= UInt64(limit) else { throw SongError.tooLarge }
        try f.seek(toOffset: 0)
        let data = try f.read(upToCount: limit+1) ?? Data()
        guard data.count <= limit else { throw SongError.tooLarge }
        return data
    }

    private static func overlay(_ value: Any, before: Any?, source: Any?) -> Any {
        guard let source else { return value }
        if let object = value as? Object, let old = before as? Object, var result = source as? Object {
            for (key,item) in object {
                if let previous = old[key] as? NSObject, previous.isEqual(item) { continue }
                result[key] = overlay(item, before: old[key], source: result[key])
            }
            return result
        }
        if let array = value as? [Any], let old = before as? [Any], var result = source as? [Any] {
            // Only a deliberate shrink may drop entries. Fixed-size editors
            // can see fewer slots than a newer file actually contains.
            if array.count < old.count && array.count < result.count {
                result.removeLast(result.count - array.count)
            }
            for (i,item) in array.enumerated() {
                if i >= result.count { result.append(item); continue }
                let previous = old.indices.contains(i) ? old[i] : nil
                if let previous = previous as? NSObject, previous.isEqual(item) { continue }
                result[i] = overlay(item, before: previous, source: result[i])
            }
            return result
        }
        return value
    }

    func encode(_ state: SongState, title: String? = nil) throws -> Data {
        var root = state.fields()
        if let take = state.take { root["take"] = take.fields }
        if let original {
            var before = initial.fields()
            if let take = initial.take { before["take"] = take.fields }
            if title == nil && state.arrangement.sections == initial.arrangement.sections && NSDictionary(dictionary: before).isEqual(to: root) { return original }
            let raw = try JSONSerialization.jsonObject(with: original)
            guard var merged = Self.overlay(root, before: before, source: raw) as? Object else {
                throw SongError.invalid("document")
            }
            // Sections can move or disappear. Match retained metadata by source
            // section, and replace the variable-length order including any cuts.
            let a = state.arrangement, old = initial.arrangement
            var song = merged.object("song")
            if a.order != old.order { song["order"] = a.order }
            if a.sections != old.sections {
                let source = (raw as? Object)?.object("song")["sections"] as? [Any] ?? []
                song["sections"] = a.sections.map { part -> Any in
                    guard let i = part.sourceIndex, old.sections.indices.contains(i),
                          source.indices.contains(i) else { return part.fields }
                    return Self.overlay(part.fields, before: old.sections[i].fields, source: source[i])
                }
            }
            if a.order != old.order || a.sections != old.sections { merged["song"] = song }
            if initial.take != nil && state.take == nil { merged.removeValue(forKey: "take") }
            root = merged
        } else {
            root["format"] = "pulsar-song"
            root["version"] = 1
            root["name"] = name
        }
        if let title { root["name"] = title }
        var data = try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys, .withoutEscapingSlashes])
        data.append(10)
        guard data.count <= Self.limit else { throw SongError.tooLarge }
        return data
    }

    static func writeRecovery(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    func write(_ state: SongState, to url: URL, replacing: Bool) throws -> SongFile {
        let stem = url.deletingPathExtension()
        let title = (stem.pathExtension == "pulsar" ? stem.deletingPathExtension() : stem).lastPathComponent
        let data = try encode(state, title: replacing ? nil : title)
        let result = try SongFile(data: data)
        if replacing {
            guard let original, (try? Self.read(url)) == original else { throw SongError.conflict }
        } else if FileManager.default.fileExists(atPath: url.path) {
            // Do not let Save As replace a newer song that Open would refuse.
            let existing = try Self.read(url)
            if let root = try? JSONSerialization.jsonObject(with: existing) as? Object,
               root["format"] as? String == "pulsar-song", number(root["version"], 0, 0...65535) > 1 {
                throw SongError.newer
            }
        }
        try data.write(to: url, options: .atomic)
        return result
    }
}

enum PlayMode: String, CaseIterable, Sendable {
    case pattern, song, live
    var id: UInt32 {
        switch self { case .pattern: 0; case .song: 1; case .live: 2 }
    }
}

struct SongPart: Sendable, Equatable {
    var sourceIndex: Int?
    var name: String
    var bars: Int
    var tempo: Double
    var banks: [Int]
    var fills: [Int]
    var mutes: [Bool]
    var echo: Bool
    var hall: Bool

    fileprivate init(_ s: Object) {
        let title = (s["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        name = title.isEmpty ? "Section" : String(title.prefix(20))
        let length = Int(number(s["bars"], 4, 0...64))
        bars = length == 0 ? 4 : length
        let bpm = number(s["tempo"], 0, 0...300)
        tempo = (60...200).contains(bpm) ? bpm : 0
        func slots(_ key: String) -> [Int] {
            (0..<6).map { i in
                let v = number(s.item(key, i), -1, -1...8)
                return v.rounded() == v && v < 8 ? Int(v) : -1
            }
        }
        banks = slots("banks")
        fills = slots("fills")
        mutes = (0..<6).map { flag(s.item("mutes", $0)) }
        echo = (s["echo"] as? Bool) ?? true
        hall = (s["hall"] as? Bool) ?? true
    }

    fileprivate var fields: Object {
        ["name": name, "bars": bars, "tempo": tempo, "banks": banks, "fills": fills,
         "mutes": mutes, "echo": echo, "hall": hall]
    }

    func sendToEngine(_ index: Int) -> Bool {
        func pack(_ values: [Int]) -> UInt32 {
            values.enumerated().reduce(0) { $0 | UInt32($1.element & 15) << (4 * $1.offset) }
        }
        let mask = mutes.indices.reduce(UInt32(0)) { $0 | (mutes[$1] ? 1 << $1 : 0) }
        return studio_section(UInt32(index), UInt32(bars), tempo, pack(banks), pack(fills), mask,
                              (echo ? 1 : 0) | (hall ? 2 : 0))
    }

    var hasNativePart: Bool {
        banks.indices.contains { !mutes[$0] && (banks[$0] >= 0 || fills[$0] >= 0) }
    }
}

struct Arrangement: Sendable, Equatable {
    var mode = PlayMode.pattern
    var cue = 0
    var sections: [SongPart] = []
    var order: [Int] = []

    init() {}

    var bars: Int { order.reduce(0) { $0 + sections[$1].bars } }
    var localData: Data? { try? JSONSerialization.data(withJSONObject: fields) }

    init(localData: Data) throws {
        guard let song = try JSONSerialization.jsonObject(with: localData) as? Object else {
            throw SongError.invalid("local arrangement")
        }
        self.init(song)
    }

    mutating func add(banks: [Int]) {
        guard sections.count < 16 else { return }
        sections.append(SongPart(["name": "Section \(sections.count + 1)", "banks": banks]))
    }

    mutating func duplicate(_ i: Int) {
        guard sections.indices.contains(i), sections.count < 16 else { return }
        var copy = sections[i]
        copy.name = String(copy.name.prefix(15)) + " copy"
        sections.append(copy)
    }

    mutating func delete(_ i: Int) {
        guard sections.indices.contains(i) else { return }
        sections.remove(at: i)
        order = order.filter { $0 != i }.map { $0 > i ? $0 - 1 : $0 }
        cue = cue == i ? 0 : (cue > i ? cue - 1 : cue)
        if sections.isEmpty { mode = .pattern }
    }

    mutating func insert(_ section: Int, at index: Int) {
        guard sections.indices.contains(section), order.count < 64, (0...order.count).contains(index) else { return }
        order.insert(section, at: index)
    }

    mutating func move(_ from: Int, to: Int) {
        guard order.indices.contains(from), order.indices.contains(to) else { return }
        let part = order.remove(at: from)
        order.insert(part, at: to)
    }

    fileprivate init(_ song: Object) {
        guard let list = song["sections"] as? [Any], !list.isEmpty else { return }
        sections = list.prefix(16).enumerated().map { i, raw in
            var part = SongPart(raw as? Object ?? [:])
            part.sourceIndex = i
            return part
        }
        mode = PlayMode(rawValue: song["mode"] as? String ?? "") ?? .pattern
        func index(_ raw: Any?) -> Int? {
            let n = number(raw, -1, -1...16)
            return n.rounded() == n && sections.indices.contains(Int(n)) ? Int(n) : nil
        }
        cue = index(song["cue"]) ?? 0
        for raw in song["order"] as? [Any] ?? [] {
            if let i = index(raw) { order.append(i) }
            if order.count == 64 { break }
        }
    }

    fileprivate var fields: Object {
        ["mode": mode.rawValue, "cue": cue, "sections": sections.map(\.fields), "order": order]
    }
}

extension Nova {
    static func restore(_ data: Data?) -> Nova {
        guard let data, let raw = try? JSONSerialization.jsonObject(with: data) as? Object else { return Nova() }
        return Nova(song: raw)
    }

    var data: Data? { try? JSONSerialization.data(withJSONObject: fields) }

    fileprivate init(song: Object) {
        self.init()
        bank = song.bankIndex
        volume = number(song["vol"], 0.6)
        muted = flag(song["mute"])
        gate = number(song["gate"], 0.5, 0.05...1)
        arp = song["mode"] as? String == "arp"
        direction = Self.directions.firstIndex(of: song["arp"] as? String ?? "") ?? 0
        set = Self.sets.firstIndex(of: song["set"] as? String ?? "") ?? 0
        patch = Self.patches.firstIndex(of: song["patch"] as? String ?? "") ?? 0
        let p = song.object("p")
        for (i,key) in Self.keys.enumerated() {
            let v = number(p[key], values[i], 0...(key == "chorus" ? 3 : 1))
            switch key {
            case "vca": values[i] = p[key] as? String == "gate" ? 1 : 0
            case "chorus": values[i] = v.rounded(.down)
            case "saw", "pulse": values[i] = v >= 0.5 ? 1 : 0
            default: values[i] = v
            }
        }
        for b in banks.indices {
            let pattern = song.pattern(b)
            banks[b].length = pattern.length
            guard let steps = pattern["steps"] as? [Any], steps.count == 16 else { continue }
            banks[b].steps = steps.map {
                let n = number($0, -1, -2...7)
                return n.rounded() == n ? Int(n) : -1
            }
        }
    }

    fileprivate var fields: Object {
        var p: Object = [:]
        for (i,key) in Self.keys.enumerated() { p[key] = values[i] }
        p["vca"] = values[14] == 1 ? "gate" : "env"
        let patterns: [Object] = banks.map { ["steps": $0.steps, "len": $0.length] }
        return ["banks": patterns, "bank": bank, "set": Self.sets[set], "patch": Self.patches[patch],
                "mode": arp ? "arp" : "chord", "arp": Self.directions[direction], "gate": gate,
                "vol": volume, "mute": muted, "p": p]
    }
}

extension Orbit {
    static func restore(_ data: Data?) -> Orbit {
        guard let data, let raw = try? JSONSerialization.jsonObject(with: data) as? Object else { return Orbit() }
        return Orbit(song: raw)
    }
    var data: Data? { try? JSONSerialization.data(withJSONObject: fields) }

    fileprivate init(song: Object) {
        self.init()
        bank = song.bankIndex
        volume = number(song["vol"], 0.6)
        gate = number(song["gate"], 0.5, 0.05...1)
        muted = flag(song["mute"])
        patch = Self.patches.firstIndex(of: song["patch"] as? String ?? "") ?? 0
        let p = song.object("p")
        for (i,key) in Self.keys.enumerated() {
            switch key {
            case "tune": values[i] = number(p[key], 0, -12...12)
            case "range", "lfoWave": values[i] = number(p[key], values[i], 0...3).rounded()
            case "pwmSrc", "subMode", "portaMode": values[i] = number(p[key], values[i], 0...2).rounded()
            case "vca": values[i] = number(p[key], 0).rounded()
            default: values[i] = number(p[key], values[i])
            }
        }
        let arp = song.object("arp")
        let m = number(arp["mode"], 0, -1...5)
        mode = m.rounded() == m && (0...4).contains(m) ? Int(m) : 0
        rate = Int(number(arp["rate"], 2, 0...3))
        octaves = Int(number(arp["oct"], 1, 1...3))
        hold = number(arp["hold"], 0) > 0
        transpose = Int(number(arp["tr"], 0, -24...24))
        keyTranspose = flag(song["keyTr"])
        for b in banks.indices {
            let pattern = song.pattern(b)
            banks[b].length = Int(number(pattern["len"], 16, 1...64))
            for i in 0..<64 {
                let step = pattern.item("notes", i) as? Object ?? [:]
                banks[b].notes[i] = Step(note: Int(number(step["n"], 0, 0...12)),
                    octave: Int(number(step["o"], 0, -1...1)), accent: flag(step["a"]),
                    slide: flag(step["s"]), gate: flag(step["g"]))
            }
        }
    }

    fileprivate var fields: Object {
        var p: Object = [:]
        for (i,key) in Self.keys.enumerated() { p[key] = values[i] }
        let patterns: [Object] = banks.map { line in
            let steps: [Object] = line.notes.map { ["n": $0.note, "o": $0.octave, "g": $0.gate, "a": $0.accent, "s": $0.slide] }
            return ["len": line.length, "notes": steps]
        }
        let arp = ["mode": mode, "rate": rate, "oct": octaves, "hold": hold ? 1 : 0, "tr": transpose]
        return ["banks": patterns, "bank": bank, "vol": volume, "mute": muted, "gate": gate,
                "patch": Self.patches[patch], "p": p, "arp": arp, "keyTr": keyTranspose]
    }
}

extension Mix {
    init(_ source: [String:Any]) {
        self.init()
        func boolean(_ raw: Any?, _ fallback: Bool) -> Bool {
            guard let n = raw as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return fallback }
            return n.boolValue
        }
        for (i,name) in Self.names.enumerated() {
            let raw = source.object("strips").object(name)
            var s = strips[i]
            s.pan = number(raw["pan"], s.pan)
            for j in s.eq.indices { s.eq[j] = number(raw.item("eq",j), s.eq[j]) }
            s.echo = number(raw["echo"], s.echo)
            s.hall = number(raw["hall"], s.hall)
            s.solo = flag(raw["solo"])
            s.duck = number(raw["duck"], s.duck)
            s.duckTime = number(raw["duckTime"], s.duckTime)
            s.drive = number(raw["drive"], s.drive)
            let key = number(raw["key"], 0, -1...72)
            if MixStrip.keys.contains(where: { Double($0.0) == key }) { s.key = Int(key) }
            if let order = raw["order"] as? [Any], order.count == 4 {
                let ids = order.map { number($0,-1,-1...4) }
                if ids.sorted() == [0,1,2,3] { s.order = ids.map { Int($0) } }
            }
            for j in s.slots.indices {
                guard let p = raw.item("slots",j) as? Object else { continue }
                let box = p.object("pedal")
                // A Squeeze wins, so one added by an older version isn't hidden by the pedal it couldn't see.
                if !flag(p["present"]), let kind = Pedal.Kind.allCases.first(where: { $0.key == box["kind"] as? String }), kind != .none {
                    var pedal = Pedal(kind)
                    pedal.on = boolean(box["on"],true)
                    pedal.follow = boolean(box["tempo"],true)
                    for (k,name) in kind.fields.enumerated() { pedal.knobs[k] = number(box[name],pedal.knobs[k]) }
                    s.pedals[j] = pedal
                }
                s.slots[j] = Squeeze(present: flag(p["present"]), on: boolean(p["on"],true),
                    sustain: number(p["sustain"],0.4), attack: number(p["attack"],4,0...5).rounded(),
                    release: number(p["release"],0.4), mix: number(p["mix"],1), level: number(p["level"],0.5))
            }
            strips[i] = s
        }
        for (i,e) in Self.effects.enumerated() {
            let values = source.object(e.name)
            for (j,(name,d,kind)) in e.settings.enumerated() {
                let raw = values[name]
                switch kind {
                case .toggle: fx[i][j] = boolean(raw,d == 1) ? 1 : 0
                case .amount: fx[i][j] = number(raw,d)
                case .steps(let options): fx[i][j] = number(raw,d,0...Double(options.count-1)).rounded()
                case .ceiling: fx[i][j] = number(raw,d,-12...0)
                }
            }
        }
    }

    var fields: [String:Any] {
        var channels = Object()
        for (i,x) in strips.enumerated() {
            let slots: [Object] = zip(x.slots,x.pedals).map { p,extra in
                // Older versions read "present" as a Squeeze and leave "pedal" alone.
                var box: Object = ["kind": p.present ? "squeeze" : extra.kind.key]
                if !p.present && extra.kind != .none {
                    box["on"] = extra.on
                    box["tempo"] = extra.follow
                    for (k,name) in extra.kind.fields.enumerated() { box[name] = extra.knobs[k] }
                }
                return ["present":p.present,"on":p.on,"sustain":p.sustain,"attack":p.attack,
                 "release":p.release,"mix":p.mix,"level":p.level,"pedal":box]
            }
            channels[Self.names[i]] = ["pan":x.pan,"eq":x.eq,"echo":x.echo,"hall":x.hall,
                "solo":x.solo,"duck":x.duck,"duckTime":x.duckTime,"key":x.key,
                "drive":x.drive,"order":x.order,"slots":slots] as Object
        }
        var root: Object = ["strips":channels]
        for (i,e) in Self.effects.enumerated() {
            var settings = Object()
            for (j,(name,_,kind)) in e.settings.enumerated() {
                if case .toggle = kind { settings[name] = fx[i][j] == 1 }
                else { settings[name] = fx[i][j] }
            }
            root[e.name] = settings
        }
        return root
    }
}
