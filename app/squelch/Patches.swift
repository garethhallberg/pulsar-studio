import Foundation
import Observation

/// A Modular case kept on the shelf. Its file's name identifies it, so two
/// copies of one file are two patches.
struct CasePatch: Identifiable, Equatable {
    let file: String
    var contents: Contents
    var id: String { file }
    var name: String { contents.name }
    var rack: Rack { contents.rack }

    struct Contents: Codable {
        var version = 1
        var name: String
        var rack: Rack
        /// What Sample A and B were playing. The sound stays out, because it can be very large.
        var recordings: [String] = ["", ""]
        var saved = Date()

        /// Nil for anything damaged, or made by a version that knows more than this one.
        static func read(_ data: Data) -> Contents? {
            guard data.count <= PatchLibrary.largest, let found = try? JSONDecoder().decode(Contents.self, from: data),
                  found.version == 1, found.rack.isSound, found.recordings.count == 2,
                  found.recordings.allSatisfy({ $0.count <= 255 }),
                  !found.name.isEmpty, found.name == PatchLibrary.tidy(found.name) else { return nil }
            return found
        }
    }

    static func == (a: CasePatch, b: CasePatch) -> Bool {
        a.file == b.file && a.name == b.name && a.contents.saved == b.contents.saved
    }
}

/// The patches on this Mac, one file each. Damaging one leaves the rest alone.
@Observable @MainActor final class PatchLibrary {
    nonisolated static let largest = 256 * 1024
    nonisolated static let longestName = 32

    private(set) var patches: [CasePatch] = []
    /// Files in the folder that aren't patches this version can read. They are never changed.
    private(set) var unreadable = 0
    let folder: URL

    init(folder: URL = .applicationSupportDirectory.appending(path: "Pulsar Native/Patches")) {
        self.folder = folder
    }

    nonisolated static func tidy(_ name: String) -> String {
        let line = name.components(separatedBy: .newlines).joined(separator: " ")
        return String(line.trimmingCharacters(in: .whitespaces).prefix(longestName)).trimmingCharacters(in: .whitespaces)
    }

    /// Read the shelf. The first time, stock it with patches from the lessons.
    /// Deleting them all leaves the folder, so they don't come back.
    func open() throws {
        let files = FileManager.default
        if !files.fileExists(atPath: folder.path) {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, starter) in CasePatch.Contents.starters.enumerated() {
                var starter = starter
                starter.saved = Date(timeIntervalSinceReferenceDate: Double(i))
                try write(starter, to: UUID().uuidString + ".json")
            }
        }
        var found: [CasePatch] = []
        var refused = 0
        for url in try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])
        where url.pathExtension == "json" {
            let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let size, size <= Self.largest, let data = try? Data(contentsOf: url),
               let contents = CasePatch.Contents.read(data) {
                found.append(CasePatch(file: url.lastPathComponent, contents: contents))
            } else { refused += 1 }
        }
        patches = found.sorted { ($0.contents.saved, $0.file) < ($1.contents.saved, $1.file) }
        unreadable = refused
    }

    func named(_ name: String) -> CasePatch? {
        patches.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Saving under a name already on the shelf replaces that patch in its place.
    @discardableResult func save(_ name: String, rack: Rack, recordings: [String]) throws -> CasePatch {
        let name = Self.tidy(name), old = named(name)
        var contents = CasePatch.Contents(name: name, rack: rack, recordings: recordings.map { String($0.prefix(255)) })
        if let old { contents.saved = old.contents.saved }
        let patch = CasePatch(file: old?.file ?? UUID().uuidString + ".json", contents: contents)
        try write(contents, to: patch.file)
        if let i = patches.firstIndex(where: { $0.id == patch.id }) { patches[i] = patch } else { patches.append(patch) }
        return patch
    }

    func rename(_ patch: CasePatch, to name: String) throws {
        guard let i = patches.firstIndex(where: { $0.id == patch.id }) else { return }
        var contents = patches[i].contents
        contents.name = Self.tidy(name)
        try write(contents, to: patch.file)
        patches[i].contents = contents
    }

    func delete(_ patch: CasePatch) throws {
        try FileManager.default.removeItem(at: folder.appending(path: patch.file))
        patches.removeAll { $0.id == patch.id }
    }

    private func write(_ contents: CasePatch.Contents, to file: String) throws {
        // The shelf refuses what it couldn't read back, so nothing is saved only to vanish.
        let data = try JSONEncoder().encode(contents)
        guard CasePatch.Contents.read(data) != nil else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: folder.appending(path: file), options: .atomic)
    }
}

extension CasePatch.Contents {
    /// The patches the lessons build, ready to load.
    static let starters: [CasePatch.Contents] = {
        func notes(_ line: [Double]) -> [UInt32: Double] {
            Dictionary(uniqueKeysWithValues: line.enumerated().map { (UInt32(100 + $0.offset), $0.element) })
        }
        // C3, G3, C4, G3 with a rest after each.
        let tune = notes([13, 0, 20, 0, 25, 0, 20, 0])

        var four = Rack()
        four.order.append(.sequence)
        four.wires = [.pitch: .sequencePitch, .gate: .sequenceGate, .gain: .envelope, .audio: .saw, .first: .amp]
        four.settings = tune

        var sweep = Rack()
        sweep.wires = [.filter: .saw, .cutoff: .sine, .first: .low]
        sweep.knobs[.cutoff] = 0.25

        var two = sweep
        two.wires[.second] = .saw

        // C2 and G2 in turn, clocked by the Conductor.
        var own = Rack()
        own.order += [.sequence, .clock, .scope]
        own.wires = Rack.follow
        own.wires[.pitch] = .sequencePitch
        own.wires[.gate] = .sequenceGate
        own.wires[.sequenceClock] = .clock1
        own.wires[.scopeIn] = .saw
        own.settings = notes([1, 8, 1, 8, 1, 8, 1, 8])

        return [CasePatch.Contents(name: "Follow the bass", rack: Rack()), CasePatch.Contents(name: "Four notes", rack: four),
                CasePatch.Contents(name: "Filter sweep", rack: sweep), CasePatch.Contents(name: "Two outputs", rack: two),
                CasePatch.Contents(name: "Its own melody", rack: own)]
    }()
}

extension Studio {
    func savePatch(_ name: String) throws -> CasePatch {
        try patches.save(name, rack: rack, recordings: recordings.map { $0?.name ?? "" })
    }

    /// Swap in another case and keep this one, so there is a way back. Output levels and
    /// mutes belong to the mix, so they stay as they are.
    func replaceCase(with patch: Rack) {
        // A take would record every knob and lead in the new case as a move.
        guard !deck.recording else { return }
        lastCase = rack
        var next = patch
        for level in [RackDial.one, .two] { next.knobs[level] = rack.knobs[level] ?? level.initial }
        next.muted = rack.muted
        next.secondMuted = rack.secondMuted
        rack = next
        syncRack()
        changed()
    }

    func putBackCase() {
        if let lastCase { replaceCase(with: lastCase) }
    }

    /// The recordings a patch was saved with that aren't loaded now.
    func missingRecordings(for patch: CasePatch) -> [String] {
        patch.contents.recordings.enumerated().compactMap { slot, name in
            guard !name.isEmpty, recordings[slot]?.name != name else { return nil }
            return name + " in Sample " + letters[slot]
        }
    }
}
