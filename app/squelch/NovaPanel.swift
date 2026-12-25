import SwiftUI

let rose = Color(red: 1, green: 0.48, blue: 0.71)

struct NovaPanel: View {
    @Environment(Studio.self) private var studio
    @Environment(\.controlActiveState) private var activity
    @FocusState private var focused: Bool
    @State private var octave = 0
    @State private var clearing = false
    private var nova: Nova { studio.nova }
    private var line: ChordLine { nova.current }
    private let labels = ["Rate","Dly","LFO","PWM","","","Sub","Nse","HP","Cut","Res","Env","LFO","Key","","Lvl","A","D","S","R"]
    private let keys = Array("awsedftgyhujk")

    var body: some View {
        VStack(spacing: 15) {
            header
            banks
            HStack(alignment: .top, spacing: 18) {
                composer.frame(width: 324)
                sound
            }.frame(height: 282)
            steps
            keyboard
        }.padding(.horizontal, 26).frame(width: 1050, height: 636)
            .foregroundStyle(cream)
            .background(Color(red: 0.29, green: 0.14, blue: 0.235).gradient)
            .focusable().focused($focused).focusEffectDisabled()
            .onAppear { focused = true }
            .onKeyPress(phases: [.down, .up, .repeat]) { press in
                let k = press.characters.lowercased()
                if press.phase == .repeat && (studio.novaEditor.held[k] != nil || k == "z" || k == "x") {
                    return .handled
                }
                if press.phase == .up, studio.novaEditor.held[k] != nil {
                    studio.novaKey(k, note: nil)
                    return .handled
                }
                guard press.modifiers.intersection([.command, .control, .option]).isEmpty,
                      press.phase == .down else { return .ignored }
                if k == "z" || k == "x" {
                    octave = min(2, max(-2, octave + (k == "z" ? -1 : 1)))
                } else if let i = keys.firstIndex(where: { String($0) == k }) {
                    studio.novaKey(k, note: 60 + octave*12 + i)
                } else { return .ignored }
                return .handled
            }
            .onChange(of: activity) { _, state in if state == .inactive { studio.releaseNova() } }
            .onChange(of: focused) { _, on in if !on { studio.releaseNova() } }
            .onDisappear { studio.releaseNova() }
            .confirmationDialog("Clear Nova-6 bank " + letters[nova.bank] + "?", isPresented: $clearing) {
                Button("Clear pattern", role: .destructive) { studio.pasteNova(ChordLine(length: line.length)) }
            }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("NOVA").font(.system(size: 36, weight: .black).italic()) +
                Text("-6").font(.system(size: 36, weight: .black).italic()).foregroundColor(rose)
            Text("POLYPHONIC  /  6 VOICES").font(mono(11)).foregroundStyle(silver)
            Spacer()
            Text("LEVEL").font(mono(11))
            Slider(value: binding(\.volume)).tint(rose).frame(width: 90).accessibilityLabel("Nova level")
            Text("\(studio.currentBPM) BPM").font(mono(18)).foregroundStyle(rose)
                .padding(12).background(ink, in: RoundedRectangle(cornerRadius: 6))
                .modifier(Adjust(synth: studio, c: .tempo))
            key("MUTE", active: nova.muted, tint: coral, height: 48) {
                studio.editNova { $0.muted.toggle() }
            }.frame(width: 70)
            TransportButton(studio: studio)
        }
    }

    private func binding(_ field: WritableKeyPath<Nova, Double>) -> Binding<Double> {
        Binding(get: { nova[keyPath: field] }, set: { v in
            if v.isFinite { studio.editNova { $0[keyPath: field] = v } }
        })
    }

    private var banks: some View {
        HStack(spacing: 6) {
            ForEach(0..<8) { b in
                let mark = studio.playingNova == b ? " ▶" : nova.banks[b].steps.contains { $0 >= 0 } ? " •" : ""
                key(letters[b] + mark, active: b == nova.bank, tint: rose) { studio.editNova { $0.bank = b } }
            }
            Text("LENGTH").font(mono(11)).padding(.leading, 8)
            key("−") { length(-1) }.frame(width: 32).disabled(line.length == 1)
            Text(String(format: "%02d", line.length)).font(mono(16))
            key("+") { length(1) }.frame(width: 32).disabled(line.length == 16)
            key("COPY") { studio.novaEditor.clipboard = line }
            key("PASTE") { if let copy = studio.novaEditor.clipboard { studio.pasteNova(copy) } }
                .disabled(studio.novaEditor.clipboard == nil)
            key("CLEAR") { clearing = true }
        }
    }

    private func length(_ delta: Int) {
        let b = nova.bank
        studio.editNova { $0.banks[b].length = min(16, max(1, $0.banks[b].length + delta)) }
    }

    private var composer: some View {
        VStack(spacing: 10) {
            HStack {
                Text("CHORD SET").font(mono(11)).foregroundStyle(rose)
                Picker("Chord set", selection: Binding(get: { nova.set }, set: { i in
                    studio.editNova { $0.set = i }
                })) {
                    ForEach(Nova.sets.indices, id: \.self) { i in Text(Nova.sets[i]).tag(i) }
                }.labelsHidden()
            }
            ForEach(0..<2) { row in
                HStack(spacing: 5) {
                    ForEach(0..<4) { col in
                        let i = row*4 + col
                        key(nova.pads[i].0, active: line.steps[studio.novaEditor.step] == i, tint: rose, height: 42) {
                            studio.enterChord(i)
                        }
                    }
                }
            }
            HStack {
                Text("STEP \(studio.novaEditor.step+1)").font(mono(12)).foregroundStyle(rose)
                key("REST") { studio.enterChord(-1) }
                key("HOLD") { studio.enterChord(-2) }
            }
            Divider()
            HStack {
                key(nova.arp ? "ARP" : "CHORDS", active: nova.arp, tint: rose) { studio.editNova { $0.arp.toggle() } }
                Picker("Direction", selection: Binding(get: { nova.direction }, set: { i in
                    studio.editNova { $0.direction = i }
                })) {
                    ForEach(Nova.directions.indices, id: \.self) { i in Text(Nova.directions[i].uppercased()).tag(i) }
                }.labelsHidden().frame(width: 145).disabled(!nova.arp)
            }
            HStack {
                Text("GATE").font(mono(11))
                Slider(value: binding(\.gate), in: 0.05...1).tint(rose).accessibilityLabel("Gate")
                Text("\(Int((nova.gate*100).rounded()))%").font(mono(12)).frame(width: 44)
            }
        }.padding(12).background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
    }

    private var sound: some View {
        VStack(spacing: 12) {
            HStack(spacing: 5) {
                ForEach(Nova.patches.indices, id: \.self) { i in
                    key(Nova.patches[i], active: nova.patch == i, tint: rose) {
                        studio.editNova { $0.patch = i; $0.values = Nova.sounds[i] }
                        studio.previewChord(0)
                    }
                }
            }
            HStack(spacing: 6) {
                group("LFO", [0,1], aqua)
                group("OSC", [2,3,6,7], amber)
                group("FILTER", [8,9,10,11,12,13], rose)
                group("AMP", [15], lime)
                group("ENV", [16,17,18,19], amber)
            }
            HStack(spacing: 6) {
                key("SAW", active: nova.values[4] == 1, tint: amber) { wave(4) }
                key("PULSE", active: nova.values[5] == 1, tint: amber) { wave(5) }
                key(nova.values[14] == 1 ? "VCA GATE" : "VCA ENV", tint: lime) {
                    studio.editNova { $0.values[14] = 1 - $0.values[14] }
                }
                Text("CHORUS").font(mono(11)).padding(.leading, 6)
                ForEach(0..<4) { i in
                    key(["OFF","I","II","I+II"][i], active: Int(nova.values[20]) == i, tint: aqua) {
                        studio.editNova { $0.values[20] = Double(i) }
                    }
                }
            }
        }.padding(12).background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
    }

    private func wave(_ i: Int) {
        studio.editNova {
            $0.values[i] = 1 - $0.values[i]
            if $0.values[4] == 0 && $0.values[5] == 0 { $0.values[4] = 1 }
        }
    }

    private func group(_ title: String, _ ids: [Int], _ tint: Color) -> some View {
        VStack(spacing: 5) {
            Text(title).font(mono(10)).foregroundStyle(tint)
            HStack(spacing: 1) {
                ForEach(ids, id: \.self) { i in
                    SynthFader(label: labels[i], name: Nova.keys[i], tint: tint, value: nova.values[i]) { next in
                        studio.editNova { $0.values[i] = next }
                    }
                }
            }
        }.padding(.vertical, 7).frame(width: CGFloat(ids.count)*34 + 5)
            .background(ink.opacity(0.65), in: RoundedRectangle(cornerRadius: 5))
    }

    private var steps: some View {
        HStack(spacing: 4) {
            ForEach(0..<16) { i in
                let c = line.steps[i]
                let text = c >= 0 ? nova.pads[c].0 : c == -2 ? "—" : "·"
                let playing = studio.playingNova == nova.bank && studio.globalStep % line.length == i
                Button {
                    studio.novaEditor.step = i
                    studio.previewChord(c)
                } label: {
                    VStack(spacing: 4) {
                        Lamp(on: playing, tint: amber)
                        Text(text).font(mono(11))
                        Text(String(format: "%02d", i+1)).font(mono(10))
                    }.foregroundStyle(c == -1 ? silver : ink)
                }.buttonStyle(Cap(fill: c == -1 ? ink : c == -2 ? silver : rose, height: 62))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(studio.novaEditor.step == i ? cream : .clear, lineWidth: 2))
                    .disabled(i >= line.length)
                    .accessibilityLabel("Step \(i+1) " + (c == -1 ? "Rest" : c == -2 ? "Hold" : text))
                    .padding(.leading, i > 0 && i % 4 == 0 ? 5 : 0)
            }
        }
    }

    private var keyboard: some View {
        HStack(spacing: 5) {
            VStack {
                Text("OCT \(octave)").font(mono(12))
                HStack {
                    key("Z −") { octave = max(-2, octave-1) }
                    key("X +") { octave = min(2, octave+1) }
                }
            }.frame(width: 119).padding(.trailing, 8)
            ForEach(0..<13) { i in
                let k = String(keys[i])
                let dark = [1,3,6,8,10].contains(i)
                let lit = studio.novaEditor.held[k] != nil || studio.novaEditor.held["mouse"+k] != nil
                VStack {
                    Text(pitches[i]).font(mono(14))
                    Text(k.uppercased()).font(mono(11))
                }.frame(maxWidth: .infinity).frame(height: 72)
                    .foregroundStyle(dark && !lit ? cream : ink)
                    .background((lit ? rose : dark ? ink : cream).gradient, in: RoundedRectangle(cornerRadius: 5))
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                        focused = true
                        studio.novaKey("mouse"+k, note: 60 + octave*12 + i)
                    }.onEnded { _ in studio.novaKey("mouse"+k, note: nil) })
            }
        }
    }
}

struct SynthFader: View {
    let label: String
    let name: String
    let tint: Color
    let value: Double
    let update: (Double) -> Void
    var body: some View {
        VStack(spacing: 5) {
            Text(label).font(mono(10)).foregroundStyle(cream)
            ZStack(alignment: .bottom) {
                Capsule().fill(.black).frame(width: 5)
                Capsule().fill(tint.opacity(0.7)).frame(width: 5, height: 100*value)
                RoundedRectangle(cornerRadius: 2).fill(tint.gradient).frame(width: 23, height: 10)
                    .overlay(Rectangle().fill(ink).frame(height: 1)).offset(y: -90*value)
            }.frame(width: 31, height: 100).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    let next = min(1, max(0, (95-g.location.y)/90))
                    if next.isFinite { update(next) }
                })
            Text("\(Int((value*100).rounded()))").font(mono(10)).foregroundStyle(tint)
        }.accessibilityElement(children: .ignore).accessibilityLabel(name)
            .accessibilityValue("\(Int((value*100).rounded())) percent")
            .accessibilityAdjustableAction { direction in
                update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01))))
            }
    }
}
