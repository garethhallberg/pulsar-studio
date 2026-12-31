import SwiftUI

// Every window shares this coordinator. Keep independently edited instrument
// values observable separately so moving one knob doesn't redraw the whole rack.
@Observable @MainActor final class Studio {
    let audioExport = AudioExport()
    let deck = TakeDeck()
    let playback = Playback()
    let files = StudioFiles()
    let history = EditHistory()
    let follow = Follower()
    let squelch = SquelchEditor()
    private let testRate: UInt32
    var offline: Bool { testRate != 0 }
    private(set) var error: String?
    private(set) var sampleRate: UInt32 = 0
    private(set) var master: Double = 0.75
    var arrangement = Arrangement()
    var recordings = [Recording?](repeating: nil, count: 2)
    var mixer = Mix()
    var rack = Rack()
    var patches = PatchLibrary()
    /// The case that loading a patch replaced. Kept until you quit or open another song.
    var lastCase: Rack?
    var orbit = Orbit()
    let orbitEditor = OrbitEditor()
    var nova = Nova()
    let novaEditor = NovaEditor()
    var vectorKit = Kit.vector
    var vectorMuted = false
    var vectorClipboard: Rhythm?
    var kit = Kit()
    var drumMuted = false
    var drumClipboard: Rhythm?

    init(testRate: UInt32 = 0) {
        self.testRate = testRate
        if !offline { install(SongState.local(from: .standard)) }
        history.reset(edits)
        playback.onFrame = { [weak self] in self?.follow.tick() }
    }

    // Connect once, after SwiftUI has established the app's model identity.
    func connect() {
        guard sampleRate == 0 else { return }
        guard studio_open(testRate) else { error = "Audio unavailable"; return }
        sampleRate = studio_rate()
        error = nil
        if !offline && files.document == nil {
            for slot in recordings.indices {
                if let data = try? Data(contentsOf: Recording.location(slot)),
                   let sample = try? PropertyListDecoder().decode(Recording.self, from: data) {
                    recordings[slot] = sample
                }
            }
        }
        syncSession()
    }

    var snapshot: SongState {
        var state = SongState()
        state.take = deck.take
        state.arrangement = arrangement
        state.patch = patch
        state.orbit = orbit
        state.mixer = mixer
        state.nova = nova
        state.vectorKit = vectorKit
        state.vectorMuted = vectorMuted
        state.kit = kit
        state.rack = rack
        state.master = master
        state.muted = muted
        state.drumMuted = drumMuted
        state.recordings = recordings
        return state
    }

    func loadSession(_ state: SongState, document file: SongFile?, url: URL?) {
        if running { transport() }
        files.cancelSave()
        if files.document == nil && file != nil {
            save()
            files.localSession = snapshot
        }
        releaseOrbit()
        releaseNova()
        files.beginSession(document: file, url: url)
        install(state)
        lastCase = nil
        if sampleRate != 0 { syncSession() }
    }

    private func install(_ state: SongState) {
        playback.cuedEntry = nil
        deck.load(state.take)
        squelch.restore(state.patch, muted: state.muted)
        arrangement = state.arrangement
        orbit = state.orbit
        orbitEditor.step = 0
        mixer = state.mixer
        nova = state.nova
        novaEditor.step = 0
        vectorKit = state.vectorKit
        vectorMuted = state.vectorMuted
        kit = state.kit
        rack = state.rack
        master = state.master
        drumMuted = state.drumMuted
        recordings = state.recordings
        history.reset(edits)
    }

    // Reuse the entire live sync, including sample uploads. No suspension or
    // main-loop callbacks may occur while the bridge is capturing these calls.
    static func stageExport(_ state: SongState, rate: UInt32) -> Bool {
        let copy = Studio(testRate: rate)
        copy.install(state)
        guard wav_begin() else { return false }
        copy.syncSession()
        let ready = state.take?.sounding?.starting(in: state.arrangement).play(exporting: true) ?? true
        return wav_finish(copy.error == nil && ready)
    }

    func syncSession(samples: Bool = true) {
        send(studio_mode(0))
        syncSquelch()
        send(studio_control(13, master))
        syncDrums(.pulsar)
        syncDrums(.vector)
        syncNova()
        syncOrbit()
        syncRack()
        syncMix()
        syncArrangement()
        syncMode()
        guard samples else { return }
        for slot in recordings.indices {
            send(recordings[slot]?.upload(slot) ?? rack_sample(UInt32(slot), nil, 0))
        }
    }

    func setMaster(_ v: Double) {
        guard v.isFinite else { return }
        master = min(1, max(0, v))
        send(studio_control(13, master))
        changed()
    }

    func shutdown() {
        if running { transport() }
        releaseOrbit()
        releaseNova()
        playback.reset(running: false, offline: offline)
        save()
        studio_close()
        sampleRate = 0
    }

    func send(_ ok: Bool) {
        if !ok && error == nil { error = "Audio queue unavailable" }
    }

    func retry() {
        shutdown()
        connect()
    }
}
