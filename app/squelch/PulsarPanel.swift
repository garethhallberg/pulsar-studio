import SwiftUI

/// Pulsar-16 on the Studio Deck. Every voice has its own knobs on the panel,
/// so balancing the kit never needs a voice to be selected first.
struct PulsarPanel: View {
    private static let fresh = Kit()
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var touched: Touch?
    @State private var clearing = false
    private let machine = DrumMachine.pulsar
    private let green = tone(0x7D9C1A)
    private let bay: CGFloat = 388
    private let columns = StepColumns(width: 1108)

    private enum Field: CaseIterable {
        case level, tune, decay
        var path: WritableKeyPath<Voice, Double> {
            switch self {
            case .level: \.level
            case .tune: \.tune
            case .decay: \.decay
            }
        }
        func name(_ row: Int) -> String {
            switch self {
            case .level: "LEVEL"
            case .tune: "TUNE"
            case .decay: row == 1 ? "SNAPPY" : "DECAY"
            }
        }
        func reading(_ v: Double) -> String {
            self == .tune ? String(format: "%+d st", Int(((v * 2 - 1) * 7).rounded())) : "\(Int((v * 100).rounded()))%"
        }
    }
    private struct Touch: Equatable {
        let row: Int
        let field: Field
    }

    private var kit: Kit { studio.kit }
    private var line: Rhythm { kit.current }
    private var playhead: Int { studio.drumHead }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            header
            strips
            bankRow
            grid
            Text(machine.ids[selected]).font(mono(24)).foregroundStyle(Metal.lamp)
                .accessibilityLabel(machine.voices[selected] + " steps").place(44, bay + 278, 60, 40)
            steps
            Text("KIT LEVEL").font(mono(12)).tracking(2).foregroundStyle(Metal.dimText)
                .place(40, bay + 358, 100, 36)
            Following { DeckFader(title: "Kit level", value: studio.mixLevel(0)) { studio.setMixLevel(0, $0) } }
                .place(150, bay + 358, 300, 36)
            DeckTransport(studio: studio, muted: studio.mixMuted(0), mute: { studio.toggleMixMute(0) }, muteWidth: 120)
                .place(836, bay + 350, 400, 50)
        }
        .frame(width: Desk.drums.canvas.width, height: Desk.drums.canvas.height)
        .preferredColorScheme(.dark)
        .confirmationDialog("Clear Pulsar-16 bank " + letters[kit.bank] + "?", isPresented: $clearing) {
            Button("Clear pattern", role: .destructive) { studio.replaceDrums(Rhythm()) }
        }
    }

    // MARK: Aluminium

    @ViewBuilder private var header: some View {
        HStack(spacing: 18) {
            NamePlate(name: "PULSAR-16", top: tone(0x6F8A17), bottom: tone(0x46590C))
            Engraved("ANALOGUE RHYTHM UNIT")
        }.frame(width: 560, alignment: .leading).place(44, 30, 560, 44)
        readout.place(640, 30, 400, 44)
        HStack(spacing: 12) {
            Engraved("BPM")
            DrumCounter(text: String(format: "%03d", studio.currentBPM))
        }.modifier(Adjust(synth: studio, c: .tempo)).place(1084, 26, 152, 52)
    }

    /// Shows the knob under the pointer, or the selected voice when nothing is touched.
    private var readout: some View {
        let row = touched?.row ?? selected, field = touched?.field
        return HStack {
            Text(machine.voices[row].uppercased()).foregroundStyle(Metal.glassText)
            Spacer()
            Following { Text(detail(row, field)).foregroundStyle(Metal.lamp) }
        }.font(mono(15)).lineLimit(1).padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity).modifier(SmokedGlass())
            .accessibilityHidden(true)
    }

    private func detail(_ row: Int, _ field: Field?) -> String {
        let voice = studio.shownVoice(row)
        if let field { return field.name(row) + "  " + field.reading(voice[keyPath: field.path]) }
        if row == 11 { return Field.level.reading(voice.level) }
        return Field.allCases.map { $0.reading(voice[keyPath: $0.path]) }.joined(separator: "  ")
    }

    private func strip(_ row: Int) -> CGFloat { 128 + 92.33 * (CGFloat(row) + 0.5) }

    @ViewBuilder private var strips: some View {
        Engraved("LEVEL").frame(width: 80, alignment: .leading).place(44, 124, 80, 20)
        Engraved("TUNE").frame(width: 80, alignment: .leading).place(44, 200, 80, 20)
        Engraved("DECAY").frame(width: 80, alignment: .leading).place(44, 276, 80, 20)
        ForEach(1..<12) { row in
            HStack(spacing: 0) {
                Rectangle().fill(.black.opacity(0.22))
                Rectangle().fill(.white.opacity(0.6))
            }.place(strip(row) - 46.5, 104, 2, 214).allowsHitTesting(false)
        }
        ForEach(0..<12) { row in
            knob(row, .level, 134)
            if row < 11 {
                knob(row, .tune, 210)
                knob(row, .decay, 286)
            }
            voiceKey(row)
        }
        VStack(spacing: 4) {
            Engraved("LIFTS", size: 11)
            Engraved("EVERY HIT", size: 11)
        }.place(strip(11) - 44, 196, 88, 36).allowsHitTesting(false)
    }

    private func knob(_ row: Int, _ field: Field, _ y: CGFloat) -> some View {
        let initial = Self.fresh.settings[row][keyPath: field.path]
        let touch = Touch(row: row, field: field)
        return Following { DeckDial(title: machine.voices[row] + " " + field.name(row).lowercased(),
                        fraction: studio.shownVoice(row)[keyPath: field.path],
                        reading: field.reading(studio.shownVoice(row)[keyPath: field.path]), radius: 22, tint: green, caption: false,
                        reset: { studio.voice(row, field.path, initial) },
                        watch: { over in
                            if over { touched = touch } else if touched == touch { touched = nil }
                        },
                        turn: { next in studio.voice(row, field.path, next) }) }
            .position(x: strip(row), y: y)
    }

    private func voiceKey(_ row: Int) -> some View {
        let sounding = playhead >= 0 && line.on(row, playhead)
        return Button {
            selected = row
            studio.hit(row)
        } label: {
            HStack(spacing: 9) {
                DeckLamp(colour: sounding ? Metal.hot : nil, socket: row == selected)
                Text(machine.ids[row])
            }
        }.buttonStyle(DeckKey(lit: row == selected, size: 16))
            .help("Play \(machine.voices[row].lowercased()) and edit its steps")
            .accessibilityLabel(machine.voices[row]).accessibilityAddTraits(row == selected ? .isSelected : [])
            .place(strip(row) - 40, 328, 80, 40)
    }

    // MARK: Bay

    private var bankRow: some View {
        HStack(spacing: 8) {
            DeckBanks(selected: kit.bank, playing: studio.playingDrums,
                      filled: { b in kit.banks[b].rows.contains { $0 != 0 } }, choose: { studio.chooseDrums($0) })
            DeckLength(length: line.length, update: { studio.drumLength($0) }).padding(.leading, 22)
            Spacer(minLength: 0)
            deckKey("COPY") { studio.drumClipboard = line }.frame(width: 66)
            deckKey("PASTE") { if let rhythm = studio.drumClipboard { studio.replaceDrums(rhythm) } }
                .frame(width: 66).disabled(studio.drumClipboard == nil)
            deckKey("CLEAR") { clearing = true }.frame(width: 66)
        }.place(44, bay + 20, 1192, 36)
    }

    private var grid: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(0..<12) { row in
                HStack(spacing: 6) {
                    Image(systemName: "play.fill").font(.system(size: 7)).opacity(row == selected ? 1 : 0)
                    Text(machine.ids[row]).font(mono(12))
                }.foregroundStyle(row == selected ? Metal.lamp : tone(0xC9A878))
                    .frame(width: 60, alignment: .leading)
                    .place(10, 5 + CGFloat(row) * 13.6, 60, 14).accessibilityHidden(true)
                ForEach(0..<16) { i in
                    cell(row, i).place(84 + columns.x(i), 5 + CGFloat(row) * 13.6, columns.cell, 13.6)
                }
                slide(row).place(84, 5 + CGFloat(row) * 13.6, columns.width, 13.6)
            }
        }.modifier(SmokedGlass()).place(44, bay + 78, 1192, 174)
    }

    @ViewBuilder private var steps: some View {
        ForEach(0..<16) { i in stepKey(i) }
        slide(selected).place(128, bay + 272, columns.width, 56)
    }

    private func slide(_ row: Int) -> some View {
        StepSlide(cell: columns.cell, left: columns.x) { i, first in studio.toggle(row, i, audition: first) }
    }

    private func cell(_ row: Int, _ i: Int) -> some View {
        let on = line.on(row, i), head = playhead == i
        let colour: Color = on ? (head ? Metal.hot : row == 11 ? tone(0xFFE2AE) : Metal.lamp)
            : Metal.lamp.opacity(head ? 0.36 : row == selected ? 0.24 : 0.1)
        return Button { studio.toggle(row, i) } label: {
            RoundedRectangle(cornerRadius: 2).fill(colour).padding(.vertical, 1.8).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(i >= line.length).opacity(i >= line.length ? 0.25 : 1)
            .accessibilityLabel("\(machine.voices[row]) step \(i + 1)").accessibilityAddTraits(on ? .isSelected : [])
    }

    private func stepKey(_ i: Int) -> some View {
        let on = line.on(selected, i)
        return Button { studio.toggle(selected, i) } label: {
            VStack(spacing: 7) {
                StepLamp(on: on, playing: playhead == i)
                Text(String(format: "%02d", i + 1))
            }
        }.buttonStyle(SilverKey(latched: on))
            .disabled(i >= line.length)
            .accessibilityLabel("\(machine.voices[selected]) step \(i + 1)").accessibilityAddTraits(on ? .isSelected : [])
            .place(128 + columns.x(i), bay + 272, columns.cell, 52)
    }
}
