import SwiftUI

// The fronts of the insert pedals after Squeeze, and the shelf you pick one from.
// Squeeze and the master effects are in MixerPanel.swift.

enum PedalChoice: CaseIterable {
    case squeeze, scorch, swirl
    var title: String {
        switch self { case .squeeze: "Squeeze"; case .scorch: "Scorch"; case .swirl: "Swirl" }
    }
    var job: String {
        switch self { case .squeeze: "compressor"; case .scorch: "overdrive"; case .swirl: "phaser" }
    }
    var name: Text {
        switch self {
        case .squeeze: Text("SQUEEZE").font(.system(size: 18, weight: .bold).width(.expanded)).foregroundStyle(.white)
        case .scorch: Text("Scorch").font(Lettering.script(24)).foregroundStyle(tone(0xFDF6E2))
        case .swirl: Text("swirl").font(Lettering.slab(22)).foregroundStyle(tone(0xFFF1D6))
        }
    }
    var paint: LinearGradient {
        switch self {
        case .squeeze: LinearGradient(colors: [tone(0x39789B), tone(0x1C4660)], startPoint: .top, endPoint: .bottom)
        case .scorch: LinearGradient(colors: [tone(0x7D1F22), tone(0x4D0F14)], startPoint: .top, endPoint: .bottom)
        case .swirl: LinearGradient(colors: [tone(0xFF7A3D), tone(0xF04F78), tone(0x7A3FB0)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

/// Fills an empty slot: one key for each pedal, painted like the pedal itself.
struct PedalShelf: View {
    let slot: Int
    let choose: (PedalChoice) -> Void
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.14)))
            Text("SLOT \(slot + 1) IS EMPTY. PICK A PEDAL").font(mono(13)).tracking(1).foregroundStyle(Metal.glassText)
                .place(0, 12, 520, 20)
            ForEach(Array(PedalChoice.allCases.enumerated()), id: \.offset) { i, pedal in
                Button { choose(pedal) } label: {
                    VStack(spacing: 8) {
                        HStack(spacing: 12) { ForEach(0..<4) { n in MiniKnob(turn: Double(n)) } }
                        pedal.name.lineLimit(1).fixedSize().frame(height: 28)
                        Text(pedal.job).font(mono(12)).foregroundStyle(.white.opacity(0.92))
                    }
                }.buttonStyle(PedalKey(paint: pedal.paint)).help("Add \(pedal.title), \(pedal.job == "overdrive" ? "an" : "a") \(pedal.job)")
                    .accessibilityLabel("Add " + pedal.title).place(26 + CGFloat(i) * 162, 44, 144, 112)
            }
        }
    }
}

private struct MiniKnob: View {
    let turn: Double
    var body: some View {
        Circle().fill(tone(0xF3E3BD)).overlay(Circle().strokeBorder(tone(0x1D1A16), lineWidth: 2))
            .overlay(alignment: .top) { Rectangle().fill(tone(0x2A1C14)).frame(width: 2, height: 8).offset(y: 1) }
            .rotationEffect(.degrees(-40 + turn * 35)).frame(width: 20, height: 20).shadow(color: .black.opacity(0.4), radius: 1, y: 2)
    }
}

private struct PedalKey: ButtonStyle {
    let paint: LinearGradient
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        return configuration.label.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(paint))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center)))
            .offset(y: configuration.isPressed ? 4 : 0)
            .background(shape.fill(tone(0x0F1012)).offset(y: 5).shadow(color: .black.opacity(0.5), radius: 5, y: 4))
            .contentShape(Rectangle())
    }
}

/// Four screws over any paint.
private struct Screws: View {
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<4) { i in
                PanelScrew(angle: Double(25 + i * 40))
                    .position(x: i % 2 == 0 ? 11 : geo.size.width - 11, y: i < 2 ? 11 : geo.size.height - 11)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// A row of four knobs with a name and value under each.
private struct PedalKnobs: View {
    let pedal: Pedal
    let titles: [String]
    let readings: [String]
    let face: Color
    let mark: Color
    let rim: Color
    let ticks: Color
    let ink: Color
    let read: Color
    var steps = 0.01
    let edit: ((inout Pedal) -> Void) -> Void

    var body: some View {
        let initial = Pedal(pedal.kind).knobs
        ForEach(0..<4) { i in
            let x = 60 + CGFloat(i) * 82
            ModuleKnob(title: titles[i], value: pedal.knobs[i], reading: readings[i], radius: 23, face: face, mark: mark, rim: rim,
                       ticks: ticks, increment: i == 0 ? steps : 0.01,
                       reset: { edit { $0.knobs[i] = initial[i] } }, turn: { next in edit { $0.knobs[i] = next } })
                .position(x: x, y: 86)
            VStack(spacing: 0) {
                Text(titles[i]).foregroundStyle(ink)
                Text(readings[i]).foregroundStyle(read)
            }.font(condensed(14)).lineLimit(1).fixedSize().position(x: x, y: 136).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

// MARK: - Scorch

struct ScorchUnit: View {
    let p: Pedal
    let meter: Int
    let edit: ((inout Pedal) -> Void) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            GrilleCloth().clipShape(RoundedRectangle(cornerRadius: 8))
                .shadow(color: .black.opacity(0.6), radius: 6, y: 6)
            RoundedRectangle(cornerRadius: 6)
                .fill(LinearGradient(colors: [tone(0x7D1F22), tone(0x4D0F14)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .clear],
                                                                                       startPoint: .top, endPoint: .center)))
                .shadow(color: .black.opacity(0.4), radius: 2, y: 2).place(14, 46, 348, 118)
            Text("Scorch").font(Lettering.script(30)).foregroundStyle(tone(0x4D0F14)).lineLimit(1).fixedSize()
                .frame(width: 200, alignment: .leading).place(30, 6, 200, 38)
            UnitLamp(name: "Scorch", on: p.on, colour: tone(0xFF5A2A)) { edit { $0.on.toggle() } }.place(320, 7, 34, 34)
            PedalKnobs(pedal: p, titles: ["Drive", "Tone", "Mix", "Level"],
                       readings: [Reading.percent(p.knobs[0]), Reading.percent(p.knobs[1]), Reading.percent(p.knobs[2]),
                                  String(format: "%+.1f dB", p.knobs[3] * 24 - 12)],
                       face: tone(0xF3E3BD), mark: tone(0x4D0F14), rim: tone(0xC49A45), ticks: tone(0xF3E3BD),
                       ink: Bake.print, read: tone(0xFFCF7A), edit: edit)
            Valves(on: p.on, drive: p.knobs[0], meter: meter).place(376, 14, 120, 68)
            Text("VALVES").font(condensed(15, .bold)).tracking(3).foregroundStyle(tone(0x4D0F14)).place(376, 96, 120, 20)
            deckKey("REMOVE") { edit { $0 = Pedal() } }.accessibilityLabel("Remove Scorch").place(376, 132, 120, 26)
            Screws()
        }
    }
}

private struct GrilleCloth: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tone(0xC9A368)))
            var dark = Path(), light = Path()
            for i in stride(from: -size.height, to: size.width, by: 8) {
                dark.move(to: CGPoint(x: i, y: size.height))
                dark.addLine(to: CGPoint(x: i + size.height, y: 0))
                light.move(to: CGPoint(x: i, y: 0))
                light.addLine(to: CGPoint(x: i + size.height, y: size.height))
            }
            ctx.stroke(dark, with: .color(tone(0x6D4A26).opacity(0.38)), lineWidth: 2)
            ctx.stroke(light, with: .color(tone(0xFFF3D0).opacity(0.25)), lineWidth: 1)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Three valves. They warm up with Drive and flare with the sound going through them.
private struct Valves: View {
    let on: Bool
    let drive: Double
    let meter: Int
    var body: some View {
        Live { ValveGlow(on: on, drive: drive, meter: meter) }
        .background(LinearGradient(colors: [tone(0x120A07), tone(0x2A120A)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .background(RoundedRectangle(cornerRadius: 8).fill(tone(0x1A1412)).padding(-3))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct ValveGlow: View {
    let on: Bool
    let drive: Double
    let meter: Int
    var body: some View {
        let glow = on ? 0.18 + 0.42 * drive + 0.4 * Meters.shared(.heat(meter)) : 0
        Canvas { ctx, size in
            let pen = Pen(ctx: ctx)
            for (i, share) in [1.0, 0.85, 1.0].enumerated() {
                let x = 24 + CGFloat(i) * 36
                ctx.fill(Path(ellipseIn: CGRect(x: x - 27, y: 17, width: 54, height: 54)), with: .radialGradient(
                    Gradient(colors: [tone(0xFFF2C0), tone(0xFF9A2E), tone(0xFF4A10).opacity(0)].map { $0.opacity(glow * share) }),
                    center: CGPoint(x: x, y: 44), startRadius: 0, endRadius: 27))
                let glass = Path(svg: "M\(x - 11) 60V24C\(x - 11) 10 \(x + 11) 10 \(x + 11) 24V60Z")
                ctx.fill(glass, with: .color(tone(0xFFE6C8).opacity(0.13)))
                ctx.stroke(glass, with: .color(tone(0xFFF0DC).opacity(0.6)), lineWidth: 1.4)
                pen.line("M\(x - 5) 56V32H\(x + 5)V56M\(x) 32V22", glow > 0 ? tone(0xFFCF7A) : tone(0x6A5A48), 1.6)
                pen.box(x - 12, 58, 24, 7, tone(0x2A2320))
            }
        }
    }
}

// MARK: - Swirl

struct SwirlUnit: View {
    let p: Pedal
    let meter: Int
    let edit: ((inout Pedal) -> Void) -> Void
    private let plum = tone(0x260E40)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Stripes().clipShape(RoundedRectangle(cornerRadius: 8)).shadow(color: .black.opacity(0.6), radius: 6, y: 6)
            Capsule().fill(plum.opacity(0.86)).place(22, 7, 140, 34)
            RoundedRectangle(cornerRadius: 18).fill(plum.opacity(0.86)).place(14, 46, 348, 118)
            Text("swirl").font(Lettering.slab(25)).foregroundStyle(tone(0xFFD98A)).lineLimit(1).fixedSize()
                .frame(width: 120, alignment: .leading).place(38, 6, 120, 34)
            UnitLamp(name: "Swirl", on: p.on, colour: tone(0xFFC145)) { edit { $0.on.toggle() } }.place(320, 7, 34, 34)
            PedalKnobs(pedal: p, titles: ["rate", "depth", "feedback", "mix"],
                       readings: [p.rate, Reading.percent(p.knobs[1]), Reading.percent(p.knobs[2]), Reading.percent(p.knobs[3])],
                       face: tone(0xFFF1D6), mark: tone(0xF04F78), rim: tone(0x7A3FB0), ticks: tone(0xFFD98A),
                       ink: tone(0xFFF1D6), read: tone(0xFFC145), steps: p.follow ? 1.0 / 7 : 0.01, edit: edit)
            Notches(on: p.on, depth: p.knobs[1], mix: p.knobs[3], meter: meter).place(376, 14, 120, 64)
            deckKey("TEMPO", lit: p.follow) { edit { $0.follow = true } }.help("Keep time with the song").place(376, 92, 58, 26)
            deckKey("FREE", lit: !p.follow) { edit { $0.follow = false } }.help("Sweep at its own speed").place(438, 92, 58, 26)
            deckKey("REMOVE") { edit { $0 = Pedal() } }.accessibilityLabel("Remove Swirl").place(376, 132, 120, 26)
            Screws()
        }
    }
}

private struct Stripes: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tone(0x3B1A5E)))
            let paints = [tone(0xFF7A3D), tone(0xFFC145), tone(0xF04F78), tone(0x7A3FB0), tone(0x3B1A5E)]
            for j in -3..<10 {
                let up = CGFloat(j) * 26
                var wave = Path()
                wave.move(to: CGPoint(x: -20, y: 220 - up))
                wave.addCurve(to: CGPoint(x: 280, y: 96 - up), control1: CGPoint(x: 110, y: 250 - up), control2: CGPoint(x: 150, y: 60 - up))
                wave.addCurve(to: CGPoint(x: 560, y: 110 - up), control1: CGPoint(x: 410, y: 132 - up), control2: CGPoint(x: 440, y: 220 - up))
                ctx.stroke(wave, with: .color(paints[(j + 5) % 5]), lineWidth: 27)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The four notches on each side, drawn from where the engine says the sweep is.
private struct Notches: View {
    let on: Bool
    let depth: Double
    let mix: Double
    let meter: Int
    var body: some View {
        Live { NotchCurves(on: on, depth: depth, mix: mix, meter: meter) }
        .background(tone(0x1C0A30)).clipShape(RoundedRectangle(cornerRadius: 32))
        .background(RoundedRectangle(cornerRadius: 35).fill(tone(0x260E40)).padding(-3))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct NotchCurves: View {
    let on: Bool
    let depth: Double
    let mix: Double
    let meter: Int

    private func curve(_ size: CGSize, _ phase: Double) -> Path {
        // Octaves either side of the middle, for eight equal stages.
        let shift = 2.6 * depth * sin(2 * Double.pi * phase)
        let cut = 1 - abs(mix * 2 - 1)
        var path = Path()
        for i in 0...100 {
            let octave = Double(i) / 100 * 10.8 - 5.4
            var level = 0.0
            for notch in [-2.33, -0.58, 0.58, 2.33] {
                let away = (octave - notch - shift) / 0.32
                level += exp(-away * away)
            }
            let point = CGPoint(x: size.width * CGFloat(i) / 100, y: 12 + (size.height - 22) * CGFloat(min(1, level) * cut))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    var body: some View {
        let phase = Meters.shared(.sweep(meter))
        Canvas { ctx, size in
            ctx.stroke(curve(size, phase + 0.25), with: .color(tone(0xF04F78).opacity(on ? 0.9 : 0.25)), lineWidth: 1.4)
            ctx.stroke(curve(size, phase), with: .color(tone(0xFFC145).opacity(on ? 1 : 0.3)),
                       style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
        }
    }
}
