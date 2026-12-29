import SwiftUI

struct PlaybackModes: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        HStack(spacing: 5) {
            ForEach(PlayMode.allCases, id: \.self) { mode in
                key(mode.rawValue.uppercased(), active: studio.arrangement.mode == mode, tint: aqua) {
                    studio.mode(mode)
                }.disabled(mode == .live && studio.arrangement.sections.isEmpty)
            }
        }
    }
}

struct SongReadout: View {
    var prominentBar = false
    @Environment(Studio.self) private var studio
    private var song: Arrangement { studio.arrangement }

    private var currentSection: Int? {
        guard song.mode != .pattern else { return nil }
        if studio.running { return studio.hasPart ? studio.sectionIndex : nil }
        if song.mode == .live { return song.cue }
        return song.order.indices.contains(studio.orderIndex) ? song.order[studio.orderIndex] : nil
    }

    var body: some View {
        HStack(spacing: 16) {
            details
            if prominentBar, let section = currentSection, song.sections.indices.contains(section) {
                let total = song.sections[section].bars
                HStack(spacing: 12) {
                    Text("BAR").font(mono(14)).tracking(1)
                    Text("\(studio.barIndex + 1) / \(total)").font(mono(27))
                }
                .foregroundStyle(ink).frame(minWidth: 196, minHeight: 40)
                .background(amber, in: RoundedRectangle(cornerRadius: 5))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Bar \(studio.barIndex + 1) of \(total)")
            }
        }
        .frame(minHeight: prominentBar ? 40 : 34)
        .padding(.horizontal, 10).padding(.vertical, prominentBar ? 7 : 4)
        .background(ink, in: RoundedRectangle(cornerRadius: 5))
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            if song.mode == .pattern {
                Text("PATTERN  ·  Loop the selected banks")
            } else if song.mode == .song && song.order.isEmpty {
                Text("No song order · Looping panel banks")
            } else if studio.running && !studio.hasPart {
                Text("Waiting for the next bar…")
            } else {
                let ordered = song.mode == .song
                let index = ordered ? studio.orderIndex : 0
                if let section = currentSection, song.sections.indices.contains(section) {
                    let part = song.sections[section]
                    HStack {
                        Text(ordered ? "\(index+1)/\(song.order.count)" : "LIVE").foregroundStyle(aqua)
                        Text(part.name).foregroundStyle(cream)
                        Spacer()
                        if prominentBar {
                            Text("\(studio.currentBPM) BPM").font(mono(14))
                        } else {
                            Text("Bar \(studio.barIndex+1)/\(part.bars)  ·  \(studio.currentBPM) BPM")
                        }
                    }
                    if !part.hasNativePart {
                        Text("All instruments sit out this section").foregroundStyle(amber)
                    } else if ordered && !song.order.isEmpty {
                        Text("Next · " + song.sections[song.order[(index+1)%song.order.count]].name)
                    } else if song.cue != section {
                        Text("Queued · " + song.sections[song.cue].name)
                    } else {
                        Text("Loop section · Choose a cue in Song")
                    }
                }
            }
        }.font(mono(prominentBar ? 13 : 11)).foregroundStyle(silver).lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
    }
}

private func colour(_ i: Int) -> Color {
    let colours = [lime, aqua, amber, coral, Color.pink, Color.purple, Color.blue]
    return colours[i % colours.count]
}

struct SongPanel: View {
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var occurrence: Int?
    @State private var target: Int?
    @State private var deleting = false
    private var song: Arrangement { studio.arrangement }
    private var index: Int { occurrence ?? -1 }
    private var valid: Bool { song.order.indices.contains(index) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("SONG").font(.system(size: 29, weight: .black).italic())
                Text((studio.files.document?.name ?? "Local session") + (studio.files.dirty ? " •" : ""))
                    .font(mono(14)).lineLimit(1)
                Spacer()
                Button(studio.files.saving ? "Saving…" : "Save") { Task { await studio.saveSong() } }
                    .disabled(studio.files.saving)
                TransportButton(studio: studio)
            }
            PlaybackModes()
            SongReadout(prominentBar: true)
            orderTools
            timeline
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 8) {
                    HStack {
                        Text("SECTIONS").foregroundStyle(silver)
                        Spacer()
                        Text("LIVE").foregroundStyle(amber).frame(width: 54)
                    }.font(mono(12))
                    ScrollViewReader { proxy in
                        ScrollView { sectionList }
                            .onChange(of: selected) { _, i in proxy.scrollTo(i) }
                    }
                    key("+ NEW SECTION", active: true, tint: lime) {
                        let banks = [studio.kit.bank, studio.vectorKit.bank, studio.bank, studio.nova.bank, studio.orbit.bank, Int(studio.rack.bank ?? 0)]
                        studio.arrange { $0.add(banks: banks) }
                        select(song.sections.count - 1)
                    }.disabled(song.sections.count >= 16)
                }.frame(width: 220)
                if song.sections.indices.contains(selected) {
                    inspector(song.sections[selected], at: selected).id(selected)
                } else {
                    VStack(spacing: 14) {
                        Text("Build your first section").font(.title2.bold())
                        Text("Choose + New Section to start with the banks on your panels.\nSet its length, then click + Song to add it to the order.")
                            .foregroundStyle(silver).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(ink, in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }.padding(18).frame(minWidth: 800, idealWidth: 920, minHeight: 650, idealHeight: 700)
            .background(chassis.gradient).foregroundStyle(cream)
            .onChange(of: studio.files.sessionID, initial: true) { _, _ in
                selected = song.order.first ?? 0
                occurrence = song.order.isEmpty ? nil : 0
                deleting = false
            }
    }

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

    private var orderTools: some View {
        HStack {
            Text("ORDER  ·  \(song.order.count) PARTS  /  \(song.bars) BARS").font(mono(12)).foregroundStyle(aqua)
            Spacer()
            Button("← Earlier") { move(index, index-1) }.keyboardShortcut(.leftArrow, modifiers: .command)
                .disabled(!valid || index == 0)
            Button("Later →") { move(index, index+1) }.keyboardShortcut(.rightArrow, modifiers: .command)
                .disabled(!valid || index+1 >= song.order.count)
            Button("Repeat") { insert(selected, at: index+1) }.keyboardShortcut("d")
                .disabled(!valid || song.order.count >= 64)
            Button("Remove") {
                guard valid else { return }
                let i = index
                studio.arrange { $0.order.remove(at: i) }
                occurrence = nil
            }.keyboardShortcut(.delete, modifiers: .command).disabled(!valid)
        }
    }

    @ViewBuilder private var timeline: some View {
        Group {
            if song.order.isEmpty {
                Text("Empty order   ·   Add a section with + Song").font(mono(13)).foregroundStyle(silver)
                    .frame(maxWidth: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) { blocks }
                        .onChange(of: studio.running) { _, playing in
                            if playing && song.mode == .song { proxy.scrollTo(studio.orderIndex, anchor: .leading) }
                        }
                        .onChange(of: studio.orderIndex) { _, i in
                            if song.mode == .song && studio.running { proxy.scrollTo(i) }
                        }
                        .onChange(of: occurrence) { _, i in
                            if let i { proxy.scrollTo(i) }
                        }
                }
            }
        }.frame(height: 74).padding(.horizontal, 6)
            .background(ink, in: RoundedRectangle(cornerRadius: 6))
    }

    private var blocks: some View {
        HStack(spacing: 4) {
            ForEach(song.order.indices, id: \.self) { i in
                block(i, section: song.order[i]).id(i)
            }
        }
    }

    private func block(_ i: Int, section: Int) -> some View {
        let part = song.sections[section], tint = colour(section)
        let playing = song.mode == .song && studio.hasPart && studio.orderIndex == i
        let cued = studio.playback.cuedEntry == i
        let canSeek = song.mode == .song && !studio.deck.recording
        let token = studio.files.sessionID.uuidString + "/"
        return Button { select(section, at: i) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    if playing || cued { Image(systemName: playing ? "play.fill" : "play") }
                    Text(part.name).font(.headline)
                }
                Text("\(i+1)  ·  \(part.bars) bars").font(mono(11))
            }.lineLimit(1).padding(.horizontal, 9)
                .frame(width: max(100, CGFloat(part.bars)*25), height: 58, alignment: .leading)
                .foregroundStyle(playing ? ink : cream)
                .background(playing ? tint : tint.opacity(0.22))
                .overlay(alignment: .top) { Rectangle().fill(tint).frame(height: 4) }
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(target == i || cued ? amber : index == i ? cream : .clear, lineWidth: 2))
        }.buttonStyle(.plain)
            .simultaneousGesture(TapGesture(count: 2).onEnded {
                select(section, at: i)
                studio.seekSong(to: i)
            })
            .help(canSeek ? "Double-click to jump to the start of \(part.name). Drag to reorder." :
                    "Select or drag \(part.name) to another position")
            .draggable(token + String(i))
            .dropDestination(for: String.self) { items, _ in
                guard let value = items.first, value.hasPrefix(token),
                      let from = Int(value.dropFirst(token.count)), song.order.indices.contains(from) else { return false }
                move(from, i)
                return true
            } isTargeted: { over in target = over ? i : nil }
    }

    private var sectionList: some View {
        VStack(spacing: 6) {
            ForEach(song.sections.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    key(song.sections[i].name, active: selected == i, tint: colour(i), height: 36) {
                        select(i)
                    }.overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(colour(i)).frame(width: 4)
                    }
                    key("CUE", active: song.mode == .live && song.cue == i, height: 36) {
                        studio.mode(.live, cue: i)
                    }.frame(width: 54).accessibilityLabel("Cue " + song.sections[i].name)
                }.id(i)
            }
        }.padding(.bottom, 4)
    }

    private func inspector(_ part: SongPart, at i: Int) -> some View {
        let session = studio.files.sessionID
        let binding = Binding<SongPart>(get: {
            song.sections.indices.contains(i) ? song.sections[i] : part
        }, set: { value in
            guard session == studio.files.sessionID, song.sections.indices.contains(i), song.sections[i] != value else { return }
            studio.arrange { $0.sections[i] = value }
        })
        return VStack(spacing: 10) {
            HStack {
                Text("SECTION \(i+1)").foregroundStyle(colour(i)).font(mono(12))
                TextField("Section name", text: Binding(get: { part.name }, set: {
                    binding.wrappedValue.name = String($0.prefix(20))
                })).textFieldStyle(.roundedBorder).accessibilityLabel("Section name")
                Button("Duplicate") {
                    studio.arrange { $0.duplicate(i) }
                    select(song.sections.count-1)
                }.disabled(song.sections.count >= 16)
                Button("Delete…") { deleting = true }
                key("+ SONG", active: true, tint: colour(i)) { insert(i, at: song.order.count) }
                    .frame(width: 84).disabled(song.order.count >= 64)
            }
            SectionSettings(part: binding)
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(.black.opacity(0.26), in: RoundedRectangle(cornerRadius: 8))
            .alert("Delete “\(part.name)”?", isPresented: $deleting) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Section", role: .destructive) {
                    studio.arrange { $0.delete(i) }
                    select(max(0, min(i, song.sections.count-1)))
                }
            } message: {
                Text("This removes the section and all its occurrences in the order (\(song.order.filter { $0 == i }.count)). Instrument patterns are kept.")
            }
    }
}

private struct SectionSettings: View {
    @Binding var part: SongPart
    private let units = ["Pulsar-16", "Vector-9", "Squelch-03", "Nova-6", "Orbit-1", "Modular"]

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Stepper("\(part.bars) bars", value: $part.bars, in: 1...64).fixedSize()
                Spacer()
                Toggle("Tempo", isOn: Binding(get: { part.tempo > 0 }, set: { part.tempo = $0 ? 120 : 0 }))
                Stepper(part.tempo > 0 ? "\(Int(part.tempo)) BPM" : "Keep", value: $part.tempo, in: 60...200)
                    .fixedSize().disabled(part.tempo == 0)
                Spacer()
                Toggle("Echo", isOn: $part.echo)
                Toggle("Hall", isOn: $part.hall)
            }.font(mono(12))
            Divider()
            HStack {
                Text("INSTRUMENT").frame(maxWidth: .infinity, alignment: .leading)
                Text("BANK").frame(width: 90)
                Text("LAST FILL").frame(width: 90)
                Text("MUTE").frame(width: 62)
            }.font(mono(11)).foregroundStyle(silver)
            ForEach(units.indices, id: \.self) { i in
                HStack {
                    Text(units[i]).font(mono(13)).foregroundStyle(cream)
                    Spacer()
                    bank($part.banks[i], label: units[i] + " bank", empty: "Off")
                    bank($part.fills[i], label: units[i] + " fill", empty: "None")
                    key("M", active: part.mutes[i], tint: coral, height: 26) {
                        part.mutes[i].toggle()
                    }.frame(width: 62).accessibilityLabel("Mute " + units[i])
                }
            }
            Divider()
            Text(part.hasNativePart ? "Last Fill replaces the bank on the final bar." : "All instruments sit out this section.")
                .font(mono(11)).foregroundStyle(part.hasNativePart ? silver : amber)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func bank(_ value: Binding<Int>, label: String, empty: String) -> some View {
        Picker(label, selection: value) {
            Text(empty).tag(-1)
            ForEach(0..<8, id: \.self) { Text(letters[$0]).tag($0) }
        }.labelsHidden().frame(width: 90)
    }
}
