import SwiftUI

/// Vector-9 in blue enamel: twelve strike buttons, a neon board and sixteen step keys.
struct VectorPanel: View {
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var clearing = false
    private let machine = DrumMachine.vector
    private static let fresh = Kit.vector
    // Hats and toms fit a button's width when shortened.
    private static let tapes = ["BASS DRUM", "SNARE", "LOW TOM", "MID TOM", "HIGH TOM", "RIMSHOT",
                                "CLAP", "CL HAT", "OPEN HAT", "CRASH", "RIDE", "ACCENT"]
    private static let tilts = [0, 0.7, -0.6, 0, 0.5, -0.5, 0.5, 0, -0.6, 0.4, 0, 0.6]

    private var kit: Kit { studio.vectorKit }
    private var line: Rhythm { kit.current }
    private var playhead: Int { studio.playingVector == kit.bank ? studio.globalStep % line.length : -1 }
    private func voice(_ row: Int) -> Voice { studio.shownVoice(row, .vector) }

    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }
    private func semitones(_ v: Double) -> String { String(format: "%+d st", Int(((v * 2 - 1) * 7).rounded())) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            EnamelCase(top: tone(0x3F6F92), bottom: tone(0x1F425E))
            EnamelTitle(name: "VECTOR-9", subtitle: "HYBRID RHYTHM UNIT")
                .frame(width: 420, alignment: .leading).place(70, 24, 420, 76)
            ForEach(0..<12) { row in strike(row) }
            traceWindow.place(622, 38, 398, 132)
            voiceDials
            board
            LabelTape(Self.tapes[selected], colours: Bake.orangeTape, size: 13)
                .frame(width: 104, alignment: .leading).place(62, 630, 104, 28)
            steps
            strip.place(62, 704, 968, 78)
            rightColumn
        }
        .frame(width: Desk.vector.canvas.width, height: Desk.vector.canvas.height)
        .preferredColorScheme(.dark)
        .confirmationDialog("Clear Vector-9 bank " + letters[kit.bank] + "?", isPresented: $clearing) {
            Button("Clear pattern", role: .destructive) { studio.replaceDrums(Rhythm(), machine: .vector) }
        }
    }

    // MARK: Voices

    private func strike(_ row: Int) -> some View {
        let chosen = row == selected
        let sounding = playhead >= 0 && line.on(row, playhead)
        let x = 108 + CGFloat(row % 6) * 88, y = 156 + CGFloat(row / 6) * 110
        let tape = chosen ? Bake.orangeTape : row == 11 ? Bake.redTape : Bake.blackTape
        let face = chosen ? [tone(0xFFE0B0), tone(0xEE8A3C), tone(0xA94A12)]
            : [tone(0xFFFBEC), tone(0xEFDFB4), tone(0xB99A5E)]
        return ZStack {
            Button {
                selected = row
                studio.hit(row, machine: .vector)
            } label: { Color.clear }
                .buttonStyle(StrikeButton(colours: face, glow: sounding ? tone(0xFFC48A) : chosen ? tone(0xFF8C32).opacity(0.6) : nil))
                .frame(width: 58, height: 58)
                .help("Play \(machine.voices[row].lowercased()) and edit its steps")
                .accessibilityLabel(machine.voices[row]).accessibilityAddTraits(chosen ? .isSelected : [])
            LabelTape(Self.tapes[row], colours: tape, size: 11, tilt: Self.tilts[row])
                .offset(y: 48).allowsHitTesting(false).accessibilityHidden(true)
        }.frame(width: 86, height: 58).position(x: x, y: y)
    }

    private func readings(_ row: Int) -> String {
        if row == 11 { return "LIFTS EVERY HIT ON ITS STEP" }
        let v = voice(row)
        return "level \(percent(v.level))   tune \(semitones(v.tune))   \(row == 1 ? "snappy" : "decay") \(percent(v.decay))"
    }

    private var traceWindow: some View {
        let row = selected
        return PaperWindow {
            VStack(spacing: 0) {
                HStack {
                    Text(machine.voices[row].uppercased()).font(condensed(19)).tracking(2)
                    Spacer()
                    Following { Text(readings(row)).font(condensed(15)) }
                }.lineLimit(1).foregroundStyle(Bake.brown).padding(.horizontal, 16).padding(.top, 9)
                Following { VoiceTrace(row: row, voice: voice(row)) }
            }
        }.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var voiceDials: some View {
        dial("LEVEL", \.level, 684, tilt: -0.5)
        if selected != 11 {
            dial("TUNE", \.tune, 821)
            dial(selected == 1 ? "SNAPPY" : "DECAY", \.decay, 958, tilt: 0.6)
        }
    }

    private func dial(_ title: String, _ field: WritableKeyPath<Voice, Double>, _ x: CGFloat, tilt: Double = 0) -> some View {
        let row = selected
        return Following { BakeliteDial(title: title, fraction: voice(row)[keyPath: field],
                            reading: field == \.tune ? semitones(voice(row)[keyPath: field]) : percent(voice(row)[keyPath: field]), radius: 33, tilt: tilt,
                            reset: { studio.voice(row, field, Self.fresh.settings[row][keyPath: field], machine: .vector) },
                            turn: { next in studio.voice(row, field, next, machine: .vector) }) }
            .position(x: x, y: 248)
    }

    // MARK: Pattern

    private var board: some View {
        ZStack(alignment: .topLeading) {
            NeonBoard()
            RoundedRectangle(cornerRadius: 3).fill(Bake.neon.opacity(0.13))
                .place(8, 8 + CGFloat(selected) * 18.6, 952, 19).allowsHitTesting(false)
            if playhead >= 0 {
                RoundedRectangle(cornerRadius: 4).fill(Bake.neon.opacity(0.13))
                    .place(LampColumns.x(playhead), 6, LampColumns.cell, 228).allowsHitTesting(false)
            }
            ForEach(0..<12) { row in
                Text(machine.voices[row].uppercased()).font(condensed(13)).tracking(0.8).lineLimit(1)
                    .foregroundStyle(row == selected ? tone(0xFFC48A) : Bake.neonDim)
                    .frame(width: 96, alignment: .leading)
                    .place(16, 8.2 + CGFloat(row) * 18.6, 96, 18.6).accessibilityHidden(true)
                ForEach(0..<16) { i in
                    lamp(row, i).place(LampColumns.x(i), 8.2 + CGFloat(row) * 18.6, LampColumns.cell, 18.6)
                }
                slide(row).place(0, 8.2 + CGFloat(row) * 18.6, 968, 18.6)
            }
        }.place(62, 352, 968, 240)
    }

    @ViewBuilder private var steps: some View {
        ForEach(0..<16) { i in stepKey(i) }
        slide(selected).place(62, 612, 968, 64)
    }

    private func slide(_ row: Int) -> some View {
        StepSlide(cell: LampColumns.cell, left: LampColumns.x) { i, first in
            studio.toggle(row, i, audition: first, machine: .vector)
        }
    }

    private func lamp(_ row: Int, _ i: Int) -> some View {
        let on = line.on(row, i)
        return Button { studio.toggle(row, i, machine: .vector) } label: {
            NeonLamp(on: on, hot: on && playhead == i, accent: row == 11).frame(width: 30, height: 9)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(i >= line.length).opacity(i >= line.length ? 0.3 : 1)
            .accessibilityLabel("\(machine.voices[row]) step \(i + 1)").accessibilityAddTraits(on ? .isSelected : [])
    }

    private func stepKey(_ i: Int) -> some View {
        let on = line.on(selected, i)
        return bakeKey(String(i + 1), lit: on, size: 19) { studio.toggle(selected, i, machine: .vector) }
            .disabled(i >= line.length)
            .accessibilityLabel("\(machine.voices[selected]) step \(i + 1)")
            .place(62 + LampColumns.x(i), 612, LampColumns.cell, 60)
    }

    private var strip: some View {
        PatternStrip(selected: kit.bank, playing: studio.playingVector,
                     filled: { b in kit.banks[b].rows.contains { $0 != 0 } },
                     choose: { studio.chooseDrums($0, machine: .vector) },
                     length: line.length, update: { studio.drumLength($0, machine: .vector) }) {
            bakeKey("COPY") { studio.vectorClipboard = line }.frame(width: 70)
            bakeKey("PASTE") {
                if let rhythm = studio.vectorClipboard { studio.replaceDrums(rhythm, machine: .vector) }
            }.frame(width: 70).disabled(studio.vectorClipboard == nil)
            bakeKey("CLEAR") { clearing = true }.frame(width: 70)
        }
    }

    @ViewBuilder private var rightColumn: some View {
        NeonTempo(studio: studio).place(1060, 36, 160, 98)
        JewelLamp(on: studio.running && studio.globalStep >= 0 && studio.globalStep % 4 == 0).place(1126, 152, 28, 28)
        Following { BakeliteDial(title: "KIT LEVEL", fraction: studio.mixLevel(1), reading: percent(studio.mixLevel(1)), radius: 46,
                     reset: { studio.setMixLevel(1, Self.fresh.level) },
                     turn: { studio.setMixLevel(1, $0) }) }.position(x: 1140, y: 288)
        bakeKey(studio.mixMuted(1) ? "MUTED" : "MUTE", lit: studio.mixMuted(1), size: 19) { studio.toggleMixMute(1) }
            .accessibilityLabel("Mute").place(1080, 440, 120, 50)
        BigStart(studio: studio).position(x: 1140, y: 640)
    }
}

/// A sketch of the voice, shaped by its knobs. It isn't sampled from the engine.
private struct VoiceTrace: View {
    let row: Int
    let voice: Voice
    // Pitch in cycles across the paper, share of noise and length for each voice.
    private static let shapes: [(cycles: Double, noise: Double, length: Double)] = [
        (11, 0, 0.32), (20, 0.65, 0.16), (13, 0.05, 0.3), (17, 0.05, 0.26), (22, 0.05, 0.22), (40, 0.2, 0.05),
        (0, 1, 0.14), (0, 1, 0.06), (0, 1, 0.24), (0, 1, 0.55), (60, 0.7, 0.5), (0, 0, 1)
    ]

    var body: some View {
        Canvas { ctx, size in
            let left: CGFloat = 18, width = size.width - 36, mid = size.height / 2 - 2
            for i in 0...8 {
                ctx.fill(Path(CGRect(x: left + CGFloat(i) * width / 8, y: 6, width: 1, height: size.height - 18)),
                         with: .color(Bake.brown.opacity(0.22)))
            }
            ctx.fill(Path(CGRect(x: left, y: mid, width: width, height: 1)), with: .color(Bake.brown.opacity(0.22)))
            guard row != 11 else { return }
            let shape = Self.shapes[row]
            let tune = pow(2, (voice.tune * 2 - 1) * 7 / 12)
            let tail = shape.length * (0.35 + 1.3 * voice.decay)
            let count = Int(width / 1.5)
            var grain = Grain(UInt64(row + 3))
            var phase = 0.0
            var trace = Path()
            trace.move(to: CGPoint(x: left, y: mid))
            for i in 0..<count {
                let t = Double(i) / Double(count)
                // Drums start high and drop, as the engine's kick and toms do.
                phase += shape.cycles * tune * (1 + 1.6 * exp(-t * 22)) / Double(count)
                let wave = sin(phase * 2 * Double.pi) * (1 - shape.noise) + (grain.next() * 2 - 1) * shape.noise
                let y = wave * voice.level * exp(-t / tail) * Double(size.height) * 0.4
                trace.addLine(to: CGPoint(x: left + CGFloat(t) * width, y: mid - CGFloat(y)))
            }
            ctx.stroke(trace, with: .color(Bake.trace), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }.accessibilityHidden(true)
    }
}
