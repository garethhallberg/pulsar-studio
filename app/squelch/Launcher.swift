import SwiftUI

let lime = Color(red: 0.73, green: 0.97, blue: 0.29)
let chassis = Color(red: 0.13, green: 0.14, blue: 0.15)

struct TransportButton: View {
    let studio: Studio
    var body: some View {
        if let error = studio.error {
            key("Retry audio", active: true, tint: coral, height: 48) { studio.retry() }
                .frame(width: 124).help(error)
        } else {
            Button { studio.transport() } label: {
                Label(studio.running ? "STOP" : "START", systemImage: studio.running ? "stop.fill" : "play.fill")
                    .font(.system(size: 16, weight: .heavy)).foregroundStyle(ink)
            }
            .buttonStyle(Cap(fill: studio.running ? coral : amber, height: 48))
            .frame(width: 124)
        }
    }
}

struct Launcher: View {
    @Environment(Studio.self) private var studio
    @Environment(\.openWindow) private var open
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PULSAR").font(.system(size: 30, weight: .black).italic())
                    Text("NATIVE STUDIO").font(mono(11)).tracking(2).foregroundStyle(silver)
                }
                Spacer()
                TransportButton(studio: studio)
            }
            HStack(spacing: 4) {
                ForEach(0..<16) { i in
                    Capsule().fill(studio.globalStep % 16 == i ? amber : .white.opacity(i % 4 == 0 ? 0.42 : 0.12))
                        .frame(height: 6)
                }
            }
            HStack {
                Dial(synth: studio, c: .tempo)
                Dial(synth: studio, c: .swing)
                LevelDial(title: "Master", value: studio.master, initial: 0.75, update: studio.setMaster)
            }
            instrument(.drums, lime, "⌘1", studio.kit.bank, studio.playingDrums, studio.drumMuted, studio.muteDrums)
            instrument(.bass, amber, "⌘3", studio.bank, studio.sounding, studio.muted, studio.mute)
            instrument(.modular, aqua, "⌘6", 0, 0, studio.rack.muted, studio.muteRack)
            HStack {
                Lamp(on: studio.error == nil, tint: lime)
                Text(studio.error ?? "CORE AUDIO   \(studio.sampleRate) Hz")
                Spacer()
                Text("SPACE  •  PLAY / STOP")
            }.font(mono(10)).foregroundStyle(silver)
        }.padding(24).frame(width: 410)
            .background(chassis.gradient).foregroundStyle(cream)
    }

    private func instrument(_ desk: Desk, _ tint: Color, _ shortcut: String, _ bank: Int,
                            _ playing: Int, _ muted: Bool, _ mute: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            Button { open(id: desk.rawValue) } label: {
                HStack {
                    Text(desk.title.uppercased()).font(.system(size: 16, weight: .heavy).italic())
                    Spacer()
                    Text(desk == .modular ? "\(studio.rack.wires.count) LEADS" : playing >= 0 && playing < 8 && bank != playing
                         ? letters[playing] + " → " + letters[bank] : letters[bank]).font(mono(13))
                    Text(shortcut).font(mono(12)).padding(.leading, 6)
                }.foregroundStyle(ink).padding(.horizontal, 13)
            }.buttonStyle(Cap(fill: tint, height: 47))
            key("MUTE", active: muted, tint: coral, height: 47, action: mute)
                .frame(width: 72).accessibilityLabel("Mute " + desk.title)
        }
    }
}
