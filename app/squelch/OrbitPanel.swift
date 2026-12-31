import SwiftUI

/// Orbit-1 in rust enamel: faders and pointer switches, a neon melody board and a piano that writes notes.
struct OrbitPanel: View {
    @Environment(Studio.self) private var studio
    @Environment(\.controlActiveState) private var activity
    @FocusState private var focused: Bool
    @State private var octave = 0
    @State private var following = true
    @State private var clearing = false
    private static let fresh = Orbit()
    private static let keys = Array("awsedftgyhujk").map(String.init)
    private static let lowest = 48 // The piano's left-hand C, an octave below a plain step.
    private static let groups: [FaderGroup] = [
        FaderGroup(title: "MOD", x: 66, faders: [(2, "Rate", "LFO rate")]),
        FaderGroup(title: "VCO", x: 139, faders: [(4, "Vib", "Vibrato"), (5, "Width", "Pulse width")]),
        FaderGroup(title: "SOURCE", x: 262, faders: [
            (7, "Pulse", "Pulse level"), (8, "Saw", "Saw level"), (9, "Sub", "Sub-oscillator level"), (11, "Noise", "Noise level")]),
        FaderGroup(title: "FILTER", x: 485, faders: [
            (12, "Cutoff", "Filter cutoff"), (13, "Res", "Filter resonance"), (14, "Env", "Envelope to filter"),
            (15, "Mod", "LFO to filter"), (16, "Key", "Keyboard to filter")]),
        FaderGroup(title: "ENVELOPE", x: 758, faders: [(17, "A", "Attack"), (18, "D", "Decay"), (19, "S", "Sustain"), (20, "R", "Release")]),
        FaderGroup(title: "GLIDE", x: 981, faders: [(22, "Time", "Glide time")])
    ]
    private static let switches: [(title: String, id: Int, options: [String])] = [
        ("LFO", 3, ["Triangle", "Square", "Random", "Noise"]),
        ("WIDTH", 6, ["Manual", "LFO", "Envelope"]),
        ("RANGE", 0, ["16 foot", "8 foot", "4 foot", "2 foot"]),
        ("SUB", 10, ["−1 octave", "−2 octaves", "−2 thin"]),
        ("VCA", 21, ["Envelope", "Gate"]),
        ("GLIDE", 23, ["Off", "On", "Auto"])
    ]
    private static let modes = ["OFF", "UP", "DOWN", "UP-DOWN", "RANDOM"]

    private var orbit: Orbit { studio.orbit }
    private var line: OrbitLine { orbit.current }
    private var selected: Int { studio.orbitEditor.step }
    private var step: Step { line.notes[selected] }
    private var page: Int { selected / 16 }
    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    var body: some View {
        panel
            .frame(width: Desk.orbit.canvas.width, height: Desk.orbit.canvas.height)
            .preferredColorScheme(.dark)
            .focusable().focused($focused).focusEffectDisabled()
            .onAppear { focused = true }
            .onChange(of: studio.orbitHead) { _, head in
                guard following, head >= 0, head / 16 != page else { return }
                studio.orbitEditor.step = head
            }
            .onKeyPress(phases: [.down, .up, .repeat]) { play($0) }
            .onChange(of: activity) { _, state in if state == .inactive { studio.releaseOrbit() } }
            .onChange(of: focused) { _, on in if !on { studio.releaseOrbit() } }
            .onDisappear { studio.releaseOrbit() }
            .confirmationDialog("Clear Orbit-1 bank " + letters[orbit.bank] + "?", isPresented: $clearing) {
                Button("Clear all 64 steps", role: .destructive) { studio.pasteOrbit(OrbitLine(length: line.length)) }
            }
    }

    private var panel: some View {
        ZStack(alignment: .topLeading) {
            EnamelCase(top: tone(0xA5492F), bottom: tone(0x642414))
            sound
            sequencer
            editing
            arpeggiator
            strip.place(62, 820, 968, 58)
            keyboard
            rightColumn
        }
    }

    private func play(_ press: KeyPress) -> KeyPress.Result {
        let k = press.characters.lowercased()
        if press.phase == .up, studio.orbitEditor.held[k] != nil {
            studio.orbitKey(k, note: nil)
            return .handled
        }
        guard press.modifiers.intersection([.command, .control, .option]).isEmpty,
              press.phase != .up else { return .ignored }
        if k == "z" || k == "x" {
            if press.phase == .down { octave = min(2, max(-2, octave + (k == "z" ? -1 : 1))) }
        } else if let i = Self.keys.firstIndex(of: k) {
            if press.phase == .down { studio.orbitKey(k, note: 60 + octave * 12 + i) }
        } else { return .ignored }
        return .handled
    }

    // MARK: Sound

    private func value(_ i: Int) -> Double { studio.shownOrbit(10 + i) }

    private var shape: SoundShape {
        // The engine narrows the pulse a little further than Nova-6 does.
        SoundShape(saw: value(8), pulse: value(7), sub: value(9), noise: value(11), width: value(5) * 1.28, cutoff: value(12),
                   resonance: value(13), attack: value(17), decay: value(18), sustain: value(19), release: value(20))
    }

    @ViewBuilder private var sound: some View {
        EnamelTitle(name: "ORBIT-1", subtitle: "MONO SYNTH, 64 STEPS")
            .frame(width: 250, alignment: .leading).place(70, 24, 250, 76)
        PaperWindow { Following { SoundDrawing(sound: shape) } }.place(330, 40, 366, 102)
        ForEach(Orbit.patches.indices, id: \.self) { i in
            bakeKey(Orbit.patches[i], lit: orbit.patch == i) {
                studio.editOrbit { $0.patch = i; $0.values = Orbit.sounds[i] }
                studio.previewOrbit(Step(gate: true))
            }.place(722 + CGFloat(i % 3) * 104, 42 + CGFloat(i / 3) * 50, 98, 40)
        }
        FaderWall(groups: Self.groups, pitch: 50, value: { value($0) }) { i, next in
            studio.editOrbit { $0.values[i] = next }
        }
        ForEach(Self.switches.indices, id: \.self) { i in
            let item = Self.switches[i]
            BakeliteSwitch(title: item.title, options: item.options, index: Int(value(item.id))) { choice in
                studio.editOrbit { $0.values[item.id] = Double(choice) }
            }.place(61 + CGFloat(i) * 163, 384, 158, 54)
        }
    }

    // MARK: Pattern

    private func select(_ i: Int) {
        guard i < line.length else { return }
        if studio.running { following = false }
        studio.orbitEditor.step = i
        studio.previewOrbit(line.notes[i])
    }

    @ViewBuilder private var sequencer: some View {
        MelodyBoard(line: line, page: page, playhead: studio.orbitHead) { select($0) }.place(62, 456, 968, 178)
        LabelTape("STEP \(selected + 1)", colours: [tone(0x1F6F8F), tone(0x124A62)])
            .frame(width: 104, alignment: .leading).place(62, 666, 104, 24)
        ForEach(0..<16) { i in stepKey(page * 16 + i).place(62 + LampColumns.x(i), 652, LampColumns.cell, 52) }
    }

    private func stepKey(_ i: Int) -> some View {
        let s = line.notes[i]
        var spoken = "Step \(i + 1) " + (s.gate ? pitches[s.note] : "Rest")
        if s.octave != 0 { spoken += s.octave > 0 ? ", up an octave" : ", down an octave" }
        if s.accent { spoken += ", accent" }
        if s.slide { spoken += ", tied" }
        return bakeKey(String(i + 1), lit: s.gate, size: 19) { select(i) }
            .overlay(alignment: .bottom) {
                if s.gate && s.octave != 0 {
                    Text(s.octave > 0 ? "▲" : "▼").font(.system(size: 8)).foregroundStyle(Bake.brown)
                        .padding(.bottom, 1).allowsHitTesting(false)
                }
            }
            .overlay { StepCursor(shown: i == selected) }
            .disabled(i >= line.length)
            .accessibilityLabel(spoken)
    }

    @ViewBuilder private var editing: some View {
        HStack(spacing: 6) {
            bakeKey("REST", lit: !step.gate) { studio.editOrbitStep { $0.gate.toggle() } }.frame(width: 62)
            shift(-1).frame(width: 62)
            shift(1).frame(width: 62)
            bakeKey("ACCENT", lit: step.accent) { studio.editOrbitStep { $0.accent.toggle() } }.frame(width: 74)
            bakeKey("TIE", lit: step.slide) { studio.editOrbitStep { $0.slide.toggle() } }.frame(width: 52)
                .help("Slide into the next step")
        }.place(62, 720, 336, 38)
        LabelTape("PAGE", size: 13).place(412, 727, 58, 24)
        ForEach(0..<4) { p in
            bakeKey("\(p * 16 + 1)–\(p * 16 + 16)", lit: page == p) {
                following = false
                studio.orbitEditor.step = p * 16
            }.disabled(p * 16 >= line.length).place(478 + CGFloat(p) * 76, 720, 70, 38)
        }
        bakeKey("FOLLOW", lit: following) {
            following.toggle()
            if following && studio.orbitHead >= 0 { studio.orbitEditor.step = studio.orbitHead }
        }.help("Turn pages with the playhead").place(796, 720, 84, 38)
        bakeKey("KEY TRANSPOSE", lit: orbit.keyTranspose) {
            studio.editOrbit { $0.keyTranspose.toggle() }
            focused = true
        }.help("Let the computer keyboard shift the pattern").place(890, 720, 140, 38)
    }

    private func shift(_ n: Int) -> some View {
        bakeKey(n < 0 ? "OCT −" : "OCT +", lit: step.octave == n) {
            studio.editOrbitStep { $0.octave = $0.octave == n ? 0 : n }
            studio.previewOrbit(step)
        }
    }

    @ViewBuilder private var arpeggiator: some View {
        let mode = Int(studio.shownOrbit(35)), rate = Int(studio.shownOrbit(36)), octaves = Int(studio.shownOrbit(37))
        let transpose = Int(studio.shownOrbit(39))
        Group {
            LabelTape("ARP", size: 13).place(62, 776, 44, 24)
            bakeKey("◀", size: 13) { arp(-1) }.accessibilityLabel("Previous arpeggio").place(112, 769, 32, 38)
            NeonText(text: Self.modes[mode], size: 20).padding(.horizontal, 4).modifier(NeonWindow())
                .accessibilityLabel("Arpeggio " + Self.modes[mode].lowercased()).place(152, 769, 96, 38)
            bakeKey("▶", size: 13) { arp(1) }.accessibilityLabel("Next arpeggio").place(256, 769, 32, 38)
        }
        Group {
            LabelTape("RATE", size: 13).place(304, 776, 56, 24)
            ForEach(0..<4) { i in
                let name = ["1/4", "1/8", "1/16", "1/32"][i]
                bakeKey(name, lit: rate == i) { studio.editOrbit { $0.rate = i } }
                    .accessibilityLabel("Arpeggio rate " + name).place(366 + CGFloat(i) * 50, 769, 44, 38)
            }
            LabelTape("RANGE", size: 13).place(576, 776, 68, 24)
            ForEach(1..<4) { n in
                bakeKey(String(n), lit: octaves == n, size: 17) { studio.editOrbit { $0.octaves = n } }
                    .accessibilityLabel("Arpeggio range, octaves: \(n)").place(610 + CGFloat(n) * 42, 769, 36, 38)
            }
            bakeKey("HOLD", lit: studio.shownOrbit(38) == 1) {
                studio.editOrbit { $0.hold.toggle() }
                focused = true
            }.help("Keep live notes going after you let go").place(784, 769, 62, 38)
        }
        Group {
            bakeKey("−", size: 19) { studio.editOrbit { $0.transpose = max(-24, $0.transpose - 1) } }
                .disabled(transpose <= -24).accessibilityLabel("Transpose down").place(856, 769, 34, 38)
            Button { studio.editOrbit { $0.transpose = 0 } } label: {
                NeonText(text: String(format: "TRANS %+d", transpose), size: 18, spacing: 1)
                    .padding(.horizontal, 4).modifier(NeonWindow()).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Click to return to the original key")
                .accessibilityLabel("Transpose").accessibilityValue(String(format: "%+d semitones", transpose))
                .place(898, 769, 90, 38)
            bakeKey("+", size: 19) { studio.editOrbit { $0.transpose = min(24, $0.transpose + 1) } }
                .disabled(transpose >= 24).accessibilityLabel("Transpose up").place(996, 769, 34, 38)
        }
    }

    private func arp(_ delta: Int) {
        let count = Self.modes.count
        studio.editOrbit { $0.mode = ($0.mode + delta + count) % count }
    }

    private var strip: some View {
        PatternStrip(selected: orbit.bank, playing: studio.playingOrbit,
                     filled: { b in orbit.banks[b].notes.contains(where: \.gate) },
                     choose: { b in studio.editOrbit { $0.bank = b } },
                     length: line.length, limit: 64, update: { studio.orbitLength($0) }) {
            bakeKey("COPY") { studio.orbitEditor.clipboard = line }.frame(width: 70)
            bakeKey("PASTE") {
                if let copy = studio.orbitEditor.clipboard { studio.pasteOrbit(copy) }
            }.frame(width: 70).disabled(studio.orbitEditor.clipboard == nil)
            bakeKey("CLEAR") { clearing = true }.frame(width: 70)
        }
    }

    // MARK: Keyboard and level

    @ViewBuilder private var keyboard: some View {
        LabelTape("OCTAVE", size: 13).place(62, 894, 74, 24)
        PrintedLabel(octave > 0 ? "+\(octave)" : String(octave), size: 20).place(140, 894, 34, 24)
        bakeKey("Z −") { octave = max(-2, octave - 1) }.disabled(octave == -2)
            .accessibilityLabel("Live keys octave down").place(62, 930, 50, 38)
        bakeKey("X +") { octave = min(2, octave + 1) }.disabled(octave == 2)
            .accessibilityLabel("Live keys octave up").place(118, 930, 50, 38)
        BenchPiano(start: Self.lowest, letters: Self.keys, firstLetter: 12 + octave * 12, sounding: sounding,
                   press: { note in write(note - Self.lowest) }, release: { _ in })
            .place(186, 886, 1032, 90)
    }

    /// Writes a piano key to the selected step and moves on. The three octaves match a step's octave setting.
    private func write(_ key: Int) {
        focused = true
        if studio.running { following = false }
        let top = key == 36 // The last C finishes the upper octave.
        studio.editOrbitStep {
            $0.note = top ? 12 : key % 12
            $0.octave = top ? 1 : key / 12 - 1
            $0.gate = true
        }
        studio.previewOrbit(step)
        studio.orbitEditor.step = (selected + 1) % line.length
    }

    private var sounding: Set<Int> {
        var notes = Set(studio.orbitEditor.held.values)
        if step.gate { notes.insert(60 + step.note + step.octave * 12) }
        return notes
    }

    @ViewBuilder private var rightColumn: some View {
        NeonTempo(studio: studio).place(1060, 36, 160, 98)
        Following { BakeliteDial(title: "LEVEL", fraction: studio.mixLevel(4), reading: percent(studio.mixLevel(4)), radius: 38, tilt: -0.5,
                     reset: { studio.setMixLevel(4, Self.fresh.volume) },
                     turn: { next in studio.setMixLevel(4, next) }) }.position(x: 1140, y: 208)
        Following { BakeliteDial(title: "GATE", fraction: (studio.shownOrbit(4) - 0.05) / 0.95, reading: percent(studio.shownOrbit(4)), radius: 30, tilt: 0.5,
                     reset: { studio.editOrbit { $0.gate = Self.fresh.gate } },
                     turn: { next in studio.editOrbit { $0.gate = 0.05 + next * 0.95 } }) }.position(x: 1140, y: 362)
        Following { BakeliteDial(title: "TUNE", fraction: (value(1) + 12) / 24,
                     reading: String(format: "%+d st", Int(value(1))), radius: 30, tilt: -0.4, increment: 1 / 24,
                     reset: { studio.editOrbit { $0.values[1] = 0 } },
                     turn: { next in studio.editOrbit { $0.values[1] = (next * 24 - 12).rounded() } }) }.position(x: 1140, y: 506)
        bakeKey(studio.mixMuted(4) ? "MUTED" : "MUTE", lit: studio.mixMuted(4), size: 19) { studio.toggleMixMute(4) }
            .accessibilityLabel("Mute").place(1080, 606, 120, 46)
        BigStart(studio: studio).position(x: 1140, y: 752)
    }
}

/// One page of the melody, a lamp for each note, with accents along the bottom.
private struct MelodyBoard: View {
    let line: OrbitLine
    let page: Int
    let playhead: Int
    let choose: (Int) -> Void

    var body: some View {
        ZStack {
            NeonBoard()
            Canvas { ctx, size in
                func y(_ note: Int) -> CGFloat { 142 - CGFloat(note) * 10.9 }
                func lamp(_ i: Int, _ centre: CGFloat) -> Path {
                    Path(roundedRect: CGRect(x: LampColumns.x(i) + 8, y: centre - 3, width: 30, height: 6), cornerRadius: 3)
                }
                for (text, at, colour) in [("LOW C", y(0), Bake.neonDim), ("E", y(4), Bake.neonDim), ("G", y(7), Bake.neonDim),
                                           ("HIGH C", y(12), Bake.neonDim), ("ACCENT", 164, tone(0xFF9A80))] {
                    ctx.draw(Text(text).font(condensed(13)).foregroundStyle(colour), at: CGPoint(x: 16, y: at), anchor: .leading)
                }
                if playhead >= 0, playhead / 16 == page {
                    ctx.fill(Path(roundedRect: CGRect(x: LampColumns.x(playhead % 16), y: 5, width: LampColumns.cell,
                                                      height: size.height - 10), cornerRadius: 4),
                             with: .color(Bake.neon.opacity(0.15)))
                }
                for i in 0..<16 {
                    let at = page * 16 + i, live = at < line.length
                    let s = line.notes[at]
                    for note in 0...12 {
                        ctx.fill(lamp(i, y(note)), with: .color(tone(0x2B1A12).opacity(live ? 1 : 0.35)))
                        ctx.stroke(lamp(i, y(note)), with: .color(tone(0x4D3020).opacity(live ? 0.8 : 0.2)), lineWidth: 0.8)
                    }
                    ctx.fill(lamp(i, 164), with: .color(tone(0x2B1A12)))
                    guard live, s.gate else { continue }
                    let next = line.notes[(at + 1) % line.length]
                    if s.slide && next.gate {
                        // A tie joins this note to the next, or runs off the edge at the end of a page.
                        var tie = Path()
                        tie.move(to: CGPoint(x: LampColumns.x(i) + 36, y: y(s.note)))
                        let joined = i < 15 && at + 1 < line.length
                        tie.addLine(to: joined ? CGPoint(x: LampColumns.x(i + 1) + 10, y: y(next.note))
                                    : CGPoint(x: LampColumns.x(i) + 50, y: y(s.note)))
                        ctx.stroke(tie, with: .color(Bake.neon), lineWidth: 4)
                    }
                    glow(ctx, lamp(i, y(s.note)), Bake.neon, hot: at == playhead)
                    if s.accent { glow(ctx, lamp(i, 164), Bake.red, hot: at == playhead) }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { point in if let i = LampColumns.step(at: point.x) { choose(page * 16 + i) } }
        // The step keys below say the same thing.
        .accessibilityHidden(true)
    }

    private func glow(_ ctx: GraphicsContext, _ lamp: Path, _ colour: Color, hot: Bool) {
        var lit = ctx
        lit.addFilter(.shadow(color: colour.opacity(0.8), radius: hot ? 7 : 4))
        lit.fill(lamp, with: .color(colour))
        let box = lamp.boundingRect.insetBy(dx: 4, dy: hot ? 1 : 1.7)
        ctx.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(hot ? .white : Bake.neonCore))
    }
}
