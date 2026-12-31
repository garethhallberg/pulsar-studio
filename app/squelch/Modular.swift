import SwiftUI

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
    /// The lead's colour. Deep enough to show on the pale panels as well as the dark ones.
    var colour: Color {
        switch self {
        case .note, .square: tone(0xE8A02C)
        case .saw, .kick: tone(0xD2542F)
        case .low, .sine: tone(0x7D9C1A)
        case .amp: tone(0x2F9AA3)
        case .gate: tone(0x7A5BD0)
        case .envelope: tone(0xC8314A)
        default: tone([0x2F9AA3, 0xE8A02C, 0x7D9C1A, 0xD2542F, 0x7A5BD0, 0xC8314A][Int(rawValue % 6)])
        }
    }
}

struct RackLayout {
    /// A module and the gap beside it.
    static let modulePitch: CGFloat = 244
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
    /// My Patches is out, in place of the case.
    @State var shelf = false
    @State private var pending: Jack?
    @State private var hover: Jack?
    @State private var loose: CGPoint?
    @State private var cancelled = false
    @State private var showingModules = false
    @State private var dragging = false
    /// The module whose title the pointer is over. Its remove button shows.
    @State private var titled: Module?
    @GestureState private var move: (Module, CGSize)?
    @State private var message = "Click two sockets or drag a lead. Click a connected input to unplug."
    private var columns: Int { studio.rack.columns ?? 5 }

    var body: some View {
        VStack(spacing: 0) {
            header
            if shelf {
                PatchShelf { line in
                    shelf = false
                    if let line { message = line }
                }
            } else { workbench }
        }
        .frame(minWidth: 1030, idealWidth: preview ? layout.width + 60 : 1136, minHeight: preview ? nil : 520, idealHeight: preview ? nil : 640)
        .background(tone(0x0D0D0F))
        .background {
            if !shelf {
                Button("Cancel patch") { cancel() }
                    .keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
            }
        }
        .onDisappear { cancel(); hover = nil }
    }

    private var workbench: some View {
        VStack(spacing: 0) {
            Group {
                if preview {
                    caseView.padding(8).background(tone(0x0B0B0C))
                } else {
                    GeometryReader { geo in
                        let layout = self.layout
                        // The case fills the window until its modules would be too small to read.
                        let scale = min(1.25, max(0.5, (geo.size.width - 16) / layout.width))
                        ScrollView([.horizontal, .vertical]) {
                            caseView.scaleEffect(scale, anchor: .topLeading)
                                .frame(width: layout.width * scale, height: layout.height * scale, alignment: .topLeading)
                                .padding(8).frame(minWidth: geo.size.width)
                        }
                    }.background(tone(0x0B0B0C))
                }
            }
            .padding(.horizontal, 22)
            .background { HStack(spacing: 0) { cheek; Spacer(minLength: 0); cheek } }
            footer
        }
    }

    // MARK: The case

    private var cheek: some View {
        Oak(top: tone(0x6D4226), bottom: tone(0x3F2413)).frame(width: 22).accessibilityHidden(true)
    }

    private var header: some View {
        HStack(spacing: 8) {
            NamePlate(name: "MODULAR", top: tone(0x4A4D52), bottom: tone(0x1D1E21))
            deckKey("+ MODULE", size: 13) { showingModules = true }.frame(width: 112, height: 40).padding(.leading, 20)
                .disabled(shelf || studio.rack.order.count == Module.allCases.count)
                .popover(isPresented: $showingModules) {
                    ModuleLibrary(installed: studio.rack.order) { module in
                        showingModules = false
                        studio.showModule(module)
                    }
                }
            deckKey("PATCHES", lit: shelf, size: 13, action: toggleShelf).frame(width: 100, height: 40)
                .help("My Patches: save this case or load another")
            Spacer(minLength: 8)
            Group {
                deckKey("FOLLOW SQ") { preset(Rack.follow) }.frame(width: 94, height: 40)
                    .help("Patch the first voice to play the Squelch-03 pattern")
                deckKey("DRONE") { preset([.filter: .saw, .first: .low]) }.frame(width: 70, height: 40)
                    .help("Patch one steady note")
                deckKey("CLEAR") { preset([:]) }.frame(width: 70, height: 40).help("Unplug every lead")
            }.disabled(shelf)
            DeckTransport(studio: studio, muted: studio.modularMuted, mute: studio.toggleModularMute)
                .frame(width: 232, height: 46).padding(.leading, 10)
        }
        .padding(.horizontal, 36).frame(height: 92)
        .background {
            BrushedPlate().overlay {
                GeometryReader { geo in
                    PanelScrew(angle: 20).position(x: 18, y: 18)
                    PanelScrew(angle: 70).position(x: geo.size.width - 18, y: 18)
                }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(tone(0x8D9198)).frame(height: 3) }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            DeckLamp(colour: studio.modularMuted ? nil : Metal.lamp, size: 10)
            Text(studio.modularMuted ? "MUTED" : "LIVE").foregroundStyle(Metal.lamp)
            Text(status).foregroundStyle(Metal.glassText).lineLimit(2).padding(.leading, 6)
            Spacer(minLength: 8)
            deckKey("−", size: 16) { across(columns - 1) }.frame(width: 30, height: 28)
                .disabled(columns <= 3).accessibilityLabel("Fewer modules across")
            Text("\(columns) ACROSS").foregroundStyle(Metal.lamp).frame(width: 72)
            deckKey("+", size: 16) { across(columns + 1) }.frame(width: 30, height: 28)
                .disabled(columns >= 8).accessibilityLabel("More modules across")
            inputs.padding(.leading, 12)
        }
        .font(mono(12)).padding(.horizontal, 34).frame(height: 48).background { AnodisedBay() }
    }

    private var inputs: some View {
        Group {
            if preview {
                Text("PATCH BY INPUT") // ImageRenderer cannot draw a menu.
            } else {
                Menu("PATCH BY INPUT") { PatchChoices(studio: studio, cancel: cancel) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden)
                    .keyboardShortcut("p", modifiers: [.command, .option])
            }
        }
        .foregroundStyle(Metal.bone).fixedSize().frame(width: 140, height: 28)
        .background(RoundedRectangle(cornerRadius: 4)
            .fill(LinearGradient(colors: [tone(0x4A4D52), tone(0x313338)], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.18)))
    }

    private func across(_ n: Int) {
        guard (3...8).contains(n) else { return }
        studio.rack.columns = n
        studio.changed()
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
        if let titled { return titled.rawValue + "   •   " + titled.family.rawValue + "   •   Drag to swap places" }
        return message
    }

    private func toggleShelf() {
        guard !shelf else { shelf = false; return }
        cancel()
        hover = nil
        do { try studio.patches.open() } catch { message = "Couldn’t open your patches on this Mac."; return }
        ModulePictures.paint(studio.patches.patches.flatMap(\.rack.order))
        shelf = true
    }

    // MARK: Patching

    private func preset(_ wires: [Inlet: Outlet]) {
        cancel()
        studio.loadWires(wires)
    }

    private func cancel() {
        cancelled = dragging
        loose = nil
        pending = nil
        message = "Drag a module by its title to swap places. Click or drag sockets to patch."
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

    // MARK: Modules

    private var layout: RackLayout {
        RackLayout(order: studio.rack.order, width: CGFloat(columns) * RackLayout.modulePitch, columns: columns,
                   moving: move?.0, offset: move?.1 ?? .zero)
    }

    private var caseView: some View {
        let layout = self.layout
        return ZStack(alignment: .topLeading) {
            Rails(count: layout.order.count, columns: columns)
            ForEach(layout.order, id: \.self) { module in
                face(module, layout).position(layout.centre(module))
                    .zIndex(move?.0 == module ? 1 : 0)
            }
            leads(layout).allowsHitTesting(false).zIndex(2)
            ForEach(layout.visible, id: \.self) { jack in
                socket(jack, layout).position(layout.point(jack)).zIndex(3)
            }
        }.frame(width: layout.width, height: layout.height).coordinateSpace(name: "rack")
    }

    private func face(_ module: Module, _ layout: RackLayout) -> some View {
        ZStack(alignment: .topLeading) {
            ModuleArt(module: module).clipShape(RoundedRectangle(cornerRadius: 2))
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(LinearGradient(
                    colors: [.white.opacity(0.55), .white.opacity(0.08), .black.opacity(0.4)], startPoint: .top, endPoint: .bottom)))
            ModuleSockets(module: module)
            RackControls(module: module)
            title(module, layout)
        }
        .frame(width: Module.size.width, height: Module.size.height)
        .background(RoundedRectangle(cornerRadius: 2).fill(.black).shadow(color: .black, radius: move?.0 == module ? 16 : 3, y: 2))
        .accessibilityElement(children: .contain).accessibilityLabel(module.rawValue)
    }

    /// The strip across the top of a module: drag it to move the module, or point at it to find the remove button.
    private func title(_ module: Module, _ layout: RackLayout) -> some View {
        let fixed = Rack.starter.contains(module)
        let patched = studio.rack.wires.contains {
            Jack.input($0.key).details.module == module || Jack.output($0.value).details.module == module
        }
        return Color.clear.contentShape(Rectangle()).frame(width: Module.size.width, height: 40)
            .gesture(DragGesture(coordinateSpace: .named("rack"))
                .updating($move) { v, state, _ in state = (module, v.translation) }
                .onEnded { v in
                    guard let index = studio.rack.order.firstIndex(of: module) else { return }
                    let target = layout.target(module, v.translation)
                    studio.rack.order.swapAt(index, target)
                    studio.changed()
                })
            .overlay(alignment: .topTrailing) {
                if titled == module && !fixed {
                    Button { remove(module) } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .black)).foregroundStyle(Metal.bone)
                            .frame(width: 22, height: 22).background(Circle().fill(tone(0x17181B)))
                            .overlay(Circle().strokeBorder(.white.opacity(0.4)))
                    }.buttonStyle(.plain).disabled(patched).opacity(patched ? 0.55 : 1)
                        .help(patched ? "Unplug all its leads to remove it" : "Remove from the case")
                        .accessibilityLabel("Remove " + module.rawValue).padding(.top, 9).padding(.trailing, 24)
                }
            }
            .onHover { inside in
                if inside { titled = module } else if titled == module { titled = nil }
            }
            .contextMenu {
                if !fixed { Button("Remove " + module.rawValue) { remove(module) }.disabled(patched) }
            }
    }

    private func remove(_ module: Module) {
        cancel()
        titled = nil
        studio.rack.order.removeAll { $0 == module }
        studio.changed()
    }

    private func socket(_ jack: Jack, _ layout: RackLayout) -> some View {
        let source: Outlet? = switch jack {
        case .input(let i): studio.rack.wires[i]
        case .output(let o): studio.rack.wires.values.contains(o) ? o : nil
        }
        let selected = jack == pending || jack == hover || loose.map { layout.hit($0) == jack } == true
        // The nut and its name are part of the module. This is the part you click.
        return Circle().stroke(.white, lineWidth: 3).frame(width: 34, height: 34).opacity(selected ? 1 : 0)
            .shadow(color: .black.opacity(0.8), radius: 2)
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
                context.opacity = dim ? 0.6 : 1
                context.stroke(path.offsetBy(dx: 1, dy: 4), with: .color(.black.opacity(0.34)), lineWidth: 10)
                context.stroke(path, with: .color(.black.opacity(0.8)), lineWidth: 9)
                context.stroke(path, with: .color(tint), lineWidth: 6)
                context.stroke(path.offsetBy(dx: -0.7, dy: -1.2), with: .color(.white.opacity(0.42)), lineWidth: 1.4)
                for end in [a, b] {
                    let pen = Pen(ctx: context)
                    pen.dot(end.x, end.y + 2, 11, .black.opacity(0.4))
                    pen.dot(end.x, end.y, 10, tint)
                    pen.ring(end.x, end.y, 10, .black.opacity(0.6), 1)
                    pen.dot(end.x - 2, end.y - 3, 4, .white.opacity(0.4))
                }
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
            }
        }.frame(width: layout.width, height: layout.height)
    }
}

/// The mounting rails, seen where a row has room for more modules.
private struct Rails: View {
    let count: Int
    let columns: Int
    var body: some View {
        Canvas { ctx, size in
            let pen = Pen(ctx: ctx)
            for i in count..<max(count, (count + columns - 1) / columns * columns) {
                let x = CGFloat(i % columns) * RackLayout.modulePitch, y = CGFloat(i / columns) * 464
                for rail in [y + 5, y + 445] {
                    pen.box(x, rail, RackLayout.modulePitch, 14, [tone(0x6B7078), tone(0x3A3D43)])
                    for hole in 0..<20 { pen.dot(x + 6 + CGFloat(hole) * 12.2, rail + 7, 2.6, tone(0x0B0B0C)) }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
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
