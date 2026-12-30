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
