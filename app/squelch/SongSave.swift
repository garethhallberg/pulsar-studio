import Foundation

extension Studio {
    // Capture on the main actor before yielding. Only this immutable version
    // goes to disk, even when the player edits a pattern during encoding.
    func startWrite(to target: URL) throws -> Task<Void, Error> {
        guard !files.saving, files.importCount == 0 else { throw SongError.conflict }
        guard target.standardizedFileURL != StudioFiles.recoveryURL.standardizedFileURL else {
            throw SongError.invalid("destination. Choose a location outside the recovery file")
        }
        let state = snapshot
        let file = files.document ?? SongFile(name: "Untitled", state: state)
        let replacing = target == files.songURL
        let session = files.sessionID
        let revision = files.revision
        let operation = Task { [self] in
            defer { files.pendingWrite = nil }
            let saved = try await Task.detached(priority: .userInitiated) {
                try file.write(state, to: target, replacing: replacing)
            }.value
            guard session == files.sessionID else { return }
            if files.document == nil {
                files.cancelSave()
                if !offline { state.saveLocal(to: .standard) }
                files.localSession = state
            }
            files.songURL = target
            files.document = saved
            files.dirty = files.revision != revision
            if files.dirty {
                // An edit can delete or duplicate a section while the snapshot
                // is saving. Keep future metadata attached to the right source.
                let written = state.arrangement.sections
                for index in arrangement.sections.indices {
                    guard let old = arrangement.sections[index].sourceIndex else { continue }
                    arrangement.sections[index].sourceIndex = written.firstIndex { $0.sourceIndex == old }
                }
                if !offline { files.scheduleRecovery { [weak self] in self?.snapshot } }
            } else {
                arrangement = saved.initial.arrangement
                if !offline { files.clearRecovery() }
            }
            history.rebase(onto: state.arrangement.sections, now: edits)
        }
        files.pendingWrite = operation
        return operation
    }
}
