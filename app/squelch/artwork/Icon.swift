import SwiftUI
import AppKit

// Draw each size from the same geometry. Simplify the jack detail at Dock tile sizes.
struct NativeIcon: View {
    let small: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 190, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.19, green: 0.25, blue: 0.29),
                                               Color(red: 0.03, green: 0.06, blue: 0.09)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 190, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 5))
                .frame(width: 824, height: 824).shadow(color: .black.opacity(0.36), radius: 15, y: 15)
            let cable = Path { p in
                p.move(to: CGPoint(x: 330, y: 742))
                p.addLine(to: CGPoint(x: 330, y: 384))
                p.addCurve(to: CGPoint(x: 522, y: 263), control1: CGPoint(x: 330, y: 284),
                           control2: CGPoint(x: 388, y: 263))
                p.addCurve(to: CGPoint(x: 522, y: 593), control1: CGPoint(x: 783, y: 263),
                           control2: CGPoint(x: 783, y: 593))
            }
            cable.stroke(LinearGradient(colors: [Color(red: 1, green: 0.79, blue: 0.24),
                                                   Color(red: 1, green: 0.34, blue: 0.16)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing),
                         style: StrokeStyle(lineWidth: small ? 117 : 100, lineCap: .round))
                .shadow(color: .black.opacity(0.6), radius: 10, y: 13)
            Circle().fill(Color(red: 0.25, green: 0.94, blue: 0.89).gradient)
                .frame(width: 151, height: 151)
                .overlay { if !small { Circle().fill(.black.opacity(0.85)).frame(width: 63, height: 63) } }
                .shadow(color: .black.opacity(0.4), radius: 6, y: 6).position(x: 522, y: 593)
        }.frame(width: 1024, height: 1024)
    }
}

@main enum Icons {
    @MainActor static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let renderer = ImageRenderer(content: NativeIcon(small: size*factor <= 32))
                renderer.scale = CGFloat(size * factor)/1024
                let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
                let name = "icon_\(size)x\(size)" + (factor == 1 ? "" : "@2x") + ".png"
                try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
            }
        }
    }
}
