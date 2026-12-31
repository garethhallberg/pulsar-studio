import SwiftUI

/// Squelch-03 on the Studio Deck: a big cutoff, a VU meter and the line drawn as a melody.
struct Panel: View {
    let synth: Studio
    @State private var clearing = false
    private let teal = tone(0x12877D)
    private let bay: CGFloat = 404
    private let columns = StepColumns(width: 1192)

    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            voice
            bankRow
            MelodyGlass(synth: synth, columns: columns).place(44, bay + 78, 1192, 112)
            ForEach(0..<16) { i in stepKey(i) }
            DeckPiano(synth: synth).place(44, bay + 288, 486, 106)
            articulation
            DeckTransport(studio: synth, muted: synth.mixMuted(2), mute: { synth.toggleMixMute(2) })
                .place(950, bay + 288, 286, 92)
        }
        .frame(width: Desk.bass.canvas.width, height: Desk.bass.canvas.height)
        .preferredColorScheme(.dark)
        .confirmationDialog("Clear bank " + letters[synth.bank] + "?", isPresented: $clearing) {
            Button("Clear pattern", role: .destructive) { synth.replace(Pattern()) }
        }
    }

    // MARK: Aluminium

    private func dial(_ c: Control, _ x: CGFloat, _ y: CGFloat, radius: CGFloat = 42) -> some View {
        let span = c.range.upperBound - c.range.lowerBound
        return Following { DeckDial(title: c.name.uppercased(), fraction: (synth.shown(c) - c.range.lowerBound) / span,
                        reading: c.display(synth.shown(c)), radius: radius, tint: teal,
                        increment: c.increment / span, reset: { synth.set(c, c.initial) },
                        turn: { next in synth.set(c, c.range.lowerBound + next * span) }) }
            .position(x: x, y: y)
    }

    @ViewBuilder private var voice: some View {
        HStack(spacing: 18) {
            NamePlate(name: "SQUELCH-03", top: tone(0x1C716A), bottom: tone(0x0F4A46))
            Engraved("BASS SYNTHESISER")
        }.frame(width: 560, alignment: .leading).place(44, 34, 560, 44)
        dial(.cutoff, 196, 226, radius: 84)
        dial(.resonance, 420, 160)
        dial(.envelope, 560, 160)
        dial(.decay, 700, 160)
        dial(.accent, 420, 310)
        dial(.drive, 560, 310)
        dial(.tune, 700, 310)
        waveSwitch.place(790, 88, 116, 150)
        VUMeter(channel: 2).place(924, 40, 312, 178)
        counter(.tempo, String(format: "%03d", synth.currentBPM), "BPM").place(924, 252, 95, 84)
        Following { counter(.swing, String(format: "%02d", Int((synth.shown(.swing) * 100).rounded())), "SWING") }
            .place(1036, 252, 76, 84)
        dial(.level, 1180, 290)
    }

    private func counter(_ c: Control, _ text: String, _ label: String) -> some View {
        VStack(spacing: 11) {
            DrumCounter(text: text)
            Engraved(label)
        }.modifier(Adjust(synth: synth, c: c))
    }

    private var waveSwitch: some View {
        let square = synth.shownSquare
        return Button { synth.wave(!square) } label: {
            VStack(spacing: 12) {
                Engraved("SAW").opacity(square ? 0.5 : 1)
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: [tone(0xD7DADE), tone(0xA9AEB5)], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.6)))
                        .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    Circle().fill(RadialGradient(colors: [.black, .black, tone(0x8B9098), tone(0xF1F2F4), tone(0x7D838B)],
                                                 center: .center, startRadius: 0, endRadius: 15))
                        .frame(width: 30, height: 30)
                    Capsule()
                        .fill(LinearGradient(colors: [tone(0x7D838B), .white, tone(0xB3B8BF), tone(0x5C6168)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: 16, height: 40)
                        .shadow(color: .black.opacity(0.45), radius: 4, y: square ? 3 : 8)
                        .offset(y: square ? 18 : -18)
                }.frame(width: 58, height: 84)
                Engraved("SQUARE").opacity(square ? 1 : 0.5)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).animation(.easeOut(duration: 0.08), value: square)
        .help("Switch between saw and square")
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("Waveform").accessibilityValue(square ? "Square" : "Saw")
        .accessibilityAction { synth.wave(!square) }
    }

    // MARK: Bay

    private var bankRow: some View {
        HStack(spacing: 8) {
            DeckBanks(selected: synth.bank, playing: synth.sounding,
                      filled: { synth.patch.banks[$0].notes.contains(where: \.gate) }, choose: synth.choose)
            DeckLength(length: synth.pattern.length, update: synth.length).padding(.leading, 22)
            Spacer(minLength: 0)
            deckKey("COPY") { synth.copy() }.frame(width: 66)
            deckKey("PASTE") { if let line = synth.clipboard { synth.replace(line) } }
                .frame(width: 66).disabled(synth.clipboard == nil)
            deckKey("RANDOMISE") { synth.randomise() }.frame(width: 100)
            deckKey("CLEAR") { clearing = true }.frame(width: 66)
        }.place(44, bay + 20, 1192, 36)
    }

    private func stepKey(_ i: Int) -> some View {
        let s = synth.pattern.notes[i]
        let chosen = i == synth.selected
        let marks = (s.octave > 0 ? "▲" : s.octave < 0 ? "▼" : "") + (s.accent ? " A" : "") + (s.slide ? " ⤴" : "")
        return Button { synth.select(i) } label: {
            VStack(spacing: 3) {
                Following { StepLamp(on: s.gate, playing: synth.head == i) }
                Text(String(format: "%02d", i + 1)).font(mono(14))
                Text(s.gate && !marks.isEmpty ? marks : " ").font(mono(10))
            }
        }
        .buttonStyle(SilverKey(latched: chosen, dimmed: !s.gate))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(chosen ? Metal.lamp : .clear, lineWidth: 3)
            .offset(y: 5).allowsHitTesting(false))
        .disabled(i >= synth.pattern.length)
        .accessibilityLabel("Step \(i + 1), " + (s.gate ? s.label : "rest"))
        .accessibilityValue(s.gate ? [s.octave > 0 ? "Octave up" : s.octave < 0 ? "Octave down" : "",
                                      s.accent ? "Accent" : "", s.slide ? "Slide" : ""]
            .filter { !$0.isEmpty }.joined(separator: ", ") : "")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .place(44 + columns.x(i), bay + 211, columns.cell, 56)
    }

    private func octave(_ amount: Int) {
        synth.edit { $0.octave = $0.octave == amount ? 0 : amount; $0.gate = true }
    }

    private var articulation: some View {
        let s = synth.note
        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                deckKey("◀ STEP") { synth.select(synth.selected - 1) }
                    .accessibilityLabel("Previous step").keyboardShortcut(.leftArrow, modifiers: [])
                deckKey("STEP ▶") { synth.select(synth.selected + 1) }
                    .accessibilityLabel("Next step").keyboardShortcut(.rightArrow, modifiers: [])
                deckKey("OCT −", lit: s.octave < 0) { octave(-1) }
                deckKey("OCT +", lit: s.octave > 0) { octave(1) }
            }
            HStack(spacing: 8) {
                deckKey("REST", lit: !s.gate) { synth.edit { $0.gate.toggle() } }
                deckKey("ACCENT", lit: s.accent) { synth.edit { $0.accent.toggle() } }
                deckKey("SLIDE", lit: s.slide) { synth.edit { $0.slide.toggle() } }
                Text("STEP " + String(format: "%02d", synth.selected + 1)).font(mono(14))
                    .foregroundStyle(Metal.lamp).frame(maxWidth: .infinity)
            }
        }.place(560, bay + 288, 360, 98)
    }
}

/// The pattern as notes on glass. Height follows pitch, a line marks a slide
/// and accents burn brighter. Click a column to choose its step.
private struct MelodyGlass: View {
    let synth: Studio
    let columns: StepColumns

    var body: some View {
        let line = synth.pattern, head = synth.head
        let active = (0..<line.length).filter { line.notes[$0].gate }
        let pitch = active.map { line.notes[$0].note + 12 * line.notes[$0].octave }
        let low = min(0, pitch.min() ?? 0), high = max(low + 12, pitch.max() ?? 12)
        return Canvas { ctx, size in
            func y(_ i: Int) -> CGFloat {
                let n = line.notes[i].note + 12 * line.notes[i].octave
                return size.height - 22 - CGFloat(n - low) / CGFloat(high - low) * (size.height - 44)
            }
            for i in 0...4 {
                let at = 13 + CGFloat(i) * (size.height - 26) / 4
                ctx.fill(Path(CGRect(x: 0, y: at, width: size.width, height: 1)), with: .color(Metal.glassText.opacity(0.1)))
            }
            for i in 1..<4 {
                ctx.fill(Path(CGRect(x: columns.x(i * 4) - 10, y: 0, width: 1, height: size.height)),
                         with: .color(Metal.glassText.opacity(0.12)))
            }
            if head >= 0 {
                ctx.fill(Path(CGRect(x: columns.x(head) - 3, y: 0, width: columns.cell + 6, height: size.height)),
                         with: .color(Metal.lamp.opacity(0.13)))
            }
            for i in active where line.notes[i].slide && i + 1 < line.length && line.notes[i + 1].gate {
                var slide = Path()
                slide.move(to: CGPoint(x: columns.x(i) + columns.cell - 2, y: y(i)))
                slide.addLine(to: CGPoint(x: columns.x(i + 1) + 2, y: y(i + 1)))
                ctx.stroke(slide, with: .color(Metal.lamp.opacity(0.8)), lineWidth: 3)
            }
            for i in active {
                let bar = CGRect(x: columns.x(i), y: y(i) - 4.5, width: columns.cell, height: 9)
                let colour = i == head ? Metal.hot : line.notes[i].accent ? tone(0xFFE2AE) : Metal.lamp
                ctx.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(colour))
                // Keep the name inside the glass at the top of the range.
                let below = y(i) < size.height / 2
                ctx.draw(Text(line.notes[i].label).font(mono(13)).foregroundStyle(Metal.glassText),
                         at: CGPoint(x: columns.x(i) + 1, y: y(i) + (below ? 13 : -13)), anchor: .leading)
            }
        }
        .modifier(SmokedGlass())
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap in
            if let i = columns.step(at: tap.location.x), i < line.length { synth.select(i) }
        })
        .accessibilityElement(children: .ignore).accessibilityLabel("Pattern")
        .accessibilityValue(active.map { "Step \($0 + 1) " + line.notes[$0].label }.joined(separator: ", "))
    }
}

private struct PianoKey: ButtonStyle {
    let dark: Bool
    let lit: Bool
    func makeBody(configuration: Configuration) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 5,
                                           bottomTrailingRadius: 5, topTrailingRadius: 2)
        let colours: [Color] = lit ? [tone(0xFFD58C), Metal.lamp, tone(0xE2962A)]
            : dark ? [tone(0x17181A), tone(0x34363B)] : [tone(0xFFFDF6), tone(0xECE5D3)]
        let down = configuration.isPressed
        return configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background(shape.fill(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom)))
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(dark ? 0.3 : 0.9)).frame(height: 1) }
            .offset(y: down ? 2 : 0)
            .background(shape.fill(dark ? .black : tone(0xA59E8C)).offset(y: dark ? 5 : 4)
                .shadow(color: .black.opacity(dark ? 0.5 : 0), radius: 3, y: 3))
            .contentShape(Rectangle())
    }
}

private struct DeckPiano: View {
    let synth: Studio
    private let white = [0, 2, 4, 5, 7, 9, 11, 12]
    // Each black key sits on the join after this many white keys.
    private let black = [(1, 1), (3, 2), (6, 4), (8, 5), (10, 6)]

    private func key(_ n: Int, dark: Bool) -> some View {
        let lit = synth.note.gate && synth.note.note == n
        return Button { synth.enter(n) } label: {
            Text(dark ? "" : pitches[n]).font(mono(14)).foregroundStyle(Metal.engraving).padding(.bottom, 8)
        }.buttonStyle(PianoKey(dark: dark, lit: lit))
            .accessibilityLabel(n == 12 ? "High C" : pitches[n]).accessibilityAddTraits(lit ? .isSelected : [])
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5).fill(tone(0x0A0A0B))
            ForEach(white.indices, id: \.self) { i in
                key(white[i], dark: false).place(6 + CGFloat(i) * 59.5, 5, 57, 92)
            }
            ForEach(black, id: \.0) { n, join in
                key(n, dark: true).place(6 + CGFloat(join) * 59.5 - 18, 5, 34, 56)
            }
        }
    }
}
