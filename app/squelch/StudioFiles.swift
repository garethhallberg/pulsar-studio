import SwiftUI

// File identity is independent of the song contents. Late imports and edits
// use sessionID to detect that their original document has been replaced.
@Observable @MainActor final class StudioFiles {
    static var recoveryURL: URL {
        URL.applicationSupportDirectory.appending(path: "Pulsar Native/Recovery.pulsar.json")
    }

    var document: SongFile?
    var songURL: URL?
    var localSession: SongState?
    var dirty = false
    @ObservationIgnored var revision: UInt64 = 0
    var pendingWrite: Task<Void, Error>?
    var saving: Bool { pendingWrite != nil }
    private(set) var recoveryError: String?
    private(set) var sessionID = UUID()
    var importCount = 0
    @ObservationIgnored private var recoveryTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    func beginSession(document file: SongFile?, url: URL?) {
        recoveryTask?.cancel()
        sessionID = UUID()
        document = file
        songURL = url
        dirty = false
        if file == nil { localSession = nil }
    }

    func cancelSave() {
        saveTask?.cancel()
        saveTask = nil
    }

    func scheduleSave(_ save: @escaping @MainActor () -> Void) {
        cancelSave()
        saveTask = Task {
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            save()
        }
    }

    func scheduleRecovery(snapshot: @escaping @MainActor () -> SongState?) {
        recoveryTask?.cancel()
        recoveryTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(750))
                guard let self, self.dirty, let file = self.document, let state = snapshot() else { return }
                let data = try await Task.detached(priority: .utility) { try file.encode(state) }.value
                try Task.checkCancellation()
                let url = Self.recoveryURL
                try SongFile.writeRecovery(data, to: url)
                self.recoveryError = nil
            } catch {
                if !Task.isCancelled { self?.recoveryError = "Recovery unavailable. Save your song." }
            }
        }
    }

    func clearRecovery() {
        recoveryTask?.cancel()
        recoveryError = nil
        let url = Self.recoveryURL
        if FileManager.default.fileExists(atPath: url.path) {
            do { try FileManager.default.removeItem(at: url) }
            catch { recoveryError = "Could not remove the previous recovery copy." }
        }
    }
}
