import SwiftUI

private struct Channel {
    let name: String
    let top: Color
    let bottom: Color
    /// The line on the fader and the knob pointers.
    let tint: Color
}

private let channels = [
    Channel(name: "PULSAR-16", top: tone(0x6F8A17), bottom: tone(0x46590C), tint: tone(0x7D9C1A)),
    Channel(name: "VECTOR-9", top: tone(0x2A74A8), bottom: tone(0x143F60), tint: tone(0x2A74A8)),
    Channel(name: "SQUELCH-03", top: tone(0x1C716A), bottom: tone(0x0F4A46), tint: tone(0x12877D)),
    Channel(name: "NOVA-6", top: tone(0xA03A6B), bottom: tone(0x611C3D), tint: tone(0xC03F7C)),
    Channel(name: "ORBIT-1", top: tone(0xC25130), bottom: tone(0x76270F), tint: tone(0xD2542F)),
    Channel(name: "MOD 1", top: tone(0x7D4E2E), bottom: tone(0x4B2B17), tint: tone(0x8F5A34)),
    Channel(name: "MOD 2", top: tone(0x7D4E2E), bottom: tone(0x4B2B17), tint: tone(0x8F5A34))
]

private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

/// The Studio Deck mixer: seven strips and the master above, the chosen channel or the
/// master effects in the bay below.
struct MixerPanel: View {
    @Environment(Studio.self) private var s
    @State private var selected: Int
    @State private var slot = 0
    private let bay: CGFloat = 628
    init(selection: Int = 0) { _selected = State(initialValue: selection) }
    private var anySolo: Bool { (0..<7).contains { s.soloed($0) } }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckChassis(bay: bay)
            header
            ForEach(0..<7) { i in
                MixStripView(i: i, selected: selected == i, dim: anySolo && !s.soloed(i)) {
                    selected = i
                    slot = 0
                }.place(44 + CGFloat(i) * 132, 104, 124, 506)
            }
            MasterStrip(selected: selected == 7) { selected = 7 }.place(976, 104, 260, 506)
            if selected == 7 {
                effects
            } else {
                ChannelBay(i: selected, slot: $slot).place(0, bay, 1280, 262)
            }
        }
        .frame(width: Desk.mixer.canvas.width, height: Desk.mixer.canvas.height)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var header: some View {
        NamePlate(name: "MIXER", top: tone(0x4A4D52), bottom: tone(0x1D1E21))
            .frame(width: 160, alignment: .leading).place(44, 26, 160, 44)
        deckKey("CLEAR SOLO", lit: anySolo) {
            s.editMix { mix in
                for i in mix.strips.indices { mix.strips[i].solo = false }
            }
        }.disabled(!anySolo).place(214, 29, 110, 38)
        Loudness().place(362, 20, 490, 60)
        TransportKey(studio: s).place(990, 22, 246, 46)
    }

    @ViewBuilder private var effects: some View {
        EchoUnit().place(44, bay + 18, 288, 226)
        HallUnit().place(345, bay + 18, 288, 226)
        GlueUnit().place(646, bay + 18, 288, 226)
        WallUnit().place(948, bay + 18, 288, 226)
    }
}

// MARK: - Meters

/// Two columns of lamps. The audio host keeps measuring with this window closed.
private struct LevelLadder: View {
    let channel: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<2) { side in Live { LadderSide(channel: channel, side: side) }.frame(width: 8) }
        }
        .padding(4)
        .frame(width: 27)
        .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0A0B0C)).shadow(color: .white.opacity(0.7), radius: 0, y: 1))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct LadderSide: View {
    let channel: Int
    let side: Int
    var body: some View {
        let lit = Int(Meters.shared(.ladder(channel: channel, side: side)))
        Canvas { ctx, size in
            let pitch = size.height / 16
            for i in 0..<16 {
                // Counted from the bottom, with red from 1 dB below full scale.
                let colour = i > 14 ? Metal.hot : i > 12 ? Metal.lamp : tone(0x7FD06A)
                let box = CGRect(x: 0, y: size.height - CGFloat(i + 1) * pitch, width: size.width, height: pitch - 2)
                ctx.fill(Path(roundedRect: box, cornerRadius: 1.5), with: .color(colour.opacity(i < lit ? 1 : 0.16)))
            }
        }
    }
}

private struct Loudness: View {
    var body: some View {
        HStack(spacing: 0) { ForEach(0..<5) { i in Live { LoudnessNumber(i: i) } } }
            .frame(maxWidth: .infinity, maxHeight: .infinity).modifier(SmokedGlass())
    }
}

private struct LoudnessNumber: View {
    let i: Int
    private static let titles = ["MOMENT", "SHORT", "OVERALL", "TRUE PK", "RANGE"]
    private static let help = ["Momentary loudness, LUFS", "Short-term loudness, LUFS", "Loudness since Start, LUFS",
                               "True peak, dBTP", "Loudness range, LU"]
    var body: some View {
        let v = Meters.shared(.loudness(i))
        let quiet = v <= -199 || (i == 4 && Meters.shared(.loudness(2)) <= -199)
        VStack(spacing: 2) {
            Text(Self.titles[i]).font(mono(12)).foregroundStyle(tone(0xC9A878))
            Text(quiet ? "––" : String(format: "%.1f", v)).font(mono(21))
                .foregroundStyle(i == 3 && !quiet && v > -1 ? tone(0xFF9A80) : tone(0xFFCF7A))
        }.lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity).help(Self.help[i])
            .accessibilityElement(children: .combine)
    }
}

/// A small needle meter. It rests at the right and swings left as the compressor works.
private struct ReductionMeter: View {
    let index: Int
    var body: some View {
        Live { ReductionNeedle(index: index) }
        .background(RadialGradient(colors: [tone(0xFFF2C9), tone(0xE6D094)], center: .bottom, startRadius: 0, endRadius: 90))
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .background(RoundedRectangle(cornerRadius: 7).fill(tone(0x17181B)).padding(-3))
        .allowsHitTesting(false)
    }
}

private struct ReductionNeedle: View {
    let index: Int
    var body: some View {
        let amount = Meters.shared(.reduction(index))
        Canvas { ctx, size in
            let pivot = CGPoint(x: size.width / 2, y: size.height * 1.2)
            func at(_ share: Double, _ radius: CGFloat) -> CGPoint {
                let a = (-50 - 80 * share) * Double.pi / 180
                return CGPoint(x: pivot.x + radius * CGFloat(cos(a)), y: pivot.y + radius * CGFloat(sin(a)))
            }
            let reach = size.height * 0.82
            for i in 0...8 {
                var tick = Path()
                tick.move(to: at(Double(i) / 8, reach))
                tick.addLine(to: at(Double(i) / 8, reach + (i % 2 == 0 ? 8 : 5)))
                ctx.stroke(tick, with: .color(tone(0x29211A)), lineWidth: 1.5)
            }
            ctx.draw(Text(String(format: "GR %.1f dB", amount)).font(condensed(13)).foregroundStyle(tone(0x29211A)),
                     at: CGPoint(x: size.width / 2, y: size.height - 11))
            var needle = Path()
            // Sixteen decibels is the whole scale.
            needle.move(to: at(min(1, amount / 16), size.height * 0.52))
            needle.addLine(to: at(min(1, amount / 16), reach + 4))
            ctx.stroke(needle, with: .color(Bake.trace), lineWidth: 2)
        }
        .accessibilityLabel(String(format: "Gain reduction %.1f decibels", amount))
    }
}

// MARK: - Strips

private struct ChannelFader: View {
    let title: String
    let value: Double
    let tint: Color
    let update: (Double) -> Void
    @State private var grip: CGFloat?
    private let cap: CGFloat = 34

    var body: some View {
        GeometryReader { geo in
            let travel = max(1, geo.size.height - cap)
            let middle = cap / 2 + CGFloat(1 - value) * travel
            ZStack(alignment: .top) {
                Canvas { ctx, size in
                    for i in 0...10 {
                        let y = cap / 2 + CGFloat(i) * travel / 10, length: CGFloat = i % 5 == 0 ? 10 : 6
                        ctx.fill(Path(CGRect(x: size.width / 2 - 20, y: y, width: length, height: 1)), with: .color(tone(0x5C6168)))
                        ctx.fill(Path(CGRect(x: size.width / 2 + 20 - length, y: y, width: length, height: 1)), with: .color(tone(0x5C6168)))
                    }
                }
                Capsule().fill(.black).frame(width: 6).shadow(color: .white.opacity(0.8), radius: 0, x: 1, y: 1)
                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(stops: [.init(color: tone(0xFBFCFC), location: 0),
                                                 .init(color: tone(0xC9CDD2), location: 0.42),
                                                 .init(color: tone(0x9BA0A8), location: 0.5),
                                                 .init(color: tone(0xDFE2E6), location: 0.6),
                                                 .init(color: tone(0xA9AEB5), location: 1)], startPoint: .top, endPoint: .bottom))
                    .overlay(Rectangle().fill(tint).frame(height: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.black.opacity(0.5)))
                    .frame(width: cap, height: cap).shadow(color: .black.opacity(0.55), radius: 4, y: 5)
                    .offset(y: middle - cap / 2)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                // Picking up the cap off centre must not make it jump. A click on the slot does move it.
                let off = drag.startLocation.y - middle
                let hold = grip ?? (abs(off) <= cap / 2 ? off : 0)
                grip = hold
                let next = Double(1 - (drag.location.y - hold - cap / 2) / travel)
                if next.isFinite { update(min(1, max(0, next))) }
            }.onEnded { _ in grip = nil })
        }
        .help("\(title): \(percent(value))")
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(percent(value))
        .accessibilityAdjustableAction { direction in
            update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01))))
        }
    }
}

/// A send or pan knob. Its name gives way to the value while the pointer is over it.
private struct StripDial: View {
    let label: String
    let title: String
    let value: Double
    let reading: String
    let tint: Color
    let initial: Double
    let update: (Double) -> Void
    @State private var showing = false
    var body: some View {
        ZStack {
            Text(showing ? reading : label).font(mono(12)).foregroundStyle(Metal.engraving).lineLimit(1)
                .frame(width: 44, alignment: .leading).position(x: 30, y: 33).accessibilityHidden(true)
            DeckDial(title: title, fraction: value, reading: reading, radius: 21, tint: tint, caption: false,
                     reset: { update(initial) }, watch: { showing = $0 }, turn: update)
                .position(x: 80, y: 33)
        }
    }
}

private struct StripFrame: View {
    let selected: Bool
    var body: some View {
        RoundedRectangle(cornerRadius: 7).fill(.white.opacity(selected ? 0.35 : 0.001))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.22)))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 8).stroke(tone(0xE2962A), lineWidth: 2).padding(-1)
                        .shadow(color: tone(0xFFAA3C).opacity(0.8), radius: 6)
                }
            }
            .shadow(color: .white.opacity(0.6), radius: 0, x: 1, y: 1)
    }
}

private struct PlateKey: ButtonStyle {
    let top: Color
    let bottom: Color
    var size: CGFloat = 12
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        return configuration.label
            .font(.system(size: size, weight: .heavy).width(size > 14 ? .expanded : .standard)).tracking(size > 14 ? 3 : 0.3)
            .lineLimit(1).foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 0, y: 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .black.opacity(0.3)],
                                                       startPoint: .top, endPoint: .bottom)))
            .brightness(configuration.isPressed ? -0.08 : 0)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
            .contentShape(Rectangle())
    }
}

private struct MixStripView: View {
    @Environment(Studio.self) private var s
    let i: Int
    let selected: Bool
    let dim: Bool
    let select: () -> Void

    private var pan: some View {
        let value = s.shown(strip: i, 40, \.pan), side = Int(((value - 0.5) * 200).rounded())
        return StripDial(label: "PAN", title: channels[i].name + " pan", value: value,
                         reading: side == 0 ? "C" : "\(side < 0 ? "L" : "R")\(abs(side))", tint: channels[i].tint, initial: 0.5) { v in
            s.editMix { $0.strips[i].pan = v }
        }
    }

    private func send(_ label: String, _ id: Int, _ path: WritableKeyPath<MixStrip, Double>) -> some View {
        let value = s.shown(strip: i, id, path)
        return StripDial(label: label, title: channels[i].name + " " + label.lowercased(), value: value, reading: percent(value),
                         tint: channels[i].tint, initial: 0) { v in s.editMix { $0.strips[i][keyPath: path] = v } }
    }

    var body: some View {
        let channel = channels[i], solo = s.soloed(i)
        ZStack(alignment: .topLeading) {
            StripFrame(selected: selected).onTapGesture(perform: select)
            Group {
                Following { pan }.place(0, 7, 124, 66)
                Following { send("ECHO", 44, \.echo) }.place(0, 77, 124, 66)
                Following { send("HALL", 45, \.hall) }.place(0, 147, 124, 66)
                Following {
                    ChannelFader(title: channel.name + " level", value: s.mixLevel(i), tint: channel.tint) { s.setMixLevel(i, $0) }
                }.place(10, 230, 56, 186)
                LevelLadder(channel: i).place(80, 230, 27, 186)
            }.opacity(dim ? 0.45 : 1)
            Button("M") { s.toggleMixMute(i) }.buttonStyle(DeckKey(lit: s.mixMuted(i), size: 14, alarm: true))
                .accessibilityLabel("Mute " + channel.name).accessibilityAddTraits(s.mixMuted(i) ? .isSelected : [])
                .place(8, 428, 50, 32)
            deckKey("S", lit: solo, size: 14) { s.editMix { $0.strips[i].solo.toggle() } }
                .accessibilityLabel("Solo " + channel.name).place(66, 428, 50, 32)
            Button(channel.name, action: select).buttonStyle(PlateKey(top: channel.top, bottom: channel.bottom))
                .help("Show its equaliser, ducking and inserts")
                .accessibilityAddTraits(selected ? .isSelected : []).place(6, 470, 112, 30)
        }
    }
}

private struct MasterStrip: View {
    @Environment(Studio.self) private var s
    let selected: Bool
    let select: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            StripFrame(selected: selected).onTapGesture(perform: select)
            VUMeter(channel: 7).scaleEffect(0.77, anchor: .topLeading)
                .frame(width: 240, height: 137, alignment: .topLeading).place(10, 10, 240, 137)
            Following { ChannelFader(title: "Master level", value: s.mixLevel(7), tint: tone(0xC9561F)) { s.setMixLevel(7, $0) } }
                .place(20, 166, 56, 250)
            LevelLadder(channel: 7).place(96, 166, 27, 250)
            ForEach(0..<4) { e in
                let on = s.shownEffect(e, 0) == 1, name = Mix.effects[e].name
                Button { s.editMix { $0.fx[e][0] = 1 - $0.fx[e][0] } } label: {
                    HStack(spacing: 12) {
                        DeckLamp(colour: on ? Metal.lamp : nil, size: 13)
                        Text(name.uppercased()).font(mono(14)).tracking(1).foregroundStyle(Metal.engraving)
                        Spacer(minLength: 0)
                    }.frame(maxHeight: .infinity).contentShape(Rectangle())
                }.buttonStyle(.plain).help("Switch \(name) on or off")
                    .accessibilityLabel(name.capitalized).accessibilityAddTraits(on ? .isSelected : [])
                    .place(152, 174 + CGFloat(e) * 40, 100, 32)
            }
            deckKey("EFFECTS", lit: selected, size: 13, action: select).place(150, 372, 96, 40)
            Button("MASTER", action: select).buttonStyle(PlateKey(top: tone(0x4A4D52), bottom: tone(0x1D1E21), size: 21))
                .help("Show the master effects").place(10, 428, 240, 72)
        }
    }
}

// MARK: - Channel bay

private struct ChannelBay: View {
    @Environment(Studio.self) private var s
    let i: Int
    @Binding var slot: Int
    @State private var choosing = false
    /// Everything except the pan, sends and solo, which are on the strip above.
    private var x: MixStrip { s.shownStrip(i) { $0 != 40 && !(44...46).contains($0) } }
    private var id: Int { x.order[slot] }
    private var keyIndex: Int { MixStrip.keys.firstIndex { $0.0 == x.key } ?? 0 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            equaliser
            Rectangle().fill(.white.opacity(0.18)).place(362, 24, 1, 210)
            ducking
            Rectangle().fill(.white.opacity(0.18)).place(690, 24, 1, 210)
            inserts
        }
    }

    private func dial(_ title: String, _ at: CGFloat, _ value: Double, _ reading: String, _ initial: Double,
                      _ change: @escaping (inout MixStrip, Double) -> Void) -> some View {
        ZStack {
            DeckDial(title: title, fraction: value, reading: reading, radius: 30, tint: tone(0xFFB547), caption: false,
                     ticks: tone(0xC3C7CD), reset: { s.editMix { change(&$0.strips[i], initial) } },
                     turn: { next in s.editMix { change(&$0.strips[i], next) } }).position(x: 50, y: 50)
            VStack(spacing: 2) {
                Text(title).font(mono(13)).tracking(1).foregroundStyle(Metal.bone)
                Text(reading).font(mono(13)).foregroundStyle(tone(0xFFCF7A))
            }.lineLimit(1).position(x: 50, y: 106).accessibilityHidden(true)
        }.place(at - 50, 72, 100, 130)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(mono(12)).tracking(3).foregroundStyle(Metal.dimText).lineLimit(1)
    }

    @ViewBuilder private var equaliser: some View {
        let channel = channels[i]
        Text(channel.name).font(.system(size: 15, weight: .heavy).width(.expanded)).tracking(1).foregroundStyle(.white)
            .lineLimit(1).fixedSize().padding(.horizontal, 12).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 3)
                .fill(LinearGradient(colors: [channel.top, channel.bottom], startPoint: .top, endPoint: .bottom)))
            .frame(width: 300, alignment: .leading).place(44, 16, 300, 28)
        ForEach(0..<3) { j in
            // The song keeps low, mid, high. The panel reads high to low.
            let band = 2 - j, value = x.eq[band]
            dial(["HIGH", "MID", "LOW"][j], 86 + CGFloat(j) * 100, value,
                 String(format: "%+.1f dB", (value - 0.5) * 24), 0.5) { $0.eq[band] = $1 }
        }
        caption("EQUALISER").place(36, 208, 300, 20)
    }

    @ViewBuilder private var ducking: some View {
        caption("KEY").place(376, 18, 44, 22)
        deckKey("◀") { step(-1) }.accessibilityLabel("Previous ducking key").place(424, 14, 30, 30)
        Button { choosing = true } label: {
            Text(MixStrip.keys[keyIndex].1.uppercased()).font(mono(14)).foregroundStyle(tone(0xFFCF7A)).lineLimit(1)
                .minimumScaleFactor(0.7).padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
                .modifier(SmokedGlass()).contentShape(Rectangle())
        }.buttonStyle(.plain).help("Choose what ducks this channel")
            .accessibilityLabel("Ducking key").accessibilityValue(MixStrip.keys[keyIndex].1)
            .popover(isPresented: $choosing, arrowEdge: .top) {
                KeyChooser(selected: x.key) { key in
                    s.editMix { $0.strips[i].key = key }
                    choosing = false
                }
            }.place(466, 14, 146, 30)
        deckKey("▶") { step(1) }.accessibilityLabel("Next ducking key").place(624, 14, 30, 30)
        dial("DUCK", 424, x.duck, x.duck < 0.01 ? "OFF" : String(format: "−%.1f dB", x.duck * 24), 0) { $0.duck = $1 }
        dial("TIME", 524, x.duckTime, "\(Int((40 + x.duckTime * 560).rounded())) ms", 0.35) { $0.duckTime = $1 }
        dial("DRIVE", 624, x.drive, percent(x.drive), 0) { $0.drive = $1 }
        caption("DUCKING + DRIVE").place(374, 208, 300, 20)
    }

    private func step(_ delta: Int) {
        let count = MixStrip.keys.count
        let key = MixStrip.keys[(keyIndex + delta + count) % count].0
        s.editMix { $0.strips[i].key = key }
    }

    private func move(_ delta: Int) {
        let target = slot + delta
        guard (0..<4).contains(target) else { return }
        s.editMix { $0.strips[i].order.swapAt(slot, target) }
        slot = target
    }

    private func edit(_ change: (inout Squeeze) -> Void) {
        let index = id
        s.editMix { change(&$0.strips[i].slots[index]) }
    }

    private func editPedal(_ change: (inout Pedal) -> Void) {
        let index = id
        s.editMix { change(&$0.strips[i].pedals[index]) }
    }

    private func add(_ choice: PedalChoice) {
        switch choice {
        case .squeeze: edit { $0.present = true; $0.on = true }
        case .scorch: editPedal { $0 = Pedal(.scorch) }
        case .swirl: editPedal { $0 = Pedal(.swirl) }
        }
    }

    @ViewBuilder private var inserts: some View {
        ForEach(0..<4) { j in
            let item = x.pedal(x.order[j])
            deckKey("\(j + 1) " + (item.map { $0.on ? $0.name.uppercased() : "OFF" } ?? "EMPTY"), lit: j == slot) { slot = j }
                .accessibilityLabel("Insert \(j + 1), " + (item.map { $0.name + ($0.on ? "" : ", off") } ?? "empty"))
                .place(716 + CGFloat(j) * 104, 14, 96, 32)
        }
        deckKey("◀") { move(-1) }.disabled(slot == 0).accessibilityLabel("Move insert left").place(1140, 14, 44, 32)
        deckKey("▶") { move(1) }.disabled(slot == 3).accessibilityLabel("Move insert right").place(1192, 14, 44, 32)
        if x.slots[id].present {
            SqueezeUnit(p: x.slots[id], meter: 18 + i * 4 + id, edit: edit).place(716, 62, 520, 176)
        } else if x.pedals[id].kind == .scorch {
            ScorchUnit(p: x.pedals[id], meter: 18 + i * 4 + id, edit: editPedal).place(716, 62, 520, 176)
        } else if x.pedals[id].kind == .swirl {
            SwirlUnit(p: x.pedals[id], meter: 18 + i * 4 + id, edit: editPedal).place(716, 62, 520, 176)
        } else {
            PedalShelf(slot: slot, choose: add).place(716, 62, 520, 176)
        }
    }
}

private struct KeyChooser: View {
    let selected: Int
    let choose: (Int) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DUCK THIS CHANNEL FROM").font(mono(12)).tracking(2).foregroundStyle(Metal.dimText)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(112), spacing: 8), count: 5), spacing: 9) {
                ForEach(MixStrip.keys, id: \.0) { pair in
                    deckKey(pair.1, lit: pair.0 == selected) { choose(pair.0) }.frame(height: 28)
                }
            }
        }.padding(18).background(AnodisedBay()).preferredColorScheme(.dark)
    }
}

// MARK: - Effect units

/// A painted box with a screw in each corner. Each effect has its own paint and lettering.
private struct UnitCase: View {
    let top: Color
    let bottom: Color
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        shape.fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            .overlay(shape.fill(RadialGradient(colors: [.white.opacity(0.26), .clear], center: UnitPoint(x: 0.3, y: 0),
                                               startRadius: 0, endRadius: 230)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center)))
            .overlay {
                GeometryReader { geo in
                    ForEach(0..<4) { i in
                        PanelScrew(angle: Double(25 + i * 40))
                            .position(x: i % 2 == 0 ? 12 : geo.size.width - 12, y: i < 2 ? 12 : geo.size.height - 12)
                    }
                }
            }
            .shadow(color: .black.opacity(0.6), radius: 6, y: 6)
            .allowsHitTesting(false)
    }
}

/// The lamp is the switch.
struct UnitLamp: View {
    let name: String
    let on: Bool
    let colour: Color
    let toggle: () -> Void
    var body: some View {
        Button(action: toggle) {
            Circle().fill(on ? colour : tone(0x3A2A20))
                .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(on ? 0.9 : 0.3), .clear],
                                                      center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 7)))
                .frame(width: 15, height: 15).padding(2).background(Circle().fill(tone(0x2A2C30)))
                .shadow(color: on ? colour.opacity(0.8) : .clear, radius: 8)
                .frame(width: 34, height: 34).contentShape(Rectangle())
        }.buttonStyle(.plain).help(on ? "Switch \(name) off" : "Switch \(name) on")
            .accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private enum KnobPaint {
    case cream, orange, red, black, grey
    var face: [Color] {
        switch self {
        case .cream: [tone(0xFFFBEC), tone(0xEFDFB4), tone(0xB99A5E)]
        case .orange: [tone(0xFFB877), tone(0xE8761E), tone(0x9A450C)]
        case .red: [tone(0xFF8A70), tone(0xC9321A), tone(0x6E1507)]
        case .black: [tone(0x5A5D63), tone(0x25272A), tone(0x0C0D0E)]
        case .grey: [tone(0xC3C7CD), tone(0x7D828A), tone(0x45494F)]
        }
    }
    var pointer: Color { self == .cream ? Bake.brown : .white }
}

/// A knob with its name and value printed beneath. The frame is centred on the knob.
private struct UnitKnob: View {
    let title: String
    let value: Double
    var initial = 0.0
    var radius: CGFloat = 21
    let paint: KnobPaint
    let ink: Color
    let read: Color
    var font = condensed(14)
    let update: (Double) -> Void

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                ctx.translateBy(x: size.width / 2, y: size.height / 2)
                ctx.rotate(by: .degrees(-135))
                for _ in 0...10 {
                    ctx.fill(Path(CGRect(x: -0.75, y: -radius - 9, width: 1.5, height: 5)), with: .color(ink.opacity(0.85)))
                    ctx.rotate(by: .degrees(27))
                }
            }.frame(width: radius * 2 + 24, height: radius * 2 + 24)
            Circle().fill(tone(0x17181B)).frame(width: radius * 2, height: radius * 2)
                .shadow(color: .black.opacity(0.5), radius: 3, y: 4)
            Circle().fill(RadialGradient(colors: paint.face, center: UnitPoint(x: 0.36, y: 0.28),
                                         startRadius: 0, endRadius: radius * 1.5))
                .frame(width: radius * 1.76, height: radius * 1.76)
            Capsule().fill(paint.pointer).frame(width: 2.5, height: radius * 0.8).offset(y: -radius * 0.5)
                .rotationEffect(.degrees(-135 + 270 * min(1, max(0, value))))
        }
        .frame(width: radius * 2, height: radius * 2)
        .modifier(KnobTurn(title: title, fraction: value, reading: percent(value), increment: 0.01,
                           reset: { update(initial) }, watch: { _ in }, turn: update))
        .overlay(alignment: .top) {
            VStack(spacing: 1) {
                Text(title).foregroundStyle(ink)
                Text(String(Int((value * 100).rounded()))).foregroundStyle(read)
            }.font(font).lineLimit(1).fixedSize().offset(y: radius * 2 + 10).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// A lit window that steps through a few settings. Right-click to pick one.
private struct PickWindow: View {
    let title: String
    let options: [String]
    let index: Int
    let ink: Color
    let choose: (Int) -> Void
    private var at: Int { min(options.count - 1, max(0, index)) }
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(condensed(13)).tracking(0.8).foregroundStyle(ink).lineLimit(1).accessibilityHidden(true)
            Button { choose((at + 1) % options.count) } label: {
                Text(options[at]).font(mono(15)).foregroundStyle(Metal.lamp).lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0C0A07)))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.3))).contentShape(Rectangle())
            }.buttonStyle(.plain).frame(height: 27)
                .contextMenu { ForEach(options.indices, id: \.self) { i in Button(options[i]) { choose(i) } } }
                .help("Click for the next setting, or right-click to choose")
                .accessibilityLabel(title.capitalized).accessibilityValue(options[at])
        }
    }
}

private struct SqueezeUnit: View {
    let p: Squeeze
    let meter: Int
    let edit: ((inout Squeeze) -> Void) -> Void

    private func knob(_ title: String, _ i: Int, _ value: Double, _ initial: Double,
                      _ field: WritableKeyPath<Squeeze, Double>) -> some View {
        UnitKnob(title: title, value: value, initial: initial, radius: 26, paint: .orange, ink: .white,
                 read: tone(0xFFD9B0)) { next in edit { $0[keyPath: field] = next } }
            .position(x: 60 + CGFloat(i) * 88, y: 88)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            UnitCase(top: tone(0x39789B), bottom: tone(0x1C4660))
            Text("SQUEEZE").font(.system(size: 21, weight: .bold).width(.expanded)).tracking(2).foregroundStyle(.white)
                .lineLimit(1).fixedSize().frame(width: 190, alignment: .leading).place(30, 10, 190, 28)
            UnitLamp(name: "Squeeze", on: p.on, colour: Metal.lamp) { edit { $0.on.toggle() } }.place(318, 7, 34, 34)
            knob("SUSTAIN", 0, p.sustain, 0.4, \.sustain)
            knob("RELEASE", 1, p.release, 0.4, \.release)
            knob("MIX", 2, p.mix, 1, \.mix)
            knob("LEVEL", 3, p.level, 0.5, \.level)
            ReductionMeter(index: meter).place(376, 16, 118, 62)
            PickWindow(title: "ATTACK", options: Mix.attacks, index: Int(p.attack), ink: .white) { j in
                edit { $0.attack = Double(j) }
            }.place(376, 86, 118, 46)
            deckKey("REMOVE") { edit { $0 = Squeeze() } }.accessibilityLabel("Remove Squeeze").place(376, 138, 118, 24)
        }
    }
}

/// Reads and writes one master effect by its place in the shared list.
@MainActor private struct EffectValues {
    let studio: Studio
    let i: Int
    var on: Bool { studio.shownEffect(i, 0) == 1 }
    func callAsFunction(_ j: Int) -> Double { studio.shownEffect(i, j) }
    func initial(_ j: Int) -> Double { Mix.effects[i].settings[j].1 }
    func set(_ j: Int, _ v: Double) { studio.editMix { $0.fx[i][j] = v } }
    func flip(_ j: Int) { studio.editMix { $0.fx[i][j] = 1 - $0.fx[i][j] } }
}

private struct EchoUnit: View {
    @Environment(Studio.self) private var s
    var body: some View {
        let fx = EffectValues(studio: s, i: 0)
        ZStack(alignment: .topLeading) {
            UnitCase(top: tone(0x4F7D52), bottom: tone(0x274A2C))
            Text("ECHO").font(condensed(28, .bold)).tracking(5).foregroundStyle(Bake.print).fixedSize()
                .frame(width: 180, alignment: .leading).place(30, 10, 180, 34)
            UnitLamp(name: "Echo", on: fx.on, colour: tone(0xFF6A3A)) { fx.flip(0) }.place(238, 8, 34, 34)
            TapeLoop().place(20, 52, 150, 60)
            PickWindow(title: "TIME", options: ["1/16", "1/8", "3/16", "1/4", "3/8", "1/2"], index: Int(fx(1)), ink: Bake.print) {
                fx.set(1, Double($0))
            }.place(186, 58, 82, 48)
            ForEach(0..<4) { n in
                UnitKnob(title: ["FEEDBACK", "TONE", "WOW", "RETURN"][n], value: fx(n + 2), initial: fx.initial(n + 2),
                         radius: 20, paint: .cream, ink: Bake.print, read: tone(0xFFE0B0)) { fx.set(n + 2, $0) }
                    .position(x: 42 + CGFloat(n) * 68, y: 153)
            }
        }
    }
}

/// The tape path inside the echo. A picture, so it doesn't move.
private struct TapeLoop: View {
    var body: some View {
        Canvas { ctx, size in
            var tape = Path()
            tape.move(to: CGPoint(x: 18, y: 45))
            tape.addCurve(to: CGPoint(x: 44, y: 23), control1: CGPoint(x: 8, y: 20), control2: CGPoint(x: 30, y: 10))
            tape.addCurve(to: CGPoint(x: 84, y: 33), control1: CGPoint(x: 58, y: 37), control2: CGPoint(x: 66, y: 51))
            tape.addCurve(to: CGPoint(x: 130, y: 20), control1: CGPoint(x: 102, y: 15), control2: CGPoint(x: 112, y: 6))
            tape.addCurve(to: CGPoint(x: 112, y: 49), control1: CGPoint(x: 148, y: 34), control2: CGPoint(x: 136, y: 51))
            tape.addLine(to: CGPoint(x: 30, y: 49))
            tape.closeSubpath()
            ctx.stroke(tape, with: .color(tone(0x7A5136)), lineWidth: 3)
            for x: CGFloat in [28, 126] {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 6, y: 37, width: 12, height: 12)), with: .color(tone(0xC9CDD2)))
            }
            for x: CGFloat in [58, 80] {
                ctx.fill(Path(roundedRect: CGRect(x: x, y: 43, width: 12, height: 13), cornerRadius: 2), with: .color(tone(0xE3E5E8)))
            }
        }
        .background(RoundedRectangle(cornerRadius: 8).fill(tone(0x1A120B)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.black.opacity(0.5), lineWidth: 2))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct HallUnit: View {
    @Environment(Studio.self) private var s
    private let ink = tone(0x22201C)
    var body: some View {
        let fx = EffectValues(studio: s, i: 1)
        let size = fx(1), damp = fx(2)
        ZStack(alignment: .topLeading) {
            UnitCase(top: tone(0xF4ECD8), bottom: tone(0xD9CDB0))
            Text("hall").font(.system(size: 28, weight: .semibold, design: .rounded)).foregroundStyle(ink).fixedSize()
                .frame(width: 180, alignment: .leading).place(30, 8, 180, 36)
            UnitLamp(name: "Hall", on: fx.on, colour: tone(0xE8761E)) { fx.flip(0) }.place(238, 8, 34, 34)
            // The tail grows with size and shrinks with damping.
            Canvas { ctx, box in
                let length = 2 + size * 11 * (1 - damp * 0.45)
                for i in 0..<20 {
                    let tall = max(2, box.height * CGFloat(exp(-Double(i) / length)))
                    ctx.fill(Path(CGRect(x: CGFloat(i) * 12.4, y: box.height - tall, width: 6, height: tall)), with: .color(tone(0x22509A)))
                }
            }.allowsHitTesting(false).accessibilityHidden(true).place(20, 54, 244, 46)
            ForEach(0..<3) { n in
                UnitKnob(title: ["size", "damp", "return"][n], value: fx(n + 1), initial: fx.initial(n + 1), radius: 25,
                         paint: n == 0 ? .red : .black, ink: ink, read: tone(0x22509A),
                         font: .system(size: 14, weight: .semibold, design: .rounded)) { fx.set(n + 1, $0) }
                    .position(x: 54 + CGFloat(n) * 90, y: 146)
            }
        }
    }
}

private struct GlueUnit: View {
    @Environment(Studio.self) private var s
    var body: some View {
        let fx = EffectValues(studio: s, i: 2)
        ZStack(alignment: .topLeading) {
            UnitCase(top: tone(0x3A3C41), bottom: tone(0x141518))
            Text("GLUE").font(mono(24)).tracking(4).foregroundStyle(.white).fixedSize()
                .frame(width: 180, alignment: .leading).place(30, 10, 180, 32)
            UnitLamp(name: "Glue", on: fx.on, colour: Metal.lamp) { fx.flip(0) }.place(238, 8, 34, 34)
            ReductionMeter(index: 16).place(22, 52, 102, 56)
            PickWindow(title: "ATTACK", options: Mix.attacks, index: Int(fx(3)), ink: .white) { fx.set(3, Double($0)) }
                .place(136, 54, 72, 48)
            PickWindow(title: "RATIO", options: ["2:1", "4:1", "10:1"], index: Int(fx(4)), ink: .white) { fx.set(4, Double($0)) }
                .place(214, 54, 54, 48)
            ForEach(0..<3) { n in
                let j = [1, 2, 6][n]
                UnitKnob(title: ["SQUASH", "RELEASE", "MIX"][n], value: fx(j), initial: fx.initial(j), radius: 21,
                         paint: .grey, ink: .white, read: tone(0xFFCF7A)) { fx.set(j, $0) }
                    .position(x: 46 + CGFloat(n) * 68, y: 151)
            }
            deckKey("HPF", lit: fx(5) == 1) { fx.flip(5) }.help("Keep the low end from driving the compressor")
                .accessibilityLabel("Sidechain high-pass filter").place(222, 124, 50, 30)
            deckKey("AUTO", lit: fx(7) == 1) { fx.flip(7) }.help("Let the release follow the music")
                .accessibilityLabel("Automatic release").place(222, 168, 50, 30)
        }
    }
}

private struct WallUnit: View {
    @Environment(Studio.self) private var s

    var body: some View {
        let fx = EffectValues(studio: s, i: 3)
        let ceiling = fx(1)
        ZStack(alignment: .topLeading) {
            UnitCase(top: tone(0xB8371F), bottom: tone(0x6C1709))
            Text("WALL").font(.system(size: 24, weight: .heavy).width(.expanded)).tracking(3).foregroundStyle(.white).fixedSize()
                .frame(width: 180, alignment: .leading).place(30, 10, 180, 32)
            UnitLamp(name: "Wall", on: fx.on, colour: tone(0xFFD23A)) { fx.flip(0) }.place(238, 8, 34, 34)
            DeckDial(title: "CEILING", fraction: (ceiling + 12) / 12, reading: String(format: "%.1f dBTP", ceiling),
                     radius: 44, tint: tone(0xC9321A), caption: false, ticks: .white, reset: { fx.set(1, fx.initial(1)) },
                     turn: { next in fx.set(1, 12 * next - 12) }).position(x: 92, y: 122)
            Text("CEILING").font(mono(13)).tracking(2).foregroundStyle(.white).lineLimit(1)
                .accessibilityHidden(true).place(32, 190, 120, 20)
            WallWindow(value: String(format: "%.1f", ceiling), unit: "dBTP", colour: tone(0xFFCF7A)).place(170, 66, 94, 52)
            Live { WallReduction() }.place(170, 142, 94, 52)
        }
    }
}

private struct WallReduction: View {
    var body: some View {
        WallWindow(value: String(format: "%.1f", Meters.shared(.reduction(17))), unit: "GR dB", colour: tone(0xFF9A80))
    }
}

private struct WallWindow: View {
    let value: String
    let unit: String
    let colour: Color
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(mono(18)).foregroundStyle(colour)
            Text(unit).font(mono(11)).foregroundStyle(tone(0xC9A878))
        }.lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity).modifier(SmokedGlass())
            .accessibilityElement(children: .combine)
    }
}
