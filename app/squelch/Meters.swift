import SwiftUI

// One clock for every needle, ladder and lamp that follows the sound. It reads the engine's
// levels twenty times a second and passes on only those that would look different, so a
// silent studio redraws nothing and a busy one redraws everything in a single pass.

@MainActor final class Meters {
    static let shared = Meters()
    static let rate = 20.0

    enum Key: Hashable {
        /// Needle travel from 0 to 1 for a channel, the louder side.
        case needle(Int)
        /// Lit segments out of 16 on one side of a channel.
        case ladder(channel: Int, side: Int)
        /// Gain reduction in dB, to a tenth.
        case reduction(Int)
        /// One of the five loudness numbers, to a tenth.
        case loudness(Int)
        /// How hard a Scorch is working, 0 to 1.
        case heat(Int)
        /// Where a Swirl's sweep is. It holds still while its channel is silent.
        case sweep(Int)

        /// Ticks between redraws. Needles want to be smooth, and numbers want to be readable.
        fileprivate var pace: Int {
            switch self {
            case .loudness: 5
            case .ladder, .reduction, .heat: 2
            case .needle, .sweep: 1
            }
        }
    }

    @Observable @MainActor final class Level {
        fileprivate(set) var value: Double
        fileprivate init(_ value: Double) { self.value = value }
    }

    @Observable @MainActor final class Trace {
        fileprivate(set) var points: [Float] = []
    }

    private var readings: [Key: Level] = [:]
    /// Needles between ticks, before rounding.
    private var needles: [Int: Double] = [:]
    /// Lamps hold a peak and fall back from it, so a short hit isn't missed.
    private var peaks: [Int: Double] = [:]
    private var ticks = 0
    private let scope = Trace()
    private var scopes = 0
    private var timer: Timer?

    /// The value to draw. Reading it in a view's body redraws that view when it changes.
    func callAsFunction(_ key: Key) -> Double {
        if let reading = readings[key] { return reading.value }
        start()
        let reading = Level(sample(key, last: 0, settled: true))
        readings[key] = reading
        return reading.value
    }

    /// The oscilloscope's 160 highs and lows.
    var trace: [Float] {
        // Before the first tick, read the engine directly. A view mustn't change what it is watching.
        scope.points.isEmpty ? Self.readTrace() : scope.points
    }

    /// Scopes on screen. The trace is only read while there is one.
    func watchScope(_ on: Bool) {
        scopes = max(0, scopes + (on ? 1 : -1))
        start()
    }

    private func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1 / Self.rate, repeats: true) { _ in
            MainActor.assumeIsolated {
                // Nothing to draw while every window is minimised or covered.
                if NSApp?.occlusionState.contains(.visible) == true { _ = Meters.shared.tick() }
            }
        }
        timer.tolerance = 0.005
        RunLoop.main.add(timer, forMode: .common) // Keep going while a knob is dragged.
        self.timer = timer
    }

    /// Takes one reading of everything in use. Returns how many displays have to redraw.
    @discardableResult func tick() -> Int {
        var changed = 0
        ticks += 1
        for (key, reading) in readings {
            let next = sample(key, last: reading.value, settled: false)
            if next != reading.value && ticks % key.pace == 0 {
                reading.value = next
                changed += 1
            }
        }
        if scopes > 0 {
            let points = Self.readTrace()
            if points != scope.points {
                scope.points = points
                changed += 1
            }
        }
        return changed
    }

    /// Start afresh, so a picture shows the levels of the moment.
    func forget() {
        readings = [:]
        needles = [:]
        peaks = [:]
        scope.points = []
    }

    private static func readTrace() -> [Float] { (0..<320).map { rack_trace(UInt32($0)) } }

    private func level(_ index: Int) -> Double {
        let value = Double(mixer_meter(UInt32(index)))
        return value.isFinite ? value : 0
    }

    private func sample(_ key: Key, last: Double, settled: Bool) -> Double {
        switch key {
        case .needle(let channel):
            let aim = VU.travel(peak: max(level(2 * channel), level(2 * channel + 1)))
            var at = needles[channel] ?? 0
            // Quick to rise and slower to fall, like a real movement.
            at = settled ? aim : at + (aim - at) * (aim > at ? 0.6 : 0.28)
            needles[channel] = at
            return (at * 250).rounded() / 250
        case .ladder(let channel, let side):
            // -60 dB at the bottom up to +3.
            let index = 2 * channel + side, peak = level(index)
            let height = peak > 0 ? min(16, max(0, (20 * log10(peak) + 60) / 63 * 16)) : 0
            let at = settled ? height : max(height, (peaks[index] ?? 0) - 1)
            peaks[index] = at
            return at.rounded(.up)
        case .reduction(let index): return (max(0, level(index)) * 10).rounded() / 10
        case .loudness(let i): return (level(46 + i) * 10).rounded() / 10
        case .heat(let index): return (min(1, max(0, level(index))) * 40).rounded() / 40
        case .sweep(let index):
            let channel = (index - 18) / 4
            guard settled || max(level(2 * channel), level(2 * channel + 1)) > 0.0005 else { return last }
            return (level(index) * 200).rounded() / 200
        }
    }
}

/// Keeps a moving display's redraws to itself. An overlay never affects the layout of the
/// view it lies on, so the panel around it stays as it is.
struct Live<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View { Color.clear.overlay { content() } }
}
