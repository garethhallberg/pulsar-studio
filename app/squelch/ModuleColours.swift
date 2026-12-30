import SwiftUI

enum ModuleFamily: String, CaseIterable {
    case source = "Sound sources"
    case filter = "Filters"
    case amplifier = "Amplifiers"
    case envelope = "Envelopes"
    case modulation = "Modulation"
    case rhythm = "Sequencing & rhythm"
    case utility = "Utilities"
    case io = "Inputs & outputs"

    var colour: Color {
        switch self {
        case .source: tone(0xFF6440)
        case .filter: tone(0xBAF74A)
        case .amplifier: Color(red: 1, green: 0.54, blue: 0.78)
        case .envelope: Color(red: 1, green: 0.91, blue: 0.28)
        case .modulation: Color(red: 0.40, green: 0.66, blue: 1)
        case .rhythm: tone(0xFFBA3D)
        case .utility: tone(0xB0CFC7)
        case .io: tone(0x45E0E6)
        }
    }
}

extension Module {
    var family: ModuleFamily {
        switch self {
        case .oscillator, .vcoB, .vcoC, .vcoD, .noise, .sampleA, .sampleB: .source
        case .filter, .filterB, .filterC: .filter
        case .amp, .ampB, .ampC, .ampD: .amplifier
        case .clock, .clockB, .lfoB, .lfoC: .modulation
        case .sequence, .euclid: .rhythm
        case .hold, .quant, .slew, .slewB, .slewC, .logic, .toggle, .voltageA, .voltageB,
             .mix, .mixB, .mixC: .utility
        case .studio, .output, .scope, .drums, .accents, .external, .vector, .song: .io
        }
    }

    // The first LFO and all four envelopes share panels with another function.
    var controlFamily: ModuleFamily {
        if self == .studio { return .modulation }
        return family == .amplifier ? .envelope : family
    }
}

struct ModuleLibrary: View {
    let installed: [Module]
    let add: (Module) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            column([.source, .filter, .amplifier, .envelope, .modulation])
            column([.rhythm, .utility, .io])
        }.padding(18).background(AnodisedBay()).preferredColorScheme(.dark)
    }

    private func column(_ families: [ModuleFamily]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(families, id: \.self) { family in
                VStack(alignment: .leading, spacing: 4) {
                    Text(family.rawValue.uppercased()).font(mono(12)).tracking(1)
                        .foregroundStyle(Metal.darkInk).padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                        .background(family.colour, in: RoundedRectangle(cornerRadius: 4))
                    if family == .envelope {
                        Text("Included in each Env + VCA")
                    }
                    if family == .modulation {
                        Text("LFO A is on Studio CV")
                    }
                    let available = Module.allCases.filter { $0.family == family && !installed.contains($0) }
                    if available.isEmpty && family != .envelope {
                        Text("All in rack").foregroundStyle(Metal.dimText)
                    }
                    ForEach(available, id: \.self) { module in
                        Button {
                            add(module)
                        } label: {
                            HStack {
                                Text(module.rawValue)
                                Spacer()
                                Image(systemName: "plus").foregroundStyle(family.colour)
                            }.padding(.horizontal, 6).frame(height: 21).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.frame(width: 204).font(.system(size: 13, weight: .medium)).foregroundStyle(Metal.bone)
    }
}
