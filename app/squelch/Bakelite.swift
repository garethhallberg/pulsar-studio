import SwiftUI

// Bakelite: hammered enamel in an oak case, with cream pointer knobs, label tape
// and neon lamps. Shared by Vector-9, Nova-6 and later Orbit-1.

func condensed(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
    .system(size: size, weight: weight).width(.condensed)
}

enum Bake {
    static let print = tone(0xFDF6E2)
    static let brown = tone(0x3A2410)
    static let neon = tone(0xFF8A2E)
    static let neonCore = tone(0xFFE6C2)
    static let neonText = tone(0xFFB27A)
    static let neonDim = tone(0xD9B48F)
    static let red = tone(0xFF6A50)
    static let trace = tone(0xB3260F)
    static let orangeTape = [tone(0xC9561F), tone(0x983A10)]
    static let blackTape = [tone(0x26272B), tone(0x141518)]
    static let redTape = [tone(0xB3301C), tone(0x8C2010)]
}

// MARK: - Case

/// Hammered paint: a tile of smooth bumps lit from the top left. Built once, then repeated.
@MainActor private enum Hammertone {
    private static let side = 512

    /// Smooth random hills. The lattice wraps, so the tile has no seam.
    private static func hills(_ cells: Int, seed: UInt64) -> [Double] {
        var grain = Grain(seed)
        let peaks = (0..<cells * cells).map { _ in grain.next() }
        // Each pixel falls between two lattice points. Ease from one to the other.
        let lattice = (0..<side).map { (at: Int) -> (near: Int, far: Int, ease: Double) in
            let u = Double(at * cells) / Double(side)
            let near = Int(u), t = u - Double(near)
            return (near, (near + 1) % cells, t * t * t * (t * (t * 6 - 15) + 10))
        }
        var field = [Double](repeating: 0, count: side * side)
        for y in 0..<side {
            let v = lattice[y]
            for x in 0..<side {
                let u = lattice[x]
                let top = peaks[v.near * cells + u.near] * (1 - u.ease) + peaks[v.near * cells + u.far] * u.ease
                let bottom = peaks[v.far * cells + u.near] * (1 - u.ease) + peaks[v.far * cells + u.far] * u.ease
                field[y * side + x] = top * (1 - v.ease) + bottom * v.ease
            }
        }
        return field
    }

    static let tile: Image? = {
        let large = hills(74, seed: 3), medium = hills(131, seed: 5), small = hills(233, seed: 7)
        let field = large.indices.map { large[$0] + medium[$0] * 0.6 + small[$0] * 0.22 }
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            let above = (y + side - 1) % side * side, below = (y + 1) % side * side
            for x in 0..<side {
                let across = field[y * side + (x + 1) % side] - field[y * side + (x + side - 1) % side]
                let slope = across + field[below + x] - field[above + x]
                let alpha = min(0.4, abs(slope) * (slope > 0 ? 0.22 : 0.4))
                let at = (y * side + x) * 4
                let white = slope > 0 ? UInt8(alpha * 255) : 0 // Premultiplied.
                pixels[at] = white
                pixels[at + 1] = white
                pixels[at + 2] = white
                pixels[at + 3] = UInt8(alpha * 255)
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return Image(decorative: image, scale: 1)
    }()
}

private struct Oak: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [tone(0xB98046), tone(0x83522A)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grain = Grain(23)
            var x: CGFloat = 0
            while x < size.width {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addCurve(to: CGPoint(x: x + CGFloat(grain.next() * 5 - 2), y: size.height),
                              control1: CGPoint(x: x + CGFloat(grain.next() * 7 - 3), y: size.height * 0.33),
                              control2: CGPoint(x: x + CGFloat(grain.next() * 7 - 3), y: size.height * 0.66))
                let dark = grain.next() > 0.35
                ctx.stroke(line, with: .color(dark ? tone(0x3C1E08).opacity(0.12 + grain.next() * 0.22) : .white.opacity(0.09)),
                           lineWidth: 1)
                x += 1.6 + CGFloat(grain.next() * 2.4)
            }
        }
    }
}

struct EnamelCase: View {
    let top: Color
    let bottom: Color
    var body: some View {
        GeometryReader { geo in
            Oak()
            ZStack {
                LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
                Hammertone.tile?.resizable(resizingMode: .tile)
                RadialGradient(colors: [.white.opacity(0.22), .clear], center: UnitPoint(x: 0.26, y: 0),
                               startRadius: 0, endRadius: geo.size.width * 0.62)
                RadialGradient(colors: [.black.opacity(0.28), .clear], center: UnitPoint(x: 0.85, y: 1),
                               startRadius: 0, endRadius: geo.size.width * 0.55)
            }
            .overlay(Rectangle().strokeBorder(.white.opacity(0.28)))
            .frame(width: geo.size.width - 52, height: geo.size.height)
            .shadow(color: .black.opacity(0.7), radius: 7)
            .offset(x: 26)
            ForEach(0..<4) { i in
                BrassScrew(angle: Double(35 + i * 47))
                    .position(x: i % 2 == 0 ? 46 : geo.size.width - 46, y: i < 2 ? 20 : geo.size.height - 20)
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct BrassScrew: View {
    let angle: Double
    var body: some View {
        Circle().fill(RadialGradient(colors: [tone(0xFFF6D8), tone(0xC9A95C), tone(0x7D602A)],
                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 12))
            .overlay(Rectangle().fill(tone(0x3D3A30)).frame(width: 15, height: 2).rotationEffect(.degrees(angle)))
            .frame(width: 16, height: 16).shadow(color: .black.opacity(0.6), radius: 1.5, y: 1)
    }
}

// MARK: - Lettering

struct EnamelTitle: View {
    let name: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(condensed(42, .bold)).tracking(4).accessibilityAddTraits(.isHeader)
            Text(subtitle).font(condensed(15)).tracking(1.5)
        }
        .lineLimit(1).fixedSize().foregroundStyle(Bake.print)
        .shadow(color: .black.opacity(0.55), radius: 1, y: 1)
    }
}

struct PrintedLabel: View {
    let text: String
    var size: CGFloat = 15
    init(_ text: String, size: CGFloat = 15) { self.text = text; self.size = size }
    var body: some View {
        Text(text).font(condensed(size)).tracking(0.5).lineLimit(1).fixedSize()
            .foregroundStyle(Bake.print).shadow(color: .black.opacity(0.5), radius: 1, y: 1)
    }
}

/// Embossed label-maker tape, never stuck on quite straight.
struct LabelTape: View {
    let text: String
    var colours = Bake.blackTape
    var size: CGFloat = 14
    var tilt = 0.0
    init(_ text: String, colours: [Color] = Bake.blackTape, size: CGFloat = 14, tilt: Double = 0) {
        self.text = text
        self.colours = colours
        self.size = size
        self.tilt = tilt
    }
    var body: some View {
        Text(text).font(condensed(size, .bold)).tracking(size * 0.11).lineLimit(1).fixedSize()
            .foregroundStyle(tone(0xFBFAF4))
            .padding(.horizontal, size * 0.55).frame(height: size + 8)
            .background(Rectangle().fill(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.55), radius: 1, y: 1))
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.22)).frame(height: 1) }
            .rotationEffect(.degrees(tilt))
    }
}

// MARK: - Windows

/// Backlit cream paper behind glass, for drawings of the sound.
struct PaperWindow<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        return content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RadialGradient(colors: [tone(0xFFF6D2), tone(0xF6E0A6), tone(0xE3C47C)],
                                       center: UnitPoint(x: 0.5, y: 1), startRadius: 0, endRadius: 300))
            .overlay {
                LinearGradient(stops: [.init(color: .white.opacity(0.2), location: 0),
                                       .init(color: .white.opacity(0.14), location: 0.4),
                                       .init(color: .clear, location: 0.401)],
                               startPoint: .topLeading, endPoint: .bottomTrailing).allowsHitTesting(false)
            }
            .clipShape(shape)
            .background(RoundedRectangle(cornerRadius: 16).fill(tone(0x17181B)).padding(-6)
                .shadow(color: .black.opacity(0.4), radius: 7, y: 6))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.4), lineWidth: 1.5).padding(-7))
    }
}

struct NeonWindow: ViewModifier {
    var radius: CGFloat = 4
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return content
            .background(shape.fill(LinearGradient(colors: [tone(0x2C1308), tone(0x0C0402)], startPoint: .top, endPoint: .bottom)))
            .background(RoundedRectangle(cornerRadius: radius + 2).fill(tone(0x1A1B1E)).padding(-3))
            .overlay(RoundedRectangle(cornerRadius: radius + 3).stroke(.white.opacity(0.32)).padding(-3.5))
    }
}

struct NeonText: View {
    let text: String
    let size: CGFloat
    var spacing: CGFloat = 2
    var body: some View {
        Text(text).font(condensed(size)).monospacedDigit().tracking(spacing).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(Bake.neonText).shadow(color: tone(0xFF6A1F).opacity(0.9), radius: size * 0.18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct NeonTempo: View {
    let studio: Studio
    var body: some View {
        VStack(spacing: 13) {
            NeonText(text: String(studio.currentBPM), size: 42, spacing: 10).padding(.leading, 10)
                .frame(width: 146, height: 58).modifier(NeonWindow(radius: 6))
            LabelTape("TEMPO")
        }.modifier(Adjust(synth: studio, c: .tempo))
    }
}

/// The dark glass behind a board of neon lamps.
struct NeonBoard: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        return shape.fill(RadialGradient(colors: [tone(0x24140C), tone(0x0B0604)], center: .top, startRadius: 0, endRadius: 560))
            .overlay {
                LinearGradient(stops: [.init(color: .white.opacity(0.1), location: 0),
                                       .init(color: .white.opacity(0.02), location: 0.34),
                                       .init(color: .clear, location: 0.342)],
                               startPoint: .topLeading, endPoint: .bottomTrailing).clipShape(shape)
            }
            .background(RoundedRectangle(cornerRadius: 13).fill(tone(0x17181B)).padding(-5)
                .shadow(color: .black.opacity(0.4), radius: 7, y: 6))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.4), lineWidth: 1.5).padding(-6))
            .allowsHitTesting(false)
    }
}

struct NeonLamp: View {
    let on: Bool
    var hot = false
    var accent = false
    var body: some View {
        if on {
            Capsule().fill(accent ? Bake.red : Bake.neon)
                .overlay(Capsule().fill(hot ? Color.white : accent ? tone(0xFFD2C8) : Bake.neonCore).padding(hot ? 1.5 : 3))
                .shadow(color: (accent ? Bake.red : Bake.neon).opacity(0.75), radius: hot ? 7 : 4)
        } else {
            Capsule().fill(tone(0x2B1A12)).overlay(Capsule().strokeBorder(tone(0x4D3020)))
        }
    }
}

struct JewelLamp: View {
    let on: Bool
    var body: some View {
        Circle().fill(on ? tone(0xFF5A2A) : tone(0x4A1D12))
            .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(on ? 0.9 : 0.35), .clear],
                                                  center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 9)))
            .padding(3).background(Circle().fill(tone(0xD7DADE)))
            .overlay(Circle().stroke(tone(0x5C6168)))
            .shadow(color: on ? tone(0xFF5A2A).opacity(0.7) : .clear, radius: 9)
            .accessibilityHidden(true)
    }
}

// MARK: - Keys

private let bakeFace: [UInt32] = [0xFBF0D3, 0xE3CF9F]
private let bakeLit: [UInt32] = [0xF7AD6A, 0xD9702A]

struct BakeliteKey: ButtonStyle {
    var lit = false
    var size: CGFloat = 15
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || lit
        let shape = RoundedRectangle(cornerRadius: 7)
        return configuration.label
            .font(condensed(size, .bold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 4)
            .foregroundStyle(tone(0x2B1D10))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(LinearGradient(colors: (lit ? bakeLit : bakeFace).map(tone), startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(lit ? 0.35 : 0.95), .clear],
                                                       startPoint: .top, endPoint: .center), lineWidth: 1.5))
            .offset(y: down ? 3 : 0)
            .background(shape.fill(lit ? tone(0x7D3A10) : tone(0xA58A58)).offset(y: 4)
                .shadow(color: .black.opacity(0.45), radius: down ? 1.5 : 4, y: down ? 1 : 3))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Rectangle())
    }
}

func bakeKey(_ label: String, lit: Bool = false, size: CGFloat = 15, action: @escaping () -> Void) -> some View {
    Button(label, action: action).buttonStyle(BakeliteKey(lit: lit, size: size))
        .accessibilityAddTraits(lit ? .isSelected : [])
}

/// A round button in a chrome collar.
struct StrikeButton: ButtonStyle {
    let colours: [Color]
    var glow: Color?
    var latched = false
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || latched
        return configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                GeometryReader { geo in
                    let r = geo.size.width / 2
                    Circle().fill(RadialGradient(colors: colours, center: UnitPoint(x: 0.38, y: 0.26),
                                                 startRadius: 0, endRadius: r * 1.5))
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .clear, .black.opacity(0.35)],
                                                                      startPoint: .top, endPoint: .bottom), lineWidth: max(2, r * 0.07)))
                        .shadow(color: .black.opacity(0.55), radius: down ? 1 : r * 0.1, y: down ? 1 : r * 0.12)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .background {
                GeometryReader { geo in
                    let edge = max(3, geo.size.width * 0.055)
                    Circle().fill(LinearGradient(colors: [tone(0xF1F2F4), tone(0x8B9098)], startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().stroke(tone(0x4A4E55)))
                        .padding(-edge)
                        .shadow(color: .black.opacity(0.5), radius: 6, y: 6)
                        .shadow(color: glow ?? .clear, radius: glow == nil ? 0 : 11)
                }
            }
            .contentShape(Circle())
    }
}

struct BigStart: View {
    let studio: Studio
    var body: some View {
        let stop = studio.running || studio.error != nil
        return Button { if studio.error != nil { studio.retry() } else { studio.transport() } } label: {
            Text(studio.error != nil ? "RETRY" : studio.running ? "STOP" : "START")
                .font(condensed(25, .bold)).tracking(1.5).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: 1, y: 1)
        }
        .buttonStyle(StrikeButton(colours: stop ? [tone(0xF08A70), tone(0xC2341C), tone(0x6D1A0C)]
                                    : [tone(0x6FC08A), tone(0x1F7A42), tone(0x0F4A27)]))
        .frame(width: 120, height: 120)
        .help(studio.error ?? (studio.running ? "Stop" : "Start"))
    }
}

struct BakeliteBanks: View {
    let selected: Int
    let playing: Int
    let filled: (Int) -> Bool
    let choose: (Int) -> Void
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<8) { b in
                Button { choose(b) } label: {
                    VStack(spacing: 2) {
                        Text(letters[b])
                        // Red is sounding, brown has a pattern.
                        Capsule().fill(playing == b ? tone(0xE02A10) : filled(b) ? Bake.brown.opacity(0.75) : .clear)
                            .frame(width: 18, height: 4)
                    }
                }.buttonStyle(BakeliteKey(lit: b == selected, size: 18)).frame(width: 39)
                    .accessibilityLabel("Bank " + letters[b])
                    .accessibilityValue(playing == b ? "Playing" : filled(b) ? "Has a pattern" : "Empty")
                    .accessibilityAddTraits(b == selected ? .isSelected : [])
            }
        }
    }
}

struct BakeliteLength: View {
    let length: Int
    let update: (Int) -> Void
    var body: some View {
        HStack(spacing: 8) {
            bakeKey("−", size: 20) { update(length - 1) }.frame(width: 38)
                .disabled(length <= 1).accessibilityLabel("Shorten pattern")
            NeonText(text: String(length), size: 26).modifier(NeonWindow()).frame(width: 50)
                .accessibilityLabel("Pattern length").accessibilityValue(String(length))
            bakeKey("+", size: 20) { update(length + 1) }.frame(width: 38)
                .disabled(length >= 16).accessibilityLabel("Lengthen pattern")
        }
    }
}

/// The recessed row of pattern controls along the bottom of each panel.
struct PatternStrip<Trailing: View>: View {
    let selected: Int
    let playing: Int
    let filled: (Int) -> Bool
    let choose: (Int) -> Void
    let length: Int
    let update: (Int) -> Void
    @ViewBuilder let trailing: () -> Trailing
    var body: some View {
        HStack(spacing: 14) {
            LabelTape("BANK")
            BakeliteBanks(selected: selected, playing: playing, filled: filled, choose: choose)
            LabelTape("STEPS").padding(.leading, 8)
            BakeliteLength(length: length, update: update)
            Spacer(minLength: 0)
            HStack(spacing: 7) { trailing() }
        }
        .frame(height: 40).padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.24)
            .shadow(.inner(color: .black.opacity(0.5), radius: 4, y: 3))))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.12)))
    }
}

// MARK: - Knobs and faders

private struct Beak: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2, x = rect.midX, y = rect.midY
        var p = Path()
        p.move(to: CGPoint(x: x, y: y - r * 1.18))
        p.addLine(to: CGPoint(x: x + r * 0.34, y: y - r * 0.1))
        p.addLine(to: CGPoint(x: x + r * 0.36, y: y + r * 0.8))
        p.addQuadCurve(to: CGPoint(x: x - r * 0.36, y: y + r * 0.8), control: CGPoint(x: x, y: y + r * 1.02))
        p.addLine(to: CGPoint(x: x - r * 0.34, y: y - r * 0.1))
        p.closeSubpath()
        return p
    }
}

private struct NumberScale: View {
    let radius: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0...10 {
                let a = (-225 + Double(i) * 27) * Double.pi / 180
                func at(_ r: CGFloat) -> CGPoint { CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a))) }
                var tick = Path()
                tick.move(to: at(radius + 4))
                tick.addLine(to: at(radius + 10))
                ctx.stroke(tick, with: .color(Bake.print), lineWidth: 1.6)
                if radius > 40 || i % 2 == 0 {
                    ctx.draw(Text(String(i)).font(condensed(13)).foregroundStyle(Bake.print), at: at(radius + 20))
                }
            }
        }.frame(width: radius * 2 + 60, height: radius * 2 + 60)
    }
}

/// Cream pointer knob. The tape beneath shows the value while the pointer is over it.
struct BakeliteDial: View {
    let title: String
    let fraction: Double
    let reading: String
    var radius: CGFloat = 34
    var tilt = 0.0
    var increment = 0.01
    let reset: () -> Void
    let turn: (Double) -> Void
    @State private var showing = false

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [tone(0xFFFBEC), tone(0xEFDFB4), tone(0xB99A5E)],
                                         center: UnitPoint(x: 0.38, y: 0.28), startRadius: 0, endRadius: radius * 1.7))
                .overlay(Circle().strokeBorder(tone(0x785A28).opacity(0.35), lineWidth: 2).padding(radius * 0.12))
                .overlay(Circle().stroke(tone(0x462D0A).opacity(0.6)))
                .shadow(color: .black.opacity(0.45), radius: 4, x: 2, y: 6)
            ZStack {
                Beak().fill(LinearGradient(stops: [.init(color: tone(0xFFFDF2), location: 0.3),
                                                   .init(color: tone(0xF1E2B9), location: 0.49),
                                                   .init(color: tone(0xD9C08A), location: 0.51),
                                                   .init(color: tone(0xB2935A), location: 0.7)],
                                           startPoint: .leading, endPoint: .trailing))
                    .overlay(Beak().stroke(tone(0x462D0A).opacity(0.7)))
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 2, y: 3)
                Capsule().fill(Bake.brown).frame(width: 2.5, height: radius * 1.1).offset(y: -radius * 0.57)
            }.rotationEffect(.degrees(-135 + 270 * min(1, max(0, fraction))))
        }
        .frame(width: radius * 2, height: radius * 2)
        // Behind the knob rather than beside it, or its extra width would stretch the knob.
        .background { NumberScale(radius: radius) }
        .modifier(KnobTurn(title: title, fraction: fraction, reading: reading, increment: increment,
                           reset: reset, watch: { showing = $0 }, turn: turn))
        .overlay(alignment: .bottom) {
            LabelTape(showing ? reading : title, tilt: tilt).offset(y: 47).allowsHitTesting(false)
        }
    }
}

struct BakeliteFader: View {
    let label: String
    let name: String
    let value: Double
    let update: (Double) -> Void
    @State private var hovering = false
    private let height: CGFloat = 128
    private var percent: Int { Int((value * 100).rounded()) }

    var body: some View {
        VStack(spacing: 5) {
            ZStack(alignment: .top) {
                FaderScale()
                Capsule().fill(.black).frame(width: 6).shadow(color: .white.opacity(0.3), radius: 0, x: 1, y: 1)
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: bakeFace.map(tone), startPoint: .top, endPoint: .bottom))
                    .overlay(Rectangle().fill(Bake.brown).frame(height: 2).padding(.horizontal, 3))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.7)))
                    .background(RoundedRectangle(cornerRadius: 5).fill(tone(0xA58A58)).offset(y: 3)
                        .shadow(color: .black.opacity(0.5), radius: 3, y: 3))
                    .frame(width: 34, height: 20)
                    .offset(y: (1 - value) * (height - 20))
            }
            .frame(maxWidth: .infinity).frame(height: height).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let next = Double(1 - (drag.location.y - 10) / (height - 20))
                if next.isFinite { update(min(1, max(0, next))) }
            })
            PrintedLabel(hovering ? String(percent) : label)
        }
        .onHover { hovering = $0 }
        .help("\(name): \(percent)%")
        .accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue("\(percent) percent")
        .accessibilityAdjustableAction { direction in
            update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01))))
        }
    }
}

private struct FaderScale: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0...10 {
                let long: CGFloat = i % 5 == 0 ? 30 : 20
                let y = 10 + CGFloat(i) * (size.height - 20) / 10
                ctx.fill(Path(CGRect(x: (size.width - long) / 2, y: y, width: long, height: 1.2)),
                         with: .color(Bake.print.opacity(0.45)))
            }
        }
    }
}

// MARK: - Sixteen steps

/// Step keys and the lamps above them share these columns.
enum LampColumns {
    static let cell: CGFloat = 46
    /// Left edge of a step, measured from the left of the board.
    static func x(_ i: Int) -> CGFloat { 113 + CGFloat(i) * 51 + CGFloat(i / 4) * 10 }
    static func step(at x: CGFloat) -> Int? {
        (0..<16).first { x >= self.x($0) - 2.5 && x <= self.x($0) + cell + 2.5 }
    }
}
