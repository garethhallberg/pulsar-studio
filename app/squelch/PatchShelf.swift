import SwiftUI

/// Small pictures of the real module fronts. Each is painted once, because the
/// full-size artwork is far too slow to draw forty times over in every case.
@MainActor enum ModulePictures {
    private(set) static var painted: [Module: Image] = [:]

    /// Call this before showing the shelf. ImageRenderer can't run while a view is drawing.
    static func paint(_ modules: some Sequence<Module>) {
        for module in Set(modules) where painted[module] == nil {
            let renderer = ImageRenderer(content: ZStack {
                ModuleArt(module: module)
                ModuleSockets(module: module)
            }.frame(width: Module.size.width, height: Module.size.height))
            renderer.scale = 0.4 // Sharp at about 40 points wide on a Retina display.
            if let picture = renderer.cgImage { painted[module] = Image(decorative: picture, scale: 1) }
        }
    }
}

/// A patch as you'd see it from across the room: its own modules in their places, and its leads.
struct CaseMiniature: View {
    let rack: Rack
    static let largest = CGSize(width: 204, height: 150)

    var body: some View {
        // Leave out empty columns, so a small patch in a wide case can still be made out.
        let columns = min(rack.columns ?? 5, max(1, rack.order.count))
        let layout = RackLayout(order: rack.order, width: CGFloat(columns) * RackLayout.modulePitch, columns: columns)
        let scale = min(Self.largest.width / layout.width, Self.largest.height / layout.height)
        let pictures = ModulePictures.painted
        Canvas { ctx, _ in
            ctx.scaleBy(x: scale, y: scale)
            for module in rack.order {
                let at = layout.centre(module)
                let front = CGRect(x: at.x - Module.size.width / 2, y: at.y - Module.size.height / 2,
                                   width: Module.size.width, height: Module.size.height)
                if let picture = pictures[module] { ctx.draw(picture, in: front) }
                else { ctx.fill(Path(front), with: .color(module.family.colour.opacity(0.6))) }
            }
            for input in Inlet.allCases {
                guard let source = rack.wires[input] else { continue }
                let a = layout.point(.output(source)), b = layout.point(.input(input))
                let sag = 70 + hypot(a.x - b.x, a.y - b.y) * 0.18
                var lead = Path()
                lead.move(to: a)
                lead.addCurve(to: b, control1: CGPoint(x: a.x, y: a.y + sag), control2: CGPoint(x: b.x, y: b.y + sag))
                ctx.stroke(lead, with: .color(.black.opacity(0.6)), style: StrokeStyle(lineWidth: 3.6 / scale, lineCap: .round))
                ctx.stroke(lead, with: .color(source.colour), style: StrokeStyle(lineWidth: 2.2 / scale, lineCap: .round))
            }
        }
        .frame(width: layout.width * scale, height: layout.height * scale)
        .background(tone(0x0B0B0C))
    }
}

/// My Patches: saved cases on oak shelves, with their names on brass plates. It takes
/// the place of the case in the Modular window.
struct PatchShelf: View {
    @Environment(Studio.self) private var studio
    /// Called with a line for the case's display when there is something to go back to.
    let close: (String?) -> Void
    @State private var chosen: String?
    @State private var name = ""
    @State private var renaming: String?
    @State private var newName = ""
    @State private var notice: String?
    @FocusState private var editingPlate: Bool

    private var library: PatchLibrary { studio.patches }
    private var selected: CasePatch? { library.patches.first { $0.id == chosen } }
    private static let bay: CGFloat = 290
    private static let shelfHeight: CGFloat = 230

    var body: some View {
        VStack(spacing: 0) {
            shelves
            counter
        }
        .background {
            Button("Close My Patches") {
                if renaming != nil { renaming = nil } else { close(nil) }
            }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
        }
    }

    // MARK: Shelves

    private var shelves: some View {
        GeometryReader { geo in
            let across = max(2, Int(geo.size.width / Self.bay))
            let filled = (library.patches.count + across - 1) / across
            let rows = max(filled, Int((geo.size.height / Self.shelfHeight).rounded(.up)))
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        ForEach(0..<rows, id: \.self) { row in
                            shelf(row, across: across)
                        }
                    }
                }
                .onChange(of: library.patches.count) { old, new in
                    if new > old, let chosen { proxy.scrollTo(chosen) }
                }
            }
        }
        .background(tone(0x352010))
    }

    private func shelf(_ row: Int, across: Int) -> some View {
        let first = row * across
        return HStack(spacing: 0) {
            ForEach(0..<across, id: \.self) { column in
                Group {
                    if library.patches.indices.contains(first + column) {
                        bay(library.patches[first + column])
                    } else { Color.clear }
                }.frame(maxWidth: .infinity)
            }
        }
        .frame(height: Self.shelfHeight)
        .background {
            VStack(spacing: 0) {
                Oak(top: tone(0x4A2C17), bottom: tone(0x352010))
                Oak(top: tone(0xA8703C), bottom: tone(0x6B4020)).frame(height: 48)
                    .overlay(alignment: .top) { Rectangle().fill(tone(0xFFEBC8).opacity(0.4)).frame(height: 2) }
                    .shadow(color: .black.opacity(0.7), radius: 6, y: 5)
            }.accessibilityHidden(true)
        }
    }

    private func bay(_ patch: CasePatch) -> some View {
        let lit = patch.id == chosen
        let wood = RoundedRectangle(cornerRadius: 4)
        return VStack(spacing: 5) {
            Spacer(minLength: 0)
            CaseMiniature(rack: patch.rack)
                .padding(8)
                .background { Oak(top: tone(0xA8703C), bottom: tone(0x6B4020)).clipShape(wood) }
                .overlay(wood.strokeBorder(.white.opacity(0.22)))
                .overlay(wood.inset(by: -3).stroke(Metal.lamp, lineWidth: 3).opacity(lit ? 1 : 0))
                .shadow(color: lit ? Metal.lamp.opacity(0.5) : .black.opacity(0.7), radius: lit ? 14 : 5, y: lit ? 0 : 3)
            plate(patch).frame(width: 220, height: 38).padding(.bottom, 5)
        }
        .frame(height: Self.shelfHeight).contentShape(Rectangle())
        .onTapGesture(count: 2) { load(patch) }
        .simultaneousGesture(TapGesture().onEnded { choose(patch) })
        .contextMenu {
            Button("Load") { load(patch) }.disabled(studio.deck.recording)
            Button("Rename") { rename(patch) }
            Button("Delete…") { delete(patch) }
        }
        .id(patch.id)
    }

    private func plate(_ patch: CasePatch) -> some View {
        Group {
            if renaming == patch.id {
                TextField("Patch name", text: limited($newName)).textFieldStyle(.plain).focused($editingPlate)
                    .onAppear { editingPlate = true }.onSubmit { finishRename(patch) }
            } else {
                // The plate is the button for VoiceOver and Full Keyboard Access.
                Button {
                    // A button takes both clicks of a double-click, so it has to notice the second.
                    if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount == 2 { load(patch) }
                    else { choose(patch) }
                } label: {
                    Text(patch.name.uppercased()).tracking(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel(patch.name).accessibilityValue(summary(patch))
                    .accessibilityAddTraits(patch.id == chosen ? .isSelected : [])
                    .accessibilityAction(named: "Load") { load(patch) }
            }
        }
        .font(.system(size: 17, weight: .semibold)).lineLimit(1).multilineTextAlignment(.center)
        .foregroundStyle(tone(0x2A1C10)).padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tone(0xF8F1DA)).padding(4)
        .background(RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [tone(0xF0DCA6), tone(0xA8843C)],
                                                                          startPoint: .top, endPoint: .bottom)))
        .shadow(color: .black.opacity(0.5), radius: 2, y: 2)
    }

    // MARK: Counter

    private var counter: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Button("LOAD PATCH") { if let selected { load(selected) } }.buttonStyle(DeckKey(lit: selected != nil, size: 13))
                    .disabled(selected == nil || studio.deck.recording).frame(width: 150)
                    .help(studio.deck.recording ? "Stop recording first" : "Put this patch in the case")
                deckKey("RENAME", size: 13) { if let selected { rename(selected) } }.disabled(selected == nil).frame(width: 96)
                deckKey("DELETE", size: 13) { if let selected { delete(selected) } }.disabled(selected == nil).frame(width: 96)
                Text(status).foregroundStyle(Metal.glassText).lineLimit(2).padding(.leading, 6)
                Spacer(minLength: 0)
            }.frame(height: 34)
            HStack(spacing: 10) {
                Text("THIS CASE").foregroundStyle(Metal.dimText).fixedSize()
                TextField("Name this patch", text: limited($name)).textFieldStyle(.plain).font(mono(15))
                    .foregroundStyle(tone(0xFFCF7A)).padding(.horizontal, 12).frame(maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 4).fill(tone(0x0A0907)))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.18)))
                    .frame(maxWidth: 268).onSubmit(save).accessibilityLabel("Name for this case")
                deckKey("SAVE", size: 13, action: save).disabled(PatchLibrary.tidy(name).isEmpty).frame(width: 100)
                    .help("Keep the case as it is now on the shelf")
                Spacer(minLength: 8)
                deckKey("↶ PUT BACK MY LAST CASE", size: 13) {
                    studio.putBackCase()
                    close("Your last case is back. To swap again, press the same key.")
                }.disabled(studio.lastCase == nil || studio.deck.recording).frame(width: 250)
                    .help("Return to the case you had before loading a patch")
            }.frame(height: 36)
        }
        .font(mono(13)).padding(.horizontal, 34).padding(.top, 16).padding(.bottom, 18).background { AnodisedBay() }
    }

    private var status: String {
        if let notice { return notice }
        if let selected { return summary(selected) }
        if library.unreadable > 0 {
            return library.unreadable == 1 ? "1 patch couldn’t be read. Its file has been left alone."
                : "\(library.unreadable) patches couldn’t be read. Their files have been left alone."
        }
        return library.patches.isEmpty ? "Name this case and press SAVE to start your shelf."
            : "Click a case to choose it. Double-click to load it."
    }

    private func summary(_ patch: CasePatch) -> String {
        let missing = studio.missingRecordings(for: patch)
        return "\(patch.rack.order.count) modules, \(patch.rack.wires.count) lead\(patch.rack.wires.count == 1 ? "" : "s")."
            + (missing.isEmpty ? "" : " Needs " + missing.joined(separator: " and "))
    }

    // MARK: Actions

    private func limited(_ text: Binding<String>) -> Binding<String> {
        Binding(get: { text.wrappedValue }, set: { text.wrappedValue = String($0.prefix(PatchLibrary.longestName)) })
    }

    private func choose(_ patch: CasePatch) {
        notice = nil
        if renaming != patch.id { renaming = nil }
        chosen = patch.id
    }

    private func load(_ patch: CasePatch) {
        guard !studio.deck.recording else { notice = "Stop recording before loading a patch."; return }
        let missing = studio.missingRecordings(for: patch)
        studio.replaceCase(with: patch.rack)
        close(patch.name + " is in the case." + (missing.isEmpty ? "" : " Load " + missing.joined(separator: " and ") + "."))
    }

    private func save() {
        let name = PatchLibrary.tidy(name)
        guard !name.isEmpty else { return }
        if let old = library.named(name), !confirm("Replace the patch “\(old.name)”?", "Replace") { return }
        attempt("Couldn’t save the patch on this Mac.") {
            chosen = try studio.savePatch(name).id
            ModulePictures.paint(studio.rack.order)
            notice = "Saved " + name + "."
        }
    }

    private func rename(_ patch: CasePatch) {
        choose(patch)
        newName = patch.name
        renaming = patch.id
    }

    private func finishRename(_ patch: CasePatch) {
        let name = PatchLibrary.tidy(newName)
        guard !name.isEmpty else { renaming = nil; return }
        if let other = library.named(name), other.id != patch.id {
            notice = "There’s already a patch called " + other.name + "."
            return
        }
        renaming = nil
        notice = nil
        attempt("Couldn’t rename the patch.") { try library.rename(patch, to: name) }
    }

    private func delete(_ patch: CasePatch) {
        choose(patch)
        guard confirm("Delete the patch “\(patch.name)”? You can’t undo this.", "Delete") else { return }
        attempt("Couldn’t delete the patch.") {
            try library.delete(patch)
            chosen = nil
            notice = "Deleted " + patch.name + "."
        }
    }

    private func attempt(_ problem: String, _ action: () throws -> Void) {
        do { try action() } catch { notice = problem }
    }
}
