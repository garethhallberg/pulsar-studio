import SwiftUI

struct ExportPanel: View {
    @Environment(Studio.self) private var studio
    @State private var options = ExportOptions()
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

    private func choice<T: Equatable>(_ title: String, _ value: T, _ binding: Binding<T>) -> some View {
        key(title, active: binding.wrappedValue == value, tint: silver) { binding.wrappedValue = value }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("STEREO WAV", systemImage: "waveform").font(.system(size: 21, weight: .black))
                Spacer()
                Text("PULSAR").font(mono(13)).tracking(2).foregroundStyle(amber)
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 5) {
                    choice("Whole song", .song, $options.source)
                    choice("Patterns", .patterns, $options.source)
                    choice("Current mode", .bars, $options.source)
                    if studio.deck.take != nil { choice("Take", .take, $options.source) }
                }
                HStack {
                    Text(detail).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                    if options.source != .song && options.source != .take {
                        key("−", height: 28) { options.bars -= 1 }
                            .frame(width: 28).disabled(options.bars <= 1).accessibilityLabel("One fewer bar")
                        Menu(options.bars == 1 ? "1 bar" : "\(options.bars) bars") {
                            ForEach([1, 2, 4, 8, 16, 32, 64, 128, 256, 512], id: \.self) { n in
                                Button(n == 1 ? "1 bar" : "\(n) bars") { options.bars = n }
                            }
                        }.frame(width: 92).accessibilityLabel("Bar count")
                        key("+", height: 28) { options.bars += 1 }
                            .frame(width: 28).disabled(options.bars >= 512).accessibilityLabel("One more bar")
                    }
                }.frame(height: 36).foregroundStyle(silver)
                Divider()
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 12) {
                    GridRow {
                        Text("Sample rate")
                        HStack(spacing: 5) {
                            choice("44.1 kHz", 44100, $options.rate)
                            choice("48 kHz", 48000, $options.rate)
                        }
                    }
                    GridRow {
                        Text("Bit depth")
                        HStack(spacing: 5) {
                            choice("16-bit · dither", 16, $options.bits)
                            choice("24-bit", 24, $options.bits)
                        }
                    }
                    GridRow {
                        Text("Loudness")
                        Picker("Loudness", selection: $options.target) {
                            Text("As mixed").tag(0.0)
                            ForEach((-30 ... -5).reversed(), id: \.self) { db in
                                Text("\(db) LUFS").tag(Double(db))
                            }
                        }
                    }
                }.labelsHidden()
                Text(options.target == 0 ? "Keeps your mixer and Wall settings." :
                     "Up to four passes through Wall at −1 dBTP.")
                    .foregroundStyle(silver).font(.callout)
                Toggle("Include the effects tail (up to 10 seconds)", isOn: $options.tail)
            }.disabled(job.busy)
            status.padding(12).frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
                .background(ink, in: RoundedRectangle(cornerRadius: 7))
            if job.busy {
                key(job.cancelling ? "CANCELLING…" : "CANCEL EXPORT", active: true, tint: coral, height: 38) {
                    job.cancel()
                }.disabled(job.cancelling)
            } else {
                key("EXPORT WAV…", active: true, height: 38) {
                    job.chooseFile(studio, options: options)
                }.disabled(!options.available(arrangement) || studio.deck.recording ||
                           (options.source == .take && studio.deck.take == nil))
            }
        }
        .padding(22).frame(width: 462).background(chassis.gradient).foregroundStyle(cream)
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

    @ViewBuilder private var status: some View {
        if job.busy {
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                let progress = wav_progress()
                VStack(alignment: .leading) {
                    Text("Exporting · \(Int(progress * 100))%").font(mono(13))
                    ProgressView(value: progress).tint(amber)
                }
            }
        } else if studio.deck.recording {
            Text("Press Stop to finish recording before exporting the take.").foregroundStyle(silver)
        } else {
            switch job.outcome {
            case .complete(let url, let report):
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    }
                    Text(String(format: "%.2f s total · %.2f s tail", report.seconds, report.tail))
                    Text(report.peak <= -199 ? "Silent mix — check levels and mutes." :
                         String(format: "%.1f dBFS · %.1f dBTP · ", report.peak, report.true_peak)
                         + (report.lufs <= -199 ? "Below gate" : String(format: "%.1f LUFS", report.lufs)))
                        .foregroundStyle(report.peak > 0 || report.peak <= -199 ? coral : silver)
                }.font(mono(12))
            case .cancelled: Text("Export cancelled. No file was replaced.")
            case .failed(let reason): Text(reason).foregroundStyle(coral)
            case nil:
                Text("Exports from the first downbeat. You can keep playing and editing while the file is made.")
                    .foregroundStyle(silver)
            }
        }
    }
}
