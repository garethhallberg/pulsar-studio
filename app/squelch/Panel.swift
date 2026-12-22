import SwiftUI

struct Panel: View {
    @ObservedObject var synth: Instrument
    @State private var clearing = false
    var body: some View {
        VStack(spacing: 20) {
            header
            section("Voice") {
                HStack(spacing: 0) {
                    ForEach(Array(Control.allCases.dropFirst(2)), id: \.rawValue) { c in
                        Dial(synth: synth, c: c)
                    }
                }
            }
            HStack(alignment: .top, spacing: 26) {
                section("Pitch  /  Step " + String(format: "%02d", synth.selected + 1)) {
                    Piano(synth: synth)
                }.frame(width: 476)
                section("Articulation") { editor }
            }
            section("Pattern") {
                VStack(spacing: 15) {
                    banks
                    steps
                }
            }
        }
        .foregroundStyle(cream).padding(.horizontal, 34).padding(.vertical, 26)
        .frame(width: 1050)
        .background(LinearGradient(colors: [Color(red: 0.14, green: 0.33, blue: 0.32),
                                            Color(red: 0.06, green: 0.20, blue: 0.20)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay {
            ForEach(0..<4) { i in
                Circle().fill(ink.gradient).frame(width: 10, height: 10)
                    .overlay(Capsule().fill(.black).frame(width: 7, height: 2).rotationEffect(.degrees(35)))
                    .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity,
                        alignment: [Alignment.topLeading, .topTrailing, .bottomLeading, .bottomTrailing][i])
            }.allowsHitTesting(false)
        }
        .preferredColorScheme(.dark)
        .confirmationDialog("Clear bank " + letters[synth.bank] + "?", isPresented: $clearing) {
            Button("Clear pattern", role: .destructive) { synth.replace(Pattern()) }
        }
    }

    private func section<Content: View>(_ name: String, @ViewBuilder contents: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(name.uppercased()).font(mono(11)).tracking(2).foregroundStyle(silver)
                Rectangle().fill(silver.opacity(0.35)).frame(height: 1)
            }
            contents()
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text("SQUELCH")
                    Text("-03").foregroundStyle(amber)
                }.font(.system(size: 36, weight: .black).italic())
                Text("PULSAR   /   BASS SYNTHESIS").tracking(2).font(mono(11)).foregroundStyle(silver)
            }
            Spacer()
            HStack(spacing: 5) {
                key("SAW", active: !synth.patch.square) { synth.wave(false) }
                key("SQUARE", active: synth.patch.square) { synth.wave(true) }
            }.frame(width: 150)
            HStack(spacing: 16) {
                readout(.tempo, "BPM")
                Rectangle().fill(silver.opacity(0.25)).frame(width: 1, height: 35)
                readout(.swing, "SWING")
            }
            .padding(.horizontal, 16).padding(.vertical, 7)
            .background(ink, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.black.opacity(0.75), lineWidth: 2))
            key("MUTE", active: synth.muted, tint: coral, height: 48) { synth.mute() }.frame(width: 65)
            if let error = synth.error {
                key("Retry audio", active: true, tint: coral, height: 48) { synth.retry() }
                    .frame(width: 124).help(error)
            } else {
                Button { synth.transport() } label: {
                    Label(synth.running ? "STOP" : "START", systemImage: synth.running ? "stop.fill" : "play.fill")
                        .font(.system(size: 16, weight: .heavy)).foregroundStyle(ink)
                }
                .buttonStyle(Cap(fill: synth.running ? coral : amber, height: 48))
                .frame(width: 124).keyboardShortcut(.space, modifiers: [])
            }
        }
    }
    private func readout(_ c: Control, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(c.display(synth.value(c))).font(mono(25)).foregroundStyle(amber)
            Text(label).font(mono(10)).tracking(1).foregroundStyle(silver)
        }.frame(width: 60).modifier(Adjust(synth: synth, c: c))
    }

    private var editor: some View {
        let s = synth.note
        return VStack(spacing: 14) {
            HStack(spacing: 7) {
                key("◀︎") { synth.select(synth.selected - 1) }.accessibilityLabel("Previous step").keyboardShortcut(.leftArrow, modifiers: [])
                key("▶︎") { synth.select(synth.selected + 1) }.accessibilityLabel("Next step").keyboardShortcut(.rightArrow, modifiers: [])
                key("REST", active: !s.gate) { synth.edit { $0.gate.toggle() } }
                key("OCT −", active: s.octave < 0) { octave(-1) }
                key("OCT +", active: s.octave > 0) { octave(1) }
            }
            HStack(spacing: 7) {
                key("ACCENT", active: s.accent, height: 46) { synth.edit { $0.accent.toggle() } }
                key("SLIDE", active: s.slide, tint: coral, height: 46) { synth.edit { $0.slide.toggle() } }
                HStack(spacing: 6) {
                    Text("LENGTH").font(mono(10)).foregroundStyle(silver)
                    key("−") { synth.length(synth.pattern.length - 1) }.frame(width: 31)
                        .disabled(synth.pattern.length == 1).accessibilityLabel("Shorten pattern")
                    Text(String(format: "%02d", synth.pattern.length)).font(mono(19)).foregroundStyle(amber)
                    key("+") { synth.length(synth.pattern.length + 1) }.frame(width: 31)
                        .disabled(synth.pattern.length == 16).accessibilityLabel("Lengthen pattern")
                }.padding(.leading, 12)
            }
        }.frame(height: 112)
    }
    private func octave(_ amount: Int) {
        synth.edit { $0.octave = $0.octave == amount ? 0 : amount; $0.gate = true }
    }

    private var banks: some View {
        HStack(spacing: 7) {
            ForEach(0..<8) { i in
                Button { synth.choose(i) } label: {
                    HStack(spacing: 6) {
                        Lamp(on: synth.sounding == i || synth.patch.banks[i].notes.contains(where: \.gate),
                             tint: synth.sounding == i ? coral : (i == synth.bank ? ink : amber))
                        Text(letters[i]).foregroundStyle(i == synth.bank ? ink : cream)
                    }
                }.buttonStyle(Cap(fill: i == synth.bank ? amber : ink))
                .accessibilityLabel("Bank " + letters[i])
                .accessibilityAddTraits(i == synth.bank ? .isSelected : [])
            }
            Spacer().frame(width: 10)
            key("COPY") { synth.copy() }.frame(width: 73)
            key("PASTE") { if let line = synth.clipboard { synth.replace(line) } }
                .frame(width: 73).disabled(synth.clipboard == nil)
            key("RANDOMISE") { synth.randomise() }.frame(width: 108)
            key("CLEAR") { clearing = true }.frame(width: 76)
        }
    }

    private var steps: some View {
        HStack(spacing: 13) {
            ForEach(0..<4) { block in
                HStack(spacing: 5) {
                    ForEach(0..<4) { offset in pad(4 * block + offset) }
                }
            }
        }
    }
    private func pad(_ i: Int) -> some View {
        let s = synth.pattern.notes[i]
        let chosen = i == synth.selected
        let colour = chosen ? amber : (s.gate ? cream : silver.opacity(0.33))
        return VStack(spacing: 7) {
            HStack(spacing: 5) {
                Lamp(on: synth.head == i, tint: coral)
                Text(String(format: "%02d", i + 1)).font(mono(12))
            }.foregroundStyle(synth.head == i ? coral : silver)
            Button { synth.select(i) } label: {
                VStack(spacing: 3) {
                    HStack {
                        Text(s.gate && s.octave != 0 ? (s.octave > 0 ? "▲" : "▼") : " ")
                        Spacer()
                        Text(s.gate && s.accent ? "A" : " ")
                    }.font(mono(11)).padding(.horizontal, 7)
                    Text(s.label).font(mono(19))
                    Capsule().fill(s.gate && s.slide ? coral : .clear).frame(height: 4).padding(.horizontal, 6)
                }.foregroundStyle(s.gate || chosen ? ink : silver)
            }
            .buttonStyle(Cap(fill: colour, height: 65))
            .accessibilityLabel("Step \(i+1), " + (s.gate ? s.label : "rest"))
            .accessibilityValue(s.gate ? [s.octave > 0 ? "Octave up" : s.octave < 0 ? "Octave down" : "",
                                          s.accent ? "Accent" : "", s.slide ? "Slide" : ""]
                .filter { !$0.isEmpty }.joined(separator: ", ") : "")
            .accessibilityAddTraits(chosen ? .isSelected : [])
        }.disabled(i >= synth.pattern.length).opacity(i >= synth.pattern.length ? 0.45 : 1)
    }
}
