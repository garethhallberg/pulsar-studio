import SwiftUI
import AppKit

@MainActor func checkInstrument() throws {
    let s = Instrument(offline: true)
    defer { sq_close() }
    precondition(s.error == nil)
    if let i = CommandLine.arguments.firstIndex(of: "--snapshot") {
        _ = NSApplication.shared
        let renderer = ImageRenderer(content: Panel(synth: s))
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            fatalError("Could not draw the panel")
        }
        try png.write(to: URL(fileURLWithPath: CommandLine.arguments[i+1]))
    }
    s.set(.tempo, 120)
    s.set(.cutoff, 1e38)
    precondition(s.value(.cutoff) == 1)
    s.set(.cutoff, 0.45)
    s.transport()
    let first = sq_test_rms(4800)
    s.poll()
    precondition(first > 0.001 && first < 1 && s.head == 0)
    s.choose(1)
    _ = sq_test_rms(12000)
    s.poll()
    precondition(s.sounding == 0 && s.head == -1)
    _ = sq_test_rms(84000)
    s.poll()
    precondition(s.sounding == 1 && s.head == 0)
    s.transport()
    _ = sq_test_rms(48000)
    let rest = sq_test_rms(4800)
    s.edit { $0.accent = true; $0.slide = true }
    s.enter(7)
    let hit = sq_test_rms(4800)
    precondition(hit > rest + 0.001 && s.selected == 1)
    s.length(7)
    s.copy()
    s.choose(7)
    s.replace(s.clipboard!)
    precondition(s.note.note == 7 && s.note.slide && s.note.accent && s.pattern.length == 7)
    s.wave(true)
    let data = try JSONEncoder().encode(s.patch)
    let p = Patch.restore(data)
    precondition(p.banks == s.patch.banks && p.bank == 7 && p.square)
    s.transport()
    _ = sq_test_rms(42500)
    s.poll()
    precondition(s.head == 0 && s.sounding == 7 && s.error == nil)
    s.mute()
    _ = sq_test_rms(48000)
    let muted = sq_test_rms(12000)
    precondition(muted < 0.0001)
    print("Passed. Lesson RMS \(first), audition \(hit), muted \(muted). Bank and length changes follow Rust.")
}
