import AppKit
import Observation
import UniformTypeIdentifiers

struct ExportOptions: Sendable {
    enum Source: Sendable { case song, patterns, bars, take }
    var source = Source.patterns
    var bars = 1
    var rate: UInt32 = 48000
    var bits: UInt16 = 24
    var tail = true
    var target = 0.0

    func mode(_ arrangement: Arrangement) -> PlayMode {
        switch source {
        case .song: .song
        case .patterns: .pattern
        case .bars, .take: arrangement.mode
        }
    }

    func length(_ arrangement: Arrangement) -> Int {
        source == .song ? arrangement.bars : bars
    }

    // The order can be checked before rendering. A take may change the
    // tempo at any step, so the renderer enforces its own time limit.
    func exceedsHour(_ state: SongState) -> Bool {
        guard source == .song else { return false }
        var tempo = state.patch.values[Control.tempo.rawValue]
        var seconds = 0.0
        for index in state.arrangement.order {
            let section = state.arrangement.sections[index]
            if section.tempo > 0 { tempo = section.tempo }
            seconds += Double(section.bars) * 240 / tempo
        }
        return seconds > 3600
    }

    func available(_ arrangement: Arrangement) -> Bool {
        if source == .take { return true }
        return switch mode(arrangement) {
        case .pattern: true
        case .song: arrangement.bars > 0
        case .live: arrangement.sections.indices.contains(arrangement.cue)
        }
    }
}

enum ExportOutcome: Sendable {
    case complete(URL, WavSummary)
    case cancelled
    case failed(String)
}

@Observable @MainActor final class AudioExport {
    private(set) var worker: Task<Void, Never>?
    private(set) var outcome: ExportOutcome?
    private(set) var cancelling = false
    var busy: Bool { worker != nil }

    func chooseFile(_ studio: Studio, options: ExportOptions) {
        guard !busy, !studio.deck.recording else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.wav]
        panel.canCreateDirectories = true
        panel.prompt = "Export"
        let name = studio.files.document?.name ?? "Pulsar Mix"
        panel.nameFieldStringValue = name.replacingOccurrences(of: "/", with: "-") + ".wav"
        let state = studio.snapshot
        guard panel.runModal() == .OK, let url = panel.url else { return }
        start(state, options: options, url: url)
    }

    func start(_ snapshot: SongState, options: ExportOptions, url: URL) {
        guard !busy else { return }
        let count = options.source == .take ? (snapshot.take?.bars ?? 0) : options.length(snapshot.arrangement)
        guard options.available(snapshot.arrangement), (1...4096).contains(count),
              url.isFileURL, url.pathExtension.lowercased() == "wav" else {
            outcome = .failed("Choose a playable range and a WAV file.")
            return
        }
        guard !options.exceedsHour(snapshot) else {
            outcome = .failed("The song exceeds one hour. Choose fewer bars in Current mode.")
            return
        }
        var state = snapshot
        if options.source != .take { state.take = nil }
        state.arrangement.mode = options.mode(state.arrangement)
        guard Studio.stageExport(state, rate: options.rate) else {
            outcome = .failed("Couldn’t prepare the mix for export.")
            return
        }
        outcome = nil
        cancelling = false
        let render = Task.detached(priority: .userInitiated) { () -> ExportOutcome in
            var summary = WavSummary()
            let result = url.path.withCString {
                wav_render($0, options.rate, options.bits, UInt32(count), options.tail, options.target, &summary)
            }
            switch result {
            case WavComplete: return .complete(url, summary)
            case WavCancelled: return .cancelled
            case WavTooLong: return .failed("The mix exceeds one hour. Choose fewer bars.")
            case WavWriteFailed: return .failed("Couldn’t write the WAV. Check free space and folder permissions.")
            default: return .failed("Check the export settings and filename.")
            }
        }
        worker = Task {
            outcome = await render.value
            cancelling = false
            worker = nil
        }
    }

    func cancel() {
        guard busy else { return }
        cancelling = true
        wav_cancel()
    }
}
