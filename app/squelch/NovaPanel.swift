import SwiftUI

/// Nova-6 in plum enamel: a paper window, a wall of faders, a neon chord board and a piano.
struct NovaPanel: View {
    @Environment(Studio.self) private var studio
    @Environment(\.controlActiveState) private var activity
    @FocusState private var focused: Bool
    @State private var octave = 0
    @State private var clearing = false
    private static let fresh = Nova()
    private static let keys = Array("awsedftgyhujk").map(String.init)
    private static let groups: [(title: String, x: CGFloat, faders: [(id: Int, label: String, name: String)])] = [
        ("LFO", 66, [(0, "Rate", "LFO rate"), (1, "Delay", "LFO delay")]),
        ("OSC", 192, [(2, "LFO", "LFO to pitch"), (3, "PWM", "Pulse width modulation"),
                      (6, "Sub", "Sub-oscillator"), (7, "Noise", "Noise")]),
        ("FILTER", 420, [(8, "HP", "High-pass filter"), (9, "Cutoff", "Filter cutoff"), (10, "Res", "Filter resonance"),
                         (11, "Env", "Envelope to filter"), (12, "LFO", "LFO to filter"), (13, "Key", "Keyboard to filter")]),
        ("AMP", 750, [(15, "Level", "Patch level")]),
        ("ENVELOPE", 825, [(16, "A", "Attack"), (17, "D", "Decay"), (18, "S", "Sustain"), (19, "R", "Release")])
    ]

    private var nova: Nova { studio.nova }
    private var line: ChordLine { nova.current }
    private var cursor: Int { studio.novaEditor.step }
    private var playhead: Int { studio.playingNova == nova.bank ? studio.globalStep % line.length : -1 }
    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    var body: some View {
        panel
            .frame(width: Desk.nova.canvas.width, height: Desk.nova.canvas.height)
            .preferredColorScheme(.dark)
            .focusable().focused($focused).focusEffectDisabled()
            .onAppear { focused = true }
            .onKeyPress(phases: [.down, .up, .repeat]) { play($0) }
            .onChange(of: activity) { _, state in if state == .inactive { studio.releaseNova() } }
            .onChange(of: focused) { _, on in if !on { studio.releaseNova() } }
            .onDisappear { studio.releaseNova() }
            .confirmationDialog("Clear Nova-6 bank " + letters[nova.bank] + "?", isPresented: $clearing) {
                Button("Clear pattern", role: .destructive) { studio.pasteNova(ChordLine(length: line.length)) }
            }
    }

    private var panel: some View {
        ZStack(alignment: .topLeading) {
            EnamelCase(top: tone(0x87486B), bottom: tone(0x4A2039))
            sound
            switches
            ChordBoard(nova: nova, playhead: playhead) { select($0) }.place(62, 446, 968, 150)
            sequencer
            strip.place(62, 746, 968, 58)
            keyboard
            rightColumn
        }
    }

    private func play(_ press: KeyPress) -> KeyPress.Result {
        let k = press.characters.lowercased()
        let shift = k == "z" || k == "x"
        if press.phase == .repeat && (studio.novaEditor.held[k] != nil || shift) { return .handled }
        if press.phase == .up, studio.novaEditor.held[k] != nil {
            studio.novaKey(k, note: nil)
            return .handled
        }
        guard press.modifiers.intersection([.command, .control, .option]).isEmpty,
              press.phase == .down else { return .ignored }
        if shift {
            octave = min(2, max(-2, octave + (k == "z" ? -1 : 1)))
        } else if let i = Self.keys.firstIndex(of: k) {
            studio.novaKey(k, note: 60 + octave * 12 + i)
        } else { return .ignored }
        return .handled
    }

    // MARK: Sound

    @ViewBuilder private var sound: some View {
        EnamelTitle(name: "NOVA-6", subtitle: "POLYPHONIC, SIX VOICES")
            .frame(width: 250, alignment: .leading).place(70, 24, 250, 76)
        PaperWindow { SoundDrawing(values: nova.values) }.place(330, 40, 366, 102)
        ForEach(Nova.patches.indices, id: \.self) { i in
            bakeKey(Nova.patches[i], lit: nova.patch == i) {
                studio.editNova { $0.patch = i; $0.values = Nova.sounds[i] }
                studio.previewChord(0)
            }.place(722 + CGFloat(i % 3) * 104, 42 + CGFloat(i / 3) * 50, 98, 40)
        }
        ForEach(Self.groups.indices, id: \.self) { g in
            let group = Self.groups[g]
            let width = CGFloat(group.faders.count) * 51
            LabelTape(group.title, size: 13).frame(width: 90).place(group.x + width / 2 - 45, 176, 90, 24)
            RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.2))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.1)))
                .place(group.x - 1, 204, width, 166)
            ForEach(group.faders.indices, id: \.self) { at in
                let fader = group.faders[at]
                BakeliteFader(label: fader.label, name: fader.name, value: nova.values[fader.id]) { next in
                    studio.editNova { $0.values[fader.id] = next }
                }.place(group.x + CGFloat(at) * 51, 212, 49, 154)
            }
        }
    }

    @ViewBuilder private var switches: some View {
        voicing
        playing
    }

    @ViewBuilder private var voicing: some View {
        bakeKey("SAW", lit: nova.values[4] == 1) { wave(4) }.place(62, 386, 58, 38)
        bakeKey("PULSE", lit: nova.values[5] == 1) { wave(5) }.place(126, 386, 64, 38)
        bakeKey(nova.values[14] == 1 ? "VCA GATE" : "VCA ENV") {
            studio.editNova { $0.values[14] = 1 - $0.values[14] }
        }.help("Switch the amplifier between the envelope and a plain gate").place(196, 386, 82, 38)
        LabelTape("CHORUS", size: 13).place(292, 393, 74, 24)
        ForEach(0..<4) { i in
            bakeKey(["OFF", "I", "II", "I+II"][i], lit: Int(nova.values[20]) == i, size: 16) {
                studio.editNova { $0.values[20] = Double(i) }
            }.accessibilityLabel("Chorus " + ["off", "one", "two", "one and two"][i])
                .place(372 + CGFloat(i) * 48, 386, 42, 38)
        }
    }

    @ViewBuilder private var playing: some View {
        bakeKey("CHORDS", lit: !nova.arp) { studio.editNova { $0.arp = false } }.place(582, 386, 76, 38)
        bakeKey("ARP", lit: nova.arp) { studio.editNova { $0.arp = true } }.place(664, 386, 50, 38)
        bakeKey(["UP", "DOWN", "UP/DN", "RAND"][nova.direction]) {
            studio.editNova { $0.direction = ($0.direction + 1) % Nova.directions.count }
        }.disabled(!nova.arp).help("Arpeggio direction: " + Nova.directions[nova.direction])
            .accessibilityLabel("Arpeggio direction").accessibilityValue(Nova.directions[nova.direction])
            .place(720, 386, 56, 38)
        bakeKey("◀", size: 13) { chordSet(-1) }.accessibilityLabel("Previous chord set").place(790, 386, 32, 38)
        NeonText(text: Nova.sets[nova.set].uppercased(), size: 20).padding(.horizontal, 6)
            .modifier(NeonWindow()).accessibilityLabel("Chord set " + Nova.sets[nova.set])
            .place(830, 386, 160, 38)
        bakeKey("▶", size: 13) { chordSet(1) }.accessibilityLabel("Next chord set").place(998, 386, 32, 38)
    }

    private func chordSet(_ delta: Int) {
        studio.editNova { $0.set = ($0.set + delta + Nova.sets.count) % Nova.sets.count }
    }

    private func wave(_ i: Int) {
        studio.editNova {
            $0.values[i] = 1 - $0.values[i]
            if $0.values[4] == 0 && $0.values[5] == 0 { $0.values[4] = 1 }
        }
    }

    // MARK: Pattern

    private func select(_ i: Int) {
        guard i < line.length else { return }
        studio.novaEditor.step = i
        studio.previewChord(line.steps[i])
    }

    @ViewBuilder private var sequencer: some View {
        LabelTape("STEP \(cursor + 1)", colours: Bake.orangeTape)
            .frame(width: 104, alignment: .leading).place(62, 629, 104, 24)
        ForEach(0..<16) { i in stepKey(i) }
        LabelTape("CHORD").frame(width: 80, alignment: .leading).place(62, 694, 80, 24)
        ForEach(nova.pads.indices, id: \.self) { i in
            bakeKey(nova.pads[i].0, lit: line.steps[cursor] == i, size: 17) { studio.enterChord(i) }
                .help("Write \(nova.pads[i].0) on step \(cursor + 1)")
                .place(150 + CGFloat(i) * 89, 686, 82, 40)
        }
        bakeKey("REST") { studio.enterChord(-1) }.place(876, 686, 74, 40)
        bakeKey("HOLD") { studio.enterChord(-2) }.place(956, 686, 74, 40)
    }

    private func stepKey(_ i: Int) -> some View {
        let c = line.steps[i]
        let content = c >= 0 ? nova.pads[c].0 : c == -2 ? "Hold" : "Rest"
        return bakeKey(String(i + 1), lit: c >= 0, size: 19) { select(i) }
            .overlay(alignment: .bottom) {
                // An orange bar holds the chord before it.
                if c == -2 {
                    Capsule().fill(Bake.orangeTape[0]).frame(width: 28, height: 4).padding(.bottom, 6)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if i == cursor {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(Bake.print, lineWidth: 2).padding(-5)
                        .offset(y: 2).allowsHitTesting(false)
                }
            }
            .disabled(i >= line.length)
            .accessibilityLabel("Step \(i + 1) \(content)")
            .place(62 + LampColumns.x(i), 614, LampColumns.cell, 52)
    }

    private var strip: some View {
        PatternStrip(selected: nova.bank, playing: studio.playingNova,
                     filled: { b in nova.banks[b].steps.contains { $0 >= 0 } },
                     choose: { b in studio.editNova { $0.bank = b } },
                     length: line.length, update: { resize($0) }) {
            bakeKey("COPY") { studio.novaEditor.clipboard = line }.frame(width: 70)
            bakeKey("PASTE") {
                if let copy = studio.novaEditor.clipboard { studio.pasteNova(copy) }
            }.frame(width: 70).disabled(studio.novaEditor.clipboard == nil)
            bakeKey("CLEAR") { clearing = true }.frame(width: 70)
        }
    }

    private func resize(_ length: Int) {
        let b = nova.bank
        studio.editNova { $0.banks[b].length = min(16, max(1, length)) }
    }

    // MARK: Keyboard and level

    @ViewBuilder private var keyboard: some View {
        LabelTape("OCTAVE", size: 13).place(62, 826, 74, 24)
        PrintedLabel(octave > 0 ? "+\(octave)" : String(octave), size: 20).place(140, 826, 34, 24)
        bakeKey("Z −") { octave = max(-2, octave - 1) }.disabled(octave == -2)
            .accessibilityLabel("Octave down").place(62, 862, 50, 38)
        bakeKey("X +") { octave = min(2, octave + 1) }.disabled(octave == 2)
            .accessibilityLabel("Octave up").place(118, 862, 50, 38)
        BenchPiano(start: 48 + octave * 12, letters: Self.keys, sounding: sounding,
                   press: { note in
                       focused = true
                       studio.novaKey("mouse\(note)", note: note)
                   },
                   release: { note in studio.novaKey("mouse\(note)", note: nil) })
            .place(186, 822, 1032, 90)
    }

    private var sounding: Set<Int> {
        Set(studio.novaEditor.held.values).union(studio.novaEditor.preview)
    }

    @ViewBuilder private var rightColumn: some View {
        NeonTempo(studio: studio).place(1060, 36, 160, 98)
        BakeliteDial(title: "LEVEL", fraction: nova.volume, reading: percent(nova.volume), radius: 40, tilt: -0.5,
                     reset: { studio.editNova { $0.volume = Self.fresh.volume } },
                     turn: { next in studio.editNova { $0.volume = next } }).position(x: 1140, y: 214)
        BakeliteDial(title: "GATE", fraction: (nova.gate - 0.05) / 0.95, reading: percent(nova.gate), radius: 34, tilt: 0.5,
                     reset: { studio.editNova { $0.gate = Self.fresh.gate } },
                     turn: { next in studio.editNova { $0.gate = 0.05 + next * 0.95 } }).position(x: 1140, y: 382)
        bakeKey(nova.muted ? "MUTED" : "MUTE", lit: nova.muted, size: 19) { studio.editNova { $0.muted.toggle() } }
            .accessibilityLabel("Mute").place(1080, 494, 120, 46)
        BigStart(studio: studio).position(x: 1140, y: 648)
    }
}

/// Wave, filter and envelope, drawn from the faders. A guide to the shape, not a measurement.
private struct SoundDrawing: View {
    let values: [Double]

    var body: some View {
        Canvas { ctx, size in
            for (text, x) in [("WAVE", 16.0), ("FILTER", 118.0), ("ENVELOPE", 256.0)] {
                ctx.draw(Text(text).font(condensed(15)).foregroundStyle(Bake.brown),
                         at: CGPoint(x: x, y: 18), anchor: .leading)
            }
            for x in [104.0, 242.0] {
                ctx.fill(Path(CGRect(x: x, y: 14, width: 1, height: size.height - 24)), with: .color(Bake.brown.opacity(0.3)))
            }
            let pen = StrokeStyle(lineWidth: 2.4, lineJoin: .round)
            ctx.stroke(wave(CGRect(x: 16, y: 42, width: 72, height: 42)), with: .color(Bake.trace), style: pen)
            for (shape, box) in [(filter(CGRect(x: 118, y: 34, width: 110, height: 56)), CGRect(x: 118, y: 34, width: 110, height: 56)),
                                 (envelope(CGRect(x: 256, y: 38, width: 94, height: 52)), CGRect(x: 256, y: 38, width: 94, height: 52))] {
                var area = shape
                area.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
                area.addLine(to: CGPoint(x: box.minX, y: box.maxY))
                area.closeSubpath()
                ctx.fill(area, with: .color(Bake.trace.opacity(0.13)))
                ctx.stroke(shape, with: .color(Bake.trace), style: pen)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Drawing of the wave, filter and envelope")
    }

    /// Three cycles of the chosen waves added together.
    private func wave(_ box: CGRect) -> Path {
        let saw = values[4], pulse = values[5], total = max(1, saw + pulse)
        let duty = 0.5 - values[3] * 0.35
        var path = Path()
        let count = 144
        for i in 0...count {
            let phase = (Double(i) / Double(count) * 3).truncatingRemainder(dividingBy: 1)
            let height = (saw * phase + pulse * (phase < duty ? 1 : 0)) / total
            let point = CGPoint(x: box.minX + box.width * CGFloat(i) / CGFloat(count), y: box.maxY - box.height * CGFloat(height))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private func filter(_ box: CGRect) -> Path {
        let high = values[8], cut = values[9], resonance = values[10]
        var path = Path()
        for i in 0...80 {
            let f = Double(i) / 80
            let d = (f - cut) * 9
            let slope = 1 / (1 + exp(d * 1.6)) * 0.6
            let peak = resonance * 0.4 * exp(-(d * 2.1) * (d * 2.1))
            let bass = high < 0.01 ? 1 : 1 / (1 + exp((high * 0.6 - f) * 22))
            let point = CGPoint(x: box.minX + box.width * CGFloat(f), y: box.maxY - box.height * CGFloat((slope + peak) * bass))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private func envelope(_ box: CGRect) -> Path {
        let share = box.width / 3.4
        let top = box.minY + 2, sustain = box.maxY - (box.height - 2) * CGFloat(values[18])
        let peak = box.minX + 2 + share * CGFloat(values[16])
        let settled = peak + 2 + share * CGFloat(values[17])
        let end = box.maxX
        let release = end - 2 - share * CGFloat(values[19])
        var path = Path()
        path.move(to: CGPoint(x: box.minX, y: box.maxY))
        path.addLine(to: CGPoint(x: peak, y: top))
        path.addCurve(to: CGPoint(x: settled, y: sustain),
                      control1: CGPoint(x: peak + (settled - peak) * 0.25, y: top + (sustain - top) * 0.7),
                      control2: CGPoint(x: peak + (settled - peak) * 0.6, y: sustain))
        path.addLine(to: CGPoint(x: release, y: sustain))
        path.addCurve(to: CGPoint(x: end, y: box.maxY),
                      control1: CGPoint(x: release + (end - release) * 0.25, y: sustain + (box.maxY - sustain) * 0.7),
                      control2: CGPoint(x: release + (end - release) * 0.6, y: box.maxY))
        return path
    }
}

/// Each step's chord as a stack of lamps, low notes at the bottom. Holds carry the chord on.
private struct ChordBoard: View {
    let nova: Nova
    let playhead: Int
    let choose: (Int) -> Void

    private var chords: [Int?] {
        var current: Int?
        return (0..<16).map { i in
            guard i < nova.current.length else { return nil }
            let c = nova.current.steps[i]
            if c != -2 { current = c >= 0 ? c : nil }
            return current
        }
    }

    var body: some View {
        let notes = nova.pads.flatMap { $0.1 }
        let low = notes.min() ?? 48, high = notes.max() ?? 72
        let gap = 102 / CGFloat(max(1, high - low))
        let row = chords
        return ZStack {
            NeonBoard()
            Canvas { ctx, size in
                func y(_ note: Int) -> CGFloat { size.height - 13 - CGFloat(note - low) * gap }
                let bar = min(5, gap * 0.92)
                if playhead >= 0 {
                    ctx.fill(Path(roundedRect: CGRect(x: LampColumns.x(playhead), y: 6, width: LampColumns.cell, height: size.height - 12),
                                  cornerRadius: 4), with: .color(Bake.neon.opacity(0.15)))
                }
                for note in low...high where note % 12 == 0 {
                    ctx.draw(Text("C\(note / 12 - 1)").font(condensed(14)).foregroundStyle(Bake.neonDim),
                             at: CGPoint(x: 16, y: y(note)), anchor: .leading)
                }
                for i in 0..<16 {
                    let left = LampColumns.x(i) + 6
                    for note in low...high where (note - low) % 4 == 0 {
                        ctx.fill(Path(CGRect(x: left + 2, y: y(note) - 1, width: 30, height: 2)),
                                 with: .color(tone(0x3A2418).opacity(i < nova.current.length ? 1 : 0.35)))
                    }
                    guard let c = row[i] else { continue }
                    if nova.current.steps[i] >= 0 {
                        ctx.draw(Text(nova.pads[c].0).font(condensed(18)).foregroundStyle(tone(0xFFC48A)),
                                 at: CGPoint(x: left - 3, y: 17), anchor: .leading)
                    }
                    var lit = Path()
                    for note in nova.pads[c].1 {
                        lit.addRoundedRect(in: CGRect(x: left, y: y(note) - bar / 2, width: 34, height: bar),
                                           cornerSize: CGSize(width: bar / 2, height: bar / 2))
                    }
                    ctx.drawLayer { glow in
                        glow.addFilter(.shadow(color: Bake.neon.opacity(0.8), radius: i == playhead ? 7 : 4))
                        glow.fill(lit, with: .color(i == playhead ? tone(0xFFE6C2) : Bake.neon))
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { point in if let i = LampColumns.step(at: point.x) { choose(i) } }
        // The step keys below say the same thing.
        .accessibilityHidden(true)
    }
}

/// Three octaves of keys. The middle one carries the computer keyboard's letters.
private struct BenchPiano: View {
    let start: Int
    let letters: [String]
    let sounding: Set<Int>
    let press: (Int) -> Void
    let release: (Int) -> Void
    private static let white = [0, 2, 4, 5, 7, 9, 11]
    // Each black key sits on the join after this many white keys.
    private static let black = [(1, 1), (3, 2), (6, 4), (8, 5), (10, 6)]
    private let pitch: CGFloat = 1020 / 22

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5).fill(tone(0x0A0A0B))
                .shadow(color: .black.opacity(0.5), radius: 5, y: 4)
            ForEach(0..<22) { i in
                key(i / 7 * 12 + Self.white[i % 7], dark: false).place(6 + CGFloat(i) * pitch, 4, pitch - 2, 78)
            }
            ForEach(0..<15) { i in
                let place = Self.black[i % 5]
                key(i / 5 * 12 + place.0, dark: true)
                    .place(6 + CGFloat(i / 5 * 7 + place.1) * pitch - 15, 4, 28, 48)
            }
        }
    }

    private func key(_ offset: Int, dark: Bool) -> some View {
        let note = start + offset
        let lit = sounding.contains(note)
        let letter = letters.indices.contains(offset - 12) ? letters[offset - 12].uppercased() : ""
        let shape = UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 5,
                                           bottomTrailingRadius: 5, topTrailingRadius: 2)
        let colours: [Color] = lit ? [tone(0xF7AD6A), tone(0xD9702A)]
            : dark ? [tone(0x17181A), tone(0x34363B)] : [tone(0xFFFDF6), tone(0xECE5D3)]
        return Text(letter).font(condensed(15, .bold))
            .foregroundStyle(dark && !lit ? Bake.print : tone(0x2B1D10)).padding(.bottom, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background(shape.fill(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom)))
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(dark ? 0.3 : 0.9)).frame(height: 1) }
            .offset(y: lit ? 2 : 0)
            .background(shape.fill(dark ? Color.black : tone(0xA59E8C)).offset(y: 4)
                .shadow(color: .black.opacity(dark ? 0.5 : 0), radius: 3, y: 3))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in press(note) }.onEnded { _ in release(note) })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(pitches[offset % 12]) \(note / 12 - 1)")
            .accessibilityAddTraits(lit ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction {
                press(note)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    release(note)
                }
            }
    }
}
