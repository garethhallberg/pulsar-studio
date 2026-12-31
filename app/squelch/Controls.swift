import SwiftUI

let ink = Color(red: 0.035, green: 0.095, blue: 0.10)

func mono(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }

struct Adjust: ViewModifier {
    let synth: Studio
    let c: Control
    @State private var origin: Double?
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                let start = origin ?? synth.shown(c)
                origin = start
                let span = c.range.upperBound - c.range.lowerBound
                synth.set(c, start - Double(drag.translation.height) * span / 170)
            }.onEnded { _ in origin = nil })
            .onTapGesture(count: 2) { synth.set(c, c.initial) }
            .help("Drag up or down to adjust \(c.name.lowercased()). Double-click to reset.")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.name)
            .accessibilityValue(c.display(synth.shown(c)))
            .accessibilityAdjustableAction { direction in
                synth.set(c, synth.shown(c) + (direction == .increment ? c.increment : -c.increment))
            }
    }
}

/// Asks before something that is hard to put back.
@MainActor func confirm(_ question: String, _ action: String) -> Bool {
    let alert = NSAlert()
    alert.messageText = question
    alert.addButton(withTitle: action)
    alert.addButton(withTitle: "Cancel")
    return alert.runModal() == .alertFirstButtonReturn
}
