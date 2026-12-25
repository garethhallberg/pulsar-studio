import AppKit
import UniformTypeIdentifiers

extension Studio {
    private func reportSongError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "Pulsar Native"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    // Only a panel can grant a writable destination. A recovered file always needs Save As.
    @discardableResult func saveSong(asCopy: Bool = false) async -> Bool {
        guard readyForFileChange() else { return false }
        var target = asCopy ? nil : files.songURL
        if target == nil {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            let stem = files.songURL?.deletingPathExtension()
            let label = stem?.pathExtension == "pulsar" ? stem?.deletingPathExtension() : stem
            panel.nameFieldStringValue = (label.map { $0.lastPathComponent + " Copy" } ?? "Untitled") + ".pulsar.json"
            panel.message = "Save a Pulsar song. Mixer settings and the recorded take are included."
            guard panel.runModal() == .OK else { return false }
            target = panel.url
        }
        guard let target else { return false }
        do {
            try await startWrite(to: target).value
            return !files.dirty && files.importCount == 0
        } catch {
            reportSongError(error)
            return false
        }
    }

    private func readyForFileChange() -> Bool {
        guard !files.saving else { return false }
        if deck.recording { transport() }
        guard !deck.recording else { return false }
        guard files.importCount > 0 else { return true }
        let alert = NSAlert()
        alert.messageText = "A sample is still loading. Please wait until it finishes."
        alert.runModal()
        return false
    }

    func confirmClose() async -> Bool {
        guard readyForFileChange() else { return false }
        guard files.dirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save changes to “\(files.document?.name ?? "Untitled")”?"
        alert.informativeText = "Discarding changes also removes the recovery copy."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Discard Changes")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return await saveSong()
        case .alertThirdButtonReturn: files.clearRecovery(); return true
        default: return false
        }
    }

    func newSong() async {
        guard await confirmClose() else { return }
        var state = SongState()
        state.kit.banks[0] = Rhythm()
        state.patch.banks[0] = Pattern()
        let file = SongFile(name: "Untitled", state: state)
        loadSession(state, document: file, url: nil)
    }

    func openSong() async {
        guard !files.saving else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Native follows the arrangement for Pulsar-16, Vector-9, Squelch, Nova-6, Orbit-1 and Modular. Native loads the mix and recorded take."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try SongFile(data: SongFile.read(url))
            guard await confirmClose() else { return }
            // Saving in the prompt may have changed the very file being opened.
            let current = url == files.songURL ? try SongFile(data: SongFile.read(url)) : file
            loadSession(current.initial, document: current, url: url)
        } catch { reportSongError(error) }
    }

    func returnToLocal() async {
        guard let localSession = files.localSession, await confirmClose() else { return }
        loadSession(localSession, document: nil, url: nil)
    }

    func offerRecovery() {
        let url = StudioFiles.recoveryURL
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let file = try SongFile(data: SongFile.read(url))
            let alert = NSAlert()
            alert.messageText = "Recover unsaved changes to “\(file.name)”?"
            alert.informativeText = "Recovery opens a copy. Save it to a location you choose."
            alert.addButton(withTitle: "Recover")
            alert.addButton(withTitle: "Discard Recovery")
            if alert.runModal() == .alertFirstButtonReturn {
                loadSession(file.initial, document: file, url: nil)
                files.dirty = true
            } else { files.clearRecovery() }
        } catch { reportSongError(error) }
    }
}
