import SwiftUI
import AppKit

@main
enum Squelch {
    @MainActor static func main() throws {
        if CommandLine.arguments.contains("--check") {
            try checkInstrument()
        } else {
            StudioApp.main()
        }
    }
}

struct StudioApp: App {
    @StateObject private var synth = Instrument()
    var body: some Scene {
        Window("Squelch-03", id: "squelch") {
            Panel(synth: synth)
                .task(id: synth.running) {
                    // Read the playhead only. Rust schedules every note.
                    while synth.running && !Task.isCancelled {
                        synth.poll()
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    synth.save()
                    sq_close()
                }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandMenu("Pattern") {
                Button("Copy Pattern") { synth.copy() }.keyboardShortcut("c")
                Button("Paste Pattern") { if let line = synth.clipboard { synth.replace(line) } }
                    .keyboardShortcut("v").disabled(synth.clipboard == nil)
                Button("Load Tutorial 3") { synth.replace(.lesson) }
                Divider()
                ForEach(0..<8) { i in
                    Button("Bank " + letters[i]) { synth.choose(i) }
                        .keyboardShortcut(KeyEquivalent(Character(String(i + 1))))
                }
            }
        }
    }
}
