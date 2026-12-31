import SwiftUI

/// Press a step and slide along the row to toggle each step the pointer meets,
/// as on a hardware drum machine.
struct StepRun {
    private var done: Set<Int> = []
    private var last: CGFloat?

    /// Steps newly reached by moving to `x`, in the order they were crossed. Fast moves
    /// skip pixels, so this looks at everything since the last position. Each step
    /// counts once per press, so a wobble on an edge can't flick it back.
    mutating func reach(_ x: CGFloat, cell: CGFloat, left: (Int) -> CGFloat) -> [Int] {
        guard x.isFinite else { return [] }
        let from = last ?? x
        last = x
        let crossed = (0..<16).filter { i in
            // A step owns its left edge but not its right, so no point belongs to two of them.
            let right = i < 15 ? min(left(i) + cell, left(i + 1)) : left(i) + cell
            return left(i) <= max(from, x) && right > min(from, x) && !done.contains(i)
        }
        done.formUnion(crossed)
        return x < from ? crossed.reversed() : crossed
    }
}

/// Lies over a row of sixteen steps and takes the mouse. The step buttons beneath
/// stay in place for VoiceOver.
struct StepSlide: View {
    let cell: CGFloat
    let left: (Int) -> CGFloat
    /// The step, and whether it is the one that was pressed.
    let toggle: (Int, Bool) -> Void
    @State private var run = StepRun()
    @State private var pressed = false
    @GestureState private var down = false

    var body: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($down) { _, state, _ in state = true }
                .onChanged { drag in
                    for i in run.reach(drag.location.x, cell: cell, left: left) { toggle(i, !pressed) }
                    pressed = true
                }
                .onEnded { _ in finish() })
            // A cancelled drag never reaches onEnded.
            .onChange(of: down) { _, on in if !on { finish() } }
            .accessibilityHidden(true)
    }

    private func finish() {
        run = StepRun()
        pressed = false
    }
}
