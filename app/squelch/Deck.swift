import SwiftUI

// Studio Deck: brushed aluminium, anodised bays, smoked glass and amber lamps,
// a family with the reel-to-reel player. Panels are laid out on a fixed canvas
// and ScaledPanel fits that canvas to the window.

func tone(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

enum Metal {
    static let engraving = tone(0x2A2C30)
    static let bone = tone(0xF2EDE2)
    static let dimText = tone(0xB9B5AB)
    static let lamp = tone(0xFFB547)
    static let lampOff = tone(0x4A3A22)
    static let hot = tone(0xFF5A3C)
    static let glassText = tone(0xFFDCA0)
    static let darkInk = tone(0x2A1C05)
}

private func vertical(_ hexes: UInt32...) -> LinearGradient {
    LinearGradient(colors: hexes.map(tone), startPoint: .top, endPoint: .bottom)
}

extension View {
    /// Positions a control by its top-left corner on the panel canvas.
    func place(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> some View {
        frame(width: width, height: height).position(x: x + width / 2, y: y + height / 2)
    }
}

/// Repeatable noise, so a panel has the same grain on every launch.
struct Grain {
    private var state: UInt64
    init(_ seed: UInt64) { state = (seed &* 0x9E37_79B9_7F4A_7C15) | 1 }
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state % 10_000) / 10_000
    }
}

// MARK: - Surfaces

struct BrushedPlate: View {
    var body: some View {
        Canvas { ctx, size in
            let all = Path(CGRect(origin: .zero, size: size))
            ctx.fill(all, with: .linearGradient(Gradient(colors: [tone(0xE3E5E8), tone(0xBFC3C8)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grain = Grain(7)
            var x: CGFloat = 0
            while x < size.width {
                let light = grain.next() > 0.5
                let alpha = 0.03 + grain.next() * 0.07
                let line = Path(CGRect(x: x, y: 0, width: 1, height: size.height))
                ctx.fill(line, with: .color(light ? .white.opacity(alpha) : .black.opacity(alpha * 0.6)))
                x += 1 + CGFloat(Int(grain.next() * 3))
            }
            ctx.fill(all, with: .radialGradient(Gradient(colors: [.white.opacity(0.5), .white.opacity(0)]),
                                                center: CGPoint(x: size.width * 0.3, y: 0),
                                                startRadius: 0, endRadius: size.width * 0.7))
        }
        .overlay(alignment: .top) { Rectangle().fill(.white).frame(height: 2) }
        .accessibilityHidden(true)
    }
}

struct AnodisedBay: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [tone(0x2B2D31), tone(0x1D1E21)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grain = Grain(11)
            var y: CGFloat = 0
            while y < size.height {
                let line = Path(CGRect(x: 0, y: y, width: size.width, height: 1))
                ctx.fill(line, with: .color(grain.next() > 0.5 ? .white.opacity(0.03) : .black.opacity(0.06)))
                y += 2 + CGFloat(Int(grain.next() * 2))
            }
        }
        // The machined lip where the aluminium meets the bay.
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                Rectangle().fill(.white.opacity(0.7)).frame(height: 1)
                Rectangle().fill(tone(0x8D9198)).frame(height: 3)
                Rectangle().fill(.black).frame(height: 1)
            }.offset(y: -4)
        }
        .accessibilityHidden(true)
    }
}

struct SmokedGlass: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        return content
            .background {
                shape.fill(RadialGradient(colors: [tone(0x1C1914), tone(0x0A0907)], center: .top,
                                          startRadius: 0, endRadius: 620)
                    .shadow(.inner(color: .black, radius: 5, y: 3)))
                    .overlay {
                        LinearGradient(stops: [.init(color: .white.opacity(0.09), location: 0),
                                               .init(color: .white.opacity(0.02), location: 0.3),
                                               .init(color: .clear, location: 0.302)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing).clipShape(shape)
                    }
            }
            .background {
                RoundedRectangle(cornerRadius: 11).fill(tone(0x17181B)).padding(-5)
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.14)).padding(-5.5))
            }
    }
}

struct PanelScrew: View {
    let angle: Double
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [.white, tone(0xB9BDC3), tone(0x6B7078)],
                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 9))
            .overlay(Rectangle().fill(tone(0x4A4E55)).frame(width: 11, height: 2).rotationEffect(.degrees(angle)))
            .overlay(Circle().stroke(.black.opacity(0.35)))
            .frame(width: 12, height: 12)
            .shadow(color: .white.opacity(0.6), radius: 0, y: 1)
            .accessibilityHidden(true)
    }
}

/// The aluminium top, the dark bay and the screws behind every Studio Deck panel.
struct DeckChassis: View {
    let bay: CGFloat
    var body: some View {
        GeometryReader { geo in
            BrushedPlate()
            AnodisedBay().frame(height: geo.size.height - bay).offset(y: bay)
            PanelScrew(angle: 20).position(x: 20, y: 20)
            PanelScrew(angle: 70).position(x: geo.size.width - 20, y: 20)
        }.allowsHitTesting(false)
    }
}

// MARK: - Lettering

struct Engraved: View {
    let text: String
    var size: CGFloat = 12
    init(_ text: String, size: CGFloat = 12) { self.text = text; self.size = size }
    var body: some View {
        Text(text).font(mono(size)).tracking(size * 0.16).lineLimit(1).fixedSize()
            .foregroundStyle(Metal.engraving)
            .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
    }
}

struct NamePlate: View {
    let name: String
    let top: Color
    let bottom: Color
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        return Text(name).font(.system(size: 25, weight: .heavy).width(.expanded)).tracking(1)
            .foregroundStyle(tone(0xF4F5F6)).shadow(color: .black.opacity(0.6), radius: 0, y: 1)
            .lineLimit(1).fixedSize().padding(.horizontal, 18).frame(height: 44)
            .background(shape.fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .black.opacity(0.4)],
                                                       startPoint: .top, endPoint: .bottom)))
            .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
            .accessibilityAddTraits(.isHeader)
    }
}

struct DrumCounter: View {
    let text: String
    var big = false
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, digit in
                let mark = digit == ":" || digit == "/"
                Text(String(digit)).font(mono(big ? 35 : 27)).foregroundStyle(tone(0xF4F1EA))
                    .frame(width: (big ? 34 : 27) * (mark ? 0.52 : 1), height: big ? 54 : 42)
                    .background(LinearGradient(stops: [.init(color: .black, location: 0),
                                                       .init(color: tone(0x2C2D30), location: 0.22),
                                                       .init(color: tone(0x3A3B3F), location: 0.5),
                                                       .init(color: tone(0x2C2D30), location: 0.78),
                                                       .init(color: .black, location: 1)],
                                               startPoint: .top, endPoint: .bottom))
            }
        }
        .padding(5)
        // Light only the housing. A shadow on the whole stack also draws under each digit.
        .background(RoundedRectangle(cornerRadius: 5).fill(tone(0x0C0C0E))
            .shadow(color: .white, radius: 0, y: 1))
    }
}

// MARK: - Keys

struct DeckLamp: View {
    let colour: Color?
    var size: CGFloat = 8
    /// A dark socket keeps the lamp readable on a lit amber key.
    var socket = false
    var body: some View {
        Circle().fill(colour ?? Metal.lampOff).frame(width: size, height: size)
            .shadow(color: (colour ?? .clear).opacity(0.9), radius: colour == nil ? 0 : socket ? 2 : 5)
            .overlay(Circle().stroke(.black.opacity(0.5)))
            .background(Circle().fill(socket ? Metal.darkInk : .clear).padding(-3))
    }
}

/// Dark rack key. A lit key stays down, like a latched selector.
struct DeckKey: ButtonStyle {
    var lit = false
    var size: CGFloat = 12
    /// Lights red instead of amber, for mutes.
    var alarm = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || lit
        let shape = RoundedRectangle(cornerRadius: 4)
        let face = !lit ? vertical(0x4A4D52, 0x313338)
            : alarm ? vertical(0xFF9D86, 0xE0452A, 0xA92A14) : vertical(0xFFD58C, 0xFFB547, 0xE2962A)
        return configuration.label
            .font(mono(size)).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(lit ? (alarm ? Color.white : Metal.darkInk) : Metal.bone)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(face))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .clear],
                                                       startPoint: .top, endPoint: .center)))
            .offset(y: down ? 3 : 0)
            .background(shape.fill(tone(0x0F1012)).offset(y: 4)
                .shadow(color: .black.opacity(0.5), radius: down ? 1 : 4, y: down ? 1 : 3))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
    }
}

func deckKey(_ label: String, lit: Bool = false, size: CGFloat = 12, action: @escaping () -> Void) -> some View {
    Button(label, action: action).buttonStyle(DeckKey(lit: lit, size: size))
        .accessibilityAddTraits(lit ? .isSelected : [])
}

/// Tall silver piano key, as on the tape deck.
struct SilverKey: ButtonStyle {
    var latched = false
    var dimmed = false
    var amber = false
    /// Red with white lettering, for recording.
    var alarm = false
    var depth: CGFloat = 7
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || latched
        let shape = RoundedRectangle(cornerRadius: 5)
        let face = alarm ? vertical(0xFF8A72, 0xD5351C, 0xA92A14)
            : amber ? vertical(0xFFD58C, 0xFFB547, 0xE2962A)
            : dimmed ? vertical(0xB9BDC3, 0x989DA4) : vertical(0xF7F8F9, 0xDFE2E6, 0xC3C7CD)
        return configuration.label
            .font(mono(14)).lineLimit(1).foregroundStyle(alarm ? Color.white : Metal.engraving)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(face))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white, .white.opacity(0)],
                                                       startPoint: .top, endPoint: .center)))
            .offset(y: down ? depth - 2 : 0)
            .background(shape.fill(vertical(0x8A8F96, 0x3D4046)).offset(y: depth)
                .shadow(color: .black.opacity(0.5), radius: down ? 2 : 6, y: down ? 2 : 5))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
    }
}

struct DeckTransport: View {
    let studio: Studio
    let muted: Bool
    let mute: () -> Void
    var muteWidth: CGFloat = 88
    var body: some View {
        HStack(spacing: 8) {
            Button(action: mute) {
                HStack(spacing: 9) {
                    DeckLamp(colour: muted ? Metal.hot : nil, size: 10)
                    Text("MUTE")
                }
            }.buttonStyle(SilverKey(latched: muted)).frame(width: muteWidth)
                .accessibilityAddTraits(muted ? .isSelected : [])
            TransportKey(studio: studio)
        }
    }
}

struct TransportKey: View {
    let studio: Studio
    var body: some View {
        if let error = studio.error {
            Button("RETRY AUDIO") { studio.retry() }.buttonStyle(SilverKey(amber: true)).help(error)
        } else {
            Button { studio.transport() } label: {
                HStack(spacing: 13) {
                    Image(systemName: studio.running ? "stop.fill" : "play.fill").font(.system(size: 20))
                    Text(studio.running ? "STOP" : "START").font(mono(16))
                }
            }.buttonStyle(SilverKey(latched: studio.running, amber: studio.running))
        }
    }
}

struct DeckBanks: View {
    let selected: Int
    let playing: Int
    let filled: (Int) -> Bool
    let choose: (Int) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<8) { b in
                Button { choose(b) } label: {
                    HStack(spacing: 8) {
                        DeckLamp(colour: playing == b ? Metal.hot : filled(b) ? Metal.lamp : nil, socket: b == selected)
                        Text(letters[b])
                    }
                }.buttonStyle(DeckKey(lit: b == selected, size: 15)).frame(width: 58)
                    .accessibilityLabel("Bank " + letters[b])
                    .accessibilityValue(playing == b ? "Playing" : filled(b) ? "Has a pattern" : "Empty")
                    .accessibilityAddTraits(b == selected ? .isSelected : [])
            }
        }
    }
}

struct DeckLength: View {
    let length: Int
    let update: (Int) -> Void
    var body: some View {
        HStack(spacing: 6) {
            Text("LENGTH").font(mono(12)).tracking(2).foregroundStyle(Metal.dimText).fixedSize()
            deckKey("−", size: 17) { update(length - 1) }.frame(width: 36)
                .disabled(length <= 1).accessibilityLabel("Shorten pattern")
            Text(String(format: "%02d", length)).font(mono(22)).foregroundStyle(Metal.lamp).frame(width: 36)
                .accessibilityLabel("Pattern length").accessibilityValue(String(length))
            deckKey("+", size: 17) { update(length + 1) }.frame(width: 36)
                .disabled(length >= 16).accessibilityLabel("Lengthen pattern")
        }
    }
}

// MARK: - Knobs

private struct KnobScale: View {
    let radius: CGFloat
    let colour: Color
    var body: some View {
        Canvas { ctx, size in
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: .degrees(-135))
            let count = radius > 30 ? 30 : 10
            for i in 0...count {
                let major = i % 5 == 0
                let length: CGFloat = radius > 60 ? (major ? 13 : 7) : major ? (radius > 30 ? 8 : 5) : 4
                let width: CGFloat = major ? 2 : 1.2
                ctx.fill(Path(CGRect(x: -width / 2, y: -radius - 5 - length, width: width, height: length)),
                         with: .color(colour))
                ctx.rotate(by: .degrees(270 / Double(count)))
            }
        }
        .frame(width: radius * 2 + 44, height: radius * 2 + 44)
    }
}

private struct KnobSkirt: View {
    let radius: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0..<72 {
                var wedge = Path()
                wedge.move(to: centre)
                wedge.addArc(center: centre, radius: radius, startAngle: .degrees(Double(i) * 5),
                             endAngle: .degrees(Double(i) * 5 + 5.3), clockwise: false)
                wedge.closeSubpath()
                ctx.fill(wedge, with: .color(i % 2 == 0 ? tone(0x3D4046) : tone(0x101114)))
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .shadow(color: .black.opacity(0.45), radius: radius * 0.16, y: radius * 0.16)
    }
}

private struct KnobCap: View {
    let radius: CGFloat
    var body: some View {
        // Light stays still while the pointer turns, like a spun metal cap.
        Circle()
            .fill(AngularGradient(stops: [.init(color: tone(0xFBFCFC), location: 0),
                                          .init(color: tone(0xA4A9B0), location: 0.117),
                                          .init(color: tone(0xEFF1F3), location: 0.256),
                                          .init(color: tone(0x969BA3), location: 0.389),
                                          .init(color: tone(0xF7F8F9), location: 0.556),
                                          .init(color: tone(0xA1A6AD), location: 0.694),
                                          .init(color: tone(0xEEF0F2), location: 0.833),
                                          .init(color: tone(0xFBFCFC), location: 1)],
                                  center: .center, angle: .degrees(-70)))
            .overlay(Circle().strokeBorder(.white.opacity(0.5)))
            .overlay(Circle().stroke(.black.opacity(0.55)))
            .frame(width: radius * 1.48, height: radius * 1.48)
    }
}

/// Turns any knob: drag up or down, double-click to reset. `watch` hears when its value should show.
struct KnobTurn: ViewModifier {
    let title: String
    let fraction: Double
    let reading: String
    let increment: Double
    let reset: () -> Void
    let watch: (Bool) -> Void
    let turn: (Double) -> Void
    @State private var origin: Double?
    @State private var hovering = false

    private func finishDrag() {
        origin = nil
        if !hovering { watch(false) }
    }

    func body(content: Content) -> some View {
        content
            .contentShape(Circle().inset(by: -6))
            .onHover { over in
                hovering = over
                if origin == nil { watch(over) }
            }
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                if origin == nil { watch(true) }
                let start = origin ?? fraction
                origin = start
                let next = start - Double(drag.translation.height) / 170
                if next.isFinite { turn(min(1, max(0, next))) }
            }.onEnded { _ in finishDrag() })
            .onTapGesture(count: 2, perform: reset)
            .help("Drag up or down to adjust \(title.lowercased()). Double-click to reset.")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title).accessibilityValue(reading)
            .accessibilityAdjustableAction { direction in
                turn(min(1, max(0, fraction + (direction == .increment ? increment : -increment))))
            }
    }
}

/// A knob centred on its own frame. The caption shows the value while the pointer is over the knob.
struct DeckDial: View {
    let title: String
    let fraction: Double
    let reading: String
    var radius: CGFloat = 42
    let tint: Color
    var caption = true
    var ticks = Metal.engraving
    var increment = 0.01
    let reset: () -> Void
    var watch: (Bool) -> Void = { _ in }
    let turn: (Double) -> Void
    @State private var showing = false

    var body: some View {
        ZStack {
            KnobScale(radius: radius, colour: ticks)
            KnobSkirt(radius: radius)
            KnobCap(radius: radius)
            Capsule().fill(tint).overlay(Capsule().stroke(.black.opacity(0.45)))
                .frame(width: 4, height: radius * 0.62)
                .offset(y: -radius * 0.69)
                .rotationEffect(.degrees(-135 + 270 * min(1, max(0, fraction))))
        }
        .frame(width: radius * 2, height: radius * 2)
        .modifier(KnobTurn(title: title, fraction: fraction, reading: reading, increment: increment, reset: reset,
                           watch: { on in
                               showing = on
                               watch(on)
                           }, turn: turn))
        .overlay(alignment: .bottom) {
            if caption {
                Engraved(showing ? reading : title, size: radius > 60 ? 15 : 12)
                    .offset(y: radius > 60 ? 46 : 32).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}

struct DeckFader: View {
    let title: String
    let value: Double
    let update: (Double) -> Void
    var body: some View {
        GeometryReader { geo in
            let travel = max(1, geo.size.width - 20)
            ZStack(alignment: .leading) {
                Capsule().fill(.black).frame(height: 6)
                    .shadow(color: .white.opacity(0.2), radius: 0, y: 1)
                RoundedRectangle(cornerRadius: 3)
                    .fill(LinearGradient(stops: [.init(color: tone(0xFBFCFC), location: 0),
                                                 .init(color: tone(0xC9CDD2), location: 0.38),
                                                 .init(color: tone(0x2A2C30), location: 0.5),
                                                 .init(color: tone(0xDFE2E6), location: 0.62),
                                                 .init(color: tone(0x9BA0A8), location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 20, height: 32).shadow(color: .black.opacity(0.6), radius: 3, y: 4)
                    .offset(x: travel * value)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let next = Double((drag.location.x - 10) / travel)
                if next.isFinite { update(min(1, max(0, next))) }
            })
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title).accessibilityValue("\(Int((value * 100).rounded())) percent")
        .accessibilityAdjustableAction { direction in
            update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01))))
        }
    }
}

// MARK: - VU meter

enum VU {
    // A peak of -9 dBFS reads 0 VU, leaving the needle room to move on a busy part.
    static let reference = 0.355
    /// Needle travel for a level in VU: 1 is the right-hand stop at +3.
    static func travel(db: Double) -> Double { min(1, max(0, pow(10, (db - 3) / 20))) }
    static func travel(peak: Double) -> Double {
        guard peak.isFinite, peak > 0 else { return 0 }
        return min(1, peak / reference * travel(db: 0))
    }
    static func point(_ travel: Double, _ radius: CGFloat) -> CGPoint {
        let t = (-135 + 90 * travel) * Double.pi / 180
        return CGPoint(x: 144 + radius * CGFloat(cos(t)), y: 172 + radius * CGFloat(sin(t)))
    }
}

private struct VUFace: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [tone(0xFFF2C9), tone(0xE3CD92)]),
                                           center: CGPoint(x: 144, y: 154), startRadius: 0, endRadius: 190))
            let black = tone(0x29211A), red = tone(0xA42117)
            func arc(_ a: Double, _ b: Double) -> Path {
                Path { p in
                    p.move(to: VU.point(a, 132))
                    for i in 1...30 { p.addLine(to: VU.point(a + (b - a) * Double(i) / 30, 132)) }
                }
            }
            let zero = VU.travel(db: 0)
            ctx.stroke(arc(0, zero), with: .color(black), lineWidth: 2)
            ctx.stroke(arc(zero, 1), with: .color(red), lineWidth: 6)
            for db in [-20, -10, -7, -5, -3, -2, -1, 0, 1, 2, 3] {
                let at = VU.travel(db: Double(db))
                let labelled = [-20, -10, -5, -3, 0, 3].contains(db)
                var tick = Path()
                tick.move(to: VU.point(at, 132))
                tick.addLine(to: VU.point(at, labelled ? 121 : 126))
                ctx.stroke(tick, with: .color(db > 0 ? red : black), lineWidth: 2)
                if labelled {
                    ctx.draw(Text(String(abs(db))).font(mono(12)).foregroundStyle(db >= 0 ? red : black),
                             at: VU.point(at, 145))
                }
            }
            ctx.draw(Text("VU").font(.system(size: 18, weight: .medium, design: .serif)).foregroundStyle(black),
                     at: CGPoint(x: 144, y: 98))
        }
    }
}

private struct VUNeedle: Shape {
    var level: Double
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: VU.point(level, 20))
        p.addLine(to: VU.point(level, 134))
        return p
    }
}

/// Limit redraws to the needle. The audio host keeps measuring with the window closed.
struct VUMeter: View {
    let channel: Int
    var body: some View {
        ZStack {
            VUFace()
            TimelineView(.periodic(from: .now, by: 1 / 30)) { _ in
                let left = mixer_meter(UInt32(2 * channel)), right = mixer_meter(UInt32(2 * channel + 1))
                let level = VU.travel(peak: Double(max(left, right)))
                VUNeedle(level: level).stroke(tone(0x15110D), lineWidth: 2)
                    .shadow(color: .black.opacity(0.25), radius: 0.5, x: 5, y: 3)
                    .animation(.easeOut(duration: 0.16), value: level)
            }
            Rectangle().fill(tone(0x17181B)).frame(height: 18).frame(maxHeight: .infinity, alignment: .bottom)
            LinearGradient(stops: [.init(color: .white.opacity(0.24), location: 0),
                                   .init(color: .white.opacity(0.18), location: 0.42),
                                   .init(color: .clear, location: 0.421)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .frame(width: 288, height: 154).clipShape(RoundedRectangle(cornerRadius: 5))
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(vertical(0x2C2E32, 0x121316))
            .shadow(color: .black.opacity(0.4), radius: 5, y: 5))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(
            LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .center)))
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore).accessibilityLabel("Output level meter")
    }
}

// MARK: - Sixteen steps

/// Step keys and the glass above them share these columns, so notes sit over their keys.
struct StepColumns {
    let width: CGFloat
    var cell: CGFloat { ((width - 60) / 4 - 24) / 4 }
    func x(_ i: Int) -> CGFloat {
        CGFloat(i / 4) * ((width - 60) / 4 + 20) + CGFloat(i % 4) * (cell + 8)
    }
    func step(at x: CGFloat) -> Int? {
        (0..<16).first { x >= self.x($0) - 4 && x <= self.x($0) + cell + 4 }
    }
}

struct StepLamp: View {
    let on: Bool
    let playing: Bool
    var body: some View {
        let colour = playing ? Metal.hot : tone(0xFFA31F)
        Capsule().fill(on || playing ? colour : tone(0x5A4A34)).frame(width: 26, height: 5)
            .shadow(color: on || playing ? colour.opacity(0.9) : .clear, radius: 4)
    }
}
