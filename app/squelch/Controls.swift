import SwiftUI

let cream = Color(red: 0.96, green: 0.94, blue: 0.86)
let silver = Color(red: 0.69, green: 0.81, blue: 0.78)
let amber = Color(red: 1, green: 0.73, blue: 0.24)
let coral = Color(red: 1, green: 0.39, blue: 0.25)
let ink = Color(red: 0.035, green: 0.095, blue: 0.10)

func mono(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }

struct Cap: ButtonStyle {
    let fill: Color
    var height: CGFloat = 32
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let key = RoundedRectangle(cornerRadius: 5)
        return configuration.label
            .font(.system(size: 12, weight: .bold))
            .lineLimit(1).frame(maxWidth: .infinity).frame(height: height)
            .background(key.fill(fill.gradient)
                .shadow(color: .black.opacity(0.72), radius: 0.6, y: configuration.isPressed ? 1 : 3))
            .overlay(key.strokeBorder(.white.opacity(0.17)))
            .offset(y: configuration.isPressed ? 2 : 0)
            .opacity(enabled ? 1 : 0.38)
            .contentShape(key)
    }
}

func key(_ label: String, active: Bool = false, tint: Color = amber, height: CGFloat = 32,
         action: @escaping () -> Void) -> some View {
    Button(action: action) { Text(label).foregroundStyle(active ? ink : cream) }
        .buttonStyle(Cap(fill: active ? tint : ink, height: height))
        .accessibilityAddTraits(active ? .isSelected : [])
}

struct Lamp: View {
    let on: Bool
    var tint = amber
    var body: some View {
        Circle().fill(on ? tint : Color.black.opacity(0.48))
            .frame(width: 7, height: 7)
            .shadow(color: on ? tint.opacity(0.8) : .clear, radius: 4)
            .overlay(Circle().stroke(Color.black.opacity(0.35)))
    }
}

struct Adjust: ViewModifier {
    let synth: Studio
    let c: Control
    @State private var origin: Double?
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                let start = origin ?? synth.value(c)
                origin = start
                let span = c.range.upperBound - c.range.lowerBound
                synth.set(c, start - Double(drag.translation.height) * span / 170)
            }.onEnded { _ in origin = nil })
            .onTapGesture(count: 2) { synth.set(c, c.initial) }
            .help("Drag up or down to adjust \(c.name.lowercased()). Double-click to reset.")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.name)
            .accessibilityValue(c.display(synth.value(c)))
            .accessibilityAdjustableAction { direction in
                synth.set(c, synth.value(c) + (direction == .increment ? c.increment : -c.increment))
            }
    }
}

struct Dial: View {
    let synth: Studio
    let c: Control
    var body: some View {
        Rotary(title: c.name, fraction: (synth.value(c) - c.range.lowerBound) / (c.range.upperBound - c.range.lowerBound),
               text: c.display(synth.value(c)), tint: amber)
            .modifier(Adjust(synth: synth, c: c))
    }
}

struct LevelDial: View {
    let title: String
    let value: Double
    let initial: Double
    var tint = amber
    var tune = false
    var span = 7.0
    let update: (Double) -> Void
    @State private var origin: Double?
    var body: some View {
        let text = tune ? String(format: "%+d st", Int(((value * 2 - 1) * span).rounded())) : "\(Int((value * 100).rounded()))%"
        Rotary(title: title, fraction: value, text: text, tint: tint)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                let start = origin ?? value
                origin = start
                update(start - drag.translation.height / 170)
            }.onEnded { _ in origin = nil })
            .onTapGesture(count: 2) { update(initial) }
            .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(text)
            .accessibilityAdjustableAction { update(value + ($0 == .increment ? 0.01 : -0.01)) }
    }
}

struct Rotary: View {
    let title: String
    let fraction: Double
    let text: String
    let tint: Color
    var body: some View {
        VStack(spacing: 6) {
            Text(title.uppercased()).font(.system(size: 11, weight: .bold)).tracking(1.3)
            ZStack {
                Canvas { ctx, size in
                    ctx.translateBy(x: size.width / 2, y: size.height / 2)
                    ctx.rotate(by: .degrees(-135))
                    for i in 0...30 {
                        let major = i % 5 == 0
                        let mark = CGRect(x: -0.8, y: -45, width: 1.6, height: major ? 7 : 3)
                        let colour = Double(i) / 30 <= fraction ? tint : silver.opacity(0.48)
                        ctx.fill(Path(mark), with: .color(colour))
                        ctx.rotate(by: .degrees(9))
                    }
                }
                Circle().fill(.black.opacity(0.8)).frame(width: 72)
                    .shadow(color: .black.opacity(0.55), radius: 4, y: 4)
                Circle().fill(LinearGradient(colors: [.white.opacity(0.52), .gray.opacity(0.1)],
                                             startPoint: .top, endPoint: .bottom)).frame(width: 68)
                Circle().fill(LinearGradient(colors: [Color(white: 0.29), Color(white: 0.12)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56).overlay(Circle().stroke(.black.opacity(0.6)))
                Capsule().fill(cream).frame(width: 4, height: 24).offset(y: -22)
                    .rotationEffect(.degrees(-135 + fraction * 270))
            }.frame(width: 94, height: 94)
            Text(text).font(mono(14)).foregroundStyle(tint).padding(.top, -12)
        }.frame(maxWidth: .infinity)
    }
}

struct SynthFader: View {
    let label: String
    let name: String
    let tint: Color
    let value: Double
    let update: (Double) -> Void
    var body: some View {
        VStack(spacing: 5) {
            Text(label).font(mono(10)).foregroundStyle(cream)
            ZStack(alignment: .bottom) {
                Capsule().fill(.black).frame(width: 5)
                Capsule().fill(tint.opacity(0.7)).frame(width: 5, height: 100*value)
                RoundedRectangle(cornerRadius: 2).fill(tint.gradient).frame(width: 23, height: 10)
                    .overlay(Rectangle().fill(ink).frame(height: 1)).offset(y: -90*value)
            }.frame(width: 31, height: 100).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    let next = min(1, max(0, (95-g.location.y)/90))
                    if next.isFinite { update(next) }
                })
            Text("\(Int((value*100).rounded()))").font(mono(10)).foregroundStyle(tint)
        }.accessibilityElement(children: .ignore).accessibilityLabel(name)
            .accessibilityValue("\(Int((value*100).rounded())) percent")
            .accessibilityAdjustableAction { direction in
                update(min(1, max(0, value + (direction == .increment ? 0.01 : -0.01))))
            }
    }
}
