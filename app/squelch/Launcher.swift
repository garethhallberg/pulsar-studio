import SwiftUI

let vectorTint = Color(red: 0.37, green: 0.78, blue: 1)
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
        VStack(spacing: 9) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PULSAR").font(.system(size: 30, weight: .black).italic())
                    Text("NATIVE STUDIO").font(mono(11)).tracking(2).foregroundStyle(silver)
                }
                Spacer()
                key("MIX  ⌘7") { open(id: Desk.mixer.rawValue) }.frame(width: 76)
                TransportButton(studio: studio)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text((studio.files.dirty ? "● " : "") + (studio.files.document?.name ?? "Local session"))
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button(studio.audioExport.busy ? "Exporting…" : "WAV…") { open(id: "export") }
                        .help("Export Audio (⇧⌘E)")
                    Button("Open…") { Task { await studio.openSong() } }.disabled(studio.files.saving)
                    Button(studio.files.saving ? "Saving…" : "Save") { Task { await studio.saveSong() } }
                    .disabled(studio.files.saving)
                }
                if let problem = studio.files.recoveryError { Text(problem).foregroundStyle(coral) }
            }.font(mono(11))
            HStack {
                PlaybackModes()
                key("ORDER  ⌘8") { open(id: Desk.song.rawValue) }.frame(width: 94)
            }
            SongReadout()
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
            instrument(.drums, lime, "⌘1", studio.kit.bank, studio.playingDrums, studio.drumMuted) { studio.muteDrums() }
            instrument(.vector, vectorTint, "⌘2", studio.vectorKit.bank, studio.playingVector, studio.vectorMuted) {
                studio.muteDrums(machine: .vector)
            }
            instrument(.bass, amber, "⌘3", studio.bank, studio.sounding, studio.muted, studio.mute)
            instrument(.nova, rose, "⌘4", studio.nova.bank, studio.playingNova, studio.nova.muted) {
                studio.editNova { $0.muted.toggle() }
            }
            instrument(.orbit, coral, "⌘5", studio.orbit.bank, studio.playingOrbit, studio.orbit.muted) {
                studio.editOrbit { $0.muted.toggle() }
            }
            instrument(.modular, aqua, "⌘6", Int(studio.rack.bank ?? 0), studio.playingRack, studio.rack.bothMuted, studio.muteRack)
            HStack {
                Lamp(on: studio.error == nil, tint: lime)
                Text(studio.error ?? "CORE AUDIO   \(studio.sampleRate) Hz")
                Spacer()
                Text("SPACE  •  PLAY / STOP")
            }.font(mono(10)).foregroundStyle(silver)
        }.padding(20).frame(width: 410)
            .background(chassis.gradient).foregroundStyle(cream)
    }

    private func instrument(_ desk: Desk, _ tint: Color, _ shortcut: String, _ bank: Int,
                            _ playing: Int, _ muted: Bool, _ mute: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            Button { open(id: desk.rawValue) } label: {
                HStack {
                    Text(desk.title.uppercased()).font(.system(size: 16, weight: .heavy).italic())
                    Spacer()
                    Text(studio.hasPart ? (letters.indices.contains(playing) ? letters[playing] : "—") : desk == .modular ? "\(studio.rack.wires.count) LEADS" : playing >= 0 && playing < 8 && bank != playing
                         ? letters[playing] + " → " + letters[bank] : letters[bank]).font(mono(13))
                    Text(shortcut).font(mono(12)).padding(.leading, 6)
                }.foregroundStyle(ink).padding(.horizontal, 13)
            }.buttonStyle(Cap(fill: tint, height: 42))
            key("MUTE", active: muted, tint: coral, height: 42, action: mute)
                .frame(width: 72).accessibilityLabel("Mute " + desk.title)
        }
    }
}
