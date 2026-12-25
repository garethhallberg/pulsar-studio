import Foundation

@MainActor func checkSession() async throws {
    let playback = Playback()
    playback.reset(running: true, offline: true)
    playback.update(Int64(262143) << 45)
    playback.update(2 << 45)
    try requireCheck(playback.globalStep == 262146)
    playback.reset(running: false, offline: true)
    try requireCheck(playback.globalStep == -1 && playback.playingBank(1) == -1)
    playback.reset(running: true, offline: true)
    playback.update(8)
    try requireCheck(playback.globalStep == 0 && playback.playingBank(1) == 15)

    // Exercise the release keys without reading or writing the player's session.
    let suite = "PulsarSessionCheck." + UUID().uuidString
    guard let defaults = UserDefaults(suiteName: suite) else { throw CheckFailure("No test defaults") }
    defer { defaults.removePersistentDomain(forName: suite) }
    var state = SongState()
    state.patch.bank = 4
    state.master = 0.43
    state.muted = true
    state.drumMuted = true
    state.vectorMuted = true
    state.kit.bank = 2
    state.vectorKit.bank = 6
    state.nova.bank = 5
    state.orbit.bank = 3
    state.arrangement = roadside()
    state.rack.columns = 4
    state.mixer.strips[1].pan = 0.25
    state.saveLocal(to: defaults)
    let local = SongState.local(from: defaults)
    try requireCheck(local.patch.bank == 4 && local.master == 0.43 && local.muted)
    try requireCheck(local.kit == state.kit && local.vectorKit == state.vectorKit)
    try requireCheck(local.drumMuted && local.vectorMuted && local.nova.bank == 5 && local.orbit.bank == 3)
    try requireCheck(local.rack.columns == 4 && local.mixer.strips[1].pan == 0.25)
    try requireCheck(local.arrangement.order == state.arrangement.order)

    let studio = Studio(testRate: 48000)
    studio.loadSession(local, document: nil, url: nil)
    let identity = studio.files.sessionID
    studio.novaEditor.step = 5
    studio.orbitEditor.step = 8
    studio.copy()
    let song = SongState()
    studio.loadSession(song, document: SongFile(name: "Test", state: song), url: nil)
    try requireCheck(studio.files.sessionID != identity && !studio.files.dirty)
    try requireCheck(studio.novaEditor.step == 0 && studio.orbitEditor.step == 0)
    try requireCheck(studio.clipboard == local.patch.banks[4] && studio.bank == 0 && !studio.muted)
    await studio.returnToLocal()
    try requireCheck(studio.files.localSession == nil && studio.bank == 4 && studio.muted)
    try requireCheck(studio.master == 0.43 && studio.vectorKit.bank == 6)
    print("Session persistence, document switching and playhead wrap passed.")
}
