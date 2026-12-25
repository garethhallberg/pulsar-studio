import Foundation

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String, file: StaticString = #fileID, line: UInt = #line) {
        description = "\(file):\(line) — \(message)"
    }
}

func requireCheck(_ passed: Bool, _ message: String = #function,
                  file: StaticString = #fileID, line: UInt = #line) throws {
    if !passed { throw CheckFailure(message, file: file, line: line) }
}

// Suites share the process-wide offline Rust host. Run them in sequence and
// let each suite's defer close the host even when an expectation fails.
@MainActor func runChecks() async -> Int32 {
    let args = CommandLine.arguments
    func argument(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), args.indices.contains(i + 1),
              !args[i + 1].hasPrefix("--") else { return nil }
        return args[i + 1]
    }
    let selection = argument("--check") ?? "all"
    let directory = URL(fileURLWithPath: argument("--songs") ?? "songs")
    typealias Suite = (name: String, run: @MainActor () async throws -> Void)
    var suites: [Suite] = [
        ("save", { try await checkBackgroundSave() }),
        ("export", { try await checkExport(directory) }),
        ("takes", { try await checkTakes() }),
        ("rack-layout", { try checkRackLayout() }),
        ("session", { try await checkSession() }),
        ("windows", { try checkWindows() }),
        ("clock", { try checkClock(rate: 44100); try checkClock(rate: 48000) }),
        ("modular", { try checkRack(); try checkFirstLeads() }),
        ("arrangement", { try checkArrangement() }),
        ("vector", { try checkVector() }),
        ("nova", { try checkNova() }),
        ("orbit", { try checkOrbit() }),
        ("mixer", { try checkMixer() }),
        ("squelch", { try checkSquelch() }),
        ("songs", { try await checkSongs(directory) }),
        ("glass-harbour", { try checkGlassHarbour(directory.appendingPathComponent("Glass Harbour.pulsar.json")) })
    ]
    // Large files and real audio devices are opt-in, even for --check all.
    if selection == "large-save" || selection == "live-save" {
        suites.append((selection, { try await checkLargeSave(live: selection == "live-save") }))
    }
    if let path = argument("--vector-song") {
        suites.append(("vector-song", { try checkVectorSong(URL(fileURLWithPath: path)) }))
    }
    if let path = argument("--snapshot") {
        suites.append(("snapshots", { try checkSnapshots(URL(fileURLWithPath: path)) }))
    }
    let selected = suites.filter { selection == "all" || selection == $0.name }
    guard !selected.isEmpty else {
        print("Choose --check all, large-save, live-save or one of", suites.map(\.name).joined(separator: ", "))
        return 2
    }
    var failed = 0
    for suite in selected {
        do {
            try await suite.run()
            print("PASS", suite.name)
        } catch {
            print("FAIL", suite.name, error)
            failed += 1
        }
    }
    print("\(selected.count - failed) passed, \(failed) failed")
    return failed == 0 ? 0 : 1
}

@MainActor private func checkWindows() throws {
    let main = CGRect(x: 0, y: 0, width: 1728, height: 1080)
    let external = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    let panel = CGRect(x: -1500, y: 120, width: Desk.panelWidth, height: Desk.nova.panelHeight)
    try requireCheck(WindowFrame.titleIsVisible(panel, on: [main, external]))
    try requireCheck(!WindowFrame.titleIsVisible(panel, on: [main]), "Restore an off-screen panel to the main display")
    try requireCheck(Desk.panelWidth == 1050)
    try requireCheck(Desk.bass.panelHeight == 620)
    for desk in [Desk.drums, .vector, .nova, .orbit] {
        try requireCheck(desk.panelHeight == 636, desk.title)
    }
    try requireCheck(Desk.mixer.panelHeight == 680)
}
