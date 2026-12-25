import SwiftUI

struct OrbitPanel: View {
    @Environment(Studio.self) private var studio
    @Environment(\.controlActiveState) private var activity
    @FocusState private var focused: Bool
    @State private var octave = 0
    @State private var following = true
    @State private var clearing = false
    private var orbit: Orbit { studio.orbit }
    private var line: OrbitLine { orbit.current }
    private var selected: Int { studio.orbitEditor.step }
    private var step: Step { line.notes[selected] }
    private var page: Int { selected / 16 }
    private let keys = Array("awsedftgyhujk")
    private let labels = ["","","Rate","","Vib","PW","","Pls","Saw","Sub","","Nse","Cut","Res","Env","Mod","Key","A","D","S","R","","Time",""]

    var body: some View {
        VStack(spacing: 14) {
            header
            banks
            HStack(alignment: .top, spacing: 16) {
                performance.frame(width: 312)
                sound
            }.frame(height: 267)
            HStack {
                Text("STEP  \(selected+1)").font(mono(13)).foregroundStyle(coral).frame(width: 78)
                key("REST", active: !step.gate, tint: coral) { studio.editOrbitStep { $0.gate.toggle() } }
                shift(-1)
                shift(1)
                key("ACCENT", active: step.accent, tint: amber) { studio.editOrbitStep { $0.accent.toggle() } }
                key("TIE", active: step.slide, tint: aqua) { studio.editOrbitStep { $0.slide.toggle() } }
                Divider().frame(height: 24)
                ForEach(0..<4) { i in
                    key("\(i*16+1)–\(i*16+16)", active: page == i, tint: coral) {
                        following = false
                        studio.orbitEditor.step = i*16
                    }.disabled(i*16 >= line.length)
                }
                key("FOLLOW", active: following, tint: aqua) {
                    following.toggle()
                    if following && studio.orbitHead >= 0 { studio.orbitEditor.step = studio.orbitHead }
                }
            }
            HStack(spacing: 4) {
                ForEach(0..<16) { i in pad(page*16+i) }
            }
            piano
        }.padding(.horizontal, 26).frame(width: 1050, height: 636)
            .foregroundStyle(cream).background(Color(red: 0.205, green: 0.218, blue: 0.248).gradient)
            .focusable().focused($focused).focusEffectDisabled()
            .onAppear { focused = true }
            .onChange(of: studio.orbitHead) { _, head in
                guard following, head >= 0, head/16 != page else { return }
                studio.orbitEditor.step = head
            }
            .onKeyPress(phases: [.down, .up, .repeat]) { press in
                let k = press.characters.lowercased()
                if press.phase == .up, studio.orbitEditor.held[k] != nil {
                    studio.orbitKey(k, note: nil)
                    return .handled
                }
                guard press.modifiers.intersection([.command, .control, .option]).isEmpty,
                      press.phase != .up else { return .ignored }
                if k == "z" || k == "x" {
                    if press.phase == .down { octave = min(2, max(-2, octave + (k == "z" ? -1 : 1))) }
                } else if let i = keys.firstIndex(where: { String($0) == k }) {
                    if press.phase == .down { studio.orbitKey(k, note: 60 + octave*12 + i) }
                } else { return .ignored }
                return .handled
            }
            .onChange(of: activity) { _, state in if state == .inactive { studio.releaseOrbit() } }
            .onChange(of: focused) { _, on in if !on { studio.releaseOrbit() } }
            .onDisappear { studio.releaseOrbit() }
            .confirmationDialog("Clear Orbit-1 bank " + letters[orbit.bank] + "?", isPresented: $clearing) {
                Button("Clear all 64 steps", role: .destructive) { studio.pasteOrbit(OrbitLine(length: line.length)) }
            }
    }

    private var header: some View {
        HStack(spacing: 14) {
            HStack(spacing: 0) {
                Text("ORBIT")
                Text("-1").foregroundStyle(coral)
            }.font(.system(size: 36, weight: .black).italic())
            Text("MONO SYNTH   /   64 STEPS").font(mono(11)).foregroundStyle(silver)
            Spacer()
            Text("LEVEL").font(mono(11))
            Slider(value: binding(\.volume)).tint(coral).frame(width: 104).accessibilityLabel("Orbit level")
            Text("\(studio.currentBPM) BPM").font(mono(18)).foregroundStyle(coral)
                .padding(12).background(ink, in: RoundedRectangle(cornerRadius: 6))
                .modifier(Adjust(synth: studio, c: .tempo))
            key("MUTE", active: orbit.muted, tint: coral, height: 48) {
                studio.editOrbit { $0.muted.toggle() }
            }.frame(width: 68)
            TransportButton(studio: studio)
        }
    }

    private var banks: some View {
        HStack(spacing: 6) {
            ForEach(0..<8) { b in
                let filled = orbit.banks[b].notes.contains(where: \.gate)
                let mark = studio.playingOrbit == b ? " ▶" : filled ? " •" : ""
                key(letters[b]+mark, active: b == orbit.bank, tint: coral) { studio.editOrbit { $0.bank = b } }
            }
            Text("LENGTH").font(mono(11)).padding(.leading, 8)
            key("−") { studio.orbitLength(line.length-1) }.frame(width: 32).disabled(line.length == 1)
            Picker("Length", selection: Binding(get: { line.length }, set: studio.orbitLength)) {
                ForEach(1...64, id: \.self) { n in Text("\(n)").tag(n) }
            }.labelsHidden().frame(width: 59)
            key("+") { studio.orbitLength(line.length+1) }.frame(width: 32).disabled(line.length == 64)
            key("COPY") { studio.orbitEditor.clipboard = line }
            key("PASTE") { if let copy = studio.orbitEditor.clipboard { studio.pasteOrbit(copy) } }
                .disabled(studio.orbitEditor.clipboard == nil)
            key("CLEAR") { clearing = true }
        }
    }

    private func binding(_ field: WritableKeyPath<Orbit, Double>) -> Binding<Double> {
        Binding(get: { orbit[keyPath: field] }, set: { value in
            if value.isFinite { studio.editOrbit { $0[keyPath: field] = value } }
        })
    }

    private func choice(_ title: String, _ options: [String], _ field: WritableKeyPath<Orbit, Int>, base: Int = 0) -> some View {
        Picker(title, selection: Binding(get: { orbit[keyPath: field] }, set: { v in studio.editOrbit { $0[keyPath: field] = v } })) {
            ForEach(options.indices, id: \.self) { i in Text(options[i]).tag(i+base) }
        }.labelsHidden()
    }

    private var performance: some View {
        VStack(spacing: 10) {
            HStack {
                Text("LIVE ARP").foregroundStyle(coral)
                Spacer()
                Text("KEYS  A–K   /   Z X  \(octave)").foregroundStyle(silver)
            }.font(mono(11))
            HStack {
                choice("Arp", ["Off","Up","Down","Up-down","Random"], \.mode)
                choice("Rate", ["1/4","1/8","1/16","1/32"], \.rate).frame(width: 74)
                choice("Octaves", ["1 oct","2 oct","3 oct"], \.octaves, base: 1).frame(width: 78)
            }
            HStack {
                key("HOLD", active: orbit.hold, tint: amber) { studio.editOrbit { $0.hold.toggle() }; focused = true }
                key("KEY TRANSPOSE", active: orbit.keyTranspose, tint: coral) {
                    studio.editOrbit { $0.keyTranspose.toggle() }
                    focused = true
                }.frame(width: 140)
                key("KEYS") { focused = true }
            }
            HStack {
                Text("TRANSPOSE").font(mono(11))
                key("−") { studio.editOrbit { $0.transpose = max(-24, $0.transpose-1) } }
                key(String(format: "%+d st", orbit.transpose), active: orbit.transpose != 0, tint: coral) {
                    studio.editOrbit { $0.transpose = 0 }
                }.frame(width: 78).help("Reset transpose")
                key("+") { studio.editOrbit { $0.transpose = min(24, $0.transpose+1) } }
            }
            Divider()
            HStack {
                Text("GATE").font(mono(11))
                Slider(value: binding(\.gate), in: 0.05...1).tint(coral).accessibilityLabel("Gate")
                Text("\(Int((orbit.gate*100).rounded()))%").font(mono(12)).frame(width: 50)
            }
            HStack {
                Text("TUNE").font(mono(11))
                Slider(value: Binding(get: { orbit.values[1] }, set: { v in
                    if v.isFinite { studio.editOrbit { $0.values[1] = v.rounded() } }
                }), in: -12...12, step: 1).tint(amber).accessibilityLabel("Tune")
                Text(String(format: "%+d st", Int(orbit.values[1]))).font(mono(12)).frame(width: 50)
            }
        }.padding(12).frame(height: 267).background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
    }

    private var sound: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(Orbit.patches.indices, id: \.self) { i in
                    key(Orbit.patches[i], active: orbit.patch == i, tint: coral) {
                        studio.editOrbit { $0.patch = i; $0.values = Orbit.sounds[i] }
                        studio.previewOrbit(Step(gate: true))
                    }
                }
            }
            HStack(spacing: 6) {
                group("MOD", [2], aqua)
                group("VCO", [4,5], amber)
                group("SOURCE", [7,8,9,11], coral)
                group("FILTER", [12,13,14,15,16], aqua)
                group("ENV", [17,18,19,20], amber)
                group("GLIDE", [22], coral)
            }
            HStack(spacing: 5) {
                selector("LFO", 3, ["Triangle","Square","Random","Noise"])
                selector("PULSE WIDTH", 6, ["Manual","LFO","Env"])
                selector("RANGE", 0, ["16′","8′","4′","2′"])
                selector("SUB", 10, ["−1 oct","−2 oct","−2 thin"])
                selector("VCA", 21, ["Env","Gate"])
                selector("GLIDE", 23, ["Off","On","Auto"])
            }
        }.padding(12).frame(height: 267).background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
    }

    private func selector(_ title: String, _ id: Int, _ options: [String]) -> some View {
        VStack(spacing: 2) {
            Text(title).font(mono(10)).foregroundStyle(silver)
            Picker(title, selection: Binding(get: { Int(orbit.values[id]) }, set: { v in
                studio.editOrbit { $0.values[id] = Double(v) }
            })) {
                ForEach(options.indices, id: \.self) { i in Text(options[i]).tag(i) }
            }.labelsHidden().frame(maxWidth: .infinity)
        }
    }

    private func group(_ title: String, _ ids: [Int], _ tint: Color) -> some View {
        VStack(spacing: 5) {
            Text(title).font(mono(10)).foregroundStyle(tint)
            HStack(spacing: 1) {
                ForEach(ids, id: \.self) { i in
                    SynthFader(label: labels[i], name: Orbit.keys[i], tint: tint, value: orbit.values[i]) { value in
                        studio.editOrbit { $0.values[i] = value }
                    }
                }
            }
        }.padding(.vertical, 7).frame(width: CGFloat(ids.count)*34 + 5)
            .background(ink.opacity(0.68), in: RoundedRectangle(cornerRadius: 5))
    }

    private func shift(_ n: Int) -> some View {
        key(n < 0 ? "OCT −" : "OCT +", active: step.octave == n, tint: coral) {
            studio.editOrbitStep { $0.octave = $0.octave == n ? 0 : n }
            studio.previewOrbit(step)
        }
    }

    private func pad(_ i: Int) -> some View {
        let s = line.notes[i]
        return Button {
            if studio.running { following = false }
            studio.orbitEditor.step = i
            studio.previewOrbit(s)
        } label: {
            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    Lamp(on: studio.orbitHead == i, tint: coral)
                    Text(String(format: "%02d", i+1)).font(mono(11))
                }
                Text(s.label).font(mono(16))
                Text((s.octave < 0 ? "▼" : s.octave > 0 ? "▲" : " ") + (s.accent ? " A" : "  ") + (s.slide ? " ↝" : "  ")).font(mono(10))
            }.foregroundStyle(s.gate ? ink : silver)
        }.buttonStyle(Cap(fill: s.gate ? cream : ink, height: 65))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(selected == i ? coral : .clear, lineWidth: 3))
            .disabled(i >= line.length)
            .padding(.leading, i > 0 && i % 4 == 0 ? 6 : 0)
    }

    private var piano: some View {
        HStack(spacing: 5) {
            VStack(alignment: .leading) {
                Text("STEP INPUT").font(mono(13)).foregroundStyle(coral)
                Text("Click to write").font(mono(11)).foregroundStyle(silver)
            }.frame(width: 113)
            ForEach(0..<13) { i in
                let dark = [1,3,6,8,10].contains(i)
                let lit = step.gate && step.note == i
                Button {
                    focused = true
                    if studio.running { following = false }
                    studio.editOrbitStep { $0.note = i; $0.gate = true }
                    studio.previewOrbit(step)
                    studio.orbitEditor.step = (selected+1) % line.length
                } label: {
                    VStack(spacing: 6) {
                        Text(pitches[i]).font(mono(16))
                        Text(String(keys[i]).uppercased()).font(mono(10))
                    }.foregroundStyle(dark && !lit ? cream : ink)
                }.buttonStyle(Cap(fill: lit ? coral : dark ? ink : cream, height: 64))
            }
        }
    }
}
