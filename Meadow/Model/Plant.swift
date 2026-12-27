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

/// Draws a plant part by part, so it can bend in the breeze, unfurl as it grows
/// and droop when it is thirsty.
struct PlantView: View, Animatable {
    let plant: Plant
    var color = 0
    var growth: Double
    /// Droops at 1 and stands up straight at 0.
    var thirst = 0.0
    /// The clock, or nil to stand still.
    var time: Double?
    var seed = 0
    /// How hard it is being brushed or blown, on top of the usual breeze.
    var rustle = 0.0

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(growth, AnimatablePair(thirst, rustle)) }
        set {
            growth = newValue.first
            thirst = newValue.second.first
            rustle = newValue.second.second
        }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 200, y: size.height / 240)
            for (i, part) in plant.parts.enumerated() { draw(part, i, in: context) }
        }
        .aspectRatio(200 / 240, contentMode: .fit)
    }

    /// Moves a point with the breeze. The base stays put and the top moves most,
    /// so every leaf and flower stays joined to its stem.
    private func bend(_ x: Double, _ y: Double) -> CGPoint {
        let height = max(0, (225 - y) / 225)
        let reach = pow(height, 1.6)
        var dx = 0.0
        if let time {
            let s = time + Double(seed) * 1.7
            // A slow breeze that comes and goes, with a small ripple up the stem.
            let breeze = sin(s * 0.9) * (0.65 + 0.35 * sin(s * 0.23)) + 0.3 * sin(s * 2.1 - height * 2.5)
            dx = reach * (5 * breeze + 12 * rustle * sin(s * 7 - height * 2))
        }
        let droop = thirst * reach
        return CGPoint(x: x + dx + droop * 20, y: y + droop * 16)
    }

    private func draw(_ part: Plant.Part, _ index: Int, in context: GraphicsContext) {
        let raw = min(1, max(0, (growth - part.t[0]) / (part.t[1] - part.t[0])))
        guard raw > 0 else { return }
        let fill = GraphicsContext.Shading.color(tone(part.c))

        if part.k == .stem, let q = part.q {
            let t = 1 - pow(1 - raw, 3)
            let start = CGPoint(x: part.x, y: part.y)
            let a = CGPoint(x: part.x + (q[0] - part.x) * t, y: part.y + (q[1] - part.y) * t)
            let b = CGPoint(x: q[0] + (q[2] - q[0]) * t, y: q[1] + (q[3] - q[1]) * t)
            let end = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            var path = Path()
            path.move(to: bend(start.x, start.y))
            path.addQuadCurve(to: bend(end.x, end.y), control: bend(a.x, a.y))
            context.stroke(path, with: fill, style: StrokeStyle(lineWidth: part.w * (0.5 + 0.5 * t), lineCap: .round))
            return
        }
        // Leaves and petals open a little too far, then settle.
        let back = 1.4, u = raw - 1
        let t = 1 + (back + 1) * u * u * u + back * u * u
        let opened = 1 - pow(1 - raw, 2)
        var angle = part.a, width = part.w * t
        switch part.k {
        case .leaf:
            // A new leaf points up and is folded narrow. A thirsty one hangs.
            angle = part.a * (0.3 + 0.7 * opened) + thirst * (part.a < 0 ? -34 : 34) * (abs(part.a) < 120 ? 1 : 0)
            width *= 0.35 + 0.65 * opened
        case .petal:
            width *= 0.3 + 0.7 * opened
        default: break
        }
        if let time {
            let own = time + Double(index) * 0.83 + Double(seed)
            let swing: Double
            switch part.k {
            case .leaf: swing = 2.2
            case .bell, .berry: swing = 4
            case .petal: swing = 0.9
            default: swing = 0
            }
            angle += swing * (sin(own * 1.25) + 3 * rustle * sin(own * 8))
        }
        let place = bend(part.x, part.y)
        var local = context
        local.translateBy(x: place.x, y: place.y)
        local.rotate(by: .degrees(angle))
        local.fill(Self.shape(part.k, length: part.l * t, half: width / 2), with: fill)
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
