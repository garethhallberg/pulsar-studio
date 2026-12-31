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
        ("passes", { try checkPasses(); try await checkTakeMode() }),
        ("rack-layout", { try checkRackLayout() }),
        ("session", { try await checkSession() }),
        ("windows", { try checkWindows() }),
        ("clock", { try checkClock(rate: 44100); try checkClock(rate: 48000) }),
        ("modular", { try checkRack(); try checkFirstLeads() }),
        ("patches", { try checkPatches() }),
        ("arrangement", { try checkArrangement() }),
        ("vector", { try checkVector() }),
        ("nova", { try checkNova() }),
        ("orbit", { try checkOrbit() }),
        ("mixer", { try checkMixer() }),
        ("pedals", { try checkPedals() }),
        ("meters", { try checkMeters() }),
        ("following", { try checkFollowing() }),
        ("undo", { try await checkUndo() }),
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
    let panel = CGRect(x: -1500, y: 120, width: Desk.panelWidth, height: Desk.nova.canvas.height)
    try requireCheck(WindowFrame.titleIsVisible(panel, on: [main, external]))
    try requireCheck(!WindowFrame.titleIsVisible(panel, on: [main]), "Restore an off-screen panel to the main display")
    try requireCheck(Desk.panelWidth == 1050)
    for desk in [Desk.bass, .drums, .vector] {
        try requireCheck(desk.canvas == CGSize(width: 1280, height: 820), desk.title)
    }
    try requireCheck(Desk.nova.canvas == CGSize(width: 1280, height: 930))
    try requireCheck(Desk.orbit.canvas == CGSize(width: 1280, height: 990))
    try requireCheck(Desk.studio.canvas == CGSize(width: 620, height: 1100))
    try requireCheck(Desk.song.canvas == CGSize(width: 1280, height: 1032))
    try requireCheck(Desk.mixer.canvas == CGSize(width: 1280, height: 890))
    // Notes on the glass line up with their keys, and every key can be clicked.
    for width: CGFloat in [1108, 1192] {
        let columns = StepColumns(width: width)
        try requireCheck(abs(columns.x(15) + columns.cell - width) < 0.01)
        for i in 0..<16 { try requireCheck(columns.step(at: columns.x(i) + columns.cell / 2) == i) }
    }
    // The last step fits on the neon board, and every step key can be clicked.
    try requireCheck(LampColumns.x(15) + LampColumns.cell <= 968)
    for i in 0..<16 { try requireCheck(LampColumns.step(at: LampColumns.x(i) + LampColumns.cell / 2) == i) }
    // A slide toggles each step once, in order, and a fast one skips none.
    var run = StepRun()
    func slide(_ x: CGFloat) -> [Int] { run.reach(x, cell: LampColumns.cell, left: LampColumns.x) }
    try requireCheck(slide(LampColumns.x(2) + 10) == [2])
    try requireCheck(slide(LampColumns.x(2) + 20) == [])
    try requireCheck(slide(LampColumns.x(6) + 10) == [3, 4, 5, 6])
    try requireCheck(slide(LampColumns.x(0) + 10) == [1, 0])
    try requireCheck(slide(2000) == Array(7..<16))
    // Steps drawn edge to edge share no point. The panels leave a gap, where a press does nothing.
    for i in 1..<16 {
        var touching = StepRun()
        try requireCheck(touching.reach(CGFloat(i) * 46.1, cell: 46.1, left: { CGFloat($0) * 46.1 }) == [i])
    }
    var gap = StepRun()
    try requireCheck(gap.reach(LampColumns.x(3) - 2, cell: LampColumns.cell, left: LampColumns.x) == [])
    try requireCheck(VU.travel(peak: 0) == 0 && VU.travel(peak: .nan) == 0 && VU.travel(peak: 9) == 1)
    try requireCheck(abs(VU.travel(peak: VU.reference) - VU.travel(db: 0)) < 0.0001)
}
