import SwiftUI

private let sectionColours = [tone(0x5B93BD), tone(0x8FB02A), tone(0xE8A02C), tone(0xA184EE), tone(0xE8603F),
                              tone(0x3FB0B8), tone(0xD0699A), tone(0xB58A5C)]
private func colour(_ section: Int) -> Color { sectionColours[section % sectionColours.count] }

private extension Lane {
    var paint: (top: Color, bottom: Color) {
        switch self {
        case .pulsar: (tone(0x6F8A17), tone(0x46590C))
        case .vector: (tone(0x2A74A8), tone(0x143F60))
        case .squelch: (tone(0x1C716A), tone(0x0F4A46))
        case .nova: (tone(0xA03A6B), tone(0x611C3D))
        case .orbit: (tone(0xC25130), tone(0x76270F))
        case .modular: (tone(0x7D4E2E), tone(0x4B2B17))
        case .mixer: (tone(0x4A4D52), tone(0x1D1E21))
        }
    }
}

private struct LanePlate: View {
    let lane: Lane
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        Text(lane.title.uppercased()).font(.system(size: 12, weight: .heavy)).tracking(0.3).lineLimit(1)
            .foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 0, y: 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(LinearGradient(colors: [lane.paint.top, lane.paint.bottom], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .center)))
            .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
    }
}

/// Where each part of the order sits on the timeline, in bars, seconds and points.
struct SongLayout {
    static let view: CGFloat = 920
    /// The least width a part can have and still be easy to click and drag.
    static let narrowest: CGFloat = 44
    let starts: [Int]
    let bars: Int
    /// The timeline also covers a take that runs past the end of the order.
    let span: Int
    let scale: CGFloat
    let map: TempoMap
    /// The left edge of each part, then the right edge of the last.
    private let edges: [CGFloat]
    var width: CGFloat { x(bar: Double(span)) }

    init(song: Arrangement, map: TempoMap, reach: Int) {
        let lengths = song.order.map { song.sections[$0].bars }
        var at = 0
        var starts = [Int]()
        for length in lengths {
            starts.append(at)
            at += length
        }
        self.starts = starts
        self.map = map
        bars = at
        span = max(at, reach, 1)
        // The whole song fits in view unless its shortest part would be too narrow to click.
        // Past three times that size, only the short parts are widened.
        let fit = Self.view / CGFloat(span)
        let scale = max(fit, min(Self.narrowest / CGFloat(max(1, lengths.min() ?? span)), fit * 3))
        self.scale = scale
        edges = lengths.reduce(into: [0]) { edges, length in
            edges.append((edges.last ?? 0) + max(Self.narrowest, CGFloat(length) * scale))
        }
    }

    func width(of part: Int) -> CGFloat { edges[part + 1] - edges[part] }

    func x(bar: Double) -> CGFloat {
        guard bar < Double(bars), let i = starts.lastIndex(where: { Double($0) <= bar }) else {
            return (edges.last ?? 0) + CGFloat(bar - Double(bars)) * scale
        }
        let length = (i + 1 < starts.count ? starts[i + 1] : bars) - starts[i]
        return edges[i] + width(of: i) * CGFloat(bar - Double(starts[i])) / CGFloat(max(1, length))
    }

    func x(step: Double) -> CGFloat { x(bar: step / 16) }

    /// How long one part of the order lasts, including any tempo it inherits.
    func lasts(_ part: Int) -> String {
        TempoMap.clock(seconds(part))
    }

    private func seconds(_ part: Int) -> Double {
        let end = part + 1 < starts.count ? starts[part + 1] : bars
        return map.seconds(to: Double(end * 16)) - map.seconds(to: Double(starts[part] * 16))
    }

    /// How long a section lasts wherever it plays. It can differ from place to place, because a
    /// section without a tempo carries on at the one before it. Nil if it isn't in the song.
    func lasts(section: Int, in order: [Int]) -> String? {
        let lengths = order.indices.filter { order[$0] == section }.map(seconds)
        guard let least = lengths.min(), let most = lengths.max() else { return nil }
        let short = TempoMap.clock(least), long = TempoMap.clock(most)
        return short == long ? short : short + "–" + long
    }

    func time(bar: Int) -> String { TempoMap.clock(map.seconds(to: Double(bar * 16))) }
}

struct SongPanel: View {
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var occurrence: Int?
    @State private var target: Int?
    @State private var deleting = false
    private let bay: CGFloat = 160
    private let lower: CGFloat = 646
    private var song: Arrangement { studio.arrangement }
    private var deck: TakeDeck { studio.deck }
    private var index: Int { occurrence ?? -1 }
    private var valid: Bool { song.order.indices.contains(index) }

    private var layout: SongLayout {
        // A pass in Pattern mode can outrun the order, so give it room as it goes.
        let live = deck.recording ? studio.globalStep / 16 + 1 : 0
        return SongLayout(song: song, map: studio.tempoMap, reach: max(deck.take?.bars ?? 0, live))
    }

    var body: some View {
        let layout = self.layout
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            header(layout)
            orderTools(layout)
            lanes
            timeline(layout).place(300, bay + 62, 936, 346)
            passes
            Rectangle().fill(.black).overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.14)).frame(height: 1) }
                .place(0, lower, 1280, 2)
            sections(layout)
            if song.sections.indices.contains(selected) {
                inspector(song.sections[selected], at: selected, layout).id(selected).place(324, lower + 16, 912, 350)
            } else {
                empty.place(324, lower + 16, 912, 350)
            }
        }
        .frame(width: Desk.song.canvas.width, height: Desk.song.canvas.height)
        .preferredColorScheme(.dark)
        .onChange(of: studio.files.sessionID, initial: true) { _, _ in
            selected = song.order.first ?? 0
            occurrence = song.order.isEmpty ? nil : 0
            deleting = false
        }
    }

    // MARK: Aluminium

    @ViewBuilder private func header(_ layout: SongLayout) -> some View {
        NamePlate(name: "SONG", top: tone(0x4A4D52), bottom: tone(0x1D1E21))
            .frame(width: 150, alignment: .leading).place(44, 26, 150, 44)
        Text((studio.files.document?.name ?? "Local session") + (studio.files.dirty ? " •" : ""))
            .font(mono(13)).foregroundStyle(Metal.engraving).lineLimit(2)
            .frame(width: 160, alignment: .leading).place(196, 26, 160, 44)
        HStack(spacing: 8) {
            ForEach(PlayMode.allCases, id: \.self) { mode in
                deckKey(mode.rawValue.uppercased(), lit: song.mode == mode, size: 13) { studio.mode(mode) }
                    .disabled(mode == .live && song.sections.isEmpty)
            }
        }.place(44, 98, 298, 38)
        SongClock(length: layout.bars == 0 ? "00:00" : padded(layout.time(bar: layout.bars)), layout: layout.map, bars: layout.bars)
            .place(362, 24, 586, 100)
        Button { studio.pressRecord() } label: {
            HStack(spacing: 11) {
                Circle().fill(RadialGradient(colors: deck.recording ? [.white, tone(0xFFD0C4), tone(0xFF9D86)]
                                                : [tone(0xFF9D86), tone(0xC9321A), tone(0x7A1608)],
                                             center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 14))
                    .frame(width: 18, height: 18)
                Text("REC").font(mono(16))
            }
        }.buttonStyle(SilverKey(latched: deck.recording, alarm: deck.recording))
            .disabled((studio.running && !deck.recording) || studio.error != nil)
            .help(deck.recording ? "Stop and keep this pass" : "Record a pass. Earlier moves play back.")
            .accessibilityLabel(deck.recording ? "Stop recording" : "Record a pass").place(956, 24, 128, 60)
        TransportKey(studio: studio).place(1092, 24, 144, 60)
        deckKey(studio.files.saving ? "SAVING" : "SAVE") { Task { await studio.saveSong() } }
            .disabled(studio.files.saving).place(1170, 108, 66, 32)
    }

    private func padded(_ clock: String) -> String { clock.count < 5 ? "0" + clock : clock }

    // MARK: Order

    private func select(_ section: Int, at position: Int? = nil) {
        selected = section
        occurrence = position
    }

    private func move(_ from: Int, _ to: Int) {
        guard song.order.indices.contains(from), song.order.indices.contains(to) else { return }
        studio.arrange { $0.move(from, to: to) }
        select(song.order[to], at: to)
    }

    private func insert(_ section: Int, at position: Int) {
        guard song.order.count < 64, song.sections.indices.contains(section) else { return }
        studio.arrange { $0.insert(section, at: position) }
        select(section, at: position)
    }

    @ViewBuilder private func orderTools(_ layout: SongLayout) -> some View {
        HStack(spacing: 22) {
            Text("ORDER").foregroundStyle(Metal.dimText)
            Text("\(song.order.count) PARTS")
            Text("\(layout.bars) BARS")
            Text(layout.time(bar: layout.bars))
        }.font(mono(14)).tracking(1).foregroundStyle(tone(0xFFCF7A)).lineLimit(1)
            .frame(width: 560, alignment: .leading).place(44, bay + 14, 560, 28)
        HStack(spacing: 8) {
            deckKey("◀ EARLIER") { move(index, index - 1) }.keyboardShortcut(.leftArrow, modifiers: .command)
                .disabled(!valid || index == 0).frame(width: 100)
            deckKey("LATER ▶") { move(index, index + 1) }.keyboardShortcut(.rightArrow, modifiers: .command)
                .disabled(!valid || index + 1 >= song.order.count).frame(width: 92)
            deckKey("REPEAT") { insert(selected, at: index + 1) }.keyboardShortcut("d")
                .disabled(!valid || song.order.count >= 64).frame(width: 80)
            deckKey("REMOVE") {
                guard valid else { return }
                let i = index
                studio.arrange { $0.order.remove(at: i) }
                occurrence = nil
            }.keyboardShortcut(.delete, modifiers: .command).disabled(!valid).frame(width: 80)
        }.place(860, bay + 12, 376, 32)
    }

    private func timeline(_ layout: SongLayout) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    LaneDrawing(take: deck.take, sketches: deck.sketches, layout: layout, order: song.order)
                    times(layout)
                    if song.order.isEmpty {
                        Text("Build a section below, then + ADD TO SONG").font(mono(13)).foregroundStyle(tone(0xA08A68))
                            .place(12, 18, 500, 50)
                    } else {
                        HStack(spacing: 0) {
                            ForEach(song.order.indices, id: \.self) { i in
                                block(i, section: song.order[i], layout: layout).id(i)
                            }
                        }.frame(width: layout.x(bar: Double(layout.bars)), height: 50, alignment: .leading).offset(y: 18)
                    }
                    SongPlayhead(layout: layout)
                }.frame(width: layout.width, height: 330, alignment: .topLeading)
            }
            .scrollIndicators(.hidden)
            .onChange(of: studio.running) { _, playing in
                if playing && song.mode == .song { proxy.scrollTo(studio.orderIndex, anchor: .leading) }
            }
            .onChange(of: studio.orderIndex) { _, i in
                if song.mode == .song && studio.running { proxy.scrollTo(i) }
            }
            .onChange(of: occurrence) { _, i in if let i { proxy.scrollTo(i) } }
        }
        .padding(8).modifier(SmokedGlass())
    }

    private func times(_ layout: SongLayout) -> some View {
        Canvas { ctx, size in
            var clear: CGFloat = 0
            let total = layout.time(bar: layout.bars)
            let end = layout.x(bar: Double(layout.bars))
            for bar in layout.starts {
                let x = layout.x(bar: Double(bar))
                // Skip a time that would run into the one before it or the total.
                guard x >= clear, x + 80 < end || bar == 0 else { continue }
                ctx.draw(Text(layout.time(bar: bar)).font(mono(12)).foregroundStyle(tone(0xC9A878)),
                         at: CGPoint(x: x + 2, y: 8), anchor: .leading)
                clear = x + 44
            }
            if layout.bars > 0 {
                ctx.draw(Text(total).font(mono(12)).foregroundStyle(tone(0xFFCF7A)), at: CGPoint(x: end - 4, y: 8), anchor: .trailing)
            }
        }.frame(width: layout.width, height: 18).allowsHitTesting(false).accessibilityHidden(true)
    }

    private func block(_ i: Int, section: Int, layout: SongLayout) -> some View {
        let part = song.sections[section], tint = colour(section)
        let width = layout.width(of: i)
        let playing = song.mode == .song && studio.hasPart && studio.orderIndex == i
        let cued = studio.playback.cuedEntry == i
        let canSeek = song.mode == .song && !deck.recording
        let token = studio.files.sessionID.uuidString + "/"
        let lasts = layout.lasts(i)
        let ink = playing ? tone(0x140D22) : tone(0xFFF3D6)
        return Button { select(section, at: i) } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if cued { Image(systemName: "play").font(.system(size: 10)) }
                    Text(part.name.uppercased()).font(mono(13))
                }
                Text(width > 118 ? "\(part.bars) bars · \(lasts)" : width > 72 ? "\(part.bars) · \(lasts)" : "\(part.bars)")
                    .font(mono(12)).opacity(0.85)
            }.lineLimit(1).foregroundStyle(ink).padding(.horizontal, width > 60 ? 9 : 4).padding(.top, 5)
                .frame(width: max(1, width - 3), height: 50, alignment: .leading)
                .background(tint.opacity(playing ? 1 : 0.32))
                .overlay(alignment: .top) { Rectangle().fill(tint).frame(height: 5) }
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(target == i || cued ? Metal.lamp : index == i ? tone(0xFFF3D6) : .clear, lineWidth: 2))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).frame(width: width, alignment: .leading)
            .simultaneousGesture(TapGesture(count: 2).onEnded {
                select(section, at: i)
                studio.seekSong(to: i)
            })
            .help(canSeek ? "\(part.name), \(lasts). Double-click to start here. Drag to reorder."
                    : "\(part.name), \(lasts). Drag to reorder.")
            .accessibilityLabel("Part \(i + 1), \(part.name), \(part.bars) bars")
            .draggable(token + String(i))
            .dropDestination(for: String.self) { items, _ in
                guard let value = items.first, value.hasPrefix(token),
                      let from = Int(value.dropFirst(token.count)), song.order.indices.contains(from) else { return false }
                move(from, i)
                return true
            } isTargeted: { over in target = over ? i : nil }
    }

    // MARK: Recorded moves

    @ViewBuilder private var lanes: some View {
        Text("RECORDED\nMOVES").font(mono(13)).tracking(2).lineSpacing(3).foregroundStyle(Metal.bone).place(44, bay + 92, 124, 44)
        Text("ARM").font(mono(12)).tracking(1).foregroundStyle(tone(0xFF9A80)).place(176, bay + 118, 48, 18)
        Text("PLAY").font(mono(12)).tracking(1).foregroundStyle(tone(0xFFCF7A)).place(228, bay + 118, 56, 18)
        ForEach(Lane.allCases, id: \.self) { lane in
            let y = bay + 146 + CGFloat(lane.rawValue) * 36
            let armed = deck.armed.contains(lane)
            let filled = !(deck.take?.events.isEmpty ?? true) && laneFilled(lane)
            let on = filled && deck.take?.off.contains(lane) == false
            LanePlate(lane: lane).help(lane == .mixer ? "Mixer settings, levels, mutes, tempo and section changes" : lane.title)
                .place(44, y + 5, 124, 26)
            Button { studio.arm(lane) } label: {
                Circle().fill(armed ? tone(0xFF4A2A) : tone(0x4A1C14))
                    .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(armed ? 0.8 : 0.3), .clear],
                                                          center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 8)))
                    .frame(width: 16, height: 16).shadow(color: armed ? Metal.hot : .clear, radius: 7)
            }.buttonStyle(DeckKey()).disabled(deck.recording).help("Record \(lane.title) on the next pass")
                .accessibilityLabel("Arm " + lane.title).accessibilityAddTraits(armed ? .isSelected : []).place(184, y + 3, 32, 28)
            Button { studio.toggleLane(lane) } label: { Image(systemName: "play.fill").font(.system(size: 11)) }
                .buttonStyle(DeckKey(lit: on)).disabled(!filled || studio.running)
                .help(on ? "Leave these moves out" : "Play these moves back")
                .accessibilityLabel("Play \(lane.title) moves").accessibilityAddTraits(on ? .isSelected : []).place(236, y + 3, 40, 28)
        }
    }

    private func laneFilled(_ lane: Lane) -> Bool {
        let sketches = deck.sketches
        guard sketches.indices.contains(lane.rawValue) else { return false }
        return !sketches[lane.rawValue].isEmpty
    }

    @ViewBuilder private var passes: some View {
        HStack(spacing: 12) {
            DeckLamp(colour: deck.recording ? Metal.hot : nil, size: 12)
            Text(status).font(mono(14)).foregroundStyle(Metal.glassText).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }.padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity).modifier(SmokedGlass())
            .place(44, bay + 424, 560, 40)
        Text("NEW MOVES").font(mono(12)).tracking(1).foregroundStyle(Metal.dimText).lineLimit(1).place(616, bay + 432, 90, 24)
        deckKey("ADD", lit: !deck.replacing) { deck.replacing = false }.disabled(deck.recording)
            .help("Keep the old moves. A knob you turn takes its new moves while you turn it.").place(712, bay + 427, 74, 34)
        deckKey("REPLACE", lit: deck.replacing) { deck.replacing = true }.disabled(deck.recording)
            .help("Record over the armed rows from where you start to where you stop, including an instrument’s own level and mute.").place(794, bay + 427, 84, 34)
        deckKey("UNDO PASS") { studio.undoPass() }.disabled(studio.running || !deck.canUndo)
            .help("Go back to the take before the last pass or clear").place(900, bay + 427, 106, 34)
        deckKey("PLAY TAKE", lit: deck.take?.enabled == true) { studio.toggleTake() }
            .disabled(studio.running || deck.take == nil).help("Replay the recorded moves when you press Start")
            .place(1014, bay + 427, 106, 34)
        deckKey("CLEAR TAKE") { studio.clearTake() }.disabled(studio.running || deck.take == nil)
            .help("Remove every recorded move. Undo Pass brings them back.").place(1128, bay + 427, 108, 34)
    }

    private var status: String {
        let names = Lane.allCases.filter { deck.armed.contains($0) }.map(\.title).joined(separator: ", ")
        if deck.recording {
            let others = deck.playing && deck.take != nil ? ", the rest playing back" : ""
            return "PASS \((deck.take?.passes ?? 0) + 1)  " + (names.isEmpty ? "Recording everything" : names + " recording" + others)
        }
        if let notice = deck.notice { return notice }
        if !names.isEmpty { return "Ready to record " + names }
        if let take = deck.take {
            return "\(take.passes) " + (take.passes == 1 ? "pass" : "passes") + ", \(take.events.count) moves. ARM a row to add more"
        }
        return "ARM a row, then REC. With none armed, REC takes everything"
    }

    // MARK: Sections

    @ViewBuilder private func sections(_ layout: SongLayout) -> some View {
        Text("SECTIONS").font(mono(13)).tracking(2).foregroundStyle(Metal.bone).frame(width: 130, alignment: .leading)
            .place(44, lower + 16, 130, 20)
        Text("LIVE").font(mono(12)).tracking(1).foregroundStyle(tone(0xFFCF7A)).place(236, lower + 16, 58, 20)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(song.sections.indices, id: \.self) { i in row(i, lasts: length(i, layout)).id(i) }
                }.padding(.bottom, 5)
            }.scrollIndicators(.never).onChange(of: selected) { _, i in proxy.scrollTo(i) }
        }.place(44, lower + 42, 250, 252)
        deckKey("+ NEW SECTION", size: 13) {
            let banks = [studio.kit.bank, studio.vectorKit.bank, studio.bank, studio.nova.bank, studio.orbit.bank, Int(studio.rack.bank ?? 0)]
            studio.arrange { $0.add(banks: banks) }
            select(song.sections.count - 1)
        }.disabled(song.sections.count >= 16).help("Start with the banks on your panels").place(44, lower + 302, 250, 36)
    }

    private func row(_ i: Int, lasts: String) -> some View {
        let part = song.sections[i], on = selected == i
        let sounding = studio.running && studio.currentSection == i
        return HStack(spacing: 8) {
            Button { select(i) } label: {
                HStack(spacing: 6) {
                    if sounding { Image(systemName: "play.fill").font(.system(size: 9)) }
                    Text(part.name.uppercased())
                    Spacer(minLength: 4)
                    Text(lasts).foregroundStyle(on ? Metal.darkInk : tone(0xFFCF7A))
                }.padding(.leading, 18).padding(.trailing, 12)
            }.buttonStyle(DeckKey(lit: on, size: 13))
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(colour(i)).frame(width: 7).offset(y: on ? 3 : 0).allowsHitTesting(false)
                }
                .accessibilityLabel("Section \(part.name), \(lasts)").accessibilityAddTraits(on ? .isSelected : [])
            deckKey("CUE", lit: song.mode == .live && song.cue == i) { studio.mode(.live, cue: i) }
                .frame(width: 58).accessibilityLabel("Cue " + part.name)
        }.frame(height: 36)
    }

    /// A section that isn't in the song yet has only its own tempo, or the panel's, to go by.
    private func length(_ i: Int, _ layout: SongLayout) -> String {
        if let lasts = layout.lasts(section: i, in: song.order) { return lasts }
        let part = song.sections[i]
        return TempoMap.clock(Double(part.bars) * 240 / max(1, part.tempo > 0 ? part.tempo : studio.value(.tempo)))
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Text("BUILD YOUR FIRST SECTION").font(mono(18)).tracking(2).foregroundStyle(tone(0xFFCF7A))
            Text("+ NEW SECTION starts with the banks on your panels.\nSet its length, then + ADD TO SONG puts it in the order.")
                .font(mono(13)).lineSpacing(5).multilineTextAlignment(.center).foregroundStyle(Metal.dimText)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.26)))
    }

    private func inspector(_ part: SongPart, at i: Int, _ layout: SongLayout) -> some View {
        let session = studio.files.sessionID
        let binding = Binding<SongPart>(get: {
            song.sections.indices.contains(i) ? song.sections[i] : part
        }, set: { value in
            guard session == studio.files.sessionID, song.sections.indices.contains(i), song.sections[i] != value else { return }
            studio.arrange { $0.sections[i] = value }
        })
        let uses = song.order.filter { $0 == i }.count
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.26))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.08)))
            Text("SECTION \(i + 1)").font(mono(12)).tracking(1).foregroundStyle(colour(i)).lineLimit(1)
                .frame(width: 86, alignment: .leading).place(16, 12, 86, 36)
            TextField("Section name", text: Binding(get: { part.name }, set: {
                binding.wrappedValue.name = String($0.prefix(20))
            })).textFieldStyle(.plain).font(mono(16)).foregroundStyle(tone(0xFFCF7A)).padding(.horizontal, 12)
                .frame(maxHeight: .infinity).background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0A0907)))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.18)))
                .accessibilityLabel("Section name").place(104, 12, 190, 36)
            deckKey("DUPLICATE") {
                studio.arrange { $0.duplicate(i) }
                select(song.sections.count - 1)
            }.disabled(song.sections.count >= 16).place(694, 12, 96, 34)
            deckKey("DELETE") { deleting = true }.place(798, 12, 98, 34)
            HStack(spacing: 18) {
                HStack(spacing: 8) {
                    Text("LASTS")
                    // With one block of the order selected, show that one.
                    Text(valid && song.order[index] == i ? layout.lasts(index) : length(i, layout)).font(mono(16)).foregroundStyle(tone(0xFFCF7A))
                }
                Text(uses == 0 ? "NOT IN THE SONG" : uses == 1 ? "USED ONCE" : uses == 2 ? "USED TWICE" : "USED \(uses) TIMES")
                Text(part.hasNativePart ? "LAST FILL PLAYS ON THE FINAL BAR" : "EVERYONE SITS OUT")
                    .foregroundStyle(part.hasNativePart ? Metal.dimText : Metal.hot)
            }.font(mono(12)).foregroundStyle(Metal.dimText).lineLimit(1)
                .frame(width: 560, alignment: .leading).place(16, 60, 560, 34)
            deckKey("+ ADD TO SONG", lit: true) { insert(i, at: song.order.count) }
                .disabled(song.order.count >= 64).place(766, 60, 130, 32)
            SectionSettings(part: binding, tempo: studio.value(.tempo))
        }
        .alert("Delete “\(part.name)”?", isPresented: $deleting) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Section", role: .destructive) {
                studio.arrange { $0.delete(i) }
                select(max(0, min(i, song.sections.count - 1)))
            }
        } message: {
            Text("This removes the section and all its occurrences in the order (\(uses)). Instrument patterns are kept.")
        }
    }
}

/// Length, time played, bar and tempo. Its own view, so the clock doesn't redraw the panel.
private struct SongClock: View {
    @Environment(Studio.self) private var studio
    let length: String
    let layout: TempoMap
    let bars: Int

    private var elapsed: String {
        guard studio.running, studio.globalStep >= 0 else { return "00:00" }
        let step = Double(studio.globalStep)
        let song = studio.arrangement.mode == .song && bars > 0
        // The order loops, so the time starts again with it.
        let seconds = song ? layout.seconds(to: step.truncatingRemainder(dividingBy: Double(bars * 16)))
            : step * 15 / Double(max(1, studio.currentBPM))
        let clock = TempoMap.clock(seconds)
        return clock.count < 5 ? "0" + clock : clock
    }

    private var bar: String {
        if let i = studio.currentSection, studio.arrangement.sections.indices.contains(i) {
            return "\(studio.barIndex + 1)/\(studio.arrangement.sections[i].bars)"
        }
        return String(max(0, studio.globalStep) / 16 + 1)
    }

    private func counter(_ text: String, _ label: String, big: Bool = false) -> some View {
        VStack(spacing: 9) {
            DrumCounter(text: text, big: big).fixedSize().frame(height: 64, alignment: .bottom)
            Engraved(label)
        }.accessibilityElement(children: .ignore).accessibilityLabel(label.lowercased()).accessibilityValue(text)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            counter(length, "TRACK LENGTH", big: true)
            counter(elapsed, "ELAPSED")
            counter(bar, "BAR").frame(minWidth: 100)
            counter(String(format: "%03d", studio.currentBPM), "BPM").modifier(Adjust(synth: studio, c: .tempo))
        }.frame(maxWidth: .infinity)
    }
}

/// Guides and recorded moves behind the parts.
private struct LaneDrawing: View {
    let take: Performance?
    let sketches: [LaneSketch]
    let layout: SongLayout
    let order: [Int]

    var body: some View {
        Canvas { ctx, size in
            for lane in Lane.allCases {
                let y = 76 + CGFloat(lane.rawValue) * 36
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: y + 2, width: size.width, height: 32), cornerRadius: 4),
                         with: .color(tone(0xFFBE5A).opacity(0.055)))
                guard sketches.indices.contains(lane.rawValue), !sketches[lane.rawValue].isEmpty else { continue }
                let sketch = sketches[lane.rawValue]
                let strength = take?.enabled == false || take?.off.contains(lane) == true ? 0.3 : 1
                var marks = Path()
                for step in sketch.marks { marks.addRect(CGRect(x: layout.x(step: step), y: y + 8, width: 2, height: 20)) }
                ctx.fill(marks, with: .color(Metal.lamp.opacity(0.75 * strength)))
                for (i, line) in sketch.lines.enumerated() {
                    var path = Path()
                    for (n, point) in line.enumerated() {
                        let at = CGPoint(x: layout.x(step: point.step), y: y + 29 - 22 * CGFloat(min(1, max(0, point.value))))
                        if n == 0 { path.move(to: at) } else { path.addLine(to: at) }
                    }
                    ctx.stroke(path, with: .color(Metal.lamp.opacity((i == 0 ? 1 : 0.55) * strength)),
                               style: StrokeStyle(lineWidth: i == 0 ? 2.2 : 1.4, lineJoin: .round))
                }
            }
            for bar in layout.starts + [layout.bars] {
                ctx.fill(Path(CGRect(x: layout.x(bar: Double(bar)) - 1, y: 74, width: 1, height: size.height - 74)),
                         with: .color(tone(0xFFCE7A).opacity(0.18)))
            }
        }
        .frame(width: layout.width, height: 330).allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The moving line, and a red band over the rows being recorded.
private struct SongPlayhead: View {
    @Environment(Studio.self) private var studio
    let layout: SongLayout

    private var step: Double? {
        guard studio.running, studio.globalStep >= 0 else { return nil }
        let now = Double(studio.globalStep), total = Double(layout.bars * 16)
        // The song goes round again. A pass keeps counting, and the timeline grows with it.
        if studio.arrangement.mode == .song, total > 0, !studio.deck.recording { return now.truncatingRemainder(dividingBy: total) }
        return now <= Double(layout.span * 16) ? now : nil
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let step {
                let x = layout.x(step: step)
                if studio.deck.recording {
                    let from = layout.x(step: studio.deck.start)
                    ForEach(Lane.allCases.filter { studio.deck.recorded.contains($0) }, id: \.self) { lane in
                        let y = 78 + CGFloat(lane.rawValue) * 36
                        RoundedRectangle(cornerRadius: 4).fill(tone(0xFF4628).opacity(0.2))
                            .frame(width: max(2, x - from), height: 32).offset(x: from, y: y)
                        Circle().fill(Metal.hot).frame(width: 9, height: 9).offset(x: x - 4.5, y: y + 11.5)
                    }
                }
                Rectangle().fill(tone(0xFFF3D6)).frame(width: 2, height: 316).offset(x: x - 1, y: 14)
                Path { p in
                    p.move(to: CGPoint(x: x - 7, y: 12))
                    p.addLine(to: CGPoint(x: x + 7, y: 12))
                    p.addLine(to: CGPoint(x: x, y: 21))
                    p.closeSubpath()
                }.fill(tone(0xFFF3D6))
            }
        }
        .frame(width: layout.width, height: 330, alignment: .topLeading).allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// A value between two keys. Drag the value itself for bigger changes.
private struct ValueKeys: View {
    let label: String
    let text: String
    let value: Int
    let range: ClosedRange<Int>
    let width: CGFloat
    let lower: () -> Void
    let raise: () -> Void
    let set: (Int) -> Void
    var canLower = true
    var canRaise = true
    @State private var origin: Int?

    var body: some View {
        HStack(spacing: 4) {
            Text(label).font(mono(12)).tracking(1).foregroundStyle(Metal.dimText).lineLimit(1).fixedSize().padding(.trailing, 6)
            deckKey("−", size: 17, action: lower).disabled(!canLower).frame(width: 32).accessibilityLabel(label.lowercased() + " down")
            Text(text).font(mono(16)).foregroundStyle(tone(0xFFCF7A)).lineLimit(1).frame(width: width).frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0A0907))).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 2).onChanged { drag in
                    let start = origin ?? value
                    origin = start
                    let next = min(range.upperBound, max(range.lowerBound, start - Int((drag.translation.height / 3).rounded())))
                    if next != value { set(next) }
                }.onEnded { _ in origin = nil })
                .help("Drag up or down to change").accessibilityLabel(label.lowercased()).accessibilityValue(text)
            deckKey("+", size: 17, action: raise).disabled(!canRaise).frame(width: 32).accessibilityLabel(label.lowercased() + " up")
        }
    }
}

private struct SectionSettings: View {
    @Binding var part: SongPart
    let tempo: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            ValueKeys(label: "BARS", text: String(part.bars), value: part.bars, range: 1...64, width: 44,
                      lower: { part.bars -= 1 }, raise: { part.bars += 1 }, set: { part.bars = $0 },
                      canLower: part.bars > 1, canRaise: part.bars < 64).place(308, 12, 176, 34)
            // Below the slowest tempo, a section goes back to keeping whatever came before it.
            ValueKeys(label: "TEMPO", text: part.tempo > 0 ? String(Int(part.tempo)) : "KEEP",
                      value: Int(part.tempo > 0 ? part.tempo : tempo), range: 60...200, width: 58,
                      lower: { part.tempo = part.tempo > 60 ? part.tempo - 1 : 0 },
                      raise: { part.tempo = part.tempo > 0 ? min(200, part.tempo + 1) : min(200, max(60, tempo.rounded())) },
                      set: { part.tempo = Double($0) }, canLower: part.tempo > 0, canRaise: part.tempo < 200)
                .contextMenu { Button("Keep the tempo before it") { part.tempo = 0 } }.place(490, 12, 196, 34)
            deckKey("ECHO", lit: part.echo) { part.echo.toggle() }.help("Let the echo sound in this section").place(610, 60, 68, 32)
            deckKey("HALL", lit: part.hall) { part.hall.toggle() }.help("Let the hall sound in this section").place(686, 60, 68, 32)
            Text("BANK").modifier(ColumnTitle()).place(152, 104, 300, 16)
            Text("LAST FILL").modifier(ColumnTitle()).place(506, 104, 300, 16)
            Text("MUTE").font(mono(12)).tracking(1).foregroundStyle(Metal.dimText).place(846, 104, 50, 16)
            ForEach(0..<6) { i in unit(i) }
        }
    }

    @ViewBuilder private func unit(_ i: Int) -> some View {
        let lane = Lane.allCases[i]
        let y = 126 + CGFloat(i) * 36
        LanePlate(lane: lane).place(16, y + 2, 122, 26)
        BankRow(value: $part.banks[i], off: "OFF", name: lane.title + " bank").place(152, y, 330, 28)
        BankRow(value: $part.fills[i], off: "–", name: lane.title + " last fill").place(506, y, 330, 28)
        Button("M") { part.mutes[i].toggle() }.buttonStyle(DeckKey(lit: part.mutes[i], size: 13, alarm: true))
            .accessibilityLabel("Mute \(lane.title) in this section").accessibilityAddTraits(part.mutes[i] ? .isSelected : [])
            .place(848, y, 46, 28)
    }
}

private struct ColumnTitle: ViewModifier {
    func body(content: Content) -> some View {
        content.font(mono(12)).tracking(2).foregroundStyle(Metal.dimText).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One click for any bank.
private struct BankRow: View {
    @Binding var value: Int
    let off: String
    let name: String
    var body: some View {
        HStack(spacing: 3) {
            deckKey(off, lit: value < 0) { value = -1 }.frame(width: 42).accessibilityLabel(name + ", off").padding(.trailing, 3)
            ForEach(0..<8) { b in
                deckKey(letters[b], lit: value == b, size: 13) { value = b }.accessibilityLabel(name + " " + letters[b])
            }
        }
    }
}
