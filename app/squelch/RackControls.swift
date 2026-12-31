import SwiftUI

// The working parts of each module: knobs, keys and anything drawn from a setting.
// ModuleArt.swift paints what lies behind them, in the same coordinates.

private let noteNames = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

private let clockRates = ["÷64", "÷32", "÷16", "÷8", "÷4", "÷3", "÷2", "×1", "×1.5", "×2", "×3", "×4", "×6", "×8", "×12", "×16"]
private let clockShapes = ["Gate", "Sine", "Triangle", "Random", "Decay", "Euclid"]

struct RackControls: View {
    @Environment(Studio.self) private var studio
    let module: Module

    var body: some View {
        ZStack(alignment: .topLeading) { panel }
            .frame(width: Module.size.width, height: Module.size.height, alignment: .topLeading)
    }

    // MARK: Building blocks

    private func value(_ s: RackSetting) -> Double { studio.rackValue(s) }

    private func knob(_ s: RackSetting, _ title: String, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat,
                      _ face: Color, _ mark: Color, _ rim: Color, ticks: Color? = nil, look: ModuleKnob.Look = .plain,
                      _ reading: @escaping (Double) -> String = Reading.percent) -> some View {
        Following { ModuleKnob(title: module.rawValue + " " + title, value: value(s), reading: reading(value(s)), radius: radius,
                   face: face, mark: mark, rim: rim, ticks: ticks, look: look,
                   reset: { studio.setRackValue(s, studio.rackInitial(s)) }, turn: { studio.setRackValue(s, $0) }) }
            .position(x: x, y: y)
    }

    private func deckKnob(_ s: RackSetting, _ title: String, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> some View {
        Following { DeckDial(title: title, fraction: value(s), reading: Reading.percent(value(s)), radius: radius, tint: tone(0xC9561F),
                 caption: false, reset: { studio.setRackValue(s, studio.rackInitial(s)) }, turn: { studio.setRackValue(s, $0) }) }
            .position(x: x, y: y)
    }

    private func slider(_ s: RackSetting, _ title: String, vertical: Bool, cap: ModuleSlider.Cap, track: Color = .black,
                        _ reading: @escaping (Double) -> String = Reading.percent) -> some View {
        Following { ModuleSlider(title: module.rawValue + " " + title, value: value(s), reading: reading(value(s)), vertical: vertical,
                     cap: cap, track: track, reset: { studio.setRackValue(s, studio.rackInitial(s)) },
                     update: { studio.setRackValue(s, $0) }) }
    }

    private func envelope(_ ids: [RackSetting]) -> [Double] { ids.map(value) }

    // MARK: Modules

    @ViewBuilder private var panel: some View {
        switch module {
        case .studio, .oscillator, .filter, .amp, .output, .euclid, .scope, .quant: firstTen
        case .sequence: SequenceControls()
        case .clock: ConductorControls(first: 0)
        case .clockB: ConductorControls(first: 4)
        case .vcoB, .vcoC, .vcoD, .noise, .ampB, .ampC, .ampD, .filterB, .filterC: voices
        case .mix, .mixB, .mixC, .lfoB, .lfoC, .slew, .slewB, .slewC, .voltageA, .voltageB: shapers
        case .sampleA: SamplePanel(slot: 0)
        case .sampleB: SamplePanel(slot: 1)
        case .drums, .accents, .vector, .song, .external: StudioFeed(module: module)
        case .logic, .toggle, .hold: EmptyView() // Sockets only.
        }
    }

    @ViewBuilder private var firstTen: some View {
        switch module {
        case .studio: deckKnob(.dial(.rate), "LFO rate", 120, 104, 40)
        case .oscillator: knob(.dial(.tune), "tune", 120, 122, 44, tone(0xE8761E), .white, tone(0x0C0D0F), ticks: .white, Reading.tune)
        case .filter:
            Following { CutoffDial(value: value(.dial(.cutoff))) }.place(20, 48, 200, 112)
            knob(.dial(.cutoff), "cutoff", 120, 152, 25, tone(0xEFDFB4), Bake.brown, tone(0xB99A5E), look: .pointer)
            Following { FilterLine(cutoff: value(.dial(.cutoff)), resonance: value(.dial(.resonance)), colour: Bake.print, fill: false) }.place(24, 334, 192, 84)
            knob(.dial(.resonance), "resonance", 200, 198, 17, tone(0xEFDFB4), Bake.brown, tone(0xB99A5E), ticks: Bake.print, look: .pointer)
        case .amp:
            let stages: [RackDial] = [.attack, .decay, .sustain, .release]
            Following { EnvelopeShape(values: stages.map { value(.dial($0)) }) }.place(20, 46, 200, 52)
            ForEach(0..<4) { i in
                knob(.dial(stages[i]), ["attack", "decay", "sustain", "release"][i], 36 + CGFloat(i) * 56, 140, 20,
                     i == 0 || i == 3 ? tone(0xC9321A) : tone(0x2A2C30), .white, tone(0x17181B), ticks: tone(0x22201C))
            }
        case .output:
            VUMeter(channel: 5).scaleEffect(0.64, anchor: .topLeading).frame(width: 200, height: 114, alignment: .topLeading).place(20, 46, 200, 114)
            deckKnob(.dial(.one), "Out 1", 158, 236, 24)
            deckKnob(.dial(.two), "Out 2", 158, 334, 24)
        case .euclid: euclid
        case .scope: scope
        default: quantiser
        }
    }

    @ViewBuilder private var euclid: some View {
        let length = Int((value(.id(13)) * 31 + 1).rounded()), hits = Int((value(.id(14)) * 32).rounded())
        let turn = Int((value(.id(15)) * 31).rounded())
        EuclidRing(length: length, hits: hits, turn: turn).place(0, 44, 240, 140)
        let pink = tone(0xFF9CC8)
        knob(.id(13), "length", 46, 352, 22, tone(0x2A2C30), .white, tone(0x0C0D0F), ticks: pink) { _ in "\(length) steps" }
        knob(.id(14), "hits", 120, 352, 22, tone(0x2A2C30), .white, tone(0x0C0D0F), ticks: pink) { _ in "\(hits) hits" }
        knob(.id(15), "rotate", 194, 352, 22, tone(0x2A2C30), .white, tone(0x0C0D0F), ticks: pink) { _ in "\(turn) steps" }
        ForEach(0..<3) { i in
            Text(String([length, hits, turn][i])).font(Lettering.menlo(13)).foregroundStyle(pink)
                .position(x: 46 + CGFloat(i) * 74, y: 408)
        }
    }

    @ViewBuilder private var scope: some View {
        ScopeScreen().place(20, 48, 200, 140)
        let names = ["10 ms", "100 ms", "2 s", "8 s"], at = Int(value(.id(250)))
        stepped(250, "time base", count: 4, 150, 276, 26, tone(0x2A2C30), .white, tone(0x0C0D0F), ticks: tone(0x1D2A22), names[at])
        Text(names[at]).font(Lettering.bench(18)).foregroundStyle(tone(0x1D2A22)).position(x: 150, y: 328)
    }

    private static let scales: [[Int]] = [[0, 2, 3, 5, 7, 8, 10], [0, 2, 4, 5, 7, 9, 11], [0, 3, 5, 7, 10], [0, 2, 4, 7, 9],
                                 [0, 2, 3, 5, 7, 9, 10], [0, 1, 3, 5, 7, 8, 10], [0, 2, 4, 6, 7, 9, 11],
                                 [0, 2, 4, 5, 7, 9, 10], [0, 1, 3, 5, 6, 8, 10], Array(0...11)]
    private static let scaleNames = ["Minor", "Major", "Minor pent.", "Major pent.", "Dorian", "Phrygian", "Lydian",
                                     "Mixolydian", "Locrian", "Chromatic"]

    @ViewBuilder private var quantiser: some View {
        let root = Int(value(.id(256))), scale = Int(value(.id(257)))
        let ink = tone(0x2A1A05), brass = tone(0xD0A552)
        ScaleKeys(notes: Set(Self.scales[scale].map { ($0 + root) % 12 }), root: root).place(19, 50, 202, 86)
        stepped(256, "root", count: 12, 66, 304, 22, brass, ink, tone(0x7C5A1C), ticks: ink, noteNames[root])
        stepped(257, "scale", count: 10, 174, 304, 22, brass, ink, tone(0x7C5A1C), ticks: ink, Self.scaleNames[scale])
        Text("Root " + noteNames[root]).font(Lettering.futura(15)).foregroundStyle(ink).position(x: 66, y: 346)
        Text(Self.scaleNames[scale]).font(Lettering.futura(15)).foregroundStyle(ink).lineLimit(1).fixedSize().position(x: 174, y: 346)
    }

    /// A knob for settings kept as whole numbers.
    private func stepped(_ id: UInt32, _ title: String, count: Int, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat,
                         _ face: Color, _ mark: Color, _ rim: Color, ticks: Color, _ reading: String) -> some View {
        let top = Double(count - 1)
        return Following { ModuleKnob(title: module.rawValue + " " + title, value: value(.id(id)) / top, reading: reading, radius: radius,
                          face: face, mark: mark, rim: rim, ticks: ticks, increment: 1 / top,
                          reset: { studio.setRack(id, Rack.defaults[id] ?? 0) }, turn: { studio.setRack(id, ($0 * top).rounded()) }) }
            .position(x: x, y: y)
    }

    @ViewBuilder private var voices: some View {
        switch module {
        case .vcoB: knob(.id(10), "tune", 120, 126, 42, tone(0xF4F7FB), tone(0x1D4F9C), tone(0xDFE7F2), Reading.tune)
        case .vcoC:
            Following { TuningGlass(value: value(.id(21))) }.place(14, 46, 212, 110)
            knob(.id(21), "tune", 120, 164, 34, tone(0xE8CF96), tone(0x5A2508), tone(0xC49A45), Reading.tune)
        case .vcoD: knob(.id(33), "tune", 120, 122, 34, tone(0x2F66C9), .white, tone(0x1B3F86), Reading.tune)
        case .noise: knob(.id(18), "range", 66, 300, 34, tone(0xE6E8EB), tone(0xC22A15), tone(0x34373C), ticks: tone(0x1C1E21), Reading.noise)
        case .ampB:
            ForEach(0..<4) { i in
                slider(.id(UInt32(5 + i)), Self.stages[i], vertical: true, cap: .block([tone(0x5A5D52), tone(0x1B1D17)]), track: tone(0x0C0D09))
                    .place(13 + CGFloat(i) * 60, 56, 34, 124)
            }
        case .ampC:
            ForEach(0..<4) { i in
                slider(.id(UInt32(22 + i)), Self.stages[i], vertical: true, cap: .ball(Self.sweets[i]))
                    .place(17 + CGFloat(i) * 58, 50, 32, 128)
            }
            Following { BlobEnvelope(values: envelope([.id(22), .id(23), .id(24), .id(25)]), dots: Self.sweets) }.place(20, 364, 200, 62)
        case .ampD:
            Following { VectorEnvelope(values: envelope([.id(34), .id(35), .id(36), .id(37)])) }.place(18, 44, 204, 86)
            ForEach(0..<4) { i in
                slider(.id(UInt32(34 + i)), Self.stages[i], vertical: false, cap: .block([tone(0xFF9BE2), tone(0xC83F9E)]))
                    .place(42, 143 + CGFloat(i) * 17, 132, 14)
                Text(Reading.percent(value(.id(UInt32(34 + i))))).font(Lettering.menlo(12)).foregroundStyle(tone(0x5CF2FF))
                    .frame(width: 44, alignment: .trailing).position(x: 202, y: 150 + CGFloat(i) * 17)
            }
        case .filterB:
            knob(.id(27), "cutoff", 92, 118, 48, tone(0x2B2D31), tone(0xFFCFA6), tone(0x111214))
            knob(.id(28), "resonance", 190, 158, 23, tone(0x2B2D31), tone(0xFFCFA6), tone(0x111214))
            Following { FilterLine(cutoff: value(.id(27)), resonance: value(.id(28)), colour: tone(0x2C1206)) }.place(20, 346, 200, 84)
        default:
            knob(.id(39), "cutoff", 120, 122, 52, tone(0x15160F), tone(0xFFD814), tone(0x15160F))
            knob(.id(40), "resonance", 198, 190, 19, tone(0xE8271C), .white, tone(0x15160F))
        }
    }

    private static let stages = ["attack", "decay", "sustain", "release"]
    private static let sweets = [tone(0xFF5D8F), tone(0xFFB72B), tone(0x36C5B0), tone(0x7A6BFF)]

    private func pair(_ a: UInt32, _ b: UInt32, _ names: (String, String), _ y: CGFloat, _ radius: CGFloat, _ face: Color,
                      _ mark: Color, _ rim: Color, ticks: Color? = nil) -> some View {
        Group {
            knob(.id(a), names.0, 66, y, radius, face, mark, rim, ticks: ticks)
            knob(.id(b), names.1, 174, y, radius, face, mark, rim, ticks: ticks)
        }
    }

    @ViewBuilder private var shapers: some View {
        switch module {
        case .mix:
            knob(.id(16), "A", 76, 126, 28, .white, tone(0xFF4F4F), .white)
            knob(.id(17), "B", 164, 126, 28, .white, tone(0x3B7BFF), .white)
        case .mixB:
            knob(.id(29), "A", 70, 116, 31, tone(0x5D3A20), tone(0xF3DCA0), tone(0xC9A95C))
            knob(.id(30), "B", 170, 116, 31, tone(0x5D3A20), tone(0xF3DCA0), tone(0xC9A95C))
        case .mixC:
            knob(.id(41), "a", 74, 150, 30, tone(0xFFF6E0), tone(0xD9502A), tone(0x5B2412))
            knob(.id(42), "b", 174, 96, 30, tone(0xFFF6E0), tone(0xD9502A), tone(0x5B2412))
        case .lfoB: knob(.id(26), "rate", 120, 132, 38, tone(0x24346E), tone(0xF4ECC8), tone(0x0B1230))
        case .lfoC: knob(.id(38), "rate", 120, 124, 42, .white, tone(0x0C4C69), tone(0xFF8A5C))
        case .slew: pair(19, 20, ("rise", "fall"), 344, 30, tone(0xE9EFE9), tone(0xC22A15), tone(0x13281D), ticks: .white)
        case .slewB: pair(31, 32, ("rise", "fall"), 336, 30, tone(0xF3F1E4), tone(0x24493A), tone(0xC9A06A))
        case .slewC: pair(43, 44, ("rise", "fall"), 340, 30, tone(0xD9B25C), tone(0x14110C), tone(0x7C5A1C), ticks: tone(0xD9B25C))
        case .voltageA:
            Following { VoltNeedle(value: value(.id(46))) }.place(24, 44, 192, 120)
            Text(Reading.amount(value(.id(45))) + "  " + Reading.offset(value(.id(46)))).font(Lettering.menlo(13))
                .foregroundStyle(tone(0xC3C7CD)).position(x: 120, y: 186)
            knob(.id(45), "amount", 66, 334, 32, tone(0xC22A15), .white, tone(0x0C0D0F), ticks: tone(0xF2EDE2), Reading.amount)
            knob(.id(46), "offset", 174, 334, 32, tone(0x25272B), .white, tone(0x0C0D0F), ticks: tone(0xF2EDE2), Reading.offset)
        default:
            let red: [Color] = [tone(0xFF8A72), tone(0xC9321A)]
            Following { VoltDisplay(value: value(.id(48))) }.place(18, 48, 204, 114)
            slider(.id(47), "amount", vertical: false, cap: .block(red), track: tone(0x8D9299), Reading.amount).place(20, 324, 200, 24)
            slider(.id(48), "offset", vertical: false, cap: .block(red), track: tone(0x8D9299), Reading.offset).place(20, 386, 200, 24)
            Text(Reading.amount(value(.id(47)))).font(Lettering.menlo(13)).foregroundStyle(tone(0xC22A15)).position(x: 194, y: 309)
            Text(Reading.offset(value(.id(48)))).font(Lettering.menlo(13)).foregroundStyle(tone(0xC22A15)).position(x: 190, y: 371)
        }
    }
}

// MARK: - Drawings that follow the settings

private struct CutoffDial: View {
    let value: Double
    var body: some View {
        Canvas { ctx, size in
            let p = Pen(ctx: ctx)
            p.box(0, 0, 200, 112, [tone(0xFFF2C9), tone(0xF0D892)], 8)
            p.ticks(100, 104, 76, 7, 30, tone(0x3A2410), from: -170, span: 160, width: 1.8)
            p.text("CUTOFF", 100, 58, Lettering.bench(15), tone(0x3A2410), tracking: 2)
            let tip = Pen.polar(100, 104, 84, -170 + 160 * value)
            p.line("M100 104L\(tip.x) \(tip.y)", tone(0xC22A15), 2.6)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .background(RoundedRectangle(cornerRadius: 11).fill(tone(0x17181B)).padding(-4))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.4)).padding(-4.5))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Points on an envelope: start, peak, start and end of the sustain, and silence, across a box of size one.
private func envelopePoints(_ v: [Double]) -> [CGPoint] {
    let attack = 0.03 + v[0] * 0.24, decay = attack + 0.04 + v[1] * 0.24, release = 0.96 - v[3] * 0.26
    return [CGPoint(x: 0, y: 1), CGPoint(x: attack, y: 0), CGPoint(x: decay, y: 1 - v[2]),
            CGPoint(x: max(decay, release), y: 1 - v[2]), CGPoint(x: 1, y: 1)]
}

private struct EnvelopeShape: View {
    let values: [Double]
    var body: some View {
        Canvas { ctx, size in
            let at = envelopePoints(values).map { CGPoint(x: 4 + $0.x * (size.width - 8), y: 3 + $0.y * (size.height - 6)) }
            func fill(_ points: [CGPoint], _ colour: Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                ctx.fill(path, with: .color(colour))
            }
            let floor = size.height - 3
            fill([at[0], at[1], CGPoint(x: at[1].x, y: floor)], tone(0xC9321A))
            fill([CGPoint(x: at[1].x, y: floor), at[1], at[2], at[3], CGPoint(x: at[3].x, y: floor)], tone(0xE8B81E))
            fill([CGPoint(x: at[3].x, y: floor), at[3], at[4]], tone(0x22509A))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct VectorEnvelope: View {
    let values: [Double]
    var body: some View {
        Canvas { ctx, size in
            let at = envelopePoints(values).map { CGPoint(x: 8 + $0.x * (size.width - 16), y: 9 + $0.y * (size.height - 18)) }
            var path = Path()
            path.addLines(at)
            var glow = ctx
            glow.addFilter(.shadow(color: tone(0x28C8FF), radius: 5))
            glow.stroke(path, with: .color(tone(0x5CF2FF)), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            for point in at[1...3] {
                ctx.fill(Path(CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)), with: .color(tone(0xFF6AD5)))
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct BlobEnvelope: View {
    let values: [Double]
    let dots: [Color]
    var body: some View {
        Canvas { ctx, size in
            let at = envelopePoints(values).map { CGPoint(x: 6 + $0.x * (size.width - 12), y: 8 + $0.y * (size.height - 14)) }
            var path = Path()
            path.move(to: at[0])
            for (a, b) in zip(at, at.dropFirst()) {
                let middle = (a.x + b.x) / 2
                path.addCurve(to: b, control1: CGPoint(x: middle, y: a.y), control2: CGPoint(x: middle, y: b.y))
            }
            path.closeSubpath()
            ctx.fill(path, with: .color(.white.opacity(0.7)))
            for (i, point) in at.dropFirst().enumerated() {
                ctx.fill(Path(ellipseIn: CGRect(x: point.x - 6, y: point.y - 6, width: 12, height: 12)), with: .color(dots[i]))
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct FilterLine: View {
    let cutoff: Double
    let resonance: Double
    let colour: Color
    var fill = true
    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            for i in 0...100 {
                let f = Double(i) / 100, d = (f - cutoff) * 9
                let level = 0.55 / (1 + exp(d * 1.6)) + resonance * 0.45 * exp(-(d * 2.1) * (d * 2.1))
                let point = CGPoint(x: size.width * CGFloat(f), y: size.height - 3 - CGFloat(level) * (size.height - 8))
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            var under = path
            under.addLine(to: CGPoint(x: size.width, y: size.height))
            under.addLine(to: CGPoint(x: 0, y: size.height))
            under.closeSubpath()
            if fill { ctx.fill(under, with: .color(colour.opacity(0.16))) }
            ctx.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: fill ? 4 : 2.4, lineJoin: .round))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct EuclidRing: View {
    let length: Int
    let hits: Int
    let turn: Int

    /// The same sum as the engine, so the ring shows what you hear.
    private func hit(_ step: Int) -> Bool {
        let i = (step + length - turn % length) % length
        return (i * min(hits, length)) % length < hits
    }

    var body: some View {
        Canvas { ctx, _ in
            let p = Pen(ctx: ctx)
            let crowd: CGFloat = length > 20 ? 0.55 : length > 12 ? 0.75 : 1
            for i in 0..<length {
                let at = Pen.polar(120, 68, 56, Double(i) / Double(length) * 360 - 90)
                if hit(i) {
                    var glow = ctx
                    glow.addFilter(.shadow(color: tone(0xFF5FA8), radius: 6))
                    Pen(ctx: glow).dot(at.x, at.y, 11 * crowd, tone(0xFF5FA8))
                    p.ring(at.x, at.y, 11 * crowd, tone(0xFFD0E4), 1.5)
                } else {
                    p.dot(at.x, at.y, 7 * crowd, tone(0x2C1A24))
                    p.ring(at.x, at.y, 7 * crowd, tone(0x6B3A52), 1.5)
                }
            }
            p.text("\(hits)/\(length)", 120, 68, Lettering.menlo(22), tone(0xFF9CC8))
        }.allowsHitTesting(false)
            .accessibilityElement(children: .ignore).accessibilityLabel("\(hits) hits in \(length) steps")
    }
}

private struct ScopeScreen: View {
    var body: some View {
        Live { ScopeTrace() }
            .onAppear { Meters.shared.watchScope(true) }
            .onDisappear { Meters.shared.watchScope(false) }
            .background(RadialGradient(colors: [tone(0x0E3A22), tone(0x03110A)], center: .center, startRadius: 0, endRadius: 120))
            .overlay {
                LinearGradient(stops: [.init(color: .white.opacity(0.1), location: 0), .init(color: .white.opacity(0.05), location: 0.4),
                                       .init(color: .clear, location: 0.402)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .background(RoundedRectangle(cornerRadius: 33).fill(tone(0x1A1D1B)).padding(-7))
            .overlay(RoundedRectangle(cornerRadius: 34).stroke(.white.opacity(0.5)).padding(-7.5))
            .allowsHitTesting(false).accessibilityLabel("Oscilloscope")
    }
}

private struct ScopeTrace: View {
    var body: some View {
        let points = Meters.shared.trace
        Canvas { ctx, size in
            let p = Pen(ctx: ctx)
            for i in 1..<10 { p.box(CGFloat(i) * 20, 0, 0.7, size.height, tone(0x3F9A63).opacity(0.45)) }
            for i in 1..<7 { p.box(0, CGFloat(i) * 20, size.width, 0.7, tone(0x3F9A63).opacity(0.45)) }
            var trace = Path()
            let middle = size.height / 2
            for n in 0..<160 {
                let x = CGFloat(n) * size.width / 160
                trace.move(to: CGPoint(x: x, y: middle - CGFloat(points[2 * n]) * middle / 6))
                trace.addLine(to: CGPoint(x: x, y: middle - CGFloat(points[2 * n + 1]) * middle / 6 + 0.6))
            }
            var glow = ctx
            glow.addFilter(.shadow(color: tone(0x4DFF88), radius: 4))
            glow.stroke(trace, with: .color(tone(0x8DFFB0)), lineWidth: 1.8)
        }
    }
}

private struct ScaleKeys: View {
    let notes: Set<Int>
    let root: Int
    var body: some View {
        Canvas { ctx, _ in
            let p = Pen(ctx: ctx)
            p.box(0, 0, 202, 86, tone(0x1C1206), 5)
            for (i, note) in [0, 2, 4, 5, 7, 9, 11].enumerated() {
                p.box(CGFloat(i) * 28 + 4, 3, 26, 80, tone(0xF7F0DC), 3)
                if notes.contains(note) { p.dot(CGFloat(i) * 28 + 17, 68, note == root ? 7 : 5, note == root ? tone(0xC22A15) : tone(0xE8703A)) }
            }
            for (join, note) in [(1, 1), (2, 3), (4, 6), (5, 8), (6, 10)] {
                p.box(CGFloat(join) * 28 - 5, 3, 17, 48, tone(0x1C1206), 2)
                if notes.contains(note) { p.dot(CGFloat(join) * 28 + 3.5, 40, note == root ? 6 : 4.5, tone(0xFF7A55)) }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct TuningGlass: View {
    let value: Double
    var body: some View {
        Canvas { ctx, size in
            let p = Pen(ctx: ctx), ink = tone(0x5A2508)
            var glass = Path()
            glass.addArc(center: CGPoint(x: 106, y: 104), radius: 100, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            glass.closeSubpath()
            ctx.fill(glass, with: .radialGradient(Gradient(colors: [tone(0xFFF3C4), tone(0xF7C765), tone(0xB5721D)]),
                                                  center: CGPoint(x: 106, y: 104), startRadius: 0, endRadius: 104))
            p.stroke(glass, tone(0xD9B25C), 4)
            p.ticks(106, 102, 72, 8, 24, ink, from: -180, span: 180, width: 1.6, big: 6)
            p.text("−12", 50, 94, Lettering.didot(14), ink)
            p.text("+12", 162, 94, Lettering.didot(14), ink)
            let tip = Pen.polar(106, 102, 88, -180 + 180 * value)
            p.line("M106 102L\(tip.x) \(tip.y)", tone(0xB01F12), 2.6)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct VoltNeedle: View {
    let value: Double
    var body: some View {
        Canvas { ctx, _ in
            let p = Pen(ctx: ctx)
            let foot = Pen.polar(96, 126, 14, -150 + 120 * value), tip = Pen.polar(96, 126, 88, -150 + 120 * value)
            p.line("M\(foot.x) \(foot.y)L\(tip.x) \(tip.y)", tone(0xC22A15), 2)
            p.box(0, 112, 192, 8, tone(0x0C0D0F))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Which segments light for each figure, and where each one is drawn.
private let figureSegments = ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg"]
private let segmentLines: [(Character, String)] = [("a", "M4 0H20"), ("b", "M22 2V18"), ("c", "M22 22V38"), ("d", "M4 40H20"),
    ("e", "M2 22V38"), ("f", "M2 2V18"), ("g", "M4 20H20")]

/// Seven-segment figures and a bar, both showing the offset.
private struct VoltDisplay: View {
    let value: Double
    var body: some View {
        let volts = (value * 2 - 1) * 2
        let tenths = Int((abs(volts) * 10).rounded())
        Canvas { ctx, _ in
            let red = tone(0xFF3B2F)
            var glow = ctx
            glow.addFilter(.shadow(color: red, radius: 4))
            func digit(_ n: Int, _ x: CGFloat) {
                for (name, d) in segmentLines {
                    let on = figureSegments[n].contains(name)
                    let path = Path(svg: d).offsetBy(dx: x, dy: 16)
                    (on ? glow : ctx).stroke(path, with: .color(red.opacity(on ? 1 : 0.13)), style: StrokeStyle(lineWidth: 4.4, lineCap: .round))
                }
            }
            let bright = Pen(ctx: glow)
            bright.line(volts < -0.04 ? "M24 36H40" : "M24 36H40M32 28V44", red, 4)
            digit(min(9, tenths / 10), 56)
            bright.dot(94, 56, 3, red)
            digit(tenths % 10, 104)
            bright.text("V", 160, 44, Lettering.futuraBold(22), red)
            let at = Int((value * 11).rounded())
            for i in 0..<12 { (i == at ? bright : Pen(ctx: ctx)).box(2 + CGFloat(i) * 17, 88, 12, 22, i == at ? red : tone(0x5B2723), 2) }
        }.allowsHitTesting(false)
            .accessibilityElement(children: .ignore).accessibilityLabel("Offset").accessibilityValue(Reading.offset(value))
    }
}

// MARK: - Sequence

private struct SequenceControls: View {
    @Environment(Studio.self) private var studio
    @State private var selected = 0
    @State private var choosing = false
    @State private var origin: Int?
    private static let names = ["Rest"] + (0..<25).map { noteNames[$0 % 12] + String(2 + $0 / 12) }
    private var bank: Int { Int(studio.rack.bank ?? 0) }

    private func id(_ step: Int) -> UInt32 { UInt32(100 + bank * 8 + step) }
    private func note(_ step: Int) -> Int { Int(studio.rack.setting(id(step))) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            NeonText(text: letters[bank], size: 23).modifier(NeonWindow()).accessibilityLabel("Bank " + letters[bank]).place(20, 48, 48, 34)
            Button { choosing = true } label: {
                NeonText(text: "STEP \(selected + 1)  \(Self.names[note(selected)].uppercased())", size: 18, spacing: 1)
                    .padding(.horizontal, 4).modifier(NeonWindow()).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Choose a note for this step")
                .popover(isPresented: $choosing) { chooser }.place(80, 48, 140, 34)
            ForEach(0..<8) { i in key(i) }
            ForEach(0..<8) { b in
                Button {
                    studio.rack.bank = UInt32(b)
                    studio.send(rack_bank(UInt32(b)))
                    studio.changed()
                } label: {
                    VStack(spacing: 4) {
                        JewelLamp(on: b == bank).frame(width: 16, height: 16)
                        Text(letters[b]).font(Lettering.bench(13)).foregroundStyle(Bake.print)
                    }.frame(width: 24, height: 42).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Bank " + letters[b]).accessibilityAddTraits(b == bank ? .isSelected : [])
                    .place(24 + CGFloat(b) * 24, 342, 24, 42)
            }
            LabelTape("BANKS", size: 12).position(x: 120, y: 404)
        }
    }

    private func key(_ i: Int) -> some View {
        let name = Self.names[note(i)]
        return bakeKey(note(i) == 0 ? "–" : name, lit: i == selected, size: 16) { selected = i }
            .highPriorityGesture(DragGesture(minimumDistance: 5).onChanged { drag in
                let start = origin ?? note(i)
                origin = start
                selected = i
                let next = min(25, max(0, start - Int((drag.translation.height / 7).rounded())))
                if next != note(i) { studio.setRack(id(i), Double(next)) }
            }.onEnded { _ in origin = nil })
            .help("Drag up or down to change the note").accessibilityLabel("Step \(i + 1) \(name)")
            .place(18 + CGFloat(i % 4) * 52, 98 + CGFloat(i / 4) * 52, 46, 42)
    }

    private var chooser: some View {
        VStack(spacing: 10) {
            deckKey("REST", lit: note(selected) == 0) { choose(0) }.frame(height: 28)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(44), spacing: 6), count: 6), spacing: 8) {
                ForEach(1..<26) { n in deckKey(Self.names[n], lit: note(selected) == n) { choose(n) }.frame(height: 28) }
            }
        }.padding(16).background(AnodisedBay()).preferredColorScheme(.dark)
    }

    private func choose(_ n: Int) {
        studio.setRack(id(selected), Double(n))
        choosing = false
    }
}

// MARK: - Conductor

/// Four clock channels. The knob turns whichever setting is lit in the list.
private struct ConductorControls: View {
    @Environment(Studio.self) private var studio
    let first: Int
    @State private var channel = 0
    @State private var chosen = 0
    private var amber: Bool { first == 0 }

    private struct Parameter {
        let name: String
        let offset: UInt32
        let range: ClosedRange<Double>
        let step: Double
        let text: (Double) -> String
    }
    private static let whole: (Double) -> String = { String(Int($0)) }
    private static let parameters = [
        Parameter(name: "Rate", offset: 0, range: 0...15, step: 1) { clockRates[Int($0)] },
        Parameter(name: "Shape", offset: 1, range: 0...5, step: 1) { clockShapes[Int($0)] },
        Parameter(name: "Level", offset: 2, range: 0...1, step: 0.01, text: Reading.percent),
        Parameter(name: "Width", offset: 3, range: 0.01...0.99, step: 0.01, text: Reading.percent),
        Parameter(name: "Phase", offset: 4, range: 0...1, step: 0.01, text: Reading.percent),
        Parameter(name: "Chance", offset: 5, range: 0...1, step: 0.01, text: Reading.percent),
        Parameter(name: "Length", offset: 6, range: 1...32, step: 1, text: whole),
        Parameter(name: "Hits", offset: 7, range: 0...32, step: 1, text: whole),
        Parameter(name: "Repeat", offset: 8, range: 0...64, step: 1, text: whole),
        Parameter(name: "Polarity", offset: 9, range: 0...1, step: 1) { $0 == 1 ? "Bipolar" : "Positive" },
        // Every channel shares one random seed, kept outside the channels.
        Parameter(name: "Seed", offset: 0, range: 0...65535, step: 1, text: whole)
    ]

    private func id(_ p: Parameter) -> UInt32 { p.name == "Seed" ? 251 : UInt32(170 + 10 * (first + channel)) + p.offset }

    var body: some View {
        let p = Self.parameters[chosen], value = studio.shownRack(id(p))
        let low = p.range.lowerBound, span = p.range.upperBound - low
        let ink = amber ? tone(0xE9EBEE) : tone(0x3A2F63), accent = amber ? tone(0xFFCF7A) : tone(0xC22A63)
        ZStack(alignment: .topLeading) {
            screen.place(20, 46, 200, 102)
            ForEach(0..<4) { i in channelKey(i).place(20 + CGFloat(i) * 51, 164, 45, 30) }
            ModuleKnob(title: p.name, value: (value - low) / span, reading: p.text(value),
                       radius: 36, face: amber ? tone(0x8D9299) : tone(0x5A4F8F), mark: .white, rim: amber ? tone(0x24262A) : tone(0x3A2F63),
                       ticks: amber ? tone(0xE9EBEE) : nil, increment: p.step / span,
                       reset: { studio.setRack(id(p), Rack.defaults[id(p)] ?? 0) }, turn: { turn(p, $0) })
                .position(x: 66, y: 268)
            Text(p.text(value)).font(lettering(15)).foregroundStyle(accent).lineLimit(1).fixedSize().position(x: 66, y: 326)
            // Three rows of a list that goes round.
            ForEach([-1, 0, 1], id: \.self) { row in
                let n = (chosen + row + Self.parameters.count) % Self.parameters.count
                Button { chosen = n } label: {
                    Text((row == 0 ? "▸ " : "   ") + styled(Self.parameters[n].name)).font(lettering(14))
                        .foregroundStyle(row == 0 ? accent : ink.opacity(0.85)).lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).help("Click a name to turn that setting").accessibilityLabel(Self.parameters[n].name)
                    .accessibilityAddTraits(row == 0 ? .isSelected : [])
                    .place(20, 366 + CGFloat(row) * 22, 104, 22)
            }
            Button { chosen = (chosen + 1) % Self.parameters.count } label: {
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(ink)
                    .frame(width: 40, height: 18).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Next setting").accessibilityLabel("Next setting").position(x: 66, y: 414)
        }
    }

    private func lettering(_ size: CGFloat) -> Font { amber ? Lettering.menlo(size) : Lettering.rounded(size) }
    private func styled(_ name: String) -> String { amber ? name.uppercased() : name.lowercased() }

    private func turn(_ p: Parameter, _ fraction: Double) {
        let raw = p.range.lowerBound + fraction * (p.range.upperBound - p.range.lowerBound)
        studio.setRack(id(p), min(p.range.upperBound, max(p.range.lowerBound, (raw / p.step).rounded() * p.step)))
    }

    private func channelKey(_ i: Int) -> some View {
        let on = i == channel
        let colours: [Color] = amber ? (on ? [tone(0xFFD58C), tone(0xE2962A)] : [tone(0x4A4D52), tone(0x313338)])
            : on ? [tone(0xFF7AA8), tone(0xC22A63)] : [.white, tone(0xCFC9E6)]
        let ink = amber ? (on ? tone(0x2A1C05) : tone(0xF2EDE2)) : on ? .white : tone(0x3A2F63)
        return Button(String(first + i + 1)) { channel = i }
            .buttonStyle(ModuleButton(colours: colours, ink: ink, font: lettering(15), radius: amber ? 4 : 14))
            .accessibilityLabel("Channel \(first + i + 1)").accessibilityAddTraits(on ? .isSelected : [])
    }

    private var screen: some View {
        let back = amber ? tone(0x0A0703) : tone(0xA9B97A), front = amber ? tone(0xFFB547) : tone(0x2A3516)
        return VStack(spacing: 0) {
            ForEach(0..<4) { i in
                let base = UInt32(170 + 10 * (first + i)), on = i == channel
                HStack {
                    Text("\(first + i + 1)  " + clockRates[Int(studio.shownRack(base))])
                    Spacer()
                    Text(clockShapes[Int(studio.shownRack(base + 1))].uppercased())
                }.font(Lettering.menlo(14)).foregroundStyle(on ? back : front).lineLimit(1).padding(.horizontal, 7).frame(height: 22)
                    .background(on ? front : .clear).contentShape(Rectangle()).onTapGesture { channel = i }
            }
        }.padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: amber ? 5 : 8).fill(back))
            .overlay(RoundedRectangle(cornerRadius: amber ? 9 : 12).strokeBorder(amber ? tone(0x0C0D0F) : tone(0x4A4663), lineWidth: 4).padding(-4))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.25)).padding(-4.5))
    }
}

// MARK: - Studio feeds

/// What each feed is sending, drawn from the instrument it comes from.
private struct StudioFeed: View {
    @Environment(Studio.self) private var studio
    let module: Module

    var body: some View {
        switch module {
        case .drums: glass { drums($0) }
        case .accents: glass { accents($0) }
        case .song: glass { song($0) }
        case .vector: vector
        default: faders
        }
    }

    private func glass(_ draw: @escaping (Pen) -> Void) -> some View {
        Canvas { ctx, _ in draw(Pen(ctx: ctx)) }.modifier(SmokedGlass()).allowsHitTesting(false).accessibilityHidden(true).place(20, 88, 200, 104)
    }

    private func drums(_ p: Pen) {
        let line = studio.kit.current, head = studio.drumHead
        // SD, CP, CH and OH, in the order of the sockets.
        for (y, row) in [1, 6, 10, 9].enumerated() {
            for i in 0..<16 {
                let on = line.on(row, i)
                p.box(12 + CGFloat(i) * 11.2, 12 + CGFloat(y) * 22, 8.4, 13, (on && head == i ? Metal.hot : Metal.lamp).opacity(on ? 1 : 0.14), 2)
            }
        }
    }

    private func accents(_ p: Pen) {
        let line = studio.pattern
        for i in 0..<line.length {
            let s = line.notes[i], x = 9 + CGFloat(i) * 11.4
            guard s.gate else { continue }
            let y = 62 - CGFloat(s.note + s.octave * 12) * 1.9
            p.box(x, y, 9, 6, s.accent ? tone(0xFFE2AE) : Metal.lamp, 2)
            let next = line.notes[(i + 1) % line.length]
            if s.slide, next.gate, i + 1 < line.length {
                p.line("M\(x + 9) \(y + 3)L\(x + 11.4) \(65 - CGFloat(next.note + next.octave * 12) * 1.9)", Metal.lamp, 2.5)
            }
            if s.accent { p.box(x, 92, 9, 5, Metal.hot, 2) }
        }
    }

    private func song(_ p: Pen) {
        let song = studio.arrangement
        guard song.bars > 0 else {
            p.text("No song order", 100, 52, mono(13), tone(0xA08A68))
            return
        }
        let colours = [tone(0x5B93BD), tone(0x8FB02A), tone(0xE8A02C), tone(0xA184EE), tone(0xE8603F), tone(0x3FB0B8)]
        let scale = 184 / CGFloat(song.bars)
        var bar = 0
        for (i, section) in song.order.enumerated() {
            let x = 8 + CGFloat(bar) * scale, width = max(1, CGFloat(song.sections[section].bars) * scale - 2)
            let playing = studio.running && song.mode == .song && studio.hasPart && studio.orderIndex == i
            p.box(x, 14, width, 40, colours[section % colours.count].opacity(playing ? 1 : 0.4), 3)
            p.box(x, 14, width, 4, colours[section % colours.count], 2)
            p.fill("M\(x) 62L\(x + 10) 67L\(x) 72Z", Metal.lamp)
            p.box(x, 62, 2, 28, Metal.lamp)
            bar += song.sections[section].bars
        }
    }

    private var vector: some View {
        let kit = studio.vectorKit, line = kit.current
        let head = studio.playingVector == kit.bank && studio.globalStep >= 0 ? studio.globalStep % line.length : -1
        return ZStack(alignment: .topLeading) {
            ForEach(0..<4) { i in
                let lit = head >= 0 && line.on([0, 1, 6, 7][i], head)
                Circle().fill(RadialGradient(colors: lit ? [tone(0xFFE0B0), tone(0xEE8A3C), tone(0xA94A12)] : [tone(0xFFFBEC), tone(0xEFDFB4), tone(0xB99A5E)],
                                             center: UnitPoint(x: 0.38, y: 0.26), startRadius: 0, endRadius: 30))
                    .padding(4).background(Circle().fill(tone(0xC9CDD2)).shadow(color: .black.opacity(0.45), radius: 3, y: 4))
                    .frame(width: 46, height: 46).position(x: 36 + CGFloat(i) * 56, y: 114)
                LabelTape(["BD", "SD", "CP", "CH"][i], size: 12).position(x: 36 + CGFloat(i) * 56, y: 158)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Orbit-1's source and filter faders, for show.
    private var faders: some View {
        Canvas { ctx, _ in
            let p = Pen(ctx: ctx)
            for (i, id) in [8, 9, 12, 13, 14].enumerated() {
                let x = 40 + CGFloat(i) * 40, y = 82 + CGFloat(1 - min(1, max(0, studio.shownOrbit(id + 10)))) * 87
                p.box(x - 3, 82, 6, 104, .black, 3)
                p.box(x - 15, y + 3, 30, 17, tone(0xA58A58), 4)
                p.box(x - 15, y, 30, 17, [tone(0xFBF0D3), tone(0xE3CF9F)], 4)
                p.box(x - 12, y + 7.5, 24, 2, Bake.brown)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
