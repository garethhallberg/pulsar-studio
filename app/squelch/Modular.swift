import SwiftUI

let aqua = Color(red: 0.27, green: 0.88, blue: 0.90)

enum Jack: Hashable {
    case input(Inlet), output(Outlet)

    var details: (module: Module, row: Int, name: String) {
        switch self {
        case .output(.note): (.studio, 0, "SQ pitch")
        case .output(.gate): (.studio, 1, "SQ gate")
        case .output(.kick): (.studio, 2, "Kick")
        case .output(.sine): (.studio, 3, "Sine")
        case .input(.pitch): (.oscillator, 0, "Pitch")
        case .output(.saw): (.oscillator, 1, "Saw")
        case .output(.square): (.oscillator, 2, "Square")
        case .input(.filter): (.filter, 0, "Signal")
        case .input(.cutoff): (.filter, 1, "CV")
        case .output(.low): (.filter, 1, "Low")
        case .input(.gate): (.amp, 0, "Gate")
        case .output(.envelope): (.amp, 0, "Env")
        case .input(.audio): (.amp, 1, "Audio")
        case .input(.gain): (.amp, 2, "CV")
        case .output(.amp): (.amp, 3, "VCA")
        case .input(.first): (.output, 0, "Out 1")
        case .input(.second): (.output, 2, "Out 2")
        }
    }
    var label: String { details.module.rawValue + " " + details.name }
    var isInput: Bool { if case .input = self { true } else { false } }
    static let all = Inlet.allCases.map(Jack.input) + Outlet.allCases.map(Jack.output)

    func connection(with other: Jack) -> (Inlet, Outlet)? {
        switch (self, other) {
        case let (.input(i), .output(o)), let (.output(o), .input(i)): (i, o)
        default: nil
        }
    }
}

extension Outlet {
    var colour: Color {
        switch self {
        case .note, .square: amber
        case .saw, .kick: coral
        case .low, .sine: lime
        case .amp: aqua
        case .gate: Color(red: 0.79, green: 0.62, blue: 1)
        case .envelope: .pink
        }
    }
}

struct RackLayout {
    let order: [Module]
    let width: CGFloat
    var moving: Module?
    var offset: CGFloat = 0
    var pitch: CGFloat { width / CGFloat(order.count) }
    func centre(_ module: Module) -> CGFloat {
        let x = (CGFloat(order.firstIndex(of: module)!) + 0.5) * pitch
        return module == moving ? max(pitch/2, min(width - pitch/2, x + offset)) : x
    }
    func point(_ jack: Jack) -> CGPoint {
        let d = jack.details
        return CGPoint(x: centre(d.module) + (jack.isInput ? -1 : 1) * (pitch/2 - 34),
                       y: 238 + CGFloat(d.row) * 49)
    }
    func hit(_ p: CGPoint) -> Jack? {
        Jack.all.first { hypot(point($0).x - p.x, point($0).y - p.y) <= 21 }
    }
}

struct ModularPanel: View {
    @Environment(Studio.self) private var studio
    var preview = false
    @State private var pending: Jack?
    @State private var hover: Jack?
    @State private var loose: CGPoint?
    @State private var cancelled = false
    @State private var dragging = false
    @GestureState private var move: (Module, CGFloat)?
    @State private var message = "Click two sockets or drag a lead. Click a connected input to unplug."

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Text("MODULAR").font(.system(size: 29, weight: .black).italic())
                Text("CASE 01").font(mono(13)).tracking(2).foregroundStyle(aqua)
                Spacer()
                key("FOLLOW SQ", height: 40) { preset(Rack.follow) }.frame(width: 100)
                key("DRONE", height: 40) { preset([.filter: .saw, .first: .low]) }.frame(width: 78)
                key("CLEAR", height: 40) { preset([:]) }.frame(width: 74)
                key(studio.rack.muted ? "UNMUTE" : "MUTE", active: studio.rack.muted,
                    tint: coral, height: 40, action: studio.muteRack).frame(width: 90)
                TransportButton(studio: studio)
            }
            if preview {
                caseView(width: 1100)
            } else {
                GeometryReader { geo in
                    ScrollView(.horizontal) {
                        caseView(width: max(1060, geo.size.width))
                    }
                }.frame(height: 478)
            }
            HStack {
                Lamp(on: !studio.rack.muted, tint: aqua)
                Text(studio.rack.muted ? "MUTED" : "LIVE").foregroundStyle(aqua)
                Text(status).foregroundStyle(cream).lineLimit(2)
                Spacer()
                Menu("Patch by input") {
                    PatchChoices(studio: studio, cancel: cancel)
                }.frame(width: 154).keyboardShortcut("p", modifiers: [.command, .option])
            }.font(mono(12)).frame(height: 32)
        }.padding(18).frame(minWidth: 820, idealWidth: 1136)
            .background(chassis.gradient).foregroundStyle(cream)
            .background {
                Button("Cancel patch") { cancel() }
                    .keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
            }
            .onDisappear { cancel(); hover = nil }
    }

    private var status: String {
        if loose != nil, case let .input(i) = pending, studio.rack.wires[i] != nil {
            return "Drop on another input to move the plug   •   Esc cancels"
        }
        if let pending { return pending.label + " → choose an " + (pending.isInput ? "output" : "input") + "   •   Esc cancels" }
        if let hover {
            if case let .input(i) = hover, let o = studio.rack.wires[i] {
                return Jack.output(o).label + " → " + hover.label + "   •   Click to unplug"
            }
            return hover.label + (hover.isInput ? "   •   Input" : "   •   Output")
        }
        return message
    }

    private func preset(_ wires: [Inlet: Outlet]) {
        cancel()
        studio.loadWires(wires)
    }

    private func cancel() {
        cancelled = dragging
        loose = nil
        pending = nil
        message = "Drag a module heading to swap positions. Click or drag sockets to patch."
    }

    private func finish(_ a: Jack, _ b: Jack?) {
        cancel()
        if let b, let (i, o) = a.connection(with: b) {
            studio.wire(i, to: o)
            message = Jack.output(o).label + " → " + Jack.input(i).label
        } else if b != nil {
            message = "Connect an output to an input."
        }
    }

    private func click(_ jack: Jack) {
        if let pending { finish(pending, jack) }
        else if case let .input(i) = jack, studio.rack.wires[i] != nil {
            studio.wire(i, to: nil)
            message = jack.label + " unplugged"
        } else { pending = jack }
    }

    private func caseView(width: CGFloat) -> some View {
        let layout = RackLayout(order: studio.rack.order, width: width, moving: move?.0, offset: move?.1 ?? 0)
        return ZStack(alignment: .topLeading) {
            ForEach(Module.allCases, id: \.self) { module in
                face(module, layout).position(x: layout.centre(module), y: 232)
                    .zIndex(move?.0 == module ? 1 : 0)
            }
            leads(layout).allowsHitTesting(false).zIndex(2)
            ForEach(Jack.all, id: \.self) { jack in
                socket(jack, layout).position(layout.point(jack)).zIndex(3)
            }
        }.frame(width: width, height: 464).coordinateSpace(name: "rack")
    }

    private func face(_ module: Module, _ layout: RackLayout) -> some View {
        let tint: Color = switch module {
        case .studio: amber
        case .oscillator: coral
        case .filter: lime
        case .amp: .pink
        case .output: aqua
        }
        return VStack(spacing: 0) {
            HStack {
                Image(systemName: "line.3.horizontal")
                Text(module.rawValue.uppercased()).font(.system(size: 16, weight: .heavy))
                Spacer()
                Image(systemName: "plus.circle")
            }.padding(.horizontal, 14).frame(height: 40).foregroundStyle(ink).background(tint.gradient)
                .help("Drag to swap modules")
                .gesture(DragGesture(coordinateSpace: .named("rack"))
                    .updating($move) { v, state, _ in state = (module, v.translation.width) }
                    .onEnded { v in
                        let index = studio.rack.order.firstIndex(of: module)!
                        let target = min(layout.order.count - 1, max(0, index + Int((v.translation.width / layout.pitch).rounded())))
                        studio.rack.order.swapAt(index, target)
                        studio.changed()
                    })
            HStack(spacing: 0) {
                switch module {
                case .studio: dial(.rate, "LFO rate", tint)
                case .oscillator: dial(.tune, "Tune", tint)
                case .filter: dial(.cutoff, "Cutoff", tint); dial(.resonance, "Res", tint)
                case .amp: dial(.attack, "Attack", tint); dial(.release, "Release", tint)
                case .output: dial(.one, "Out 1", tint); dial(.two, "Out 2", tint)
                }
            }.frame(height: 144)
            HStack {
                if module != .studio { Text("IN") }
                Spacer()
                if module != .output { Text("OUT") }
            }.font(mono(11)).foregroundStyle(silver).padding(.horizontal, 22).frame(height: 28).background(ink)
            Spacer()
        }.frame(width: layout.pitch - 6, height: 460)
            .background(Color(white: move?.0 == module ? 0.32 : 0.21).gradient)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.16)))
            .shadow(radius: 2, y: 2)
    }

    private func dial(_ d: RackDial, _ title: String, _ tint: Color) -> some View {
        LevelDial(title: title, value: studio.rack.knobs[d] ?? d.initial, initial: d.initial,
                  tint: tint, tune: d == .tune, span: 12) { studio.adjust(d, $0) }
    }

    private func socket(_ jack: Jack, _ layout: RackLayout) -> some View {
        let source: Outlet? = switch jack {
        case .input(let i): studio.rack.wires[i]
        case .output(let o): studio.rack.wires.values.contains(o) ? o : nil
        }
        let selected = jack == pending || jack == hover || loose.map { layout.hit($0) == jack } == true
        return Circle().fill(.black)
            .overlay(Circle().strokeBorder(silver.gradient, lineWidth: 4))
            .overlay(Circle().fill((source?.colour ?? .black).gradient).padding(5))
            .overlay(Circle().stroke(selected ? .white : .black, lineWidth: selected ? 3 : 1))
            .frame(width: 26, height: 26)
            .overlay {
                Text(jack.details.name.uppercased()).font(mono(12)).fixedSize()
                    .padding(3).background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 3))
                    .frame(width: 84, alignment: jack.isInput ? .leading : .trailing)
                    .offset(x: jack.isInput ? 60 : -60).allowsHitTesting(false)
            }
            .frame(width: 42, height: 42).contentShape(Circle())
            .onHover { inside in
                if inside { hover = jack } else if hover == jack { hover = nil }
            }
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("rack"))
                .onChanged { v in
                    dragging = true
                    if !cancelled && hypot(v.translation.width, v.translation.height) > 4 {
                        pending = jack
                        loose = v.location
                    }
                }
                .onEnded { v in
                    defer { cancelled = false; dragging = false }
                    if cancelled { return }
                    if loose == nil {
                        click(jack)
                    } else if case let .input(from) = jack, let source = studio.rack.wires[from],
                              let destination = layout.hit(v.location) {
                        guard case let .input(to) = destination, from != to else { cancel(); return }
                        studio.wire(to, to: source)
                        studio.wire(from, to: nil)
                        cancel()
                    } else {
                        finish(jack, layout.hit(v.location))
                    }
                })
            .accessibilityElement(children: .ignore).accessibilityLabel(jack.label)
            .accessibilityValue(source.map { Jack.output($0).label } ?? "Unpatched")
            .accessibilityAddTraits(.isButton).accessibilityAction { click(jack) }
    }

    private func leads(_ layout: RackLayout) -> some View {
        let wires = studio.rack.wires
        let focus = pending ?? hover
        return Canvas { context, _ in
            func cable(_ a: CGPoint, _ b: CGPoint, _ tint: Color, _ dim: Bool) {
                // Bend away from the column of sockets before dropping into the loop.
                let drop = min(450, max(a.y, b.y) + 52 + abs(a.x - b.x) * 0.25)
                let bend: CGFloat = b.x >= a.x ? 1 : -1
                let spread = min(100, abs(a.x - b.x) * 0.41)
                let start = a.x + bend * min(spread, (drop - a.y) * 0.46)
                let end = b.x - bend * min(spread, (drop - b.y) * 0.46)
                var path = Path()
                path.move(to: a)
                path.addCurve(to: b, control1: CGPoint(x: start, y: drop), control2: CGPoint(x: end, y: drop))
                context.opacity = dim ? 0.22 : 1
                context.stroke(path, with: .color(.black.opacity(0.8)), lineWidth: 9)
                context.stroke(path, with: .color(tint), lineWidth: 6)
                context.stroke(path, with: .color(.white.opacity(0.32)), lineWidth: 1.6)
            }
            for active in [false, true] {
                for i in Inlet.allCases {
                    guard let o = wires[i], (focus == .input(i) || focus == .output(o)) == active else { continue }
                    if loose != nil && pending == .input(i) { continue }
                    cable(layout.point(.output(o)), layout.point(.input(i)), o.colour, focus != nil && !active)
                }
            }
            if let pending, let loose {
                if case let .input(i) = pending, let o = wires[i] {
                    cable(layout.point(.output(o)), loose, o.colour, false)
                } else {
                    cable(layout.point(pending), loose, .white, false)
                }
                context.fill(Path(ellipseIn: CGRect(x: loose.x-8, y: loose.y-8, width: 16, height: 16)), with: .color(aqua))
            }
        }.frame(width: layout.width, height: 464)
    }
}


// Also available from the menu bar for full keyboard access.
struct PatchChoices: View {
    let studio: Studio
    var cancel: () -> Void = {}
    var body: some View {
        ForEach(Inlet.allCases, id: \.self) { i in
            Menu(Jack.input(i).label) {
                Button("Unplug") { cancel(); studio.wire(i, to: nil) }
                ForEach(Outlet.allCases, id: \.self) { o in
                    Button((studio.rack.wires[i] == o ? "✓ " : "") + Jack.output(o).label) {
                        cancel()
                        studio.wire(i, to: o)
                    }
                }
            }
        }
    }
}
