import SwiftUI

// The windows still to be redrawn share these.
let lime = Color(red: 0.73, green: 0.97, blue: 0.29)
let chassis = Color(red: 0.13, green: 0.14, blue: 0.15)

struct TransportButton: View {
    let studio: Studio
    var body: some View {
        if let error = studio.error {
            key("Retry audio", active: true, tint: coral, height: 48) { studio.retry() }
                .frame(width: 124).help(error)
        } else {
            Button { studio.transport() } label: {
                Label(studio.running ? "STOP" : "START", systemImage: studio.running ? "stop.fill" : "play.fill")
                    .font(.system(size: 16, weight: .heavy)).foregroundStyle(ink)
            }
            .buttonStyle(Cap(fill: studio.running ? coral : amber, height: 48))
            .frame(width: 124)
        }
    }
}

/// The studio deck: transport and take on top, then each instrument as a slice of its own panel.
struct Launcher: View {
    @Environment(Studio.self) private var studio
    @Environment(\.openWindow) private var open
    private let bay: CGFloat = 292

    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            header
            StudioGlass().place(34, bay + 20, 552, 104)
            modes
            transport
            rack
            footer
        }
        .frame(width: Desk.studio.canvas.width, height: Desk.studio.canvas.height)
        .preferredColorScheme(.dark)
    }

    // MARK: Aluminium

    @ViewBuilder private var header: some View {
        HStack(spacing: 24) {
            NamePlate(name: "PULSAR", top: tone(0x4A4D52), bottom: tone(0x1D1E21))
            Engraved("STUDIO DECK")
        }.frame(width: 330, alignment: .leading).place(34, 34, 330, 44)
        HStack(spacing: 8) {
            deckKey(studio.audioExport.busy ? "BUSY…" : "WAV", size: 13) { open(id: "export") }
                .help("Export Audio (⇧⌘E)")
            deckKey("OPEN", size: 13) { Task { await studio.openSong() } }.disabled(studio.files.saving)
            deckKey(studio.files.saving ? "SAVING" : "SAVE", size: 13) { Task { await studio.saveSong() } }
                .disabled(studio.files.saving)
        }.place(372, 36, 214, 34)
        VUMeter(channel: 7).place(34, 92, 312, 178)
        counter(.tempo, String(format: "%03d", studio.currentBPM), "BPM").place(368, 92, 100, 84)
        counter(.swing, String(format: "%02d", Int((studio.value(.swing) * 100).rounded())), "SWING")
            .place(368, 184, 100, 84)
        DeckDial(title: "MASTER", fraction: studio.master, reading: "\(Int((studio.master * 100).rounded()))%",
                 radius: 44, tint: tone(0xC9561F), reset: { studio.setMaster(0.75) },
                 turn: { next in studio.setMaster(next) }).position(x: 528, y: 170)
    }

    private func counter(_ c: Control, _ text: String, _ label: String) -> some View {
        VStack(spacing: 11) {
            DrumCounter(text: text)
            Engraved(label)
        }.modifier(Adjust(synth: studio, c: c))
    }

    // MARK: Transport

    private var modes: some View {
        HStack(spacing: 8) {
            ForEach(PlayMode.allCases, id: \.self) { mode in
                deckKey(mode.rawValue.uppercased(), lit: studio.arrangement.mode == mode, size: 14) { studio.mode(mode) }
                    .disabled(mode == .live && studio.arrangement.sections.isEmpty).frame(width: 120)
            }
            deckKey("PLAY TAKE", lit: studio.deck.take?.enabled == true, size: 13) { studio.toggleTake() }
                .disabled(studio.running || studio.deck.take == nil)
                .help("Replay recorded moves when you press Start").padding(.leading, 8)
            deckKey("CLEAR", size: 13) {
                if confirm("Clear the recorded take?", "Clear") { studio.clearTake() }
            }.disabled(studio.running || studio.deck.take == nil).accessibilityLabel("Clear take").frame(width: 62)
        }.place(34, bay + 146, 552, 40)
    }

    private var transport: some View {
        HStack(spacing: 8) {
            Button {
                if studio.deck.recording { studio.transport() }
                else if !(studio.deck.take != nil && studio.deck.replacing && studio.deck.armed.isEmpty)
                            || confirm("Record over every instrument’s moves?", "Record") {
                    studio.recordTake()
                }
            } label: {
                HStack(spacing: 14) {
                    Circle().fill(RadialGradient(colors: [tone(0xFF9D86), tone(0xC9321A), tone(0x7A1608)],
                                                 center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 17))
                        .overlay(Circle().stroke(.black.opacity(0.3), lineWidth: 2)).frame(width: 22, height: 22)
                        .shadow(color: studio.deck.recording ? Metal.hot : .clear, radius: 8)
                    Text(studio.deck.recording ? "RECORDING" : "RECORD").font(mono(16))
                }
            }.buttonStyle(SilverKey(latched: studio.deck.recording)).frame(width: 226)
                .disabled((studio.running && !studio.deck.recording) || studio.error != nil)
                .help("Record your moves. Earlier passes play back. Choose what to record in Song (⌘8).")
            if let error = studio.error {
                Button { studio.retry() } label: { Text("RETRY AUDIO").font(mono(17)) }
                    .buttonStyle(SilverKey(amber: true)).help(error)
            } else {
                Button { studio.transport() } label: {
                    HStack(spacing: 16) {
                        Image(systemName: studio.running ? "stop.fill" : "play.fill").font(.system(size: 24))
                        Text(studio.running ? "STOP" : "START").font(mono(18))
                    }
                }.buttonStyle(SilverKey(latched: studio.running, amber: studio.running))
            }
        }.place(34, bay + 206, 552, 68)
    }

    private func confirm(_ question: String, _ action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = question
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    // MARK: Instruments

    @ViewBuilder private var rack: some View {
        slice(.drums, 0, bank(studio.kit.bank, studio.playingDrums), studio.drumMuted) { studio.muteDrums() }
        slice(.vector, 1, bank(studio.vectorKit.bank, studio.playingVector), studio.vectorMuted) {
            studio.muteDrums(machine: .vector)
        }
        slice(.bass, 2, bank(studio.bank, studio.sounding), studio.muted) { studio.mute() }
        slice(.nova, 3, bank(studio.nova.bank, studio.playingNova), studio.nova.muted) {
            studio.editNova { $0.muted.toggle() }
        }
        slice(.orbit, 4, bank(studio.orbit.bank, studio.playingOrbit), studio.orbit.muted) {
            studio.editOrbit { $0.muted.toggle() }
        }
        slice(.modular, 5, studio.hasPart ? bank(0, studio.playingRack) : "\(studio.rack.wires.count) LEADS",
              studio.rack.bothMuted) { studio.muteRack() }
    }

    /// The bank to show. In a song that's the one sounding. In a pattern it is the one you
    /// chose, with the bank still sounding before it until the bar ends.
    private func bank(_ chosen: Int, _ playing: Int) -> String {
        let heard = letters.indices.contains(playing) ? letters[playing] : nil
        if studio.hasPart { return heard ?? "—" }
        if let heard, playing != chosen { return heard + "→" + letters[chosen] }
        return letters[chosen]
    }

    @ViewBuilder private func slice(_ desk: Desk, _ row: Int, _ bank: String, _ muted: Bool,
                                    _ mute: @escaping () -> Void) -> some View {
        let y = bay + 302 + CGFloat(row) * 64
        Button { open(id: desk.rawValue) } label: { PanelSlice(desk: desk, bank: bank) }
            .buttonStyle(SliceStyle()).help("Open " + desk.title)
            .accessibilityLabel("Open " + desk.title).accessibilityValue(bank)
            .place(34, y, 446, 54)
        Button(action: mute) {
            HStack(spacing: 8) {
                DeckLamp(colour: muted ? Metal.hot : nil, size: 9)
                Text("MUTE")
            }
        }.buttonStyle(DeckKey(size: 13)).accessibilityLabel("Mute " + desk.title)
            .accessibilityAddTraits(muted ? .isSelected : []).place(492, y + 4, 94, 44)
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: 12) {
            destination(.mixer, "⌘7")
            destination(.song, "⌘8")
        }.place(34, bay + 696, 552, 52)
        HStack(spacing: 10) {
            DeckLamp(colour: studio.error == nil ? tone(0x7FD06A) : Metal.hot, size: 9)
            Text(studio.error ?? "CORE AUDIO \(studio.sampleRate) Hz")
            Spacer()
            Text("SPACE  PLAY / STOP").fixedSize()
        }.font(mono(12)).foregroundStyle(Metal.dimText).lineLimit(1).place(36, bay + 770, 548, 20)
    }

    private func destination(_ desk: Desk, _ shortcut: String) -> some View {
        Button { open(id: desk.rawValue) } label: {
            HStack {
                Text(desk.title.uppercased()).font(.system(size: 18, weight: .heavy).width(.expanded)).tracking(1)
                Spacer()
                Text(shortcut).font(mono(14))
            }.padding(.horizontal, 20)
        }.buttonStyle(SilverKey()).accessibilityLabel("Open " + desk.title)
    }
}

/// Song, take and beat on smoked glass.
private struct StudioGlass: View {
    @Environment(Studio.self) private var studio
    private var song: Arrangement { studio.arrangement }

    var body: some View {
        let now = readout
        VStack(spacing: 8) {
            HStack {
                Text((studio.files.dirty ? "● " : "") + (studio.files.document?.name ?? "Local session"))
                    .truncationMode(.middle).foregroundStyle(tone(0xC9A878))
                Spacer(minLength: 14)
                Text(take).foregroundStyle(studio.deck.recording ? Metal.hot : tone(0xC9A878)).layoutPriority(1)
            }.font(mono(13))
            HStack(alignment: .firstTextBaseline) {
                Text(now.title).font(mono(23)).foregroundStyle(tone(0xFFCF7A)).layoutPriority(1)
                Spacer(minLength: 14)
                if let problem = studio.files.recoveryError {
                    Text(problem).font(mono(13)).foregroundStyle(Metal.hot).help(problem)
                } else {
                    Text(now.detail).font(mono(13)).foregroundStyle(tone(0xE9CF9F))
                }
            }.minimumScaleFactor(0.75)
            HStack(spacing: 6) {
                ForEach(0..<16) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Metal.lamp.opacity(beat == i ? 1 : i % 4 == 0 ? 0.4 : 0.16)).frame(height: 10)
                }
            }.accessibilityHidden(true)
        }
        .lineLimit(1).padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity).modifier(SmokedGlass())
    }

    private var beat: Int { studio.globalStep >= 0 ? studio.globalStep % 16 : -1 }

    private var take: String {
        if studio.deck.recording { return "● Pass \((studio.deck.take?.passes ?? 0) + 1), bar \(max(0, studio.globalStep) / 16 + 1)" }
        if let notice = studio.deck.notice { return notice }
        guard let take = studio.deck.take else { return "No take" }
        return (studio.deck.playing ? "Playing " : "") + String(take.events.count) + " moves"
    }

    private var readout: (title: String, detail: String) {
        let mode = song.mode.rawValue.uppercased()
        if song.mode == .pattern { return (mode, "Loop the selected banks") }
        if song.mode == .song && song.order.isEmpty { return (mode, "No song order, looping panel banks") }
        if studio.running && !studio.hasPart { return (mode, "Waiting for the next bar…") }
        guard let section = studio.currentSection, song.sections.indices.contains(section) else { return (mode, "") }
        let part = song.sections[section]
        let bar = "Bar \(studio.barIndex + 1)/\(part.bars)"
        if !part.hasNativePart { return (part.name, bar + " · Everyone sits out") }
        if song.mode == .song {
            let index = studio.orderIndex
            let next = song.sections[song.order[(index + 1) % song.order.count]].name
            return (part.name, "\(index + 1)/\(song.order.count) · \(bar) · Next \(next)")
        }
        return (part.name, song.cue != section ? bar + " · Queued " + song.sections[song.cue].name : bar + " · Looping")
    }
}

/// A strip of the instrument's own panel, with its name, a few of its controls and its bank.
private struct PanelSlice: View {
    let desk: Desk
    let bank: String
    private var metal: Bool { desk == .drums || desk == .bass }

    var body: some View {
        HStack(spacing: 11) {
            PanelScrew(angle: 40)
            title
            Spacer(minLength: 0)
            controls
            Text(bank).font(mono(17)).fixedSize().foregroundStyle(Metal.lamp).padding(.horizontal, 8).frame(minWidth: 34, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0C0A07)))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.25)))
            Text(shortcut).font(mono(13)).foregroundStyle(metal ? Metal.engraving : Bake.print)
            PanelScrew(angle: 125)
        }
        .lineLimit(1).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { surface }
    }

    private var shortcut: String {
        switch desk {
        case .drums: "⌘1"
        case .vector: "⌘2"
        case .bass: "⌘3"
        case .nova: "⌘4"
        case .orbit: "⌘5"
        default: "⌘6"
        }
    }

    @ViewBuilder private var surface: some View {
        switch desk {
        case .vector: EnamelFace(top: tone(0x4A7FA6), bottom: tone(0x234A69))
        case .nova: EnamelFace(top: tone(0x87486B), bottom: tone(0x4A2039))
        case .orbit: EnamelFace(top: tone(0xA5492F), bottom: tone(0x642414))
        case .modular: Oak(top: tone(0x7D4E2E), bottom: tone(0x4B2B17))
        default: BrushedPlate()
        }
    }

    @ViewBuilder private var title: some View {
        let name = desk.title.uppercased()
        switch desk {
        case .drums: plate(name, tone(0x6F8A17), tone(0x46590C))
        case .bass: plate(name, tone(0x1C716A), tone(0x0F4A46))
        case .modular:
            Text(name).font(.system(size: 17, weight: .heavy).width(.expanded)).fixedSize()
                .foregroundStyle(Bake.print).shadow(color: .black.opacity(0.5), radius: 1, y: 1)
        default:
            Text(name).font(condensed(27, .bold)).tracking(3).fixedSize()
                .foregroundStyle(Bake.print).shadow(color: .black.opacity(0.5), radius: 1, y: 1)
        }
    }

    private func plate(_ name: String, _ top: Color, _ bottom: Color) -> some View {
        Text(name).font(.system(size: 15, weight: .heavy).width(.expanded)).tracking(1).fixedSize()
            .foregroundStyle(tone(0xF4F5F6)).padding(.horizontal, 10).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)))
            .shadow(color: .black.opacity(0.4), radius: 1, y: 1)
    }

    /// Drawn to suggest the panel. They don't follow its settings.
    private var controls: some View {
        Canvas { ctx, _ in
            for i in 0..<4 {
                let x = 10 + CGFloat(i) * 24
                func disc(_ r: CGFloat, _ y: CGFloat = 20) -> Path {
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                }
                switch desk {
                case .nova, .orbit:
                    ctx.fill(Path(roundedRect: CGRect(x: x - 2, y: 3, width: 4, height: 34), cornerRadius: 2), with: .color(.black))
                    let y: CGFloat = [9, 19, 14, 23][i]
                    ctx.fill(Path(roundedRect: CGRect(x: x - 8, y: y, width: 16, height: 9), cornerRadius: 2), with: .color(tone(0xEFDFB4)))
                case .modular:
                    ctx.fill(disc(8), with: .color(tone(0xC9CDD2)))
                    ctx.fill(disc(7), with: .color([tone(0xE8A02C), tone(0x7A5BD0), tone(0xD2542F), tone(0x2F9AA3)][i]))
                    ctx.fill(disc(3.5), with: .color(.black))
                default:
                    let cream = desk == .vector
                    ctx.fill(disc(9, 23), with: .color(.black.opacity(0.35)))
                    ctx.fill(disc(9), with: .color(cream ? tone(0xEFDFB4) : tone(0x1B1C1F)))
                    if !cream { ctx.fill(disc(6), with: .color(tone(0xC3C7CD))) }
                    ctx.fill(Path(CGRect(x: x - 1, y: 12, width: 2, height: 8)), with: .color(cream ? Bake.brown : tone(0x1B1C1F)))
                }
            }
        }.frame(width: 92, height: 40)
    }
}

private struct SliceStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        return configuration.label
            .clipShape(shape)
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .black.opacity(0.25)],
                                                       startPoint: .top, endPoint: .bottom)))
            .offset(y: configuration.isPressed ? 3 : 0)
            .background(shape.fill(.black.opacity(0.75)).offset(y: 5)
                .shadow(color: .black.opacity(0.5), radius: 4, y: 3))
            .contentShape(Rectangle())
    }
}
