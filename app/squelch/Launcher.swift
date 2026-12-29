import SwiftUI

let vectorTint = Color(red: 0.37, green: 0.78, blue: 1)
let rose = Color(red: 1, green: 0.48, blue: 0.71)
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
        VStack(spacing: 7) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PULSAR").font(.system(size: 30, weight: .black).italic())
                    Text("NATIVE STUDIO").font(mono(11)).tracking(2).foregroundStyle(silver)
                }
                Spacer()
                key(studio.deck.recording ? "● REC" : "● RECORD", active: true, tint: coral, height: 48) {
                    if studio.deck.recording { studio.transport() }
                    else if studio.deck.take == nil || confirm("Replace the current take when you record new moves?", "Record") {
                        studio.recordTake()
                    }
                }.frame(width: 84)
                    .disabled((studio.running && !studio.deck.recording) || studio.error != nil)
                    .help("Record from the first beat. Stop to finish the take.")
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
            HStack(spacing: 6) {
                key("PLAY TAKE", active: studio.deck.take?.enabled == true, tint: aqua, height: 28) {
                    studio.toggleTake()
                }.frame(width: 92).disabled(studio.running || studio.deck.take == nil)
                    .help("Replay recorded moves when you press Start")
                key("CLEAR", height: 28) {
                    if confirm("Clear the recorded take?", "Clear") { studio.clearTake() }
                }.frame(width: 60).disabled(studio.running || studio.deck.take == nil)
                Spacer()
                Text(takeStatus).font(mono(11)).foregroundStyle(studio.deck.recording ? coral : silver)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            PlaybackModes()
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
            HStack(spacing: 9) {
                destination(.mixer, Color(red: 0.74, green: 0.60, blue: 1), "⌘7")
                destination(.song, cream, "⌘8")
            }
            HStack {
                Lamp(on: studio.error == nil, tint: lime)
                Text(studio.error ?? "CORE AUDIO   \(studio.sampleRate) Hz")
                Spacer()
                Text("SPACE  •  PLAY / STOP")
            }.font(mono(10)).foregroundStyle(silver)
        }.padding(20).frame(width: 410)
            .background(chassis.gradient).foregroundStyle(cream)
    }

    private var takeStatus: String {
        if studio.deck.recording { return "● Recording · bar " + String(max(0, studio.globalStep) / 16 + 1) }
        if let notice = studio.deck.notice { return notice }
        guard let take = studio.deck.take else { return "No take" }
        return (studio.deck.playing ? "Playing · " : "") + String(take.events.count) + " moves"
    }

    private func confirm(_ question: String, _ action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = question
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func destination(_ desk: Desk, _ colour: Color, _ shortcut: String) -> some View {
        Button { open(id: desk.rawValue) } label: {
            HStack {
                Text(desk.title.uppercased()).font(.system(size: 16, weight: .heavy).italic())
                Spacer()
                Text(shortcut).font(mono(12))
            }.foregroundStyle(ink).padding(.horizontal, 13)
        }.buttonStyle(Cap(fill: colour, height: 38))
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
            }.buttonStyle(Cap(fill: tint, height: 38))
            key("MUTE", active: muted, tint: coral, height: 38, action: mute)
                .frame(width: 72).accessibilityLabel("Mute " + desk.title)
        }
    }
}
