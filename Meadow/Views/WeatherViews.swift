import SwiftUI

/// Rain, snow or fog in front of the meadow. Always soft and slow, and it
/// holds still when movement is turned off.
struct Precipitation: View {
    let weather: Weather

    var body: some View {
        switch weather.kind {
        case .rain: Living { time in RainArt(time: time ?? 0, strength: weather.strength) }.quietly()
        case .snow: Living { time in SnowArt(time: time ?? 0, strength: weather.strength) }.quietly()
        case .fog: Living { time in FogArt(time: time ?? 0) }.quietly()
        case .clear, .partly, .cloudy: EmptyView()
        }
    }
}

private extension View {
    func quietly() -> some View { ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true) }
}

/// The same scattered numbers every time, from 0 to 1.
private func scatter(_ i: Int, _ salt: Double) -> Double {
    let x = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
    return x - x.rounded(.down)
}

private struct RainArt: View {
    let time: Double
    let strength: Double

    var body: some View {
        Canvas { context, size in
            // More drops on a wider screen, so it looks equally wet everywhere.
            let count = Int(70 * strength * max(1, size.width / 500))
            for i in 0..<count {
                let near = 0.6 + 0.4 * scatter(i, 1)
                let length = 22 * near * size.height / 850
                let fall = (scatter(i, 2) + time * 0.5 * near).truncatingRemainder(dividingBy: 1)
                let y = fall * (size.height + length * 2) - length
                let x = scatter(i, 3) * (size.width + 60) - y * 0.06
                var drop = Path()
                drop.move(to: CGPoint(x: x, y: y))
                drop.addLine(to: CGPoint(x: x - length * 0.06, y: y + length))
                context.stroke(drop, with: .color(Color(hex: "#f4f8f8").opacity(0.55 * near)), style: StrokeStyle(lineWidth: 2.2 * near, lineCap: .round))
            }
        }
    }
}

private struct SnowArt: View {
    let time: Double
    let strength: Double

    var body: some View {
        Canvas { context, size in
            let count = Int(60 * strength * max(1, size.width / 500))
            for i in 0..<count {
                let near = 0.5 + 0.5 * scatter(i, 4)
                let radius = 4.2 * near * size.height / 850
                let fall = (scatter(i, 5) + time * 0.05 * near).truncatingRemainder(dividingBy: 1)
                let sway = sin(time * 0.6 + Double(i)) * 10 * near
                let x = scatter(i, 6) * size.width + sway, y = fall * (size.height + 20) - 10
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(Color(hex: "#fdfcf8").opacity(0.6 + 0.35 * near)))
            }
        }
    }
}

private struct FogArt: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: "#eef0ec").opacity(0.3)))
            context.addFilter(.blur(radius: size.height * 0.035))
            for i in 0..<6 {
                let width = size.width * (0.9 + 0.5 * scatter(i, 7)), height = size.height * 0.1
                let x = size.width * scatter(i, 8) + sin(time * 0.07 + Double(i) * 1.7) * size.width * 0.12
                let y = size.height * (0.22 + 0.12 * Double(i))
                context.fill(Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height)),
                             with: .color(Color(hex: "#f4f5f1").opacity(0.6)))
            }
        }
    }
}

extension Weather {
    /// How much of the blue and of the sun is behind clouds, from 0 to 1.
    var cover: Double {
        switch kind {
        case .clear, .partly: return 0
        case .cloudy, .snow: return 0.75
        case .fog, .rain: return 0.9
        }
    }

    /// Dulls the colours of the land a little.
    var tint: Color {
        switch kind {
        case .clear, .partly: return .white
        case .cloudy: return Color(hex: "#eceeee")
        case .fog: return Color(hex: "#eef0ef")
        case .rain: return Color(hex: "#d9e0e3")
        case .snow: return Color(hex: "#eef2f6")
        }
    }
}
