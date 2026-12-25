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
    @discardableResult func saveSong(asCopy: Bool = false) -> Bool {
        guard readyForFileChange() else { return false }
        let file = files.document ?? SongFile(name: "Untitled", state: snapshot)
        var target = asCopy ? nil : files.songURL
        if target == nil {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            let stem = files.songURL?.deletingPathExtension()
            let label = stem?.pathExtension == "pulsar" ? stem?.deletingPathExtension() : stem
            panel.nameFieldStringValue = (label.map { $0.lastPathComponent + " Copy" } ?? "Untitled") + ".pulsar.json"
            panel.message = "Save a Pulsar song. Mixer settings are included. Recorded takes are preserved but do not play in Pulsar Native."
            guard panel.runModal() == .OK else { return false }
            target = panel.url
        }
        guard let target else { return false }
        do {
            guard target.standardizedFileURL != StudioFiles.recoveryURL.standardizedFileURL else {
                throw SongError.invalid("destination. Choose a location outside the recovery file")
            }
            let saved = try file.write(snapshot, to: target, replacing: target == files.songURL)
            if files.document == nil {
                save()
                files.localSession = snapshot
            }
            files.songURL = target
            files.document = saved
            arrangement = saved.initial.arrangement
            files.dirty = false
            files.clearRecovery()
            return true
        } catch {
            reportSongError(error)
            return false
        }
    }

    private func readyForFileChange() -> Bool {
        guard files.importCount > 0 else { return true }
        let alert = NSAlert()
        alert.messageText = "A sample is still loading. Please wait until it finishes."
        alert.runModal()
        return false
    }

    func confirmClose() -> Bool {
        guard readyForFileChange() else { return false }
        guard files.dirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save changes to “\(files.document?.name ?? "Untitled")”?"
        alert.informativeText = "Discarding changes also removes the recovery copy."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Discard Changes")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return saveSong()
        case .alertThirdButtonReturn: files.clearRecovery(); return true
        default: return false
        }
    }

    func newSong() {
        guard confirmClose() else { return }
        var state = SongState()
        state.kit.banks[0] = Rhythm()
        state.patch.banks[0] = Pattern()
        let file = SongFile(name: "Untitled", state: state)
        loadSession(state, document: file, url: nil)
    }

    func openSong() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Native follows the arrangement for Pulsar-16, Vector-9, Squelch, Nova-6, Orbit-1 and Modular. Native loads the mix and preserves recorded takes on save."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try SongFile(data: SongFile.read(url))
            guard confirmClose() else { return }
            // Saving in the prompt may have changed the very file being opened.
            let current = url == files.songURL ? try SongFile(data: SongFile.read(url)) : file
            loadSession(current.initial, document: current, url: url)
        } catch { reportSongError(error) }
    }

    func returnToLocal() {
        guard let localSession = files.localSession, confirmClose() else { return }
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
