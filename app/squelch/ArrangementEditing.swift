import Foundation

extension Studio {
    func syncMode() {
        send(studio_mode(arrangement.mode.id))
        if arrangement.mode == .live && !arrangement.sections.isEmpty {
            send(studio_cue(UInt32(arrangement.cue)))
        }
    }

    func mode(_ mode: PlayMode, cue: Int? = nil) {
        if let cue {
            guard arrangement.sections.indices.contains(cue) else { return }
            arrangement.cue = cue
        } else if arrangement.mode == mode { return }
        playback.cuedEntry = nil
        arrangement.mode = mode
        syncMode()
        if mode == .pattern { send(studio_control(0, value(.tempo))) }
        changed()
    }

    func syncArrangement() {
        for (i,part) in arrangement.sections.enumerated() { send(part.sendToEngine(i)) }
        for (i,part) in arrangement.order.enumerated() { send(studio_entry(UInt32(i), UInt32(part))) }
        send(studio_order_length(UInt32(arrangement.order.count)))
    }

    func arrange(_ edit: (inout Arrangement) -> Void) {
        var next = arrangement
        edit(&next)
        let reindexed = next.sections.count < arrangement.sections.count
        let reordered = next.order != arrangement.order
        // A playing order position may no longer exist after a structural edit.
        // A take repeats with the song, so its moves would drift if the song changed length.
        let resized = deck.playing && next.bars != arrangement.bars
        if running && (reindexed || ((reordered || resized) && arrangement.mode == .song)) { transport() }
        let previous = arrangement
        arrangement = next
        if reindexed || reordered {
            playback.cuedEntry = nil
            syncArrangement()
            if reindexed { syncMode() }
        } else {
            for (i, part) in next.sections.enumerated() {
                if !previous.sections.indices.contains(i) || previous.sections[i] != part {
                    send(part.sendToEngine(i))
                }
            }
        }
        changed()
    }
}
