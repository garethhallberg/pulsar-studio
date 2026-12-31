import SwiftUI
import AppKit

@main
enum NativeStudio {
    @MainActor static func main() async {
        if CommandLine.arguments.contains("--check") {
            exit(await runChecks())
        } else {
            StudioApp.main()
        }
    }
}

@MainActor final class Session: NSObject, NSApplicationDelegate {
    let studio = Studio()
    var restored = false
    private var presses: Any?
    func applicationDidFinishLaunching(_ notification: Notification) {
        studio.connect()
        studio.offerRecovery()
        // Undo treats everything from one press of the mouse or a key as a single step.
        presses = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [studio = self.studio] event in
            if event.type != .keyDown { studio.history.press() }
            else if !event.isARepeat {
                studio.history.press(typing: event.modifierFlags.contains(.command) ? nil : event.timestamp)
            }
            return event
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if studio.deck.recording { studio.transport() }
        if studio.audioExport.busy {
            let alert = NSAlert()
            alert.messageText = "A WAV export is in progress."
            alert.informativeText = "Wait for it to finish or cancel it in File → Export Audio before quitting."
            alert.runModal()
            return .terminateCancel
        }
        if let write = studio.files.pendingWrite {
            Task {
                let success = (try? await write.value) != nil
                sender.reply(toApplicationShouldTerminate: success && !studio.files.dirty && studio.files.importCount == 0)
            }
            return .terminateLater
        }
        guard studio.files.dirty || studio.files.importCount != 0 else { return .terminateNow }
        Task {
            let confirmed = await studio.confirmClose()
            sender.reply(toApplicationShouldTerminate: confirmed)
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) { studio.shutdown() }
}

enum Desk: String, CaseIterable {
    case studio, drums, vector, bass, nova, orbit, modular, mixer, song
    static let panelWidth: CGFloat = 1050
    /// How far a panel can shrink before its labels are too small to read.
    static let smallest: CGFloat = 0.85
    /// How wide the window opens.
    var openingWidth: CGFloat { self == .studio ? 500 : Self.panelWidth }
    /// The size a panel is drawn at. ScaledPanel fits it to a window that opens at openingWidth.
    var canvas: CGSize {
        switch self {
        case .bass, .drums, .vector: CGSize(width: 1280, height: 820)
        case .nova: CGSize(width: 1280, height: 930)
        case .mixer: CGSize(width: 1280, height: 890)
        case .orbit: CGSize(width: 1280, height: 990)
        case .studio: CGSize(width: 620, height: 1100)
        case .song: CGSize(width: 1280, height: 1032)
        case .modular: .zero // Its layout resizes, so it does not use ScaledPanel.
        }
    }
    /// Redrawn panels are hardware, so their windows resize in proportion.
    var keepsShape: Bool { [.studio, .bass, .drums, .vector, .nova, .orbit, .mixer, .song].contains(self) }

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
    /// macOS keeps a closed window, and its panel would go on drawing every step.
    @State private var showing = true
    var body: some View {
        Group {
            switch desk {
            case .studio: ScaledPanel(canvas: desk.canvas, showing: showing, width: desk.openingWidth) { Launcher() }
            case .modular: if showing { ModularPanel() } else { ink }
            case .mixer: ScaledPanel(canvas: desk.canvas, showing: showing) { MixerPanel() }
            case .song: ScaledPanel(canvas: desk.canvas, showing: showing) { SongPanel() }
            case .vector: ScaledPanel(canvas: desk.canvas, showing: showing) { VectorPanel() }
            case .drums: ScaledPanel(canvas: desk.canvas, showing: showing) { PulsarPanel() }
            case .orbit: ScaledPanel(canvas: desk.canvas, showing: showing) { OrbitPanel() }
            case .nova: ScaledPanel(canvas: desk.canvas, showing: showing) { NovaPanel() }
            case .bass: ScaledPanel(canvas: desk.canvas, showing: showing) { Panel(synth: session.studio) }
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
        .background(WindowFrame(desk: desk) { showing = $0 })
    }
}

// Keep the proportions of the hardware while fitting smaller displays.
struct ScaledPanel<Content: View>: View {
    let canvas: CGSize
    /// The window keeps its size while its panel is away.
    let showing: Bool
    var width = Desk.panelWidth
    @ViewBuilder let content: () -> Content
    private var height: CGFloat { width * canvas.height / canvas.width }
    var body: some View {
        GeometryReader { geo in
            if showing {
                content().frame(width: canvas.width, height: canvas.height)
                    .scaleEffect(min(geo.size.width / canvas.width, geo.size.height / canvas.height))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }.frame(minWidth: width * Desk.smallest, idealWidth: width, minHeight: height * Desk.smallest, idealHeight: height)
            .background(ink)
    }
}

struct WindowFrame: NSViewRepresentable {
    let desk: Desk
    /// Told when the window opens or closes.
    let shown: (Bool) -> Void
    static func titleIsVisible(_ window: NSRect, on displays: [NSRect]) -> Bool {
        let top = NSPoint(x: window.midX, y: window.maxY - 10)
        return displays.contains { $0.contains(top) }
    }

    final class Marker: NSView {
        var desk = Desk.studio
        var shown: (Bool) -> Void = { _ in }
        private var closed = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            NotificationCenter.default.removeObserver(self)
            // The old launcher was narrower with the same proportions, so its saved frame would
            // open the new one too small to read. The new name starts it afresh.
            let name = "Native-" + (desk == .studio ? "studio-deck" : desk.rawValue)
            if desk.keepsShape { window.contentAspectRatio = desk.canvas }
            let restored = window.setFrameUsingName(name)
            if restored && desk.keepsShape { fit(window) }
            if !restored && desk == .studio {
                window.setContentSize(NSSize(width: desk.openingWidth,
                                             height: desk.openingWidth * desk.canvas.height / desk.canvas.width))
            }
            if desk.keepsShape { shrinkToScreen(window) }
            window.setFrameAutosaveName(name)
            if !restored, let frame = NSScreen.main?.visibleFrame {
                let x: CGFloat
                if desk == .studio {
                    x = frame.minX + 12
                } else {
                    let left = min(frame.minX + 526, frame.maxX - window.frame.width - 14)
                    x = desk == .bass ? frame.maxX - window.frame.width - 12 : max(frame.minX + 12, left - 80)
                }
                let y = desk == .bass ? frame.minY + window.frame.height + 18 : frame.maxY - 18
                window.setFrameTopLeftPoint(NSPoint(x: x, y: y))
            }
            if !WindowFrame.titleIsVisible(window.frame, on: NSScreen.screens.map(\.visibleFrame)) {
                window.center()
            }
            UserDefaults.standard.set(true, forKey: desk.rawValue)
            NotificationCenter.default.addObserver(self, selector: #selector(closing),
                                                    name: NSWindow.willCloseNotification, object: window)
            // Opening a closed window brings the same one back, so nothing above runs again.
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didChangeOcclusionStateNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(opening), name: name, object: window)
            }
        }
        // A frame saved before a redesign can have the old panel's proportions.
        // Keep its width and title bar, and let the bottom edge move. Widen one that was
        // saved smaller than panels can now go.
        private func fit(_ window: NSWindow) {
            let content = window.contentRect(forFrameRect: window.frame)
            let width = max(content.width, desk.openingWidth * Desk.smallest)
            let height = (width * desk.canvas.height / desk.canvas.width).rounded()
            guard abs(height - content.height) > 1 || width > content.width else { return }
            var frame = window.frameRect(forContentRect: NSRect(x: content.minX, y: content.minY,
                                                                width: width, height: height))
            frame.origin.y = window.frame.maxY - frame.height
            window.setFrame(frame, display: true)
        }
        /// Tall panels can open bigger than a laptop screen. Bring the whole panel into view.
        private func shrinkToScreen(_ window: NSWindow) {
            guard let screen = (window.screen ?? NSScreen.main)?.visibleFrame, window.frame.height > screen.height else { return }
            let bar = window.frame.height - window.contentRect(forFrameRect: window.frame).height
            let height = screen.height - bar
            let top = min(window.frame.maxY, screen.maxY)
            window.setContentSize(NSSize(width: (height * desk.canvas.width / desk.canvas.height).rounded(), height: height))
            window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
        }
        @objc func closing() {
            closed = true
            UserDefaults.standard.set(false, forKey: desk.rawValue)
            shown(false)
        }
        @objc func opening() {
            guard closed, window?.isVisible == true else { return }
            closed = false
            UserDefaults.standard.set(true, forKey: desk.rawValue)
            shown(true)
        }
    }
    func makeNSView(context: Context) -> Marker {
        let marker = Marker()
        marker.desk = desk
        marker.shown = shown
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
        Window("Export Audio", id: "export") {
            ExportPanel().environment(session.studio).preferredColorScheme(.dark)
        }.windowResizability(.contentSize)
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
    @Environment(\.openWindow) private var open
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
            Button("New Song") { Task { await studio.newSong() } }.disabled(studio.files.saving).keyboardShortcut("n")
            Button("Open Song…") { Task { await studio.openSong() } }.disabled(studio.files.saving).keyboardShortcut("o")
            Divider()
            Button("Save Song") { Task { await studio.saveSong() } }.disabled(studio.files.saving).keyboardShortcut("s")
            Button("Save Song As…") { Task { await studio.saveSong(asCopy: true) } }
                .disabled(studio.files.saving).keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Export Audio…") { open(id: "export") }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Divider()
            Button("Return to Local Session") { Task { await studio.returnToLocal() } }.disabled(studio.files.saving || studio.files.document == nil)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo" + (studio.history.undoName.map { " " + $0 } ?? "")) { studio.undoCommand(back: true) }
                .keyboardShortcut("z").disabled(studio.deck.recording)
            Button("Redo" + (studio.history.redoName.map { " " + $0 } ?? "")) { studio.undoCommand(back: false) }
                .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(studio.deck.recording)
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
