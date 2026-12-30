import SwiftUI

// The painted part of each module. The name on the front matches the menus and the lessons. It takes only the module's name, so SwiftUI can leave it
// alone while knobs turn. Anything that follows a setting is in RackControls.swift.

private let black = tone(0x15160F)
private let steelInk = tone(0x2A2C30)

extension Module {
    var socketStyle: SocketStyle {
        let bone = tone(0xF2EDE2), cream = tone(0xFDF6E2), dark = tone(0x26282C)
        return switch self {
        case .studio, .drums, .accents: SocketStyle(ink: steelInk, font: { mono($0) }, size: 14, plate: dark, plateInk: bone)
        case .output: SocketStyle(ink: steelInk, font: { mono($0) }, size: 14)
        case .oscillator: SocketStyle(ink: .white, font: Lettering.tech, size: 13, metal: .black, plate: tone(0xC9561F))
        case .filter, .sequence: SocketStyle(ink: cream, font: Lettering.bench, size: 18, metal: .brass, plate: .black.opacity(0.35))
        case .amp: SocketStyle(ink: tone(0x22201C), font: Lettering.futura, size: 16, plate: tone(0xE8B81E), letters: .lower)
        case .clock: SocketStyle(ink: tone(0xE9EBEE), font: Lettering.menlo, size: 18, plate: tone(0x1A1B1E))
        case .euclid: SocketStyle(ink: tone(0xFFD0E4), font: Lettering.tech, size: 13, metal: .black, plate: tone(0x4A1F36))
        case .scope: SocketStyle(ink: tone(0x1D2A22), font: Lettering.bench, size: 18)
        case .quant: SocketStyle(ink: tone(0x2A1A05), font: Lettering.futura, size: 16, metal: .brass, plate: tone(0x2A1A05), plateInk: tone(0xF7F0DC), letters: .asWritten)
        case .vcoB: SocketStyle(ink: .white, font: Lettering.menlo, size: 14, plate: .white.opacity(0.16))
        case .vcoC: SocketStyle(ink: tone(0xF3DCA0), font: Lettering.didot, size: 17, metal: .brass, plate: .black.opacity(0.3), letters: .asWritten)
        case .vcoD: SocketStyle(ink: tone(0xF2F5EE), font: Lettering.menlo, size: 14, metal: .brass, plate: tone(0x041E0E).opacity(0.75))
        case .noise: SocketStyle(ink: .white, font: Lettering.futura, size: 15, plate: tone(0x1C1E21))
        case .sampleA: SocketStyle(ink: .white, font: Lettering.futura, size: 16, plate: .black.opacity(0.35))
        case .sampleB: SocketStyle(ink: tone(0x1C1E21), font: Lettering.futura, size: 16, plate: tone(0x1C1E21).opacity(0.14))
        case .ampB: SocketStyle(ink: tone(0xE8DFB4), font: Lettering.impact, size: 16, metal: .black, plate: .black.opacity(0.35))
        case .ampC: SocketStyle(ink: tone(0x5A1240), font: Lettering.rounded, size: 16, plate: .white.opacity(0.5), letters: .lower)
        case .ampD: SocketStyle(ink: tone(0xD9C9FF), font: Lettering.tech, size: 13, metal: .black, plate: tone(0x5A46A8).opacity(0.55))
        case .filterB: SocketStyle(ink: tone(0x2C1206), font: Lettering.futura, size: 16, metal: .brass, plate: tone(0x2C1206).opacity(0.22))
        case .filterC: SocketStyle(ink: black, font: Lettering.impact, size: 18, plate: black.opacity(0.16))
        case .mix: SocketStyle(ink: tone(0x1C1E21), font: Lettering.futura, size: 17, plate: tone(0x1C1E21).opacity(0.1))
        case .mixB: SocketStyle(ink: tone(0xF3E3C0), font: Lettering.didot, size: 18, metal: .brass, plate: .black.opacity(0.35), letters: .asWritten)
        case .mixC: SocketStyle(ink: tone(0x5B2412), font: Lettering.rounded, size: 17, plate: tone(0xFFF6E0).opacity(0.75), letters: .lower)
        case .lfoB: SocketStyle(ink: tone(0xF4ECC8), font: Lettering.didot, size: 18, metal: .brass, plate: tone(0x8FA0D8).opacity(0.25), letters: .asWritten)
        case .lfoC: SocketStyle(ink: tone(0x0C4C69), font: Lettering.rounded, size: 17, plate: .white.opacity(0.6), letters: .lower)
        case .slew: SocketStyle(ink: .white, font: Lettering.futura, size: 16, plate: .black.opacity(0.35))
        case .slewB: SocketStyle(ink: tone(0xF3F1E4), font: Lettering.chalk, size: 15, metal: .brass, plate: .white.opacity(0.12), letters: .lower)
        case .slewC: SocketStyle(ink: tone(0xF3DCA0), font: Lettering.copperplate, size: 17, metal: .brass, plate: tone(0xD9B25C).opacity(0.18), letters: .asWritten)
        case .voltageA: SocketStyle(ink: bone, font: Lettering.futura, size: 16, plate: .white.opacity(0.14))
        case .voltageB: SocketStyle(ink: steelInk, font: Lettering.rounded, size: 16, plate: steelInk.opacity(0.12), letters: .lower)
        case .logic: SocketStyle(ink: tone(0x5A3E28), font: Lettering.menlo, size: 15, plate: tone(0x5A3E28).opacity(0.14))
        case .toggle: SocketStyle(ink: tone(0xF3EFE2), font: Lettering.typewriter, size: 16, metal: .brass, plate: .black.opacity(0.32), letters: .asWritten)
        case .hold: SocketStyle(ink: tone(0xF1F2F4), font: Lettering.futura, size: 15, plate: .white.opacity(0.16))
        case .clockB: SocketStyle(ink: tone(0x3A2F63), font: Lettering.rounded, size: 18, plate: .white.opacity(0.55))
        case .vector: SocketStyle(ink: cream, font: Lettering.bench, size: 19, metal: .brass, plate: .black.opacity(0.35))
        case .external: SocketStyle(ink: cream, font: Lettering.bench, size: 16, metal: .brass, plate: .black.opacity(0.35))
        case .song: SocketStyle(ink: bone, font: { mono($0) }, size: 14, plate: tone(0x0F1012))
        }
    }
}

struct ModuleArt: View {
    let module: Module

    var body: some View {
        ZStack(alignment: .topLeading) {
            surface
            Canvas { ctx, _ in draw(Pen(ctx: ctx)) }
            ForEach(0..<4) { i in
                let x: CGFloat = i % 2 == 0 ? 12.5 : 227.5, y: CGFloat = i < 2 ? 12.5 : 445.5
                Group {
                    if module.socketStyle.metal == .brass { BrassScrew(angle: Double(30 + i * 47)).scaleEffect(0.75) }
                    else { PanelScrew(angle: Double(30 + i * 47)) }
                }.position(x: x, y: y)
            }
            // The family colour, for finding your way around.
            Capsule().fill(module.family.colour).overlay(Capsule().strokeBorder(.black.opacity(0.35)))
                .frame(width: 52, height: 6).position(x: 120, y: 445)
        }
        .frame(width: Module.size.width, height: Module.size.height)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func paint(_ top: UInt32, _ bottom: UInt32) -> LinearGradient {
        LinearGradient(colors: [tone(top), tone(bottom)], startPoint: .top, endPoint: .bottom)
    }

    @ViewBuilder private var surface: some View {
        switch module {
        case .studio, .output, .drums, .accents: BrushedPlate()
        case .song: AnodisedBay()
        case .oscillator: paint(0x25272B, 0x131417)
        case .filter: EnamelFace(top: tone(0x5D8F3C), bottom: tone(0x33591E))
        case .amp: paint(0xF7F1E0, 0xE3D9BF)
        case .sequence, .vector: EnamelFace(top: tone(0x4A7FA6), bottom: tone(0x234A69))
        case .euclid: tone(0x0C0B0E)
        case .clock: paint(0x5B626C, 0x343941)
        case .scope: paint(0xB9C4B2, 0x8A9A86)
        case .quant: Brushed(top: tone(0xE8C982), bottom: tone(0xB18A42))
        case .vcoB: paint(0x2A62B4, 0x173F80)
        case .vcoC: paint(0x82202A, 0x4A0D14)
        case .vcoD: paint(0x14693A, 0x0A4425)
        case .noise: paint(0xB7BCC3, 0x868C95)
        case .sampleA: paint(0xD9682B, 0x8F3A10)
        case .sampleB: Brushed(top: tone(0xDFE1E4), bottom: tone(0xADB2B9))
        case .ampB: paint(0x6D7346, 0x434826)
        case .ampC: paint(0xFFC4DE, 0xF08BB8)
        case .ampD: paint(0x241A4A, 0x0D0820)
        case .filterB: Brushed(top: tone(0xEBA97D), bottom: tone(0xA85C30))
        case .filterC: paint(0xFFE23A, 0xF0B800)
        case .mix: paint(0xFBFAF6, 0xDFDDD4)
        case .mixB: Oak(top: tone(0xA8683A), bottom: tone(0x6B3B1C))
        case .mixC: paint(0xFBEFCF, 0xEEDAA6)
        case .lfoB: paint(0x0E1738, 0x26356F)
        case .lfoC: paint(0xD6F3F4, 0xAEE4E8)
        case .slew: LinearGradient(stops: [.init(color: tone(0xFFE2B8), location: 0), .init(color: tone(0xF4B38A), location: 0.26),
                                           .init(color: tone(0xC9A7B8), location: 0.4), .init(color: tone(0x7FA4C6), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
        case .slewB: paint(0x2F5B4A, 0x1F4034)
        case .slewC: paint(0x241F16, 0x0E0C08)
        case .voltageA: Speckled(top: tone(0x34363B), bottom: tone(0x1E2023))
        case .voltageB: paint(0xECEEF0, 0xC4C8CD)
        case .logic: paint(0xE8DCC0, 0xCBB98F)
        case .toggle: paint(0x2B5A44, 0x173427)
        case .hold: Speckled(top: tone(0x2C2A2A), bottom: tone(0x191717))
        case .clockB: paint(0xD8D2EE, 0xA79DCB)
        case .external:
            VStack(spacing: 0) {
                EnamelFace(top: tone(0xA5492F), bottom: tone(0x642414)).frame(height: 310)
                Rectangle().fill(.black.opacity(0.5)).frame(height: 2)
                EnamelFace(top: tone(0x87486B), bottom: tone(0x4A2039))
            }
        }
    }

    private func draw(_ p: Pen) {
        switch module {
        case .studio: studio(p)
        case .oscillator: oscillator(p)
        case .filter: filter(p)
        case .amp: amp(p)
        case .output: output(p)
        case .sequence: sequence(p)
        case .euclid: euclid(p)
        case .clock: clock(p)
        case .scope: scope(p)
        case .quant: quant(p)
        case .vcoB: blueprint(p)
        case .vcoC: valveRadio(p)
        case .vcoD: circuitBoard(p)
        case .noise: television(p)
        case .sampleA: cassette(p)
        case .sampleB: turntable(p)
        case .ampB: fieldRadio(p)
        case .ampC: bubblegum(p)
        case .ampD: vectorScreen(p)
        case .filterB: copper(p)
        case .filterC: warning(p)
        case .mix: inks(p)
        case .mixB: hiFi(p)
        case .mixC: stripes(p)
        case .lfoB: moon(p)
        case .lfoC: sea(p)
        case .slew: mountain(p)
        case .slewB: blackboard(p)
        case .slewC: deco(p)
        case .voltageA: voltmeter(p)
        case .voltageB: digital(p)
        case .logic: computer(p)
        case .toggle: railway(p)
        case .hold: camera(p)
        case .clockB: handheld(p)
        case .drums: plate(p, "PULSAR-16", 0x6F8A17, 0x46590C, "DRUM GATES", from: "⌘1")
        case .accents: plate(p, "ACCENTS", 0x1C716A, 0x0F4A46, "SQUELCH-03 + BAR", from: "⌘3")
        case .song: plate(p, "SONG + V9", 0x4A4D52, 0x1D1E21, "SECTION + HAT", from: "⌘8", ink: tone(0xF2EDE2))
        case .vector: vector(p)
        case .external: external(p)
        }
    }

    // MARK: The first ten

    private func arrow(_ p: Pen, _ y: CGFloat, _ colour: Color) {
        p.line("M18 \(y)H92M82 \(y - 8)L92 \(y)L82 \(y + 8)", colour, 2.5)
    }

    private func studio(_ p: Pen) {
        p.text("STUDIO CV", 120, 25, Lettering.tech(18), steelInk, tracking: 1)
        p.text("LFO RATE", 120, 168, mono(12), steelInk, tracking: 2)
        p.text("FROM THE", 18, 307, mono(12), steelInk, tracking: 1, anchor: .leading)
        p.text("STUDIO", 18, 324, mono(12), steelInk, tracking: 1, anchor: .leading)
        arrow(p, 346, steelInk)
    }

    private func oscillator(_ p: Pen) {
        p.text("VCO A", 120, 25, Lettering.tech(18), .white, tracking: 1)
        p.line("M14 46H226", tone(0xE8761E), 3)
        p.ring(120, 122, 66, .white.opacity(0.5), 1.5)
        p.text("TUNE", 120, 203, Lettering.tech(13), .white, tracking: 1)
        p.line("M28 340V308L58 340V308L88 340V308L118 340M28 396V368H48V396H68V368H88V396H108V368H118", tone(0xE8761E), 2.5)
    }

    private func filter(_ p: Pen) {
        p.text("FILTER", 120, 24, Lettering.bench(27), Bake.print, tracking: 6)
        p.text("RES", 172, 199, Lettering.bench(16), Bake.print, tracking: 2, anchor: .trailing)
    }

    private func amp(_ p: Pen) {
        p.text("env + vca", 120, 25, Lettering.futuraBold(20), tone(0x22201C))
        for (i, name) in ["attack", "decay", "sustain", "release"].enumerated() {
            p.text(name, 36 + CGFloat(i) * 56, 182, Lettering.futura(13), tone(0x22201C))
        }
    }

    private func output(_ p: Pen) {
        p.text("OUTPUT", 120, 25, Lettering.tech(18), steelInk, tracking: 1)
        p.text("OUT 1", 158, 283, mono(12), steelInk, tracking: 1)
        p.text("OUT 2", 158, 381, mono(12), steelInk, tracking: 1)
    }

    private func sequence(_ p: Pen) { p.text("SEQUENCE", 120, 24, Lettering.bench(25), Bake.print, tracking: 5) }

    private func euclid(_ p: Pen) {
        p.fill("M150 0H240V230L86 458H-60Z", .white.opacity(0.05))
        p.text("EUCLIDEAN", 120, 25, Lettering.tech(17), tone(0xFFD0E4), tracking: 2)
        p.ring(120, 112, 56, tone(0x6B3A52), 1)
        for (i, name) in ["LENGTH", "HITS", "ROTATE"].enumerated() {
            p.text(name, 46 + CGFloat(i) * 74, 391, Lettering.tech(10), tone(0xFFD0E4))
        }
    }

    private func clock(_ p: Pen) {
        for i in stride(from: 0, to: 458, by: 3) { p.box(0, CGFloat(i), 240, 1, .white.opacity(0.03)) }
        p.text("CONDUCTOR 1–4", 120, 25, Lettering.menlo(17), tone(0xE9EBEE))
    }

    private func scope(_ p: Pen) {
        p.text("SCOPE", 120, 25, Lettering.bench(22), tone(0x1D2A22), tracking: 3)
        p.text("TIME BASE", 150, 348, Lettering.bench(15), tone(0x1D2A22), tracking: 1)
        for i in 0..<10 { p.box(32 + CGFloat(i) * 18, 394, 8, 26, tone(0x1D2A22), 4) }
    }

    private func quant(_ p: Pen) {
        p.text("Quantiser", 120, 26, Lettering.didot(24), tone(0x2A1A05), tracking: 1)
        p.line("M26 200H56V186H80V161H104V153H136V165H160V180H184V183H214", tone(0x2A1A05), 2.5)
        p.line("M26 200C70 200 80 153 120 153C160 153 170 194 214 176", tone(0x2A1A05).opacity(0.5), 1.5)
    }

    // MARK: Voices

    private func blueprint(_ p: Pen) {
        for i in 0...20 { p.box(CGFloat(i) * 12, 0, 0.5, 458, .white.opacity(0.2)) }
        for i in 0...38 { p.box(0, CGFloat(i) * 12, 240, 0.5, .white.opacity(0.2)) }
        p.frame(10, 10, 220, 438, .white.opacity(0.7), 1.2)
        p.line("M10 40H230M120 52V206M36 126H204", .white.opacity(0.6), 0.8, dash: [8, 3, 2, 3])
        p.ring(120, 126, 62, .white, 1.2)
        p.ticks(120, 126, 62, 6, 24, .white)
        p.line("M184 126L210 86H228", .white, 1)
        p.text("VCO B", 120, 26, Lettering.menlo(16), .white, tracking: 2)
        p.text("±12 st", 228, 77, Lettering.menlo(12), .white, anchor: .trailing)
        p.text("TUNE", 20, 199, Lettering.menlo(13), .white, tracking: 1, anchor: .leading)
        p.line("M30 372L70 332V372L110 332V372L150 332V372L190 332V372", .white, 1.6)
        p.line("M30 424V390H60V424H90V390H120V424H150V390H180V424H210", .white, 1.6)
        p.text("SHEET 2", 222, 434, Lettering.menlo(10), .white, anchor: .trailing)
    }

    private func valveRadio(_ p: Pen) {
        let gold = tone(0xF3DCA0)
        p.box(0, 0, 240, 150, [.white.opacity(0.16), .clear])
        p.text("VCO C", 120, 25, Lettering.didot(23), gold)
        for i in 0..<7 {
            p.box(26, 338 + CGFloat(i) * 13, 188, 6, tone(0x2A0508), 3)
            p.box(26, 344 + CGFloat(i) * 13, 188, 1, tone(0xC0535A).opacity(0.5))
        }
        p.text("Tuning", 190, 203, Lettering.didot(16), gold)
    }

    private func circuitBoard(_ p: Pen) {
        let ink = tone(0xF2F5EE)
        for trace in ["M30 60H70L90 80V96", "M210 58H176L156 78V92", "M14 236V190L46 158H76", "M208 236V196L176 164H164",
                      "M208 285H184L150 251V166", "M60 340V380L90 410H150", "M190 330V372L166 396V430", "M120 340V452", "M30 420H76L96 440"] {
            p.line(trace, tone(0x3FAE62).opacity(0.8), 3)
        }
        for (x, y) in [(30, 60), (210, 58), (60, 340), (150, 410), (190, 330), (166, 430), (120, 340), (30, 420), (96, 440)] as [(CGFloat, CGFloat)] {
            p.dot(x, y, 5, tone(0xD9B25C))
            p.dot(x, y, 2, tone(0x08210F))
        }
        for i in 0..<7 {
            p.box(86 + CGFloat(i) * 11, 343, 5, 7, tone(0xC9CDD2))
            p.box(86 + CGFloat(i) * 11, 388, 5, 7, tone(0xC9CDD2))
        }
        p.box(78, 350, 84, 38, tone(0x141518), 3)
        p.dot(86, 369, 3, tone(0x3A3C41))
        p.text("VCO-D", 124, 369, Lettering.menlo(12), tone(0xC9CDD2))
        p.ring(120, 122, 50, ink, 1.5, dash: [4, 4])
        p.ticks(120, 122, 50, 7, 12, ink, big: 6)
        p.text("VCO D", 120, 25, Lettering.menlo(18), ink, tracking: 2)
        p.text("R1 TUNE", 20, 195, Lettering.menlo(12), ink, anchor: .leading)
    }

    private func television(_ p: Pen) {
        let ink = tone(0x1C1E21)
        p.text("NOISE", 120, 25, Lettering.impact(22), ink, tracking: 6)
        p.box(12, 40, 216, 144, tone(0xCFD3D8), 40)
        p.box(14, 42, 212, 140, tone(0x101113), 38)
        var screen = p.ctx
        screen.clip(to: Path(roundedRect: CGRect(x: 22, y: 50, width: 196, height: 124), cornerRadius: 30))
        let glass = Pen(ctx: screen)
        glass.box(22, 50, 196, 124, tone(0x22252A))
        var grain = Grain(9)
        for _ in 0..<720 {
            glass.box(22 + CGFloat(Int(grain.next() * 49) * 4), 50 + CGFloat(Int(grain.next() * 41) * 3),
                      2 + CGFloat(grain.next() * 5), 2.6, .white.opacity(0.2 + grain.next() * 0.8))
        }
        glass.fill("M42 50H132L92 174H22V50Z", .white.opacity(0.12))
        p.text("RANGE", 66, 354, Lettering.futura(13), ink, tracking: 1)
        for i in 0..<7 { for j in 0..<9 { p.dot(146 + CGFloat(i) * 12, 300 + CGFloat(j) * 12, 3.4, ink) } }
    }

    private func cassette(_ p: Pen) {
        p.text("SAMPLE A", 120, 25, Lettering.futuraBold(18), .white, tracking: 3)
        p.box(20, 46, 200, 104, tone(0x3A3E46), 8)
        p.frame(20, 46, 200, 104, .black, 1, 8)
        p.box(32, 56, 176, 60, tone(0xF5EEDA), 4)
        p.line("M32 82H208M32 88H208", tone(0xD2542F), 3)
        p.box(64, 90, 112, 30, tone(0x1A1512), 15)
        for x: CGFloat in [82, 158] {
            p.dot(x, 105, 11, tone(0xF5EEDA))
            p.line("M\(x) 96V114M\(x - 9) 105H\(x + 9)M\(x - 6) 99L\(x + 6) 111M\(x + 6) 99L\(x - 6) 111", tone(0x1A1512), 2)
        }
        p.fill("M64 150L74 128H166L176 150Z", .black.opacity(0.35))
        p.fill("M42 374V398L62 386Z", .white.opacity(0.9))
        p.box(110, 376, 20, 20, .white.opacity(0.9))
        p.line("M178 378H202V392H184M190 386L184 392L190 398", .white.opacity(0.9), 3)
    }

    private func turntable(_ p: Pen) {
        p.text("SAMPLE B", 28, 24, Lettering.futuraBold(16), tone(0x1C1E21), tracking: 2, anchor: .leading)
        p.dot(104, 126, 82, .black.opacity(0.35))
        p.dot(104, 122, 80, tone(0x8D9299))
        p.dot(104, 122, 76, tone(0x0E0F11))
        for r in stride(from: 36, to: 74, by: 4) { p.ring(104, 122, CGFloat(r), .white.opacity(0.13), 0.6) }
        p.fill("M104 122L52 66L78 51ZM104 122L156 178L130 193Z", .white.opacity(0.1))
        p.dot(104, 122, 28, tone(0x2F9A8A))
        p.ring(104, 122, 28, tone(0xF5EEDA), 2)
        p.line("M212 62V128L168 176", tone(0x5C6168), 7)
        p.line("M212 62V128L168 176", tone(0xE3E5E8), 4)
        p.dot(212, 58, 14, tone(0xC3C7CD))
        p.ring(212, 58, 14, tone(0x5C6168), 1)
        p.line("M174 166L160 181", tone(0x1C1E21), 13)
    }

    private func fieldRadio(_ p: Pen) {
        let ink = tone(0xE8DFB4)
        p.text("ENV + VCA B", 120, 25, Lettering.impact(20), ink, tracking: 2)
        p.line("M14 42H226", ink, 2)
        for i in 0..<4 {
            let x = 30 + CGFloat(i) * 60
            for j in 0..<6 { p.box(x - 15, 62 + CGFloat(j) * 22, 30, 1.4, ink.opacity(0.7)) }
            p.text(["ATT", "DEC", "SUS", "REL"][i], x, 196, Lettering.impact(15), ink, tracking: 1)
        }
        p.hazard(20, 376, 200, 44, tone(0x17180F), tone(0xD6B21C), 14)
        p.box(48, 384, 144, 28, tone(0x17180F))
        p.text("MIND THE GAIN", 120, 398, Lettering.impact(16), ink, tracking: 1)
    }

    private func bubblegum(_ p: Pen) {
        let ink = tone(0x5A1240)
        p.text("env + vca c", 120, 25, Lettering.rounded(21), ink)
        for (i, name) in ["attack", "decay", "sustain", "release"].enumerated() {
            let x = 33 + CGFloat(i) * 58
            p.box(x - 16, 48, 32, 132, [ink.opacity(0.22), .white.opacity(0.6)], 16)
            p.text(name, x, 194, Lettering.rounded(12), ink)
        }
    }

    private func vectorScreen(_ p: Pen) {
        let ink = tone(0xD9C9FF), pink = tone(0xFF6AD5)
        p.text("ENV + VCA D", 120, 25, Lettering.tech(16), ink, tracking: 2)
        p.box(14, 40, 212, 94, tone(0x5B46A8), 8)
        p.box(15, 41, 210, 92, .black, 8)
        p.box(18, 44, 204, 86, tone(0x05030C), 6)
        for i in 1..<12 { p.box(18 + CGFloat(i) * 17, 44, 0.6, 86, tone(0x6B51D8).opacity(0.45)) }
        for i in 1..<6 { p.box(18, 44 + CGFloat(i) * 14.4, 204, 0.6, tone(0x6B51D8).opacity(0.45)) }
        for (i, name) in ["A", "D", "S", "R"].enumerated() {
            p.text(name, 18, 150 + CGFloat(i) * 17, Lettering.tech(12), ink, anchor: .leading)
        }
        p.line("M14 440L82 380H158L226 440M42 416H198M62 398H178M120 380V440M96 380L68 440M144 380L172 440", pink.opacity(0.8), 1.5)
    }

    private func copper(_ p: Pen) {
        let ink = tone(0x2C1206)
        p.text("FILTER B", 120, 26, Lettering.futuraBold(19), ink, tracking: 5)
        p.ticks(92, 118, 56, 7, 30, ink)
        p.ticks(190, 158, 29, 5, 10, ink)
        p.text("CUTOFF", 92, 197, Lettering.futura(14), ink, tracking: 1)
        p.text("RES", 190, 205, Lettering.futura(14), ink, tracking: 1)
    }

    private func warning(_ p: Pen) {
        p.hazard(0, 0, 240, 44, black, tone(0xFFD814), 16)
        p.box(50, 8, 140, 28, black)
        p.text("FILTER C", 120, 22, Lettering.impact(20), tone(0xFFD814), tracking: 3)
        p.ticks(120, 122, 60, 8, 20, black, width: 3)
        p.text("CUTOFF", 44, 197, Lettering.impact(17), black, tracking: 1)
        p.text("RES", 152, 193, Lettering.impact(17), black, tracking: 1)
        p.fill("M120 330L176 428H64Z", black)
        p.line("M120 330L176 428H64Z", black, 10)
        p.line("M84 416L96 384L106 404L120 356L134 404L144 384L156 416", tone(0xFFD814), 5)
    }

    // MARK: Shapers

    private func inks(_ p: Pen) {
        let red = tone(0xFF4F4F), blue = tone(0x3B7BFF)
        var ink = p.ctx
        ink.blendMode = .multiply
        let press = Pen(ctx: ink)
        press.dot(86, 126, 66, red)
        press.dot(154, 126, 66, blue)
        p.text("MIX", 120, 28, Lettering.futuraBold(22), tone(0x1C1E21), tracking: 8)
        p.text("A", 76, 206, Lettering.futuraBold(17), red)
        p.text("B", 164, 206, Lettering.futuraBold(17), blue)
        press.line("M30 420C90 420 90 384 210 384", red, 8)
        press.line("M30 350C90 350 90 384 210 384", blue, 8)
    }

    private func hiFi(_ p: Pen) {
        let ink = tone(0x3A2410)
        p.box(14, 16, 212, 186, .black.opacity(0.4), 4)
        p.box(14, 14, 212, 186, [tone(0xEFE6CF), tone(0xC7B88F)], 4)
        for i in stride(from: 17, to: 198, by: 3) { p.box(14, CGFloat(i), 212, 1, .white.opacity(0.12)) }
        p.text("Mix B", 120, 38, Lettering.didot(23), ink)
        for (x, name) in [(70, "Channel A"), (170, "Channel B")] as [(CGFloat, String)] {
            p.ticks(x, 116, 36, 6, 10, ink)
            p.text(name, x, 177, Lettering.didot(14), ink)
        }
        p.box(20, 336, 200, 92, tone(0x1A100A), 4)
        for i in 0..<33 { p.box(23 + CGFloat(i) * 6, 336, 3, 92, tone(0x3B2618)) }
        p.box(20, 336, 200, 14, [.black.opacity(0.7), .clear])
    }

    private func stripes(_ p: Pen) {
        let ink = tone(0x5B2412)
        for (i, colour) in [tone(0xF7C548), tone(0xEE8A2C), tone(0xD9502A), tone(0x8C2F1C)].enumerated() {
            let a = 70 + CGFloat(i) * 20, b = 380 + CGFloat(i) * 20
            p.line("M-10 \(a)H90C150 \(a) 150 \(b) 250 \(b)", colour, 20.5)
        }
        p.text("mix c", 120, 27, Lettering.rounded(24), ink)
        p.text("a", 74, 197, Lettering.rounded(18), ink)
        p.text("b", 174, 145, Lettering.rounded(18), ink)
    }

    private func moon(_ p: Pen) {
        let cream = tone(0xF4ECC8)
        var grain = Grain(3)
        for _ in 0..<70 {
            p.dot(8 + CGFloat(grain.next() * 224), 44 + CGFloat(grain.next() * 400), 0.7 + CGFloat(grain.next()), .white.opacity(0.35 + grain.next() * 0.6))
        }
        for i in 0..<8 { phase(p, Pen.polar(120, 132, 72, Double(i) * 45 - 90), 13, i, cream) }
        p.text("LFO B", 120, 26, Lettering.didot(23), cream, tracking: 3)
        p.text("Rate", 18, 206, Lettering.didot(17), cream, anchor: .leading)
        p.line("M16 372H224", tone(0x8FA0D8), 1, dash: [3, 5])
        p.stroke(sine(16, 224, 372, 34, 2), cream, 2.5)
    }

    /// Phase 0 is new and 4 is full. The lit side is on the right until then, as seen from Britain.
    private func phase(_ p: Pen, _ c: CGPoint, _ r: CGFloat, _ phase: Int, _ light: Color) {
        p.dot(c.x, c.y, r, tone(0x1A2550))
        let side: CGFloat = phase <= 4 ? 1 : -1
        let bulge = CGFloat(cos(Double.pi * Double(phase) / 4)) * side
        var lit = Path()
        for i in 0...20 {
            let y = -1 + CGFloat(i) / 10
            let point = CGPoint(x: c.x + side * r * sqrt(max(0, 1 - y * y)), y: c.y + y * r)
            if i == 0 { lit.move(to: point) } else { lit.addLine(to: point) }
        }
        for i in 0...20 {
            let y = 1 - CGFloat(i) / 10
            lit.addLine(to: CGPoint(x: c.x + bulge * r * sqrt(max(0, 1 - y * y)), y: c.y + y * r))
        }
        if phase > 0 { p.ctx.fill(lit, with: .color(light)) }
        p.ring(c.x, c.y, r, tone(0x8FA0D8), 1)
    }

    private func sine(_ from: CGFloat, _ to: CGFloat, _ y: CGFloat, _ height: CGFloat, _ cycles: Double) -> Path {
        Path { path in
            for i in 0...80 {
                let share = Double(i) / 80
                let point = CGPoint(x: from + (to - from) * CGFloat(share), y: y - height * CGFloat(sin(share * cycles * 2 * Double.pi)))
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }

    private func sea(_ p: Pen) {
        let ink = tone(0x0C4C69)
        for (i, colour) in [tone(0x8FDCD8), tone(0x4FBFC4), tone(0x2596A8), tone(0x156F8A), ink].enumerated() {
            let y = 320 + CGFloat(i) * 28
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: y))
            for n in 0..<5 {
                let x = CGFloat(n) * 60
                wave.addQuadCurve(to: CGPoint(x: x + 30, y: y), control: CGPoint(x: x + 15, y: y - 16))
                wave.addQuadCurve(to: CGPoint(x: x + 60, y: y), control: CGPoint(x: x + 45, y: y + 16))
            }
            wave.addLine(to: CGPoint(x: 300, y: 458))
            wave.addLine(to: CGPoint(x: 0, y: 458))
            p.ctx.fill(wave, with: .color(colour))
        }
        p.dot(120, 124, 66, tone(0xFFD56B))
        p.ticks(120, 124, 70, 8, 16, tone(0xFFB347), width: 4, big: 2)
        p.text("LFO C", 120, 26, Lettering.rounded(22), ink, tracking: 2)
        p.text("rate", 193, 196, Lettering.rounded(16), ink)
    }

    private func mountain(_ p: Pen) {
        p.fill("M0 206L62 110L92 146L136 74L186 150L240 96V230H0Z", tone(0x5F86AD))
        p.fill("M136 74L118 104L132 98L142 110L154 101Z", .white)
        p.fill("M62 110L48 132L62 126L76 130Z", .white)
        p.fill("M0 230L80 176L140 208L240 160V458H0Z", tone(0x2F5B46))
        p.fill("M0 330L240 300V458H0Z", tone(0x234735))
        p.text("SLEW", 120, 27, Lettering.futuraBold(21), tone(0x1D3550), tracking: 8)
        p.text("RISE", 66, 401, Lettering.futura(15), .white, tracking: 2)
        p.text("FALL", 174, 401, Lettering.futura(15), .white, tracking: 2)
    }

    private func blackboard(_ p: Pen) {
        let chalk = tone(0xF3F1E4), yellow = tone(0xFFD86B)
        p.ctx.fill(Path(ellipseIn: CGRect(x: 60, y: 210, width: 220, height: 130)),
                   with: .radialGradient(Gradient(colors: [.white.opacity(0.08), .clear]), center: CGPoint(x: 170, y: 275), startRadius: 0, endRadius: 100))
        p.text("Slew B", 120, 27, Lettering.chalk(20), chalk)
        p.line("M28 60V196H220", chalk, 2.5, cap: .round)
        p.line("M30 194H58V86H146V194H212", chalk, 1.5, dash: [5, 6])
        p.line("M58 194C70 130 96 92 146 87C152 150 170 190 212 193", yellow, 3.5, cap: .round)
        p.text("rise", 104, 134, Lettering.chalk(14), yellow)
        p.text("fall", 192, 134, Lettering.chalk(14), yellow)
        p.text("Rise", 66, 387, Lettering.chalk(14), chalk)
        p.text("Fall", 174, 387, Lettering.chalk(14), chalk)
        p.box(0, 418, 240, 10, [tone(0xD9AC70), tone(0x8D6331)])
        p.box(34, 410, 44, 8, .white, 3)
        p.box(86, 410, 28, 8, yellow, 3)
    }

    private func deco(_ p: Pen) {
        let gold = tone(0xD9B25C), pale = tone(0xF3DCA0), night = tone(0x14110C)
        for (i, a) in stride(from: -172.0, to: -7, by: 12).enumerated() {
            let end = Pen.polar(120, 178, 170, a)
            p.line("M120 178L\(end.x) \(end.y)", gold, i % 2 == 0 ? 2.4 : 1)
        }
        var dial = Path()
        dial.addArc(center: CGPoint(x: 120, y: 178), radius: 84, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        dial.closeSubpath()
        p.ctx.fill(dial, with: .color(night))
        p.stroke(dial, gold, 4)
        for (i, a) in [-165.0, -127, -90, -53, -15].enumerated() {
            let at = Pen.polar(120, 178, 64, a)
            p.text(["G", "1", "2", "3", "4"][i], at.x, at.y, Lettering.copperplate(15), pale)
        }
        let hand = Pen.polar(120, 176, 46, -110)
        p.line("M120 176L\(hand.x) \(hand.y)", pale, 4, cap: .round)
        p.dot(120, 176, 8, gold)
        p.line("M14 194H226M14 200H226", gold, 2)
        p.box(38, 6, 164, 36, gold)
        p.box(40, 8, 160, 32, night)
        p.text("SLEW C", 120, 24, Lettering.copperplate(21), pale, tracking: 3)
        p.fill("M120 300L132 322H108ZM120 384L132 362H108Z", gold)
        p.text("Rise", 66, 398, Lettering.copperplate(16), pale, tracking: 1)
        p.text("Fall", 174, 398, Lettering.copperplate(16), pale, tracking: 1)
    }

    private func voltmeter(_ p: Pen) {
        let ink = tone(0x1C1E21), bone = tone(0xF2EDE2)
        p.text("VOLTAGE A", 120, 25, Lettering.futuraBold(18), bone, tracking: 3)
        p.frame(23, 43, 194, 122, .white.opacity(0.3), 1, 9)
        p.box(24, 44, 192, 120, tone(0x0C0D0F), 8)
        p.box(32, 52, 176, 104, [.white, tone(0xF3EBD2)], 7)
        p.ticks(120, 170, 82, 8, 20, ink, from: -150, span: 120, width: 1.6)
        p.text("−2", 54, 146, Lettering.futura(13), ink)
        p.text("0", 120, 66, Lettering.futura(13), ink)
        p.text("+2", 186, 146, Lettering.futura(13), ink)
        p.text("V", 96, 136, Lettering.futura(17), ink)
        p.text("AMOUNT", 66, 393, Lettering.futura(14), bone, tracking: 1)
        p.text("OFFSET", 174, 393, Lettering.futura(14), bone, tracking: 1)
    }

    private func digital(_ p: Pen) {
        p.text("voltage b", 28, 25, Lettering.rounded(19), steelInk, anchor: .leading)
        p.box(14, 44, 212, 80, steelInk, 9)
        p.box(18, 48, 204, 72, tone(0x1A0605), 6)
        for (x, name) in [(20, "−2"), (120, "0"), (220, "+2")] as [(CGFloat, String)] {
            p.text(name, x, 172, Lettering.rounded(12), steelInk, anchor: x < 60 ? .leading : x > 180 ? .trailing : .center)
        }
        p.text("amount", 20, 309, Lettering.rounded(15), steelInk, anchor: .leading)
        p.text("offset", 20, 371, Lettering.rounded(15), steelInk, anchor: .leading)
    }

    // MARK: Logic and time

    private func computer(_ p: Pen) {
        let ink = tone(0x5A3E28), green = tone(0x62FF8F)
        p.text("LOGIC", 28, 26, Lettering.menlo(18), ink, tracking: 2, anchor: .leading)
        p.box(11, 41, 218, 164, tone(0x7D6A4A), 20)
        p.box(12, 42, 216, 162, tone(0xB8A583), 19)
        p.box(18, 48, 204, 150, [tone(0x0C3A1C), tone(0x021006)], 14)
        for (i, row) in ["A B  AND OR XOR", "0 0   0   0   0", "0 1   0   1   1", "1 0   0   1   1", "1 1   1   1   0"].enumerated() {
            p.text(row, 34, 72 + CGFloat(i) * 25, Lettering.menlo(15), green.opacity(i == 0 ? 1 : 0.75), anchor: .leading)
        }
        // The usual gate symbols, in the same order as the sockets.
        for (i, x) in ([36, 110, 184] as [CGFloat]).enumerated() {
            let y: CGFloat = 372
            p.line("M\(x - 12) \(y + 8)H\(x + 2)M\(x - 12) \(y + 20)H\(x + 2)M\(x + 29) \(y + 14)H\(x + 42)", ink, 2.4)
            if i == 0 {
                p.line("M\(x + 14) \(y)H\(x)V\(y + 28)H\(x + 14)C\(x + 33) \(y + 28) \(x + 33) \(y) \(x + 14) \(y)", ink, 2.4)
            } else {
                p.line("M\(x) \(y)Q\(x + 10) \(y + 14) \(x) \(y + 28)Q\(x + 22) \(y + 28) \(x + 30) \(y + 14)Q\(x + 22) \(y) \(x) \(y)Z", ink, 2.4)
                if i == 2 { p.line("M\(x - 6) \(y)Q\(x + 4) \(y + 14) \(x - 6) \(y + 28)", ink, 2.4) }
            }
        }
        for i in 0..<15 { p.box(20 + CGFloat(i) * 14, 418, 8, 14, ink.opacity(0.35), 2) }
    }

    private func railway(_ p: Pen) {
        let cream = tone(0xE8E2CF), ink = tone(0x1B1C1F)
        p.box(21, 7, 198, 38, ink, 5)
        p.box(24, 10, 192, 32, tone(0xF3EFE2), 3)
        p.text("SEQ SWITCH", 120, 26, Lettering.typewriter(20), ink, tracking: 3)
        p.line("M30 86H70C104 86 112 124 146 124H210", cream, 7, cap: .round)
        p.line("M30 162H70C104 162 112 124 146 124", cream, 7, cap: .round)
        for (y, name, colour) in [(86, "A", tone(0x3FAE4E)), (162, "B", tone(0xC2341C))] as [(CGFloat, String, Color)] {
            p.dot(30, y, 13, colour)
            p.ring(30, y, 13, cream, 3)
            p.text(name, 58, y < 100 ? 68 : 184, Lettering.typewriter(17), cream)
        }
        p.text("A, then B,", 172, 162, Lettering.typewriter(13), cream)
        p.text("on each clock", 172, 180, Lettering.typewriter(13), cream)
        p.box(164, 342, 26, 76, tone(0x101F18), 4)
        p.line("M177 408L198 346", tone(0xC9CDD2), 9, cap: .round)
        p.line("M198 346L204 328", tone(0xB01F12), 16, cap: .round)
        p.dot(177, 408, 10, tone(0x8D9299))
        p.ring(177, 408, 10, tone(0x101F18), 2)
    }

    private func camera(_ p: Pen) {
        let chrome = tone(0xD7DADE)
        p.box(0, 0, 240, 46, [tone(0xF1F2F4), tone(0xA9AEB5)])
        p.box(0, 46, 240, 5, [.black.opacity(0.6), .clear])
        p.text("SAMPLE & HOLD", 120, 25, Lettering.futuraBold(15), tone(0x1C1E21), tracking: 1.5)
        p.dot(120, 128, 76, tone(0x101113))
        p.ring(120, 128, 72, chrome, 3)
        p.dot(120, 128, 60, tone(0x1B1D21))
        for (a, name) in [(-75, "8"), (-45, "11"), (-15, "16"), (15, "22"), (45, "5.6"), (75, "4")] as [(Double, String)] {
            let at = Pen.polar(120, 128, 65, a - 90)
            p.text(name, at.x, at.y, Lettering.futura(9), chrome)
        }
        p.dot(120, 128, 44, tone(0x060A14))
        p.ring(120, 128, 44, tone(0x3A3D43), 3)
        p.ctx.fill(Path(ellipseIn: CGRect(x: 86, y: 94, width: 68, height: 68)),
                   with: .radialGradient(Gradient(colors: [tone(0x8A6BE0), tone(0x22418F), tone(0x060A14)]),
                                         center: CGPoint(x: 113, y: 118), startRadius: 0, endRadius: 50))
        p.ctx.fill(Path(ellipseIn: CGRect(x: 97, y: 106, width: 22, height: 15)), with: .color(.white.opacity(0.5)))
        p.dot(133, 142, 4, .white.opacity(0.3))
        let held: [CGFloat] = [40, 18, 30, 8, 26, 14]
        var steps = "M18 420"
        for (i, h) in held.enumerated() { steps += "V\(376 + h)H\(18 + CGFloat(i + 1) * 34)" }
        p.line(steps, tone(0xF1F2F4), 2.5)
        for (i, h) in held.enumerated() { p.dot(18 + CGFloat(i) * 34, 376 + h, 4, tone(0xE8271C)) }
    }

    private func handheld(_ p: Pen) {
        p.text("conductor 5–8", 120, 25, Lettering.rounded(17), tone(0x3A2F63))
        p.box(13, 39, 214, 116, tone(0x4A4663), 15)
    }

    // MARK: Feeds from the studio, each in its instrument's own finish

    private func plate(_ p: Pen, _ name: String, _ top: UInt32, _ bottom: UInt32, _ about: String, from: String, ink: Color = steelInk) {
        p.box(28, 16, 184, 34, .black.opacity(0.4), 4)
        p.box(28, 14, 184, 34, [tone(top), tone(bottom)], 4)
        p.text(name, 120, 31, Lettering.tech(17), tone(0xF4F5F6))
        p.text(about, 120, 68, mono(13), ink, tracking: 2)
        p.text("FROM " + from, 16, 234, mono(13), ink, tracking: 1, anchor: .leading)
        arrow(p, 262, ink)
    }

    private func vector(_ p: Pen) {
        p.text("VECTOR-9", 120, 30, Lettering.bench(28), Bake.print, tracking: 4)
        p.text("DRUM GATES", 120, 61, Lettering.bench(16), Bake.print, tracking: 3)
        p.text("FROM ⌘2", 16, 234, Lettering.bench(17), Bake.print, tracking: 1, anchor: .leading)
        arrow(p, 262, Bake.print)
    }

    private func external(_ p: Pen) {
        p.text("ORBIT-1", 120, 30, Lettering.bench(28), Bake.print, tracking: 4)
        p.text("PITCH + GATE", 120, 61, Lettering.bench(16), Bake.print, tracking: 3)
        p.text("FROM ⌘5", 16, 234, Lettering.bench(17), Bake.print, tracking: 1, anchor: .leading)
        arrow(p, 262, Bake.print)
        p.text("FROM ⌘4", 16, 336, Lettering.bench(17), Bake.print, tracking: 1, anchor: .leading)
        arrow(p, 364, Bake.print)
        p.text("NOVA-6", 16, 420, Lettering.bench(25), Bake.print, tracking: 4, anchor: .leading)
    }
}

/// Vertical brushing in any metal.
private struct Brushed: View {
    let top: Color
    let bottom: Color
    var body: some View {
        Canvas { ctx, size in
            let all = Path(CGRect(origin: .zero, size: size))
            ctx.fill(all, with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grain = Grain(13)
            var x: CGFloat = 0
            while x < size.width {
                let light = grain.next() > 0.5
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)),
                         with: .color((light ? Color.white : .black).opacity(0.03 + grain.next() * 0.07)))
                x += 1 + CGFloat(Int(grain.next() * 3))
            }
            ctx.fill(all, with: .radialGradient(Gradient(colors: [.white.opacity(0.4), .clear]), center: CGPoint(x: size.width * 0.3, y: 0),
                                                startRadius: 0, endRadius: size.width))
        }
    }
}

/// Crackle paint and leatherette.
private struct Speckled: View {
    let top: Color
    let bottom: Color
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grain = Grain(17)
            var light = Path(), dark = Path()
            for _ in 0..<2600 {
                let dot = CGRect(x: CGFloat(grain.next()) * size.width, y: CGFloat(grain.next()) * size.height, width: 1.8, height: 1.6)
                if grain.next() > 0.5 { light.addEllipse(in: dot) } else { dark.addEllipse(in: dot) }
            }
            ctx.fill(light, with: .color(.white.opacity(0.1)))
            ctx.fill(dark, with: .color(.black.opacity(0.4)))
        }
    }
}
