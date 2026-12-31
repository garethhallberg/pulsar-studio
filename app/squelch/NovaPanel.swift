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
    private static let groups: [FaderGroup] = [
        FaderGroup(title: "LFO", x: 66, faders: [(0, "Rate", "LFO rate"), (1, "Delay", "LFO delay")]),
        FaderGroup(title: "OSC", x: 192, faders: [
            (2, "LFO", "LFO to pitch"), (3, "PWM", "Pulse width modulation"), (6, "Sub", "Sub-oscillator"), (7, "Noise", "Noise")]),
        FaderGroup(title: "FILTER", x: 420, faders: [
            (8, "HP", "High-pass filter"), (9, "Cutoff", "Filter cutoff"), (10, "Res", "Filter resonance"),
            (11, "Env", "Envelope to filter"), (12, "LFO", "LFO to filter"), (13, "Key", "Keyboard to filter")]),
        FaderGroup(title: "AMP", x: 750, faders: [(15, "Level", "Patch level")]),
        FaderGroup(title: "ENVELOPE", x: 825, faders: [(16, "A", "Attack"), (17, "D", "Decay"), (18, "S", "Sustain"), (19, "R", "Release")])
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
            Following { ChordBoard(nova: nova, playhead: playhead) { select($0) } }.place(62, 446, 968, 150)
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

    private func value(_ i: Int) -> Double { studio.shownNova(10 + i) }

    private var shape: SoundShape {
        SoundShape(saw: value(4), pulse: value(5), width: value(3), highPass: value(8), cutoff: value(9), resonance: value(10),
                   attack: value(16), decay: value(17), sustain: value(18), release: value(19))
    }

    /// Whether the arpeggio is on, and which way it runs.
    private var arpeggio: (on: Bool, way: Int) {
        let way = Int(studio.shownNova(3))
        return way > 0 ? (true, way - 1) : (false, nova.direction)
    }

    @ViewBuilder private var sound: some View {
        EnamelTitle(name: "NOVA-6", subtitle: "POLYPHONIC, SIX VOICES")
            .frame(width: 250, alignment: .leading).place(70, 24, 250, 76)
        PaperWindow { Following { SoundDrawing(sound: shape) } }.place(330, 40, 366, 102)
        ForEach(Nova.patches.indices, id: \.self) { i in
            bakeKey(Nova.patches[i], lit: nova.patch == i) {
                studio.editNova { $0.patch = i; $0.values = Nova.sounds[i] }
                studio.previewChord(0)
            }.place(722 + CGFloat(i % 3) * 104, 42 + CGFloat(i / 3) * 50, 98, 40)
        }
        FaderWall(groups: Self.groups, pitch: 51, value: { value($0) }) { i, next in
            studio.editNova { $0.values[i] = next }
        }
    }

    @ViewBuilder private var switches: some View {
        voicing
        playing
    }

    @ViewBuilder private var voicing: some View {
        bakeKey("SAW", lit: value(4) == 1) { wave(4) }.place(62, 386, 58, 38)
        bakeKey("PULSE", lit: value(5) == 1) { wave(5) }.place(126, 386, 64, 38)
        bakeKey(value(14) == 1 ? "VCA GATE" : "VCA ENV") {
            studio.editNova { $0.values[14] = 1 - $0.values[14] }
        }.help("Switch the amplifier between the envelope and a plain gate").place(196, 386, 82, 38)
        LabelTape("CHORUS", size: 13).place(292, 393, 74, 24)
        ForEach(0..<4) { i in
            bakeKey(["OFF", "I", "II", "I+II"][i], lit: Int(value(20)) == i, size: 16) {
                studio.editNova { $0.values[20] = Double(i) }
            }.accessibilityLabel("Chorus " + ["off", "one", "two", "one and two"][i])
                .place(372 + CGFloat(i) * 48, 386, 42, 38)
        }
    }

    @ViewBuilder private var playing: some View {
        let arp = arpeggio
        bakeKey("CHORDS", lit: !arp.on) { studio.editNova { $0.arp = false } }.place(582, 386, 76, 38)
        bakeKey("ARP", lit: arp.on) { studio.editNova { $0.arp = true } }.place(664, 386, 50, 38)
        bakeKey(["UP", "DOWN", "UP/DN", "RAND"][arp.way]) {
            studio.editNova { $0.direction = ($0.direction + 1) % Nova.directions.count }
        }.disabled(!arp.on).help("Arpeggio direction: " + Nova.directions[arp.way])
            .accessibilityLabel("Arpeggio direction").accessibilityValue(Nova.directions[arp.way])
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
        // One of the two is always on, so set both together.
        var saw = value(4), pulse = value(5)
        if i == 4 { saw = 1 - saw } else { pulse = 1 - pulse }
        if saw == 0 && pulse == 0 { saw = 1 }
        studio.editNova { $0.values[4] = saw; $0.values[5] = pulse }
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
            .overlay { StepCursor(shown: i == cursor) }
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
        Following { BakeliteDial(title: "LEVEL", fraction: studio.mixLevel(3), reading: percent(studio.mixLevel(3)), radius: 40, tilt: -0.5,
                     reset: { studio.setMixLevel(3, Self.fresh.volume) },
                     turn: { next in studio.setMixLevel(3, next) }) }.position(x: 1140, y: 214)
        Following { BakeliteDial(title: "GATE", fraction: (studio.shownNova(4) - 0.05) / 0.95, reading: percent(studio.shownNova(4)), radius: 34, tilt: 0.5,
                     reset: { studio.editNova { $0.gate = Self.fresh.gate } },
                     turn: { next in studio.editNova { $0.gate = 0.05 + next * 0.95 } }) }.position(x: 1140, y: 382)
        bakeKey(studio.mixMuted(3) ? "MUTED" : "MUTE", lit: studio.mixMuted(3), size: 19) { studio.toggleMixMute(3) }
            .accessibilityLabel("Mute").place(1080, 494, 120, 46)
        BigStart(studio: studio).position(x: 1140, y: 648)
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
