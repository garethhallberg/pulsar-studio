import SwiftUI

struct DrumPanel: View {
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var clearing = false
    private var kit: Kit { studio.kit }
    private var line: Rhythm { kit.current }

    var body: some View {
        VStack(spacing: 18) {
            header
            banks
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Text("VOICE").tracking(2).frame(width: 116, alignment: .leading)
                        cells { i in
                            Text(String(format: "%02d", i + 1)).foregroundStyle(i == studio.drumHead ? lime : silver)
                        }
                    }.font(mono(11)).foregroundStyle(silver)
                    ForEach(voices.indices, id: \.self) { r in
                        HStack(spacing: 0) {
                            Button {
                                selected = r
                                studio.hit(r)
                            } label: {
                                HStack(spacing: 7) {
                                    Lamp(on: studio.drumHead >= 0 && line.on(r, studio.drumHead), tint: lime)
                                    Text(voiceIDs[r]).font(mono(11)).foregroundStyle(r == selected ? lime : silver)
                                    Text(voices[r]).font(.system(size: 11, weight: .semibold))
                                }.frame(width: 116, height: 23, alignment: .leading).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel(voices[r])
                                .accessibilityAddTraits(r == selected ? .isSelected : [])
                            cells { i in cell(r, i) }
                        }
                    }
                }
                inspector.frame(width: 184)
            }
            HStack(spacing: 14) {
                Text(voiceIDs[selected]).font(.system(size: 22, weight: .black).italic()).foregroundStyle(lime)
                Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
                Text("STEP INPUT").tracking(2).font(mono(11)).foregroundStyle(silver)
            }
            HStack(spacing: 0) {
                cells { i in
                    let on = line.on(selected, i)
                    Button { studio.toggle(selected, i) } label: {
                        VStack(spacing: 8) {
                            Lamp(on: studio.drumHead == i, tint: coral)
                            Text(String(format: "%02d", i+1)).font(mono(15)).foregroundStyle(ink)
                        }
                    }.buttonStyle(Cap(fill: on ? lime : (i/4 % 2 == 0 ? cream : silver), height: 55))
                        .disabled(i >= line.length)
                        .accessibilityLabel("\(voices[selected]) step \(i+1)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .foregroundStyle(cream).padding(.horizontal, 30).frame(width: 1050, height: 636)
        .background(chassis.gradient)
        .confirmationDialog("Clear Pulsar-16 bank " + letters[kit.bank] + "?", isPresented: $clearing) {
            Button("Clear pattern", role: .destructive) { studio.replaceDrums(Rhythm()) }
        }
    }

    private var header: some View {
        HStack(spacing: 15) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text("PULSAR")
                    Text("-16").foregroundStyle(lime)
                }.font(.system(size: 36, weight: .black).italic())
                Text("ANALOGUE RHYTHM UNIT").font(mono(11)).tracking(2).foregroundStyle(silver)
            }
            Spacer()
            Text("LENGTH").font(mono(11)).foregroundStyle(silver)
            key("−") { studio.drumLength(line.length - 1) }.frame(width: 32).disabled(line.length == 1)
            Text(String(format: "%02d", line.length)).font(mono(20)).foregroundStyle(lime)
            key("+") { studio.drumLength(line.length + 1) }.frame(width: 32).disabled(line.length == 16)
            Text("\(Int(studio.value(.tempo))) BPM").font(mono(20)).foregroundStyle(lime)
                .padding(12).background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
                .modifier(Adjust(synth: studio, c: .tempo))
            key("MUTE", active: studio.drumMuted, tint: coral, height: 48) { studio.muteDrums() }.frame(width: 68)
            TransportButton(studio: studio)
        }
    }
    private var banks: some View {
        HStack(spacing: 7) {
            ForEach(0..<8) { b in
                let filled = kit.banks[b].rows.contains { $0 != 0 }
                let text = letters[b] + (studio.playingDrums == b ? " ▶" : filled ? " •" : "")
                key(text, active: kit.bank == b, tint: lime) { studio.chooseDrums(b) }
                    .accessibilityLabel("Bank " + letters[b])
            }
            Spacer().frame(width: 12)
            key("COPY") { studio.drumClipboard = line }
            key("PASTE") { if let p = studio.drumClipboard { studio.replaceDrums(p) } }
                .disabled(studio.drumClipboard == nil)
            key("CLEAR") { clearing = true }
        }
    }
    private var inspector: some View {
        VStack(spacing: 12) {
            Text(voices[selected].uppercased()).font(mono(12)).tracking(1.4).foregroundStyle(lime)
            voiceDial("Level", \.level)
            if selected != 11 {
                voiceDial("Tune", \.tune)
                voiceDial(selected == 1 ? "Snappy" : "Decay", \.decay)
            } else {
                Text("Accented steps emphasise every active voice.").font(.caption).foregroundStyle(silver)
            }
            Divider()
            Text("KIT LEVEL").font(mono(11)).foregroundStyle(silver)
            Slider(value: Binding(get: { kit.level }, set: studio.drumLevel))
                .tint(lime).accessibilityLabel("Kit level")
        }.padding(16).frame(height: 355)
            .background(.black.opacity(0.27), in: RoundedRectangle(cornerRadius: 9))
    }
    private func voiceDial(_ name: String, _ field: WritableKeyPath<Voice, Double>) -> some View {
        let v = kit.settings[selected][keyPath: field]
        return VStack(spacing: 3) {
            HStack {
                Text(name)
                Spacer()
                Text(field == \.tune ? String(format: "%+d st", Int(((v*2-1)*7).rounded())) : "\(Int((v*100).rounded()))%")
                    .font(mono(12)).foregroundStyle(lime)
            }
            Slider(value: Binding(get: { kit.settings[selected][keyPath: field] },
                                  set: { studio.voice(selected, field, $0) }))
                .tint(lime).accessibilityLabel(voices[selected] + " " + name)
        }
    }

    @ViewBuilder private func cells<V: View>(@ViewBuilder content: @escaping (Int) -> V) -> some View {
        ForEach(0..<16) { i in
            content(i).frame(maxWidth: .infinity).padding(.horizontal, 2)
                .padding(.leading, i > 0 && i % 4 == 0 ? 7 : 0)
        }
    }

    private func cell(_ row: Int, _ i: Int) -> some View {
        let on = line.on(row, i)
        let background = row == selected ? Color(white: 0.34) : Color(white: 0.105)
        return Button { studio.toggle(row, i) } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(on ? (row == 11 ? amber : lime) : background)
                .frame(height: 23)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(
                    studio.drumHead == i ? coral : .white.opacity(0.13),
                    lineWidth: studio.drumHead == i ? 2 : 1))
        }.buttonStyle(.plain).disabled(i >= line.length).opacity(i >= line.length ? 0.25 : 1)
            .accessibilityLabel("\(voices[row]) step \(i+1)").accessibilityAddTraits(on ? .isSelected : [])
    }
}
