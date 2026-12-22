import SwiftUI
import AppKit

@MainActor func checkInstrument() throws {
    try checkClock(rate: 44100)
    try checkClock(rate: 48000)
    let s = Studio(testRate: 48000)
    s.connect()
    defer { s.shutdown() }
    precondition(s.error == nil)
    if let i = CommandLine.arguments.firstIndex(of: "--snapshot") {
        _ = NSApplication.shared
        let url = URL(fileURLWithPath: CommandLine.arguments[i+1])
        func draw<V: View>(_ view: V, to file: URL) throws {
            let renderer = ImageRenderer(content: view.environment(s).preferredColorScheme(.dark))
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                fatalError("Could not draw the panel")
            }
            try png.write(to: file)
        }
        try draw(Panel(synth: s), to: url)
        try draw(DrumPanel(), to: url.deletingLastPathComponent().appendingPathComponent("pulsar16-panel.png"))
        try draw(Launcher(), to: url.deletingLastPathComponent().appendingPathComponent("studio-launcher.png"))
    }
    s.muteDrums()
    s.set(.tempo, 120)
    s.set(.cutoff, 1e38)
    precondition(s.value(.cutoff) == 1)
    s.set(.cutoff, 0.45)
    s.transport()
    let first = studio_test_rms(4800)
    s.poll()
    precondition(first > 0.001 && first < 1 && s.head == 0)
    s.choose(1)
    _ = studio_test_rms(12000)
    s.poll()
    precondition(s.sounding == 0 && s.head == -1)
    _ = studio_test_rms(84000)
    s.poll()
    precondition(s.sounding == 1 && s.head == 0)
    s.transport()
    _ = studio_test_rms(48000)
    let rest = studio_test_rms(4800)
    s.edit { $0.accent = true; $0.slide = true }
    s.enter(7)
    let hit = studio_test_rms(4800)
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
    _ = studio_test_rms(42500)
    s.poll()
    precondition(s.head == 0 && s.sounding == 7 && s.error == nil)
    s.mute()
    _ = studio_test_rms(48000)
    let muted = studio_test_rms(12000)
    precondition(muted < 0.0001)
    print("Passed. Lesson RMS \(first), audition \(hit), muted \(muted). Bank and length changes follow Rust.")
}

@MainActor private func checkClock(rate: UInt32) throws {
    let s = Studio(testRate: rate)
    s.connect()
    defer { s.shutdown() }
    precondition(s.sampleRate == rate && !studio_open(rate))
    s.set(.tempo, 120)
    s.length(7)
    s.transport()
    // Split the render so the status queue is drained regularly.
    for second in 0..<14 {
        let rms = studio_test_rms(second == 13 ? rate - 1 : rate)
        precondition(rms.isFinite && rms > 0.0001)
    }
    s.poll()
    precondition(s.globalStep == 111 && s.head == 6 && s.drumHead == 15)
    _ = studio_test_rms(4)
    s.poll()
    precondition(s.globalStep == 112 && s.head == 0 && s.drumHead == 0)
    s.chooseDrums(2)
    s.choose(3)
    s.set(.tempo, 90)
    s.set(.swing, 0.2)
    _ = studio_test_rms(rate * 2)
    s.poll()
    precondition(s.sounding == 0 && s.playingDrums == 0 && s.globalStep == 124)
    _ = studio_test_rms(rate * 2 / 3 - 64)
    s.poll()
    precondition(s.globalStep == 127 && s.sounding == 0 && s.playingDrums == 0)
    _ = studio_test_rms(128)
    s.poll()
    precondition(s.globalStep == 128 && s.sounding == 3 && s.playingDrums == 2)
    s.transport()
    s.toggle(0, 0)
    s.toggle(11, 0)
    s.voice(0, \.level, 0.9)
    s.drumLength(9)
    let data = try JSONEncoder().encode(s.kit)
    precondition(Kit.restore(data) == s.kit)
    // Allow the audition to decay before measuring the sequenced drum.
    _ = studio_test_rms(rate * 2)
    let quiet = studio_test_rms(rate / 8)
    s.transport()
    let hit = studio_test_rms(rate / 8)
    precondition(hit > quiet + 0.001 && s.error == nil)
    print("Passed at \(rate) Hz. Both downbeats on step 112, both bank changes on step 128, isolated drum RMS \(hit).")
}
