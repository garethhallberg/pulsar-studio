import SwiftUI
import AppKit

@main
enum NativeStudio {
    @MainActor static func main() throws {
        if CommandLine.arguments.contains("--check") {
            try checkInstrument()
        } else {
            StudioApp.main()
        }
    }
}

@MainActor final class Session: NSObject, NSApplicationDelegate {
    let studio = Studio()
    var restored = false
    func applicationDidFinishLaunching(_ notification: Notification) { studio.connect(); studio.offerRecovery() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        studio.confirmClose() ? .terminateNow : .terminateCancel
    }
    func applicationWillTerminate(_ notification: Notification) { studio.shutdown() }
}

enum Desk: String, CaseIterable {
    case studio, drums, vector, bass, nova, orbit, modular, mixer, song
    var title: String {
        switch self {
        case .studio: "Studio"
        case .drums: "Pulsar-16"
        case .vector: "Vector-9"
        case .bass: "Squelch-03"
        case .nova: "Nova-6"
        case .orbit: "Orbit-1"
        case .modular: "Modular"
        case .mixer: "Mixer"
        case .song: "Song"
        }
    }
    var shortcut: KeyEquivalent {
        switch self {
        case .studio: "0"
        case .drums: "1"
        case .vector: "2"
        case .bass: "3"
        case .nova: "4"
        case .orbit: "5"
        case .modular: "6"
        case .mixer: "7"
        case .song: "8"
        }
    }
}

private struct FocusedDesk: FocusedValueKey { typealias Value = Desk }
extension FocusedValues {
    var desk: Desk? {
        get { self[FocusedDesk.self] }
        set { self[FocusedDesk.self] = newValue }
    }
}

struct Workspace: View {
    let desk: Desk
    let session: Session
    @Environment(\.openWindow) private var open
    var body: some View {
        Group {
            switch desk {
            case .studio: Launcher()
            case .modular: ModularPanel()
            case .mixer: ScaledPanel(height: 680) { MixerPanel() }
            case .song: SongPanel()
            case .vector: ScaledPanel(height: 636) { DrumPanel(machine: .vector) }
            case .drums: ScaledPanel(height: 636) { DrumPanel() }
            case .orbit: ScaledPanel(height: 636) { OrbitPanel() }
            case .nova: ScaledPanel(height: 636) { NovaPanel() }
            case .bass: ScaledPanel(height: 620) { Panel(synth: session.studio) }
            }
        }
        .environment(session.studio)
        .focusedSceneValue(\.desk, desk)
        .preferredColorScheme(.dark)
        .onAppear {
            guard !session.restored else { return }
            session.restored = true
            let defaults = UserDefaults.standard
            for d in Desk.allCases where d != desk && (defaults.object(forKey: d.rawValue) as? Bool ?? (d != .mixer && d != .modular && d != .song && d != .vector && d != .nova && d != .orbit)) {
                open(id: d.rawValue)
            }
        }
        .background(WindowFrame(desk: desk))
    }
}

// Keep the proportions of the hardware while fitting smaller displays.
struct ScaledPanel<Content: View>: View {
    let height: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View {
        GeometryReader { geo in
            content().frame(width: 1050, height: height)
                .scaleEffect(min(geo.size.width / 1050, geo.size.height / height))
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }.frame(minWidth: 735, idealWidth: 1050, minHeight: height * 0.7, idealHeight: height)
            .background(ink)
    }
}

struct WindowFrame: NSViewRepresentable {
    let desk: Desk
    final class Marker: NSView {
        var desk = Desk.studio
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            NotificationCenter.default.removeObserver(self)
            let name = "Native-" + desk.rawValue
            if desk == .bass || desk == .drums || desk == .vector || desk == .nova || desk == .orbit {
                window.contentAspectRatio = NSSize(width: 1050, height: desk == .drums ? 636 : 620)
            }
            let restored = window.setFrameUsingName(name)
            window.setFrameAutosaveName(name)
            if !restored, let frame = NSScreen.main?.visibleFrame {
                let x: CGFloat
                if desk == .studio {
                    x = frame.minX + 12
                } else {
                    let left = min(frame.minX + 438, frame.maxX - window.frame.width - 14)
                    x = desk == .bass ? frame.maxX - window.frame.width - 12 : max(frame.minX + 12, left - 80)
                }
                let y = desk == .bass ? frame.minY + window.frame.height + 18 : frame.maxY - 18
                window.setFrameTopLeftPoint(NSPoint(x: x, y: y))
            }
            let top = NSPoint(x: window.frame.midX, y: window.frame.maxY - 10)
            if !NSScreen.screens.contains(where: { $0.visibleFrame.contains(top) }) {
                window.center()
            }
            UserDefaults.standard.set(true, forKey: desk.rawValue)
            NotificationCenter.default.addObserver(self, selector: #selector(closing),
                                                    name: NSWindow.willCloseNotification, object: window)
        }
        @objc func closing() { UserDefaults.standard.set(false, forKey: desk.rawValue) }
    }
    func makeNSView(context: Context) -> Marker {
        let marker = Marker()
        marker.desk = desk
        return marker
    }
    func updateNSView(_ view: Marker, context: Context) {}
}

struct StudioApp: App {
    @NSApplicationDelegateAdaptor(Session.self) private var session
    var body: some Scene {
        window(.studio)
            .commands { StudioCommands(studio: session.studio) }
        window(.drums)
        window(.vector)
        window(.bass)
        window(.nova)
        window(.orbit)
        window(.modular)
        window(.mixer)
        window(.song)
    }
    private func window(_ desk: Desk) -> some Scene {
        Window(desk.title, id: desk.rawValue) {
            Workspace(desk: desk, session: session)
        }.windowResizability(.contentSize)
            .keyboardShortcut(desk.shortcut, modifiers: .command)
    }
}

struct StudioCommands: Commands {
    let studio: Studio
    @FocusedValue(\.desk) private var focused

    private func openGuide(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "html",
                                        subdirectory: "Guides/native"),
              NSWorkspace.shared.open(url) else {
            let alert = NSAlert()
            alert.messageText = "Couldn’t open the Pulsar Native tutorials."
            alert.informativeText = "Check that the app contains the offline guide and a browser is available."
            alert.runModal()
            return
        }
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Song") { studio.newSong() }.keyboardShortcut("n")
            Button("Open Song…") { studio.openSong() }.keyboardShortcut("o")
            Divider()
            Button("Save Song") { studio.saveSong() }.keyboardShortcut("s")
            Button("Save Song As…") { studio.saveSong(asCopy: true) }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Return to Local Session") { studio.returnToLocal() }.disabled(studio.files.document == nil)
        }
        CommandGroup(replacing: .help) {
            Button("Pulsar Native Tutorials") { openGuide("guide") }
            Button("Whole Tracks — Learn by Listening") { openGuide("whole-tracks") }
        }
        CommandMenu("Transport") {
            Button(studio.running ? "Stop" : "Start") { studio.transport() }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(studio.error != nil)
        }
        CommandMenu("Patch") {
            PatchChoices(studio: studio)
        }
        CommandMenu("Pattern") {
            Button("Copy Pattern") {
                if focused == .orbit { studio.orbitEditor.clipboard = studio.orbit.current }
                else if focused == .nova { studio.novaEditor.clipboard = studio.nova.current }
                else if focused == .vector { studio.vectorClipboard = studio.vectorKit.current }
                else if drumsFocused { studio.drumClipboard = studio.kit.current } else { studio.copy() }
            }.keyboardShortcut("c").disabled(!inEditor)
            Button("Paste Pattern") {
                if focused == .orbit {
                    if let line = studio.orbitEditor.clipboard { studio.pasteOrbit(line) }
                } else if focused == .nova {
                    if let line = studio.novaEditor.clipboard { studio.pasteNova(line) }
                } else if focused == .vector {
                    if let rhythm = studio.vectorClipboard { studio.replaceDrums(rhythm, machine: .vector) }
                } else if drumsFocused {
                    if let rhythm = studio.drumClipboard { studio.replaceDrums(rhythm) }
                } else if let line = studio.clipboard { studio.replace(line) }
            }.keyboardShortcut("v").disabled(!canPaste)
            Button("Load Tutorial 3 into Squelch") { studio.replace(.lesson) }
            Divider()
            ForEach(0..<8) { i in
                Button("Bank " + letters[i]) {
                    if focused == .orbit { studio.editOrbit { $0.bank = i } }
                    else if focused == .nova { studio.editNova { $0.bank = i } }
                    else if drumsFocused { studio.chooseDrums(i, machine: focused == .vector ? .vector : .pulsar) } else { studio.choose(i) }
                }.keyboardShortcut(KeyEquivalent(Character(String(i + 1))), modifiers: .option).disabled(!inEditor)
            }
        }
    }
    private var drumsFocused: Bool { focused == .drums || focused == .vector }
    private var inEditor: Bool { drumsFocused || focused == .bass || focused == .nova || focused == .orbit }
    private var canPaste: Bool {
        switch focused {
        case .orbit: studio.orbitEditor.clipboard != nil
        case .nova: studio.novaEditor.clipboard != nil
        case .vector: studio.vectorClipboard != nil
        case .drums: studio.drumClipboard != nil
        case .bass: studio.clipboard != nil
        default: false
        }
    }
}
