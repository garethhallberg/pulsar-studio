import AppKit
import Observation

extension Performance: Equatable {
    /// A pass always makes a new take, so its identity stands for its moves.
    static func == (a: Performance, b: Performance) -> Bool { a.id == b.id && a.enabled == b.enabled && a.off == b.off }
}

/// The parts of a session that Undo covers. Recordings in Sample A and B stay out,
/// because a few of them would fill the Mac's memory.
struct Edits: Equatable, Sendable {
    var patch: Patch
    var kit: Kit, vectorKit: Kit
    var nova: Nova
    var orbit: Orbit
    var rack: Rack
    var mixer: Mix
    var arrangement: Arrangement
    var take: Performance?
    var master: Double
    var muted: Bool, drumMuted: Bool, vectorMuted: Bool

    /// Without the choices about what to play or look at. Those aren't edits, so changing one
    /// mustn't use up an undo or throw away a redo.
    var work: Edits {
        var plain = self
        plain.patch.bank = 0
        plain.kit.bank = 0
        plain.vectorKit.bank = 0
        plain.nova.bank = 0
        plain.orbit.bank = 0
        plain.rack.bank = nil
        plain.arrangement.mode = .pattern
        plain.arrangement.cue = 0
        plain.take?.enabled = true
        return plain
    }

    // MARK: Names for the menu

    static let sectionName = "Section Name"

    /// What changed, in the words used on the panels.
    static func name(_ a: Edits, _ b: Edits) -> String {
        var names: [String] = []
        func part(_ owner: String, _ changes: [(Bool, String)]) {
            let found = changes.filter { $0.0 }.map { $0.1 }
            if let first = found.first { names.append(owner + " " + (found.count == 1 ? first : "Changes")) }
        }
        func drums(_ owner: String, _ a: Kit, _ b: Kit, _ mute: Bool) {
            part(owner, [(a.banks != b.banks, "Pattern"), (a.settings != b.settings, "Sound"), (a.level != b.level, "Level"), (mute, "Mute")])
        }
        if a.take != b.take { names.append("Take") }
        drums("Pulsar-16", a.kit, b.kit, a.drumMuted != b.drumMuted)
        drums("Vector-9", a.vectorKit, b.vectorKit, a.vectorMuted != b.vectorMuted)
        let turned = Control.allCases.filter { a.patch.values[$0.rawValue] != b.patch.values[$0.rawValue] }
        for shared in turned where shared == .tempo || shared == .swing { names.append(shared.name) }
        var bass = [(a.patch.banks != b.patch.banks, "Pattern"), (a.patch.square != b.patch.square, "Wave"), (a.muted != b.muted, "Mute")]
        for own in turned where own != .tempo && own != .swing { bass.append((true, own.name.capitalized)) }
        part("Squelch-03", bass)
        part("Nova-6", [(a.nova.banks != b.nova.banks, "Pattern"), (a.nova.set != b.nova.set, "Chord Set"),
                        (a.nova.values != b.nova.values || a.nova.patch != b.nova.patch, "Sound"),
                        (a.nova.arp != b.nova.arp || a.nova.direction != b.nova.direction || a.nova.gate != b.nova.gate, "Arpeggio"),
                        (a.nova.volume != b.nova.volume, "Level"), (a.nova.muted != b.nova.muted, "Mute")])
        part("Orbit-1", [(a.orbit.banks != b.orbit.banks, "Pattern"),
                         (a.orbit.values != b.orbit.values || a.orbit.patch != b.orbit.patch, "Sound"),
                         (a.orbit.arpeggio != b.orbit.arpeggio, "Arpeggio"),
                         (a.orbit.volume != b.orbit.volume, "Level"), (a.orbit.muted != b.orbit.muted, "Mute")])
        part("Modular", modular(a.rack, b.rack))
        let channels = ["Pulsar-16", "Vector-9", "Squelch-03", "Nova-6", "Orbit-1", "Modular 1", "Modular 2"]
        for i in channels.indices where a.mixer.strips[i] != b.mixer.strips[i] { names.append(channels[i] + " Channel") }
        for (i, effect) in Mix.effects.enumerated() where a.mixer.fx[i] != b.mixer.fx[i] { names.append(effect.name.capitalized) }
        names += song(a.arrangement, b.arrangement)
        if a.master != b.master { names.append("Master Level") }
        return names.count == 1 ? names[0] : "Changes"
    }

    private static func modular(_ a: Rack, _ b: Rack) -> [(Bool, String)] {
        let turned = Rack.defaults.keys.filter { a.setting($0) != b.setting($0) }
        let levels = [RackDial.one, .two]
        let knobs = RackDial.allCases.contains { !levels.contains($0) && a.knobs[$0] != b.knobs[$0] }
            || turned.contains { !Rack.notes.contains($0) }
        let leads = a.wires != b.wires
        return [(leads, "Leads"), (knobs, "Knob"), (turned.contains { Rack.notes.contains($0) }, "Notes"),
                (levels.contains { a.knobs[$0] != b.knobs[$0] }, "Level"),
                (a.muted != b.muted || a.secondMuted != b.secondMuted, "Mute"),
                // Plugging in a lead can bring its module with it, which isn't worth a second name.
                (!leads && (a.order != b.order || a.columns != b.columns), "Layout")]
    }

    private static func song(_ a: Arrangement, _ b: Arrangement) -> [String] {
        if a.sections.count != b.sections.count { return ["Sections"] }
        if a.sections != b.sections {
            let renamed = zip(a.sections, b.sections).allSatisfy { old, new in
                var same = old
                same.name = new.name
                return same == new
            }
            return [renamed ? sectionName : "Section"]
        }
        return a.order != b.order ? ["Song Order"] : []
    }
}

/// Steps to go back through. `Studio.changed` reports every edit here. One drag of a knob,
/// or one slide along the step keys, is one step.
@Observable @MainActor final class EditHistory {
    struct Step {
        let before: Edits
        var after: Edits
        var name: String
        let gesture: Int
        var at: TimeInterval
    }
    static let limit = 200

    /// Only these are watched, because a turning knob updates its step many times a second.
    private(set) var undoName: String?
    private(set) var redoName: String?
    private(set) var notice: String?

    @ObservationIgnored private var past: [Step] = []
    @ObservationIgnored private var future: [Step] = []
    @ObservationIgnored private var settled: Edits?
    /// Counts presses of the mouse and the keyboard.
    @ObservationIgnored private var gesture = 0
    /// When a letter was last typed, and when a step was last made or undone.
    @ObservationIgnored private(set) var typed: TimeInterval = 0
    @ObservationIgnored private(set) var touched: TimeInterval = 0
    /// Still inside the event that made the last step. One click can call `changed` many times.
    @ObservationIgnored private var open = false
    @ObservationIgnored private var travelling = false
    @ObservationIgnored private var fade: Task<Void, Never>?
    var count: Int { past.count }

    func reset(_ now: Edits) {
        past = []
        future = []
        settled = now
        open = false
        say(nil)
        refresh()
    }

    func press(typing at: TimeInterval? = nil) {
        gesture += 1
        open = false
        if let at { typed = at }
    }

    func note(_ now: Edits, held: Bool, at time: TimeInterval) {
        guard !travelling else { return }
        let was = settled ?? now
        settled = now
        guard was.work != now.work else { return }
        future = []
        touched = time
        let name = Edits.name(was, now)
        if let last = past.last, continues(last, name, held: held, at: time) {
            let i = past.count - 1
            past[i].after = now
            past[i].at = time
            if last.name != name { past[i].name = Edits.name(last.before, now) }
            // A knob turned back to where it started has done nothing.
            if last.before.work == now.work { past.removeLast() }
        } else {
            past.append(Step(before: was, after: now, name: name, gesture: gesture, at: time))
            if past.count > Self.limit { past.removeFirst() }
        }
        if !open {
            open = true
            Task { [weak self] in self?.open = false }
        }
        if notice != nil { say(nil) }
        refresh()
    }

    private func continues(_ last: Step, _ name: String, held: Bool, at time: TimeInterval) -> Bool {
        if open { return true }
        guard last.name == name else { return false }
        if last.gesture == gesture { return held || time - last.at < 1 }
        return name == Edits.sectionName && time - last.at < 1.5
    }

    /// Hands over the step to undo or redo. `apply` changes the studio, which mustn't count as an edit.
    func travel(back: Bool, _ apply: (Step) -> Edits) -> Bool {
        guard let step = back ? past.popLast() : future.popLast() else { return false }
        if back { future.append(step) } else { past.append(step) }
        travelling = true
        settled = apply(step)
        travelling = false
        press()
        touched = ProcessInfo.processInfo.systemUptime
        say((back ? "Undid " : "Redid ") + step.name)
        refresh()
        return true
    }

    /// Saving can renumber the sections in the file. Keep the ones in older steps attached to the right entries.
    func rebase(onto written: [SongPart], now: Edits) {
        func moved(_ edits: Edits) -> Edits {
            var edits = edits
            for i in edits.arrangement.sections.indices {
                guard let old = edits.arrangement.sections[i].sourceIndex else { continue }
                edits.arrangement.sections[i].sourceIndex = written.firstIndex { $0.sourceIndex == old }
            }
            return edits
        }
        func rebased(_ steps: [Step]) -> [Step] {
            steps.map { Step(before: moved($0.before), after: moved($0.after), name: $0.name, gesture: $0.gesture, at: $0.at) }
        }
        past = rebased(past)
        future = rebased(future)
        settled = now
    }

    private func refresh() {
        if undoName != past.last?.name { undoName = past.last?.name }
        if redoName != future.last?.name { redoName = future.last?.name }
    }

    private func say(_ line: String?) {
        fade?.cancel()
        notice = line
        guard line != nil else { return }
        fade = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.notice = nil
        }
    }
}

extension Studio {
    var edits: Edits {
        Edits(patch: patch, kit: kit, vectorKit: vectorKit, nova: nova, orbit: orbit, rack: rack, mixer: mixer,
              arrangement: arrangement, take: deck.take, master: master, muted: muted, drumMuted: drumMuted, vectorMuted: vectorMuted)
    }

    /// Undoing while recording would put the moves it makes in the take.
    @discardableResult func undo() -> Bool {
        !deck.recording && history.travel(back: true) { step in
            restore(from: step.after, to: step.before)
            return edits
        }
    }

    @discardableResult func redo() -> Bool {
        !deck.recording && history.travel(back: false) { step in
            restore(from: step.before, to: step.after)
            return edits
        }
    }

    /// Send only what differs, so the music carries on. Notes come back with their bank selected,
    /// so you can see them. Anything else leaves the banks alone.
    private func restore(from a: Edits, to b: Edits) {
        let was = a.work, next = b.work
        if was.take != next.take {
            if running { transport() }
            var take = b.take
            if let on = deck.take?.enabled { take?.enabled = on }
            deck.restore(take)
            changed()
        }
        if was.arrangement != next.arrangement { restoreSong(b.arrangement) }
        if was.patch != next.patch {
            var target = b.patch
            if a.patch.banks == b.patch.banks { target.bank = bank }
            restoreSquelch(target)
        }
        if muted != b.muted && a.muted != b.muted { mute() }
        if was.kit != next.kit { restoreDrums(b.kit, keepBank: a.kit.banks == b.kit.banks, machine: .pulsar) }
        if was.vectorKit != next.vectorKit { restoreDrums(b.vectorKit, keepBank: a.vectorKit.banks == b.vectorKit.banks, machine: .vector) }
        if drumMuted != b.drumMuted && a.drumMuted != b.drumMuted { muteDrums() }
        if vectorMuted != b.vectorMuted && a.vectorMuted != b.vectorMuted { muteDrums(machine: .vector) }
        if was.nova != next.nova {
            let bank = a.nova.banks == b.nova.banks ? nova.bank : b.nova.bank
            var target = b.nova
            target.bank = bank
            restoreNova(target)
        }
        if was.orbit != next.orbit {
            let bank = a.orbit.banks == b.orbit.banks ? orbit.bank : b.orbit.bank
            var target = b.orbit
            target.bank = bank
            restoreOrbit(target)
        }
        if was.rack != next.rack {
            var target = b.rack
            if Rack.notes.allSatisfy({ a.rack.setting($0) == b.rack.setting($0) }) { target.bank = rack.bank }
            restoreRack(target)
        }
        if was.mixer != next.mixer { restoreMixer(b.mixer) }
        if was.master != next.master { setMaster(b.master) }
    }

    private func restoreSong(_ target: Arrangement) {
        let count = arrangement.sections.count
        arrange { song in
            song.sections = target.sections
            song.order = target.order
            if target.sections.count != count { song.cue = target.cue }
            song.cue = min(song.cue, max(0, song.sections.count - 1))
            if song.sections.isEmpty { song.mode = .pattern }
        }
        // Removing a section sends the cue again. Putting one back has to as well.
        if arrangement.sections.count > count && arrangement.mode == .live { syncMode() }
    }

    /// ⌘Z in a text box undoes typing that isn't part of the song, such as a name for a patch.
    func undoCommand(back: Bool) {
        if history.typed > history.touched, let editor = NSApp.keyWindow?.firstResponder as? NSTextView,
           let typing = editor.undoManager, back ? typing.canUndo : typing.canRedo {
            if back { typing.undo() } else { typing.redo() }
        } else if !(back ? undo() : redo()) { NSSound.beep() }
    }
}
