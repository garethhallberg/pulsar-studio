import SwiftUI

extension Module {
    var controls: [(UInt32, String)] {
        switch self {
        case .euclid: [(13, "Length"), (14, "Hits"), (15, "Rotate")]
        case .vcoB: [(10, "Tune")]
        case .ampB: [(5, "Attack"), (6, "Decay"), (7, "Sustain"), (8, "Release")]
        case .mix: [(16, "A"), (17, "B")]
        case .noise: [(18, "Range")]
        case .slew: [(19, "Rise"), (20, "Fall")]
        case .voltageA: [(45, "Amount"), (46, "Offset")]
        case .vcoC: [(21, "Tune")]
        case .ampC: [(22, "Attack"), (23, "Decay"), (24, "Sustain"), (25, "Release")]
        case .lfoB: [(26, "Rate")]
        case .filterB: [(27, "Cutoff"), (28, "Res")]
        case .mixB: [(29, "A"), (30, "B")]
        case .slewB: [(31, "Rise"), (32, "Fall")]
        case .voltageB: [(47, "Amount"), (48, "Offset")]
        case .vcoD: [(33, "Tune")]
        case .ampD: [(34, "Attack"), (35, "Decay"), (36, "Sustain"), (37, "Release")]
        case .lfoC: [(38, "Rate")]
        case .filterC: [(39, "Cutoff"), (40, "Res")]
        case .mixC: [(41, "A"), (42, "B")]
        case .slewC: [(43, "Rise"), (44, "Fall")]
        default: []
        }
    }
}

struct RackControls: View {
    @Environment(Studio.self) private var studio
    let module: Module
    let tint: Color
    @State private var channel = 0
    @State private var page = 0
    @State private var selected = 0
    private let notes = ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
    private var base: UInt32 { UInt32(170 + 10 * (channel + (module == .clockB ? 4 : 0))) }

    var body: some View {
        Group {
            switch module {
            case .sampleA, .sampleB: SamplePanel(slot: module == .sampleA ? 0 : 1)
            case .sequence: sequencer
            case .clock, .clockB: conductor
            case .scope:
                VStack {
                    TimelineView(.periodic(from: .now, by: 1/24)) { _ in
                        Canvas { ctx, size in
                            var trace = Path()
                            let mid = size.height / 2
                            for n: UInt32 in 0..<160 {
                                let x = CGFloat(n) * size.width / 160
                                let a = mid - CGFloat(rack_trace(2*n)) * mid / 6
                                let b = mid - CGFloat(rack_trace(2*n+1)) * mid / 6
                                trace.move(to: CGPoint(x: x, y: a))
                                trace.addLine(to: CGPoint(x: x, y: b + 0.6))
                            }
                            ctx.stroke(trace, with: .color(lime), lineWidth: 1.6)
                        }.background(ink).clipped()
                    }.frame(height: 82)
                    choice(250, ["10 ms","100 ms","2 s","8 s"])
                }
            case .quant:
                VStack {
                    choice(256, notes)
                    choice(257, ["Minor","Major","Minor pentatonic","Major pentatonic","Dorian","Phrygian","Lydian","Mixolydian","Locrian","Chromatic"])
                }
            case .external: Text("Reserved for future\nstudio windows").foregroundStyle(silver)
            case .logic: Text("A  ∧  B\nA  ∨  B\nA  ⊻  B").font(mono(20))
            case .toggle: Text("Clock alternates A / B\nReset cues A")
            case .hold: Text("Capture signal\non each clock pulse")
            case .drums, .accents, .vector, .song: Text("STUDIO IN").foregroundStyle(silver)
            default:
                if module.controls.count <= 2 {
                    HStack(spacing: 0) {
                        ForEach(module.controls, id: \.0) { id, label in
                            LevelDial(title: label, value: studio.rack.setting(id), initial: Rack.defaults[id] ?? 0,
                                      tint: tint, tune: label == "Tune", span: 12) { studio.setRack(id, $0) }
                        }
                    }
                } else {
                    VStack(spacing: 3) {
                        ForEach(module.controls, id: \.0) { id, label in
                            if module == .euclid {
                                let count = id == 14 ? 32.0 : 31.0
                                let start = id == 13 ? 1.0 : 0.0
                                let n = (studio.rack.setting(id)*count + start).rounded()
                                HStack {
                                    Text(label)
                                    Spacer()
                                    key("−", height: 28) { studio.setRack(id, (n-1-start)/count) }.frame(width: 30)
                                    Text(String(Int(n))).frame(width: 20)
                                    key("+", height: 28) { studio.setRack(id, (n+1-start)/count) }.frame(width: 30)
                                }
                            } else { slider(id, label) }
                        }
                    }
                }
            }
        }.font(mono(11)).tint(tint).padding(.horizontal, module.controls.count <= 2 && !module.controls.isEmpty ? 0 : 12)
    }

    private func choice(_ id: UInt32, _ options: [String]) -> some View {
        Picker("", selection: Binding(get: { Int(studio.rack.setting(id)) }, set: { studio.setRack(id, Double($0)) })) {
            ForEach(options.indices, id: \.self) { Text(options[$0]).tag($0) }
        }.labelsHidden()
    }

    private func slider(_ id: UInt32, _ name: String, _ range: ClosedRange<Double> = 0...1, step: Double = 0.01) -> some View {
        HStack {
            Text(name).frame(width: 54, alignment: .leading)
            Slider(value: Binding(get: { studio.rack.setting(id) }, set: { studio.setRack(id, $0) }), in: range, step: step)
                .accessibilityLabel(name)
            Text(String(format: step == 1 ? "%.0f" : "%.2f", studio.rack.setting(id)))
        }
    }

    private var sequencer: some View {
        let names = ["Rest"] + (0..<25).map { notes[$0%12] + String(2 + $0/12) }
        let bank = studio.rack.bank ?? 0
        let first = 100 + bank * 8
        return VStack(spacing: 6) {
            HStack {
                Menu("Bank " + letters[Int(bank)]) {
                    ForEach(0..<8) { n in
                        Button(letters[n]) {
                            studio.rack.bank = UInt32(n)
                            studio.send(rack_bank(UInt32(n)))
                            studio.changed()
                        }
                    }
                }
                choice(first + UInt32(selected), names)
            }
            ForEach(0..<2) { row in
                HStack(spacing: 4) {
                    ForEach(0..<4) { col in
                        let step = row*4 + col
                        let note = Int(studio.rack.setting(first+UInt32(step)))
                        key(note == 0 ? "–" : names[note], active: step == selected, tint: aqua) { selected = step }
                            .accessibilityLabel("Step " + String(step+1) + " " + names[note])
                    }
                }
            }
        }
    }

    private var conductor: some View {
        VStack(spacing: 2) {
            HStack {
                ForEach(0..<4) { i in
                    key(String(i + (module == .clockB ? 5 : 1)), active: channel == i, tint: tint, height: 22) { channel = i }
                }
                Button("•••") { page = (page+1)%4 }.help("More channel settings")
            }
            switch page {
            case 0:
                HStack {
                    choice(base, ["÷64","÷32","÷16","÷8","÷4","÷3","÷2","×1","×1.5","×2","×3","×4","×6","×8","×12","×16"])
                    choice(base+1, ["Gate","Sine","Triangle","Random","Decay","Euclid"])
                }
                slider(base+2, "Level")
                slider(base+3, "Width", 0.01...0.99)
            case 1:
                slider(base+4, "Phase")
                slider(base+5, "Chance")
                choice(base+9, ["Positive","Bipolar"])
            case 2:
                slider(base+6, "Length", 1...32, step: 1)
                slider(base+7, "Hits", 0...32, step: 1)
                slider(base+8, "Repeat", 0...64, step: 1)
            default:
                Text("Shared random seed")
                Text(String(Int(studio.rack.setting(251)))).font(mono(16))
                key("NEW SEED") { studio.setRack(251, Double(Int.random(in: 0...65535))) }
            }
        }
    }
}
