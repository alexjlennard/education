import SwiftUI

/// A plant drawn from parts that each grow during their own share of the time.
/// The shapes come from `tools/make_art.py`.
struct Plant: Decodable {
    struct Part: Decodable {
        enum Kind: String, Decodable { case stem, leaf, petal, bell, berry, cap, disc, oval }
        let k: Kind
        let x, y, l, w, a: Double
        let c: String
        let t: [Double]
        let q: [Double]?
    }

    /// Where the plant and its visitor live, on the 2600 x 1000 meadow.
    struct Spot: Decodable {
        struct Visitor: Decodable {
            let art: String
            let x, y, size: Double
        }
        let x, y, scale: Double
        let visitor: Visitor
    }

    let name: String
    let colors: [[String]]
    let parts: [Part]
    let spot: Spot

    static let all: [Plant] = loadResource("plants")

    /// "a tulip", "an allium".
    var introduction: String { "You grew \("aeiou".contains(name.first ?? "x") ? "an" : "a") \(name)." }
}

struct PlantView: View, Animatable {
    let plant: Plant
    var color = 0
    var growth: Double

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 200, y: size.height / 240)
            for part in plant.parts { draw(part, in: context) }
        }
        .aspectRatio(200 / 240, contentMode: .fit)
    }

    private func draw(_ part: Plant.Part, in context: GraphicsContext) {
        let raw = min(1, max(0, (growth - part.t[0]) / (part.t[1] - part.t[0])))
        guard raw > 0 else { return }
        let t = 1 - pow(1 - raw, 3)
        let fill = GraphicsContext.Shading.color(tone(part.c))

        if part.k == .stem, let q = part.q {
            let start = CGPoint(x: part.x, y: part.y)
            let a = CGPoint(x: part.x + (q[0] - part.x) * t, y: part.y + (q[1] - part.y) * t)
            let b = CGPoint(x: q[0] + (q[2] - q[0]) * t, y: q[1] + (q[3] - q[1]) * t)
            var path = Path()
            path.move(to: start)
            path.addQuadCurve(to: CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), control: a)
            context.stroke(path, with: fill, style: StrokeStyle(lineWidth: part.w * (0.5 + 0.5 * t), lineCap: .round))
            return
        }
        var local = context
        local.translateBy(x: part.x, y: part.y)
        local.rotate(by: .degrees(part.a))
        local.fill(Self.shape(part.k, length: part.l * t, half: part.w * t / 2), with: fill)
    }

    private func tone(_ name: String) -> Color {
        let pair = plant.colors[color % plant.colors.count]
        switch name {
        case "bloom": return Color(hex: pair[0])
        case "bloomDark": return Color(hex: pair[1])
        case "leaf": return Color(hex: "#8fab84")
        case "leafDark", "stem": return Color(hex: "#6c8d6e")
        default: return Color(hex: name)
        }
    }

    private static func shape(_ kind: Plant.Part.Kind, length l: Double, half w: Double) -> Path {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * l) }
        var path = Path()
        switch kind {
        case .disc, .stem:
            path.addEllipse(in: CGRect(x: -w, y: -w, width: 2 * w, height: 2 * w))
        case .oval:
            path.addEllipse(in: CGRect(x: -w, y: -l, width: 2 * w, height: l))
        case .leaf:
            path.move(to: .zero)
            path.addCurve(to: p(0, -1), control1: p(-1.3, -0.35), control2: p(-0.9, -0.75))
            path.addCurve(to: .zero, control1: p(0.9, -0.75), control2: p(1.3, -0.35))
        case .petal:
            path.move(to: .zero)
            path.addCurve(to: p(0, -1), control1: p(-0.7, -0.2), control2: p(-1.5, -1))
            path.addCurve(to: .zero, control1: p(1.5, -1), control2: p(0.7, -0.2))
        case .berry:
            path.move(to: .zero)
            path.addCurve(to: p(0, -1), control1: p(-1.5, -0.05), control2: p(-0.9, -0.8))
            path.addCurve(to: .zero, control1: p(0.9, -0.8), control2: p(1.5, -0.05))
        case .bell:
            path.move(to: .zero)
            path.addCurve(to: p(-1.1, -1), control1: p(-1.2, -0.1), control2: p(-0.7, -0.7))
            path.addQuadCurve(to: p(0, -1), control: p(-0.5, -0.88))
            path.addQuadCurve(to: p(1.1, -1), control: p(0.5, -0.88))
            path.addCurve(to: .zero, control1: p(0.7, -0.7), control2: p(1.2, -0.1))
        case .cap:
            path.move(to: p(-1, 0))
            path.addCurve(to: p(1, 0), control1: p(-1, -1.3), control2: p(1, -1.3))
            path.addQuadCurve(to: p(-1, 0), control: p(0, 0.2))
        }
        path.closeSubpath()
        return path
    }
}
