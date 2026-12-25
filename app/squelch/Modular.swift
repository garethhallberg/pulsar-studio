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
        case .input(.sampleATrig): (.sampleA, 0, "Trig")
        case .output(.sampleAOut): (.sampleA, 0, "Out")
        case .input(.sampleBTrig): (.sampleB, 0, "Trig")
        case .output(.sampleBOut): (.sampleB, 0, "Out")
        case .input(.sequenceClock): (.sequence, 0, "Clock")
        case .input(.sequenceReset): (.sequence, 1, "Reset")
        case .output(.sequencePitch): (.sequence, 0, "Pitch")
        case .output(.sequenceGate): (.sequence, 1, "Gate")
        case .input(.euclidClock): (.euclid, 0, "Clock")
        case .input(.euclidReset): (.euclid, 1, "Reset")
        case .output(.euclidGate): (.euclid, 0, "Gate")
        case .output(.clock1): (.clock, 0, "1")
        case .output(.clock2): (.clock, 1, "2")
        case .output(.clock3): (.clock, 2, "3")
        case .output(.clock4): (.clock, 3, "4")
        case .output(.clockB5): (.clockB, 0, "5")
        case .output(.clockB6): (.clockB, 1, "6")
        case .output(.clockB7): (.clockB, 2, "7")
        case .output(.clockB8): (.clockB, 3, "8")
        case .input(.scopeIn): (.scope, 0, "In")
        case .input(.vcoBPitch): (.vcoB, 0, "Pitch")
        case .output(.vcoBSaw): (.vcoB, 0, "Saw")
        case .output(.vcoBSquare): (.vcoB, 1, "Square")
        case .input(.ampBGate): (.ampB, 0, "Gate")
        case .input(.ampBAudio): (.ampB, 1, "Audio")
        case .input(.ampBCv): (.ampB, 2, "CV")
        case .output(.ampBEnv): (.ampB, 0, "Env")
        case .output(.ampBVca): (.ampB, 1, "VCA")
        case .input(.mixA): (.mix, 0, "A")
        case .input(.mixB): (.mix, 1, "B")
        case .output(.mixOut): (.mix, 0, "Out")
        case .output(.noiseWhite): (.noise, 0, "White")
        case .input(.holdSignal): (.hold, 0, "Signal")
        case .input(.holdClock): (.hold, 1, "Clock")
        case .output(.holdHeld): (.hold, 0, "Held")
        case .input(.quantPitch): (.quant, 0, "Pitch")
        case .output(.quantOut): (.quant, 0, "Out")
        case .input(.slewIn): (.slew, 0, "In")
        case .output(.slewOut): (.slew, 0, "Out")
        case .input(.logicA): (.logic, 0, "A")
        case .input(.logicB): (.logic, 1, "B")
        case .output(.logicAnd): (.logic, 0, "AND")
        case .output(.logicOr): (.logic, 1, "OR")
        case .output(.logicXor): (.logic, 2, "XOR")
        case .input(.toggleA): (.toggle, 0, "A")
        case .input(.toggleB): (.toggle, 1, "B")
        case .input(.toggleClock): (.toggle, 2, "Clock")
        case .input(.toggleReset): (.toggle, 3, "Reset")
        case .output(.toggleOut): (.toggle, 0, "Out")
        case .output(.toggleBon): (.toggle, 1, "B on")
        case .input(.voltageAIn): (.voltageA, 0, "In")
        case .output(.voltageAOut): (.voltageA, 0, "Out")
        case .input(.vcoCPitch): (.vcoC, 0, "Pitch")
        case .output(.vcoCSaw): (.vcoC, 0, "Saw")
        case .output(.vcoCSquare): (.vcoC, 1, "Square")
        case .input(.ampCGate): (.ampC, 0, "Gate")
        case .input(.ampCAudio): (.ampC, 1, "Audio")
        case .input(.ampCCv): (.ampC, 2, "CV")
        case .output(.ampCEnv): (.ampC, 0, "Env")
        case .output(.ampCVca): (.ampC, 1, "VCA")
        case .output(.lfoBSine): (.lfoB, 0, "Sine")
        case .input(.filterBSignal): (.filterB, 0, "Signal")
        case .input(.filterBCv): (.filterB, 1, "CV")
        case .output(.filterBLow): (.filterB, 0, "Low")
        case .input(.mixBA): (.mixB, 0, "A")
        case .input(.mixBB): (.mixB, 1, "B")
        case .output(.mixBOut): (.mixB, 0, "Out")
        case .input(.slewBIn): (.slewB, 0, "In")
        case .output(.slewBOut): (.slewB, 0, "Out")
        case .input(.voltageBIn): (.voltageB, 0, "In")
        case .output(.voltageBOut): (.voltageB, 0, "Out")
        case .input(.vcoDPitch): (.vcoD, 0, "Pitch")
        case .output(.vcoDSaw): (.vcoD, 0, "Saw")
        case .output(.vcoDSquare): (.vcoD, 1, "Square")
        case .input(.ampDGate): (.ampD, 0, "Gate")
        case .input(.ampDAudio): (.ampD, 1, "Audio")
        case .input(.ampDCv): (.ampD, 2, "CV")
        case .output(.ampDEnv): (.ampD, 0, "Env")
        case .output(.ampDVca): (.ampD, 1, "VCA")
        case .output(.lfoCSine): (.lfoC, 0, "Sine")
        case .input(.filterCSignal): (.filterC, 0, "Signal")
        case .input(.filterCCv): (.filterC, 1, "CV")
        case .output(.filterCLow): (.filterC, 0, "Low")
        case .input(.mixCA): (.mixC, 0, "A")
        case .input(.mixCB): (.mixC, 1, "B")
        case .output(.mixCOut): (.mixC, 0, "Out")
        case .input(.slewCIn): (.slewC, 0, "In")
        case .output(.slewCOut): (.slewC, 0, "Out")
        case .output(.drumsSd): (.drums, 0, "SD")
        case .output(.drumsCp): (.drums, 1, "CP")
        case .output(.drumsCh): (.drums, 2, "CH")
        case .output(.drumsOh): (.drums, 3, "OH")
        case .output(.accentsSqacc): (.accents, 0, "SQ acc")
        case .output(.accentsSlide): (.accents, 1, "Slide")
        case .output(.accentsDrum): (.accents, 2, "Drum")
        case .output(.accentsBar): (.accents, 3, "Bar")
        case .output(.externalOrbitp): (.external, 0, "Orbit P")
        case .output(.externalOrbitg): (.external, 1, "Orbit G")
        case .output(.externalNovap): (.external, 2, "Nova P")
        case .output(.externalNovag): (.external, 3, "Nova G")
        case .output(.vectorBd): (.vector, 0, "BD")
        case .output(.vectorSd): (.vector, 1, "SD")
        case .output(.vectorCp): (.vector, 2, "CP")
        case .output(.vectorCh): (.vector, 3, "CH")
        case .output(.songV9oh): (.song, 0, "V9 OH")
        case .output(.songV9acc): (.song, 1, "V9 acc")
        case .output(.songSection): (.song, 2, "Section")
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
        default: [aqua, amber, lime, coral, Color.purple, Color.pink][Int(rawValue % 6)]
        }
    }
}

struct RackLayout {
    let order: [Module]
    let width: CGFloat
    var columns = 5
    var moving: Module?
    var offset: CGSize = .zero
    var pitch: CGFloat { width / CGFloat(columns) }
    var height: CGFloat { CGFloat((order.count + columns - 1)/columns) * 464 }
    var visible: [Jack] { Jack.all.filter { order.contains($0.details.module) } }

    func centre(_ module: Module) -> CGPoint {
        guard let i = order.firstIndex(of: module) else { return .zero }
        let x = (CGFloat(i % columns) + 0.5) * pitch
        let y = CGFloat(i / columns)*464 + 232
        guard module == moving else { return CGPoint(x: x, y: y) }
        return CGPoint(x: max(pitch/2, min(width - pitch/2, x + offset.width)),
                       y: max(232, min(height - 232, y + offset.height)))
    }

    func target(_ module: Module, _ delta: CGSize) -> Int {
        let index = order.firstIndex(of: module) ?? 0
        let col = max(0, min(columns-1, index%columns + Int((delta.width/pitch).rounded())))
        let row = max(0, index/columns + Int((delta.height/464).rounded()))
        return min(order.count-1, row*columns+col)
    }
    func point(_ jack: Jack) -> CGPoint {
        let d = jack.details
        return CGPoint(x: centre(d.module).x + (jack.isInput ? -1 : 1) * (pitch/2 - 34),
                       y: centre(d.module).y + 6 + CGFloat(d.row) * 49)
    }
    func hit(_ p: CGPoint) -> Jack? {
        visible.first { hypot(point($0).x - p.x, point($0).y - p.y) <= 21 }
    }
}

struct ModularPanel: View {
    @Environment(Studio.self) private var studio
    var preview = false
    @State private var pending: Jack?
    @State private var hover: Jack?
    @State private var loose: CGPoint?
    @State private var cancelled = false
    @State private var showingModules = false
    @State private var dragging = false
    @GestureState private var move: (Module, CGSize)?
    @State private var message = "Click two sockets or drag a lead. Click a connected input to unplug."

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Text("MODULAR").font(.system(size: 29, weight: .black).italic())
                Button("Modules ▾") { showingModules = true }
                    .popover(isPresented: $showingModules) {
                        ModuleLibrary(installed: studio.rack.order) { module in
                            showingModules = false
                            studio.showModule(module)
                        }
                    }
                Spacer()
                key("FOLLOW SQ", height: 40) { preset(Rack.follow) }.frame(width: 100)
                key("DRONE", height: 40) { preset([.filter: .saw, .first: .low]) }.frame(width: 78)
                key("CLEAR", height: 40) { preset([:]) }.frame(width: 74)
                key(studio.rack.bothMuted ? "UNMUTE" : "MUTE", active: studio.rack.bothMuted,
                    tint: coral, height: 40, action: studio.muteRack).frame(width: 90)
                TransportButton(studio: studio)
            }
            if preview {
                caseView(width: 1100)
            } else {
                GeometryReader { geo in
                    ScrollView([.horizontal, .vertical]) {
                        caseView(width: max(212 * CGFloat(studio.rack.columns ?? 5), geo.size.width))
                    }
                }.frame(minHeight: 380, idealHeight: 478, maxHeight: .infinity)
            }
            HStack {
                Lamp(on: !studio.rack.bothMuted, tint: aqua)
                Text(studio.rack.bothMuted ? "MUTED" : "LIVE").foregroundStyle(aqua)
                Text(status).foregroundStyle(cream).lineLimit(2)
                Spacer()
                Menu("\(studio.rack.columns ?? 5) across") {
                    ForEach(3...8, id: \.self) { n in
                        Button("\(n) across") { studio.rack.columns = n; studio.changed() }
                    }
                }.frame(width: 104)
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
        let layout = RackLayout(order: studio.rack.order, width: width, columns: studio.rack.columns ?? 5, moving: move?.0, offset: move?.1 ?? .zero)
        return ZStack(alignment: .topLeading) {
            ForEach(layout.order, id: \.self) { module in
                face(module, layout).position(layout.centre(module))
                    .zIndex(move?.0 == module ? 1 : 0)
            }
            leads(layout).allowsHitTesting(false).zIndex(2)
            ForEach(layout.visible, id: \.self) { jack in
                socket(jack, layout).position(layout.point(jack)).zIndex(3)
            }
        }.frame(width: width, height: layout.height).coordinateSpace(name: "rack")
    }

    private func face(_ module: Module, _ layout: RackLayout) -> some View {
        let tint = module.controlFamily.colour
        return VStack(spacing: 0) {
            HStack {
                Image(systemName: "line.3.horizontal")
                HStack(spacing: 4) {
                    if module.family == .amplifier {
                        Text("ENV").padding(.horizontal, 5).padding(.vertical, 2)
                            .background(tint, in: RoundedRectangle(cornerRadius: 4))
                        Text(String(module.rawValue.uppercased().dropFirst(4)))
                    } else {
                        Text(module.rawValue.uppercased())
                        if module == .studio {
                            Text("LFO").padding(.horizontal, 5).padding(.vertical, 2)
                                .background(tint, in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                }.font(.system(size: 16, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.72)
                Spacer()
                if !Rack.starter.contains(module) {
                    Button {
                        cancel()
                        studio.rack.order.removeAll { $0 == module }
                        studio.changed()
                    } label: { Image(systemName: "minus.circle") }.buttonStyle(.plain)
                        .disabled(studio.rack.wires.contains { Jack.input($0.key).details.module == module ||
                            Jack.output($0.value).details.module == module })
                        .help("Unplug all leads to remove")
                }
            }.padding(.horizontal, 14).frame(height: 40).foregroundStyle(ink).background(module.family.colour.gradient)
                .help(module.family.rawValue + " · Drag to swap modules")
                .gesture(DragGesture(coordinateSpace: .named("rack"))
                    .updating($move) { v, state, _ in state = (module, v.translation) }
                    .onEnded { v in
                        guard let index = studio.rack.order.firstIndex(of: module) else { return }
                        let target = layout.target(module, v.translation)
                        studio.rack.order.swapAt(index, target)
                        studio.changed()
                    })
            HStack(spacing: 0) {
                switch module {
                case .studio: dial(.rate, "LFO rate", tint)
                case .oscillator: dial(.tune, "Tune", tint)
                case .filter: dial(.cutoff, "Cutoff", tint); dial(.resonance, "Res", tint)
                case .amp:
                    VStack {
                        HStack { dial(.attack, "Attack", tint); dial(.release, "Release", tint) }
                            .scaleEffect(0.78).frame(height: 94)
                        HStack {
                            ForEach([RackDial.decay, .sustain], id: \.self) { d in
                                Text(d == .decay ? "D" : "S").font(mono(10))
                                Slider(value: Binding(get: { studio.rack.knobs[d] ?? d.initial }, set: { studio.adjust(d, $0) }))
                                    .accessibilityLabel(d == .decay ? "Decay" : "Sustain")
                            }
                        }.padding(.horizontal, 12).tint(tint)
                    }
                case .output: dial(.one, "Out 1", tint); dial(.two, "Out 2", tint)
                default: RackControls(module: module, tint: tint)
                }
            }.frame(height: 144)
            HStack {
                if Inlet.allCases.contains(where: { Jack.input($0).details.module == module }) { Text("IN") }
                Spacer()
                if Outlet.allCases.contains(where: { Jack.output($0).details.module == module }) { Text("OUT") }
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
        let source: Outlet? = switch focus {
        case .input(let i): wires[i]
        case .output(let o): o
        default: nil
        }
        return Canvas { context, _ in
            func cable(_ a: CGPoint, _ b: CGPoint, _ tint: Color, _ dim: Bool) {
                // Bend away from the column of sockets before dropping into the loop.
                let length = hypot(a.x-b.x, a.y-b.y)
                let drop = min((floor(max(a.y,b.y)/464)+1)*464 - 12, max(a.y, b.y) + 34 + sqrt(length)*6)
                let bend: CGFloat = b.x >= a.x ? 1 : -1
                let spread = min(82, abs(a.x - b.x) * 0.21)
                let start = a.x + bend * min(spread, (drop - a.y) * 0.46)
                let end = b.x - bend * min(spread, (drop - b.y) * 0.46)
                var path = Path()
                path.move(to: a)
                if abs(a.y-b.y) > 230 {
                    path.addCurve(to: b, control1: CGPoint(x: a.x+55, y: a.y+155),
                                  control2: CGPoint(x: b.x-55, y: b.y+155))
                } else {
                    path.addCurve(to: b, control1: CGPoint(x: start, y: drop), control2: CGPoint(x: end, y: drop))
                }
                context.opacity = dim ? 0.15 : 1
                context.stroke(path.offsetBy(dx: 1, dy: 4), with: .color(.black.opacity(0.34)), lineWidth: 10)
                context.stroke(path, with: .color(.black.opacity(0.8)), lineWidth: 9)
                context.stroke(path, with: .color(tint), lineWidth: 6)
                context.stroke(path.offsetBy(dx: -0.7, dy: -1.2), with: .color(.white.opacity(0.42)), lineWidth: 1.4)
            }
            for active in [false, true] {
                for i in Inlet.allCases {
                    guard let o = wires[i], (source == o) == active else { continue }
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
        }.frame(width: layout.width, height: layout.height)
    }
}


// Also available from the menu bar for full keyboard access.
struct PatchChoices: View {
    let studio: Studio
    var cancel: () -> Void = {}
    var body: some View {
        ForEach(Inlet.allCases.filter { studio.rack.order.contains(Jack.input($0).details.module) }, id: \.self) { i in
            Menu(Jack.input(i).label) {
                Button("Unplug") { cancel(); studio.wire(i, to: nil) }
                ForEach(Outlet.allCases.filter { studio.rack.order.contains(Jack.output($0).details.module) }, id: \.self) { o in
                    Button((studio.rack.wires[i] == o ? "✓ " : "") + Jack.output(o).label) {
                        cancel()
                        studio.wire(i, to: o)
                    }
                }
            }
        }
    }
}
