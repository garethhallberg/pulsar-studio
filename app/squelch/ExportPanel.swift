import SwiftUI

/// The mastering recorder: what to export and how long, then the format, then the big key.
struct ExportPanel: View {
    @Environment(Studio.self) private var studio
    @State private var options = ExportOptions()
    /// The loudness on the dial, kept while As Mixed is chosen.
    @State private var loudness = -14.0
    private let bay: CGFloat = 240
    private var job: AudioExport { studio.audioExport }
    private var arrangement: Arrangement { studio.arrangement }

    private var detail: String {
        if options.source == .take {
            guard let take = studio.deck.take else { return "Record a take in Studio first." }
            return "Recorded mix · \(take.events.count) moves · \(take.bars) bars"
        }
        switch options.mode(arrangement) {
        case .song:
            guard arrangement.bars > 0 else { return "Add a section to the Song order first (⌘8)." }
            return options.source == .song ? "Once through the order · \(arrangement.bars) bars" :
                "Song · repeats from the start"
        case .live:
            guard options.available(arrangement) else { return "Choose a Live cue in Song first (⌘8)." }
            return "Live · repeating " + arrangement.sections[arrangement.cue].name
        case .pattern: return "Pattern · selected panel banks"
        }
    }

    /// A song or a take sets its own length. The other two play as many bars as you ask for.
    private var free: Bool { options.source == .patterns || options.source == .bars }
    private var bars: Int { options.source == .take ? studio.deck.take?.bars ?? 0 : options.length(arrangement) }
    private var ready: Bool {
        options.available(arrangement) && !studio.deck.recording && (options.source != .take || studio.deck.take != nil)
    }

    private func choice<T: Equatable>(_ title: String, _ value: T, _ binding: Binding<T>) -> some View {
        deckKey(title, lit: binding.wrappedValue == value) { binding.wrappedValue = value }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            NamePlate(name: "EXPORT", top: tone(0x4A4D52), bottom: tone(0x1D1E21))
                .frame(width: 180, alignment: .leading).place(38, 28, 180, 44)
            Engraved("STEREO WAV").position(x: 418, y: 50)
            Group {
                source
                length
                format
            }.disabled(job.busy)
            glass
            actions
        }
        .frame(width: 520, height: 700)
        .preferredColorScheme(.dark)
        .onChange(of: studio.deck.recording) { _, recording in
            if !recording && studio.deck.take?.enabled == true && !job.busy { options.source = .take }
        }
        .onChange(of: studio.deck.take?.enabled) { _, enabled in
            if !job.busy {
                if enabled == true { options.source = .take }
                else if options.source == .take { options.source = .bars }
            }
        }
        .onAppear {
            if !job.busy {
                if studio.deck.take?.enabled == true { options.source = .take; return }
                switch arrangement.mode {
                case .song: options.source = .song
                case .live: options.source = .bars
                case .pattern: options.source = .patterns
                }
            }
        }
    }

    // MARK: Aluminium

    private var source: some View {
        HStack(spacing: 8) {
            choice("WHOLE SONG", .song, $options.source)
            choice("PATTERNS", .patterns, $options.source)
            choice("CURRENT MODE", .bars, $options.source)
            choice("TAKE", .take, $options.source).disabled(studio.deck.take == nil).frame(width: 74)
        }.place(30, 90, 460, 38)
    }

    @ViewBuilder private var length: some View {
        Group {
            step("÷2", "Halve the bars", bars / 2).place(108, 154, 44, 34)
            step("−", "One fewer bar", bars - 1).place(160, 154, 40, 34)
            step("+", "One more bar", bars + 1).place(320, 154, 40, 34)
            step("×2", "Double the bars", bars * 2).place(368, 154, 44, 34)
        }.disabled(!free)
        DrumCounter(text: String(format: "%03d", bars)).fixedSize().position(x: 260, y: 172)
            .accessibilityElement(children: .ignore).accessibilityLabel("Bars").accessibilityValue(String(bars))
        Engraved("BARS").position(x: 260, y: 214).accessibilityHidden(true)
    }

    private func step(_ title: String, _ help: String, _ next: Int) -> some View {
        deckKey(title, size: 15) { options.bars = next }.disabled(!(1...512).contains(next))
            .help(help).accessibilityLabel(help)
    }

    // MARK: The bay

    private var glass: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(detail).font(mono(14)).foregroundStyle(Metal.glassText).lineLimit(1).minimumScaleFactor(0.7)
            Rectangle().fill(Metal.lamp.opacity(0.2)).frame(height: 1)
            status.font(mono(12)).foregroundStyle(tone(0xC9A878))
            Spacer(minLength: 0)
        }
        .padding(16).frame(width: 460, height: 122, alignment: .topLeading).modifier(SmokedGlass()).place(30, 264, 460, 122)
    }

    @ViewBuilder private var format: some View {
        row("SAMPLE RATE", 410) {
            choice("44.1 kHz", 44100, $options.rate)
            choice("48 kHz", 48000, $options.rate)
        }
        row("BIT DEPTH", 456) {
            choice("16-BIT + DITHER", 16, $options.bits)
            choice("24-BIT", 24, $options.bits)
        }
        row("LOUDNESS", 502) {
            choice("AS MIXED", 0, $options.target)
            HStack(spacing: 6) {
                deckKey("−", size: 16) { aim(loudness - 1) }.frame(width: 30)
                    .disabled(loudness <= -30).accessibilityLabel("Quieter")
                deckKey("−\(Int(-loudness)) LUFS", lit: options.target != 0) { aim(loudness) }
                deckKey("+", size: 16) { aim(loudness + 1) }.frame(width: 30)
                    .disabled(loudness >= -5).accessibilityLabel("Louder")
            }
        }
        Text(options.target == 0 ? "Keeps your mixer and Wall settings." : "Up to four passes through Wall at −1 dBTP.")
            .font(mono(11)).foregroundStyle(Metal.dimText).place(174, 542, 316, 16)
        row("EFFECTS TAIL", 568) {
            choice("OFF", false, $options.tail)
            choice("UP TO 10 S", true, $options.tail)
        }
    }

    private func aim(_ level: Double) {
        loudness = level
        options.target = level
    }

    private func row<Keys: View>(_ title: String, _ y: CGFloat, @ViewBuilder keys: () -> Keys) -> some View {
        HStack(spacing: 8) {
            Text(title).font(mono(12)).tracking(1.5).foregroundStyle(Metal.dimText).lineLimit(1)
                .frame(width: 136, alignment: .leading)
            HStack(spacing: 8) { keys() }
        }.place(30, y, 460, 32)
    }

    @ViewBuilder private var actions: some View {
        if job.busy {
            Button(job.cancelling ? "CANCELLING…" : "CANCEL EXPORT") { job.cancel() }
                .buttonStyle(SilverKey(alarm: true)).disabled(job.cancelling).place(30, 628, 296, 44)
        } else {
            Button("EXPORT WAV…") { job.chooseFile(studio, options: options) }
                .buttonStyle(SilverKey(amber: true)).disabled(!ready).place(30, 628, 296, 44)
        }
        Button("SHOW IN FINDER") { if let finished { NSWorkspace.shared.activateFileViewerSelecting([finished]) } }
            .buttonStyle(SilverKey()).disabled(finished == nil).place(338, 628, 152, 44)
    }

    /// The file from the last export, once it is safely on disk.
    private var finished: URL? {
        if !job.busy, case .complete(let url, _) = job.outcome { url } else { nil }
    }

    @ViewBuilder private var status: some View {
        if job.busy {
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                let progress = wav_progress()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Exporting · \(Int(progress * 100))%")
                    HStack(spacing: 4) {
                        ForEach(0..<24) { i in
                            RoundedRectangle(cornerRadius: 2).fill(Metal.lamp.opacity(Double(i) < progress * 24 ? 1 : 0.14)).frame(height: 14)
                        }
                    }.accessibilityHidden(true)
                }
            }
        } else if studio.deck.recording {
            Text("Press Stop to finish recording before exporting the take.").lineLimit(2)
        } else {
            switch job.outcome {
            case .complete(let url, let report):
                VStack(alignment: .leading, spacing: 5) {
                    Text(url.lastPathComponent).foregroundStyle(Metal.lamp).lineLimit(1).truncationMode(.middle)
                    Text(String(format: "%.2f s total · %.2f s tail", report.seconds, report.tail))
                    Text(report.peak <= -199 ? "Silent mix. Check levels and mutes." :
                         String(format: "%.1f dBFS · %.1f dBTP · ", report.peak, report.true_peak)
                         + (report.lufs <= -199 ? "Below gate" : String(format: "%.1f LUFS", report.lufs)))
                        .foregroundStyle(report.peak > 0 || report.peak <= -199 ? Metal.hot : tone(0xC9A878))
                }
            case .cancelled: Text("Export cancelled. No file was replaced.")
            case .failed(let reason): Text(reason).foregroundStyle(Metal.hot).lineLimit(3)
            case nil:
                Text("Starts on the first downbeat. You can keep playing and editing while the file is made.").lineLimit(3)
            }
        }
    }
}
