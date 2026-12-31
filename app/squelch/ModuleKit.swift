import SwiftUI

// Parts for the modular case. Every module looks as if it came from a different maker,
// so this file holds only what they share: a pen, lettering, sockets and controls.

/// Lettering that comes with macOS, so nothing needs to be installed.
enum Lettering {
    static func futura(_ size: CGFloat) -> Font { .custom("Futura-Medium", size: size) }
    static func futuraBold(_ size: CGFloat) -> Font { .custom("Futura-Bold", size: size) }
    static func didot(_ size: CGFloat) -> Font { .custom("Didot-Bold", size: size) }
    static func copperplate(_ size: CGFloat) -> Font { .custom("Copperplate-Bold", size: size) }
    static func chalk(_ size: CGFloat) -> Font { .custom("Chalkduster", size: size) }
    static func typewriter(_ size: CGFloat) -> Font { .custom("AmericanTypewriter-Bold", size: size) }
    static func impact(_ size: CGFloat) -> Font { .custom("Impact", size: size) }
    static func rounded(_ size: CGFloat) -> Font { .custom("ArialRoundedMTBold", size: size) }
    static func marker(_ size: CGFloat) -> Font { .custom("MarkerFelt-Wide", size: size) }
    static func script(_ size: CGFloat) -> Font { .custom("SnellRoundhand-Black", size: size) }
    static func slab(_ size: CGFloat) -> Font { .custom("Superclarendon-BlackItalic", size: size) }
    static func menlo(_ size: CGFloat) -> Font { .custom("Menlo-Bold", size: size) }
    static func bench(_ size: CGFloat) -> Font { condensed(size, .bold) }
    static func tech(_ size: CGFloat) -> Font { .system(size: size, weight: .bold).width(.expanded) }
}

extension Path {
    /// Reads the subset of SVG path data used by the panel drawings: M, L, H, V, C, Q and Z, all absolute.
    init(svg: String) {
        self.init()
        var numbers = [CGFloat]()
        var command: Character = "M"
        var at = CGPoint.zero

        func flush(_ path: inout Path) {
            var i = 0
            func left(_ n: Int) -> Bool { i + n <= numbers.count }
            func point(_ k: Int) -> CGPoint { CGPoint(x: numbers[k], y: numbers[k + 1]) }
            switch command {
            case "M":
                while left(2) {
                    at = point(i)
                    if i == 0 { path.move(to: at) } else { path.addLine(to: at) }
                    i += 2
                }
            case "L": while left(2) { at = point(i); path.addLine(to: at); i += 2 }
            case "H": while left(1) { at.x = numbers[i]; path.addLine(to: at); i += 1 }
            case "V": while left(1) { at.y = numbers[i]; path.addLine(to: at); i += 1 }
            case "C": while left(6) { at = point(i + 4); path.addCurve(to: at, control1: point(i), control2: point(i + 2)); i += 6 }
            case "Q": while left(4) { at = point(i + 2); path.addQuadCurve(to: at, control: point(i)); i += 4 }
            case "Z": path.closeSubpath()
            default: break
            }
            numbers = []
        }

        var token = ""
        func endNumber() {
            if let value = Double(token) { numbers.append(CGFloat(value)) }
            token = ""
        }
        var started = false
        for c in svg {
            if c.isLetter {
                endNumber()
                if started { flush(&self) }
                started = true
                command = c
            } else if c == "-" {
                endNumber()
                token = "-"
            } else if c.isNumber || c == "." {
                token.append(c)
            } else { endNumber() }
        }
        endNumber()
        if started { flush(&self) }
    }
}

/// Draws on a module in the same coordinates as the design: 240 across and 458 down.
struct Pen {
    let ctx: GraphicsContext

    func fill(_ d: String, _ colour: Color) { ctx.fill(Path(svg: d), with: .color(colour)) }
    func line(_ d: String, _ colour: Color, _ width: CGFloat, dash: [CGFloat] = [], cap: CGLineCap = .butt) {
        stroke(Path(svg: d), colour, width, dash: dash, cap: cap)
    }
    func stroke(_ path: Path, _ colour: Color, _ width: CGFloat, dash: [CGFloat] = [], cap: CGLineCap = .butt) {
        ctx.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: .round, dash: dash))
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ colour: Color, _ radius: CGFloat = 0) {
        ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius), with: .color(colour))
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ colours: [Color], _ radius: CGFloat = 0) {
        ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius),
                 with: .linearGradient(Gradient(colors: colours), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: y + h)))
    }
    func frame(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ colour: Color, _ width: CGFloat, _ radius: CGFloat = 0) {
        stroke(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius), colour, width)
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ colour: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(colour))
    }
    func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ colour: Color, _ width: CGFloat, dash: [CGFloat] = []) {
        stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), colour, width, dash: dash)
    }
    static func polar(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ degrees: Double) -> CGPoint {
        let a = degrees * Double.pi / 180
        return CGPoint(x: x + r * CGFloat(cos(a)), y: y + r * CGFloat(sin(a)))
    }
    func ticks(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ length: CGFloat, _ count: Int, _ colour: Color,
               from: Double = -225, span: Double = 270, width: CGFloat = 1.5, big: Int = 5) {
        var path = Path()
        for i in 0...count {
            let a = from + span * Double(i) / Double(count)
            path.move(to: Self.polar(x, y, r, a))
            path.addLine(to: Self.polar(x, y, r + (i % big == 0 ? length * 1.6 : length), a))
        }
        stroke(path, colour, width)
    }
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ font: Font, _ colour: Color, tracking: CGFloat = 0, anchor: UnitPoint = .center) {
        ctx.draw(Text(s).font(font).tracking(tracking).foregroundStyle(colour), at: CGPoint(x: x, y: y), anchor: anchor)
    }
    /// Diagonal warning tape.
    func hazard(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ a: Color, _ b: Color, _ band: CGFloat) {
        var clipped = ctx
        clipped.clip(to: Path(CGRect(x: x, y: y, width: w, height: h)))
        clipped.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(a))
        var stripes = Path()
        var at = x - h
        while at < x + w {
            stripes.addLines([CGPoint(x: at, y: y + h), CGPoint(x: at + h, y: y), CGPoint(x: at + h + band, y: y), CGPoint(x: at + band, y: y + h)])
            stripes.closeSubpath()
            at += band * 2
        }
        clipped.fill(stripes, with: .color(b))
    }
}

// MARK: - Sockets

enum SocketMetal {
    case steel, brass, black
    var nut: Color {
        switch self { case .steel: tone(0xC9CDD2); case .brass: tone(0xD0B06A); case .black: tone(0x3A3C41) }
    }
    var ring: Color {
        switch self { case .steel: tone(0xEEF0F2); case .brass: tone(0xF0DCA6); case .black: tone(0x6B7078) }
    }
}

struct SocketStyle {
    enum Case { case upper, lower, asWritten }
    let ink: Color
    let font: (CGFloat) -> Font
    var size: CGFloat = 15
    var metal = SocketMetal.steel
    var plate: Color?
    /// Lettering on the plate, where it differs from the panel's.
    var plateInk: Color?
    var letters = Case.upper
}

extension Module {
    var jacks: [Jack] { Self.sockets[self] ?? [] }
    private static let sockets = Dictionary(grouping: Jack.all) { $0.details.module }

    static let size = CGSize(width: 240, height: 458)
    /// Where a socket sits on its module. RackLayout puts the leads in the same place.
    static func spot(_ jack: Jack) -> CGPoint {
        CGPoint(x: jack.isInput ? 32 : size.width - 32, y: 235 + CGFloat(jack.details.row) * 49)
    }
}

struct ModuleSockets: View {
    let module: Module
    var body: some View {
        let style = module.socketStyle
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                for jack in module.jacks {
                    let at = Module.spot(jack)
                    if !jack.isInput, let plate = style.plate {
                        ctx.fill(Path(roundedRect: CGRect(x: 130, y: at.y - 19, width: 105, height: 38), cornerRadius: 5), with: .color(plate))
                    }
                    var nut = Path()
                    for i in 0..<6 {
                        let corner = Pen.polar(at.x, at.y, 16, Double(i) * 60)
                        if i == 0 { nut.move(to: corner) } else { nut.addLine(to: corner) }
                    }
                    nut.closeSubpath()
                    ctx.fill(nut.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.35)))
                    ctx.fill(nut, with: .color(style.metal.nut))
                    ctx.stroke(nut, with: .color(tone(0x2C2E32)), lineWidth: 1)
                    let pen = Pen(ctx: ctx)
                    pen.dot(at.x, at.y, 11, style.metal.ring)
                    pen.ring(at.x, at.y, 11, tone(0x55595F), 1)
                    pen.dot(at.x, at.y, 7, tone(0x050506))
                }
            }
            ForEach(module.jacks, id: \.self) { jack in
                let at = Module.spot(jack)
                Text(name(jack, style)).font(style.font(style.size)).lineLimit(1).minimumScaleFactor(0.62)
                    .foregroundStyle(jack.isInput ? style.ink : style.plateInk ?? style.ink)
                    .frame(width: jack.isInput ? 74 : 54, alignment: jack.isInput ? .leading : .trailing)
                    .position(x: jack.isInput ? 93 : 160, y: at.y)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

    private func name(_ jack: Jack, _ style: SocketStyle) -> String {
        switch style.letters {
        case .upper: jack.details.name.uppercased()
        case .lower: jack.details.name.lowercased()
        case .asWritten: jack.details.name
        }
    }
}

// MARK: - Controls

/// One of the case's settings, whichever of the two places it is kept.
enum RackSetting {
    case dial(RackDial), id(UInt32)
}

extension Studio {
    /// What a knob shows, which is the take's setting while one plays. `ownRack` is yours.
    func rackValue(_ setting: RackSetting) -> Double {
        switch setting {
        case .dial(.one): mixLevel(5)
        case .dial(.two): mixLevel(6)
        case .dial(let d): follow.value(5, Rack.engineID(d.rawValue)).map { min(1, max(0, $0)) } ?? ownRack(setting)
        case .id(let id): shownRack(id)
        }
    }
    func ownRack(_ setting: RackSetting) -> Double {
        switch setting {
        case .dial(let d): rack.knobs[d] ?? d.initial
        case .id(let id): rack.setting(id)
        }
    }
    func rackInitial(_ setting: RackSetting) -> Double {
        switch setting {
        case .dial(let d): d.initial
        case .id(let id): Rack.defaults[id] ?? 0
        }
    }
    func setRackValue(_ setting: RackSetting, _ value: Double) {
        switch setting {
        case .dial(let d): adjust(d, value)
        case .id(let id): setRack(id, value)
        }
    }
}

enum Reading {
    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }
    static func tune(_ v: Double) -> String { String(format: "%+d st", Int(((v * 2 - 1) * 12).rounded())) }
    static func noise(_ v: Double) -> String { String(format: "±%.1f V", v * 5) }
    static func amount(_ v: Double) -> String { String(format: "×%.2f", v * 2 - 1) }
    static func offset(_ v: Double) -> String { String(format: "%+.1f V", (v * 2 - 1) * 2) }
}

/// The value of a control while the pointer is on it.
private struct ReadingTag: View {
    let text: String
    var body: some View {
        Text(text).font(mono(12)).foregroundStyle(Metal.lamp).lineLimit(1).fixedSize()
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0C0A07)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.3)))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ModuleKnob: View {
    enum Look { case plain, pointer }
    let title: String
    let value: Double
    let reading: String
    let radius: CGFloat
    let face: Color
    let mark: Color
    let rim: Color
    var ticks: Color?
    var look = Look.plain
    var increment = 0.01
    let reset: () -> Void
    let turn: (Double) -> Void
    @State private var showing = false

    var body: some View {
        ZStack {
            Circle().fill(rim).shadow(color: .black.opacity(0.42), radius: 2, x: 2, y: 5)
            Circle().fill(face).padding(radius * 0.16)
            Circle().fill(RadialGradient(stops: [.init(color: .white.opacity(0.5), location: 0),
                                                 .init(color: .clear, location: 0.55),
                                                 .init(color: .black.opacity(0.26), location: 1)],
                                         center: UnitPoint(x: 0.38, y: 0.28), startRadius: 0, endRadius: radius * 1.4)).padding(radius * 0.16)
            Group {
                if look == .pointer {
                    Beak().fill(LinearGradient(colors: [tone(0xFFFDF2), tone(0xD9C08A)], startPoint: .leading, endPoint: .trailing))
                        .overlay(Beak().stroke(tone(0x462D0A).opacity(0.7)))
                }
                Capsule().fill(mark).frame(width: max(3, radius * 0.1), height: radius * 0.58).offset(y: -radius * 0.53)
            }.rotationEffect(.degrees(-135 + 270 * min(1, max(0, value))))
        }
        .frame(width: radius * 2, height: radius * 2)
        .background {
            if let ticks {
                Canvas { ctx, size in
                    Pen(ctx: ctx).ticks(size.width / 2, size.height / 2, radius + 4, 5, 10, ticks)
                }.frame(width: radius * 2 + 30, height: radius * 2 + 30)
            }
        }
        .modifier(KnobTurn(title: title, fraction: value, reading: reading, increment: increment,
                           reset: reset, watch: { showing = $0 }, turn: turn))
        .overlay { if showing { ReadingTag(text: reading).offset(y: -radius - 14) } }
        .zIndex(showing ? 1 : 0)
    }
}

/// Slides either way. The value shows while it moves.
struct ModuleSlider: View {
    enum Cap { case block([Color]), ball(Color) }
    let title: String
    let value: Double
    let reading: String
    let vertical: Bool
    let cap: Cap
    var track = Color.black
    let reset: () -> Void
    let update: (Double) -> Void
    @State private var showing = false
    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let long: CGFloat = 16
            let travel = max(1, (vertical ? geo.size.height : geo.size.width) - (isBall ? geo.size.width - 6 : long))
            let half = (isBall ? geo.size.width - 6 : long) / 2
            let along = half + CGFloat(vertical ? 1 - value : value) * travel
            ZStack {
                if !isBall {
                    Capsule().fill(track).frame(width: vertical ? 6 : nil, height: vertical ? nil : 6)
                        .shadow(color: .white.opacity(0.3), radius: 0, x: vertical ? 1 : 0, y: vertical ? 0 : 1)
                }
                handle(geo.size)
                    .position(x: vertical ? geo.size.width / 2 : along, y: vertical ? along : geo.size.height / 2)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                dragging = true
                let place = vertical ? drag.location.y : drag.location.x
                let next = Double((place - half) / travel)
                if next.isFinite { update(min(1, max(0, vertical ? 1 - next : next))) }
            }.onEnded { _ in dragging = false })
            .simultaneousGesture(TapGesture(count: 2).onEnded(reset))
            .overlay { if showing || dragging { ReadingTag(text: reading).position(x: geo.size.width / 2, y: -12) } }
        }
        .onHover { showing = $0 }
        .zIndex(showing || dragging ? 1 : 0)
        .help("Drag to adjust \(title.lowercased()). Double-click to reset.")
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(reading)
        .accessibilityAdjustableAction { direction in update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01)))) }
    }

    private var isBall: Bool { if case .ball = cap { true } else { false } }

    @ViewBuilder private func handle(_ size: CGSize) -> some View {
        switch cap {
        case .ball(let colour):
            Circle().fill(colour)
                .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .clear], center: UnitPoint(x: 0.35, y: 0.28),
                                                      startRadius: 0, endRadius: size.width * 0.4)))
                .frame(width: size.width - 6, height: size.width - 6).shadow(color: .black.opacity(0.35), radius: 2, y: 3)
        case .block(let colours):
            RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .clear], startPoint: .top, endPoint: .center)))
                .overlay(Rectangle().fill(.black.opacity(0.6)).frame(width: vertical ? nil : 2, height: vertical ? 2 : nil).padding(3))
                .frame(width: vertical ? size.width : 16, height: vertical ? 16 : size.height)
                .shadow(color: .black.opacity(0.5), radius: 2, y: 3)
        }
    }
}

struct ModuleButton: ButtonStyle {
    let colours: [Color]
    let ink: Color
    var font = Lettering.futuraBold(12)
    var radius: CGFloat = 4
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return configuration.label.font(font).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .clear], startPoint: .top, endPoint: .center)))
            .offset(y: configuration.isPressed ? 2 : 0)
            .background(shape.fill(.black.opacity(0.6)).offset(y: 3))
            .opacity(enabled ? 1 : 0.45).contentShape(Rectangle())
    }
}
