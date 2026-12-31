import SwiftUI

// The Rust clock drives the display even when no instrument window is open.
@Observable @MainActor final class Playback {
    var cuedEntry: Int?
    private(set) var running = false
    /// The engine packs all of this into one number that changes on every step. Each part is
    /// kept separately, so a view showing the tempo isn't redrawn by the steps.
    private(set) var globalStep = -1
    private var banks = -1
    private var part = 0
    private(set) var tempo: Int?
    @ObservationIgnored private(set) var position: Int64 = -1
    @ObservationIgnored private var stepBase = 0
    @ObservationIgnored private var monitor: Task<Void, Never>?
    /// Called about 30 times a second while playing.
    @ObservationIgnored var onFrame: (() -> Void)?

    func reset(running: Bool, offline: Bool) {
        monitor?.cancel()
        monitor = nil
        self.running = running
        position = -1
        stepBase = 0
        unpack()
        guard running && !offline else { return }
        monitor = Task { [weak self] in
            var even = false
            while !Task.isCancelled {
                self?.poll()
                even.toggle()
                if even { self?.onFrame?() }
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
        }
    }

    func poll() {
        guard running else { return }
        let next = studio_position()
        update(next)
    }

    func update(_ next: Int64) {
        // Unwrap the 18-bit display counter during long sessions.
        if next >= 0 && position >= 0 && (position >> 45) - (next >> 45) > 131072 {
            stepBase += 1 << 18
        }
        guard next != position else { return }
        position = next
        unpack()
    }

    private func unpack() {
        func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Playback, T>, _ value: T) {
            if self[keyPath: path] != value { self[keyPath: path] = value }
        }
        let playing = position >= 0
        set(\.globalStep, playing ? stepBase + Int(position >> 45) : -1)
        set(\.banks, playing ? Int(position & 0xfffff) : -1)
        set(\.part, playing ? Int(position >> 20) & 0x1ffff : 0)
        set(\.tempo, playing ? Int(position >> 37) & 255 : nil)
    }

    // The bridge packs six base-nine digits, with 8 for a silent part.
    func playingBank(_ divisor: Int) -> Int {
        guard running && banks >= 0 else { return -1 }
        let bank = banks / divisor % 9
        return bank == 8 ? 15 : bank
    }
    var hasPart: Bool { part & (1 << 16) != 0 }
    var orderIndex: Int { hasPart ? part >> 10 & 63 : 0 }
    var sectionIndex: Int { hasPart ? part >> 6 & 15 : -1 }
    var barIndex: Int { hasPart ? part & 63 : 0 }
}

extension Studio {
    var running: Bool { playback.running }
    var globalStep: Int { playback.globalStep }
    var hasPart: Bool { playback.hasPart }
    var orderIndex: Int { playback.cuedEntry ?? playback.orderIndex }
    var sectionIndex: Int { playback.sectionIndex }
    var barIndex: Int { playback.barIndex }
    /// The section sounding now, or the one Start would play.
    var currentSection: Int? {
        guard arrangement.mode != .pattern else { return nil }
        if running { return hasPart ? sectionIndex : nil }
        if arrangement.mode == .live { return arrangement.cue }
        return arrangement.order.indices.contains(orderIndex) ? arrangement.order[orderIndex] : nil
    }
    var activeTake: Performance? { deck.take.flatMap { $0.enabled ? $0.sounding : nil } }
    var tempoMap: TempoMap { TempoMap(arrangement, tempo: value(.tempo), take: activeTake) }
    var currentBPM: Int {
        if let entry = playback.cuedEntry, arrangement.order.indices.contains(entry) {
            return Int(arrangement.downbeat(at: entry, tempo: value(.tempo), take: activeTake).bpm.rounded())
        }
        return playback.tempo ?? Int(value(.tempo))
    }
    var playingDrums: Int { playback.playingBank(1) }
    var playingVector: Int { playback.playingBank(9) }
    var sounding: Int { playback.playingBank(81) }
    var playingNova: Int { playback.playingBank(729) }
    var playingRack: Int { playback.playingBank(6561) }
    var playingOrbit: Int { playback.playingBank(59049) }
    var drumHead: Int { playingDrums == kit.bank ? globalStep % kit.current.length : -1 }

    func poll() {
        playback.poll()
        follow.tick()
    }

    func seekSong(to entry: Int) {
        guard arrangement.mode == .song, arrangement.order.indices.contains(entry),
              !deck.recording else { return }
        if !running {
            playback.cuedEntry = entry
            return
        }
        releaseOrbit(stopping: true)
        releaseNova()
        startSong(at: entry)
    }

    private func startSong(at entry: Int) {
        let take = activeTake
        let plan = arrangement.startPlan(at: entry, tempo: value(.tempo), take: take)
        guard plan.play(exporting: false, entry: Int32(entry)) else { send(false); return }
        if take != nil { startFollowing(plan) } else { follow.stop() }
        deck.playing = take != nil
        playback.cuedEntry = nil
        playback.reset(running: true, offline: offline)
    }

    func transport() {
        if running { releaseOrbit(stopping: true) }
        else { orbitKey("preview", note: nil) }
        releaseNova()
        if !running {
            deck.notice = nil
            if let entry = playback.cuedEntry, arrangement.mode == .song,
               arrangement.order.indices.contains(entry) {
                startSong(at: entry)
                return
            }
            if let take = activeTake {
                let opening = take.starting(in: arrangement)
                guard opening.play(exporting: false) else { send(false); return }
                startFollowing(opening)
                deck.playing = true
                playback.reset(running: true, offline: offline)
                return
            }
            send(studio_control(0, value(.tempo)))
            syncMode()
        }
        let end = deck.recording ? take_position() : 0
        guard studio_play(!running) else { send(false); return }
        playback.reset(running: !running, offline: offline)
        if !running {
            follow.stop()
            if deck.finish(end: end) { changed() }
            if deck.playing {
                deck.playing = false
                syncSession(samples: false)
            }
        }
    }
}
