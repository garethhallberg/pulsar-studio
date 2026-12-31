import AppKit

extension SongState {
    static func local(from defaults: UserDefaults) -> SongState {
        var state = SongState()
        if let data = defaults.data(forKey: "take.v1"), let raw = try? JSONSerialization.jsonObject(with: data) {
            state.take = Performance(raw)
        }
        state.rack = Rack.restore(defaults.data(forKey: "rack.v1"))
        state.orbit = Orbit.restore(defaults.data(forKey: "orbit1.v1"))
        state.mixer = Mix.restore(defaults.data(forKey: "mix.v1"))
        state.muted = defaults.bool(forKey: "squelch.muted")
        state.drumMuted = defaults.bool(forKey: "pulsar16.muted")
        state.nova = Nova.restore(defaults.data(forKey: "nova6.v1"))
        state.vectorKit = Kit.restore(defaults.data(forKey: "vector9.v1"), fallback: .vector)
        state.vectorMuted = defaults.bool(forKey: "vector9.muted")
        state.kit = Kit.restore(defaults.data(forKey: "pulsar16.v1"))
        state.patch = Patch.restore(defaults.data(forKey: "squelch.patch.v1"))
        if let data = defaults.data(forKey: "arrangement.v1"),
           let saved = try? Arrangement(localData: data) { state.arrangement = saved }
        if let v = defaults.object(forKey: "master") as? Double, (0...1).contains(v) {
            state.master = v
        }
        return state
    }

    func saveLocal(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(rack) { defaults.set(data, forKey: "rack.v1") }
        if let data = arrangement.localData { defaults.set(data, forKey: "arrangement.v1") }
        if let take {
            defaults.set(try? JSONSerialization.data(withJSONObject: take.fields), forKey: "take.v1")
        } else { defaults.removeObject(forKey: "take.v1") }
        defaults.set(mixer.data, forKey: "mix.v1")
        defaults.set(muted, forKey: "squelch.muted")
        defaults.set(drumMuted, forKey: "pulsar16.muted")
        defaults.set(master, forKey: "master")
        defaults.set(orbit.data, forKey: "orbit1.v1")
        defaults.set(nova.data, forKey: "nova6.v1")
        if let data = try? JSONEncoder().encode(vectorKit) { defaults.set(data, forKey: "vector9.v1") }
        defaults.set(vectorMuted, forKey: "vector9.muted")
        if let data = try? JSONEncoder().encode(kit) { defaults.set(data, forKey: "pulsar16.v1") }
        if let data = try? JSONEncoder().encode(patch) { defaults.set(data, forKey: "squelch.patch.v1") }
    }
}

extension Studio {
    func save() {
        guard !offline, files.document == nil else { return }
        snapshot.saveLocal(to: .standard)
    }

    func changed() {
        history.note(edits, held: NSEvent.pressedMouseButtons != 0, at: ProcessInfo.processInfo.systemUptime)
        files.revision &+= 1
        guard !offline else { return }
        if files.document != nil {
            files.dirty = true
            files.scheduleRecovery { [weak self] in self?.snapshot }
        } else {
            files.scheduleSave { [weak self] in self?.save() }
        }
    }
}
