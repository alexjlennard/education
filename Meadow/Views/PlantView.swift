import SwiftUI

/// Draws a plant at any point of its life. It comes up as a seedling, its leaves
/// ride up and unfold as the stem gets longer, buds swell and show their colour,
/// and the flowers open. It also bends in the breeze and droops when thirsty.
///
/// Each visit ends on something worth seeing: a leafy young plant after the
/// first, buds after the second, flowers after the last.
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
            guard growth > 0 else { return }
            context.scaleBy(x: size.width / 200, y: size.height / 240)
            let middle = middleStem
            for (i, part) in plant.parts.enumerated() {
                if part.isStem {
                    drawStem(part, isMiddle: i == middle, in: context)
                } else {
                    if part.bud != nil { drawBud(part, in: context) }
                    drawPart(part, i, in: context)
                }
            }
        }
        .aspectRatio(200 / 240, contentMode: .fit)
    }

    // MARK: Growing

    private var isFern: Bool { plant.name == "fern" }
    private var hasSeedLeaves: Bool { !isFern && plant.name != "mushroom" }

    /// The seed leaves open on the stem nearest the middle.
    private var middleStem: Int? {
        func distance(_ i: Int) -> Double { abs((plant.parts[i].q?[2] ?? 0) - 100) }
        return plant.parts.indices.filter { plant.parts[$0].isFromSoil }.min { distance($0) < distance($1) }
    }

    /// How much of a stem is up, from 0 to 1. Every stem keeps getting longer
    /// until the flowers open.
    static func stemLength(_ part: Plant.Part, growth: Double) -> Double {
        let delay = part.t[0] * 0.55
        let g = (growth - delay) / (1 - delay)
        return ease(along(g, [(0, 0), (0.1, 0.24), (0.33, 0.52), (0.67, 0.76), (0.92, 1), (1, 1)]))
    }

    /// Flowers and fruit open late, so the last visit is the one that shows them.
    private static func late(_ t: Double) -> Double {
        along(t, [(0, 0), (0.4, 0.42), (0.6, 0.7), (1, 1)])
    }

    /// Where a part is now. `spread` is how far a part that stands away from its
    /// stem has moved out to its place.
    private func place(_ part: Plant.Part, spread: Double = 1) -> CGPoint {
        guard part.on[0] >= 0 else {
            // Joined to the soil. A pumpkin's stalk rises as the pumpkin swells.
            let lift = part.y < 200 ? (part.y - 224) * (spread - 1) : 0
            return CGPoint(x: part.x, y: part.y + lift)
        }
        let stem = plant.parts[Int(part.on[0])]
        let base = place(stem)
        let end = stem.point(part.on[1])
        let now = stem.point(part.on[1] * Self.stemLength(stem, growth: growth))
        return CGPoint(x: now.x + base.x - stem.x + (part.x - end.x) * spread,
                       y: now.y + base.y - stem.y + (part.y - end.y) * spread)
    }

    /// Moves a point with the breeze. The base stays put and the top moves most,
    /// so every leaf and flower stays joined to its stem.
    private func bend(_ p: CGPoint) -> CGPoint {
        let height = max(0, (225 - p.y) / 225)
        let reach = pow(height, 1.6)
        var dx = 0.0
        if let time {
            let s = time + Double(seed) * 1.7
            // A slow breeze that comes and goes, with a small ripple up the stem.
            let breeze = sin(s * 0.9) * (0.65 + 0.35 * sin(s * 0.23)) + 0.3 * sin(s * 2.1 - height * 2.5)
            dx = reach * (5 * breeze + 12 * rustle * sin(s * 7 - height * 2))
        }
        let droop = thirst * reach
        return CGPoint(x: p.x + dx + droop * 20, y: p.y + droop * 16)
    }

    private func swing(_ part: Plant.Part, _ index: Int) -> Double {
        guard let time else { return 0 }
        let amount: Double
        switch part.k {
        case .leaf: amount = 2.2
        case .bell, .berry: amount = 4
        case .petal: amount = 0.9
        default: return 0
        }
        let own = time + Double(index) * 0.83 + Double(seed)
        return amount * (sin(own * 1.25) + 3 * rustle * sin(own * 8))
    }

    // MARK: Stems

    private func path(of stem: Plant.Part, from start: CGPoint, length t: Double) -> Path {
        let q = stem.q ?? [stem.x, stem.y, stem.x, stem.y]
        let shift = CGPoint(x: start.x - stem.x, y: start.y - stem.y)
        let end = stem.point(t)
        let control = CGPoint(x: mix(stem.x, q[0], t) + shift.x, y: mix(stem.y, q[1], t) + shift.y)
        var path = Path()
        path.move(to: bend(start))
        path.addQuadCurve(to: bend(CGPoint(x: end.x + shift.x, y: end.y + shift.y)), control: bend(control))
        return path
    }

    private func drawStem(_ stem: Plant.Part, isMiddle: Bool, in context: GraphicsContext) {
        let length = Self.stemLength(stem, growth: growth)
        guard length > 0 else { return }
        let tone = paint(stem.c)
        let width = stem.w * mix(0.55, 1, ease(growth / 0.9))
        let line = path(of: stem, from: place(stem), length: length)
        context.stroke(line, with: .color(tone.shaded(-0.08).color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        if stem.w >= 4 {
            // Light along one side.
            var side = context
            side.translateBy(x: -width * 0.16, y: 0)
            side.stroke(line, with: .color(tone.shaded(0.16).color), style: StrokeStyle(lineWidth: width * 0.36, lineCap: .round))
        }
        if isMiddle, hasSeedLeaves { drawSeedLeaves(stem, length, in: context) }
        guard stem.isFromSoil else { return }
        let tip = stem.point(length), below = stem.point(max(0, length - 0.05))
        if isFern {
            drawCurl(tip, below, length, turnsLeft: (stem.q?[2] ?? 100) < 100, width: width, tone: tone, in: context)
        } else if hasSeedLeaves, stem.w >= 3.5 {
            drawGrowingTip(tip, below, delay: stem.t[0] * 0.55, in: context)
        }
    }

    /// The first two round leaves. They stay low and fade once the real ones are out.
    private func drawSeedLeaves(_ stem: Plant.Part, _ length: Double, in context: GraphicsContext) {
        let size = ease(growth / 0.13) * (1 - ease((growth - 0.42) / 0.2))
        guard size > 0.01 else { return }
        let spot = bend(stem.point(min(length, 0.2)))
        let open = mix(10, 64, ease((growth - 0.03) / 0.14)) + thirst * 30
        for side in [-1.0, 1] {
            var leaf = context
            leaf.translateBy(x: spot.x, y: spot.y)
            leaf.rotate(by: .degrees(side * open))
            fillLeaf(length: 30 * size, half: 10 * size, curl: side * 0.12, tone: RGB(side < 0 ? "#a6c08f" : "#97b384"), veins: size > 0.5, in: leaf)
        }
    }

    /// Young leaves at the top of a stem, until the buds take their place.
    private func drawGrowingTip(_ tip: CGPoint, _ below: CGPoint, delay: Double, in context: GraphicsContext) {
        let size = ease((growth - delay - 0.06) / 0.12) * (1 - ease((growth - 0.5) / 0.15))
        guard size > 0.02 else { return }
        let spot = bend(tip), under = bend(below)
        let lean = atan2(spot.x - under.x, under.y - spot.y) * 180 / .pi
        let open = mix(12, 40, ease(growth / 0.4)) + thirst * 40
        for (side, length, hex) in [(-1.0, 22.0, "#9cb887"), (1, 19, "#8fab84"), (-0.2, 19, "#b3c99b")] {
            var leaf = context
            leaf.translateBy(x: spot.x, y: spot.y)
            leaf.rotate(by: .degrees(lean + side * open))
            fillLeaf(length: length * size, half: length * 0.27 * size, curl: side * 0.16, tone: RGB(hex), veins: true, in: leaf)
        }
    }

    /// A young fern is rolled up at the end and unrolls as it grows.
    private func drawCurl(_ tip: CGPoint, _ below: CGPoint, _ length: Double, turnsLeft: Bool, width: Double, tone: RGB,
                          in context: GraphicsContext) {
        let radius = (3 + 7 * ease(length / 0.5)) * (1 - ease((length - 0.72) / 0.25))
        guard radius > 0.3 else { return }
        let turn = turnsLeft ? -1.0 : 1
        let end = bend(tip), under = bend(below)
        let heading = atan2(end.y - under.y, end.x - under.x)
        let centre = CGPoint(x: end.x - turn * sin(heading) * radius, y: end.y + turn * cos(heading) * radius)
        let points = (0...26).map { step -> CGPoint in
            let u = Double(step) / 26
            let angle = heading - turn * .pi / 2 + turn * u * 8.5
            let reach = radius * (1 - 0.72 * u)
            return CGPoint(x: centre.x + reach * cos(angle), y: centre.y + reach * sin(angle))
        }
        var path = Path()
        path.addLines(points)
        context.stroke(path, with: .color(tone.shaded(0.05).color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    // MARK: Buds

    /// A green bud that shows its colour at the top just before it opens.
    private func drawBud(_ part: Plant.Part, in context: GraphicsContext) {
        guard let bud = part.bud else { return }
        let opens = Self.late(bud[1])
        let swell = ease((growth - opens + 0.34) / 0.34)
        let gone = ease((growth - opens - 0.03) / 0.1)
        guard swell > 0.01, gone < 1 else { return }
        let length = bud[0] * 0.62 * swell * (1 - gone * 0.5), half = length * 0.36
        let spot = bend(place(part))
        var local = context
        local.translateBy(x: spot.x, y: spot.y + length * 0.3)
        let show = ease((growth - opens + 0.16) / 0.16)
        if show > 0 {
            for angle in [-9.0, 9, 0] {
                var petal = local
                petal.translateBy(x: 0, y: -length * 0.35)
                petal.rotate(by: .degrees(angle))
                let path = Self.shape(.petal, length: length * 0.62 * (0.7 + 0.5 * show), half: half * 0.62)
                petal.fill(path, with: .color(paint(angle == 0 ? "bloom" : "bloomDark").color))
            }
        }
        for side in [-1.0, 1, 0] {
            var sepal = local
            sepal.rotate(by: .degrees(side * (8 + 16 * show)))
            fillLeaf(length: length * (side == 0 ? 0.86 : 0.92), half: half * 0.72, curl: 0,
                     tone: RGB(side == 0 ? "#93b189" : "#7c9d75"), veins: false, in: sepal)
        }
    }

    // MARK: Leaves, petals and fruit

    private struct Pose {
        var size = 0.0
        var spread = 0.0
        var angle: Double
        var width: Double
        var curl = 0.0
        /// A round flower is seen from the side as it opens, then turns to face her.
        var tilt = 1.0
        /// From green to its own colour.
        var ripe = 1.0
    }

    private func isGreen(_ part: Plant.Part) -> Bool { part.c == "leaf" || part.c == "leafDark" }

    private func posed(_ part: Plant.Part) -> Pose? {
        var pose = Pose(angle: part.a, width: part.w)
        if isFern || part.k == .cap || (isGreen(part) && part.t[0] < 0.6) {
            let start = part.t[0] * 0.5
            let r = (growth - start) / (min(1, part.t[1] + 0.02) - start)
            guard r > 0 else { return nil }
            pose.size = ease(r * 1.05)
            pose.spread = pose.size
            if part.k == .leaf {
                // A new leaf points up, folded narrow and curled in. Then it opens out.
                let open = ease((r - 0.1) / 0.8)
                let side = abs(part.a) < 120 && part.a != 0 ? (part.a < 0 ? -1.0 : 1) : 0
                pose.angle = part.a * mix(0.2, 1, open) + thirst * side * 34
                pose.width *= mix(0.4, 1, open)
                pose.curl = side * mix(-0.25, 0.14, open) * (part.l > 25 ? 1 : 0.3)
            } else if part.k == .cap {
                pose.size = ease(growth / 0.08) * 0.26 + 0.74 * ease(r)
                pose.spread = mix(0.4, 1, ease(r))
                pose.width *= mix(0.7, 1, ease(r))
                if part.on[0] >= 0 { pose.size *= ease(Self.stemLength(plant.parts[Int(part.on[0])], growth: growth) / 0.12) }
            }
            return pose
        }
        let start = Self.late(part.t[0]), end = Self.late(part.t[1])
        let open = ease((growth - start) / (end - start))
        if part.head == true {
            pose.size = 1 - pow(1 - open, 2.2)
            // Still inside the bud.
            guard pose.size > 0.13 else { return nil }
            pose.tilt = mix(0.45, 1, ease((growth - start - 0.02) / (end - start)))
            pose.width *= mix(0.7, 1, open)
        } else {
            let hasColor = part.c == "bloom" || part.c == "bloomDark"
            // Small and green first, then it swells and colours.
            let small = hasColor || part.k == .stem ? 0.52 : 0
            pose.size = small * ease((growth - start + 0.3) / 0.28) + (1 - small) * open
            guard pose.size > 0.01 else { return nil }
            if hasColor { pose.ripe = ease((growth - start + 0.16) / (end - start + 0.05) * 1.3) }
            if part.k == .petal {
                let turned = remainder(part.a, 360)
                if abs(turned) < 140 { pose.angle = turned * mix(0.45, 1, open) }
                pose.width *= mix(0.8, 1, open)
            } else if part.k == .bell {
                pose.width *= mix(0.7, 1, open)
            }
        }
        pose.spread = pose.size
        return pose
    }

    private func drawPart(_ part: Plant.Part, _ index: Int, in context: GraphicsContext) {
        guard let pose = posed(part), pose.size > 0.01 else { return }
        let own = paint(part.c)
        let unripe = RGB(part.c == "bloom" ? "#a3bd90" : "#84a37b")
        let tone = pose.ripe < 1 ? unripe.mixed(own, min(1, pose.ripe * 2)) : own
        let base = pose.ripe < 1 ? unripe.mixed(own, pose.ripe * pose.ripe) : own
        let length = part.l * pose.size, half = pose.width * pose.size / 2
        let spot = place(part, spread: pose.spread)
        if part.k == .stem {
            context.stroke(path(of: part, from: spot, length: pose.size), with: .color(tone.color),
                           style: StrokeStyle(lineWidth: part.w, lineCap: .round))
            return
        }
        let at = bend(spot)
        var local = context
        local.translateBy(x: at.x, y: at.y)
        local.scaleBy(x: 1, y: pose.tilt)
        local.rotate(by: .degrees(pose.angle + swing(part, index)))
        switch part.k {
        case .leaf where isGreen(part) || part.c.hasPrefix("#"):
            fillLeaf(length: length, half: half, curl: pose.curl, tone: tone, veins: part.w >= 11 && pose.size > 0.25, in: local)
        case .disc where part.w >= 38 && (isGreen(part) || part.c == "#a9c09a"):
            fillFoliage(radius: half, tone: tone, seed: index, in: local)
        case .disc:
            fillDisc(part, radius: half, tone: tone, in: local)
        case .oval, .cap:
            local.fill(Self.shape(part.k, length: length, half: half), with: .linearGradient(
                Gradient(colors: [tone.shaded(0.14).color, tone.shaded(-0.1).color]),
                startPoint: CGPoint(x: -half, y: -length), endPoint: CGPoint(x: half, y: 0)))
        default:
            let shape = Self.shape(part.k, length: length, half: half, curl: pose.curl)
            guard part.w >= 8, !isFern else { return local.fill(shape, with: .color(tone.color)) }
            let colors = [base.shaded(-0.16).color, base.mixed(tone, 0.7).color, tone.shaded(0.1).color]
            local.fill(shape, with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: -length)))
            if part.k == .petal || part.k == .leaf, part.w >= 11, part.l >= 20 {
                var crease = Path()
                crease.move(to: CGPoint(x: 0, y: -length * 0.2))
                crease.addLine(to: CGPoint(x: 0, y: -length * 0.72))
                local.stroke(crease, with: .color(tone.shaded(-0.12).color.opacity(0.5)), lineWidth: 0.9)
            }
        }
    }

    /// A leaf with one side in shade and pale veins.
    private func fillLeaf(length l: Double, half w: Double, curl: Double, tone: RGB, veins: Bool, in context: GraphicsContext) {
        let colors = [tone.shaded(-0.13).color, tone.color, tone.shaded(0.12).color]
        context.fill(Self.shape(.leaf, length: l, half: w, curl: curl),
                     with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: -l)))
        guard veins else { return }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w + curl * y * y * l, y: y * l) }
        var shade = Path()
        shade.move(to: .zero)
        shade.addQuadCurve(to: p(0, -1), control: p(0, -0.5))
        shade.addCurve(to: .zero, control1: p(0.9, -0.75), control2: p(1.3, -0.35))
        context.fill(shade, with: .color(Color(hex: "#3c5a42").opacity(0.13)))
        var lines = Path()
        lines.move(to: CGPoint(x: 0, y: -l * 0.04))
        lines.addQuadCurve(to: p(0, -0.86), control: p(0, -0.45))
        for y in [-0.28, -0.45, -0.62] {
            let reach = 0.5 * (1 - abs(y + 0.42))
            for side in [-1.0, 1] {
                lines.move(to: p(0, y))
                lines.addLine(to: p(side * reach, y - 0.13))
            }
        }
        context.stroke(lines, with: .color(tone.shaded(0.28).color.opacity(0.6)), style: StrokeStyle(lineWidth: max(0.6, w * 0.09), lineCap: .round))
    }

    /// Fruit, or the middle of a flower with its seeds.
    private func fillDisc(_ part: Plant.Part, radius: Double, tone: RGB, in context: GraphicsContext) {
        let circle = Self.shape(.disc, length: radius, half: radius)
        guard part.w >= 9 else { return context.fill(circle, with: .color(tone.color)) }
        context.fill(circle, with: .radialGradient(
            Gradient(colors: [tone.shaded(0.14).color, tone.shaded(-0.07).color]),
            center: CGPoint(x: -radius * 0.3, y: -radius * 0.35), startRadius: 0, endRadius: radius * 1.35))
        guard part.head == true, part.w >= 12, !isGreen(part) else { return }
        let count = min(30, Int(part.w)), size = max(0.4, radius * 0.055)
        var seeds = Path()
        for n in 1..<count {
            let angle = Double(n) * 2.4, reach = radius * 0.88 * sqrt(Double(n) / Double(count))
            seeds.addEllipse(in: CGRect(x: reach * cos(angle) - size, y: reach * sin(angle) - size, width: size * 2, height: size * 2))
        }
        context.fill(seeds, with: .color(tone.shaded(-0.2).color))
    }

    /// The leafy top of a bush or tree.
    private func fillFoliage(radius r: Double, tone: RGB, seed: Int, in context: GraphicsContext) {
        let count = Int((9 + r / 5).rounded()), turn = Double(seed) * 0.37
        func edge(_ i: Double, _ reach: Double) -> CGPoint {
            let angle = (i + turn) / Double(count) * 2 * .pi
            return CGPoint(x: cos(angle) * r * reach, y: sin(angle) * r * reach)
        }
        var outline = Path()
        outline.move(to: edge(0, 0.96))
        for i in 1...count { outline.addQuadCurve(to: edge(Double(i), 0.96), control: edge(Double(i) - 0.5, 1.16)) }
        outline.closeSubpath()
        context.fill(outline, with: .linearGradient(
            Gradient(colors: [tone.shaded(0.13).color, tone.shaded(-0.12).color]),
            startPoint: CGPoint(x: -r * 0.5, y: -r), endPoint: CGPoint(x: r * 0.4, y: r)))
        let leaf = Self.shape(.leaf, length: min(12, r * 0.36), half: min(3.4, r * 0.1))
        var light = Path(), dark = Path()
        for i in 1..<max(2, Int(Double(count) * 1.1)) {
            let angle = Double(i) * 2.4 + Double(seed), reach = r * 0.86 * sqrt(Double(i) / (Double(count) * 1.1))
            let move = CGAffineTransform(translationX: reach * cos(angle), y: reach * sin(angle))
                .rotated(by: sin(Double(i) * 5.1 + Double(seed)) * 0.9)
            if i.isMultiple(of: 2) { dark.addPath(leaf, transform: move) } else { light.addPath(leaf, transform: move) }
        }
        context.fill(light, with: .color(tone.shaded(0.13).color))
        context.fill(dark, with: .color(tone.shaded(-0.1).color))
    }

    private func paint(_ name: String) -> RGB {
        let pair = plant.colors[color % plant.colors.count]
        switch name {
        case "bloom": return RGB(pair[0])
        case "bloomDark": return RGB(pair[1])
        case "leaf": return RGB("#8fab84")
        case "leafDark", "stem": return RGB("#6c8d6e")
        default: return RGB(name)
        }
    }

    /// `curl` bends the tip to one side.
    private static func shape(_ kind: Plant.Part.Kind, length l: Double, half w: Double, curl: Double = 0) -> Path {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w + curl * y * y * l, y: y * l) }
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

/// A colour that can be mixed and shaded.
private struct RGB {
    var r, g, b: Double

    init(_ hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
        r = Double(value >> 16 & 255) / 255
        g = Double(value >> 8 & 255) / 255
        b = Double(value & 255) / 255
    }

    var color: Color { Color(red: r, green: g, blue: b) }

    func mixed(_ other: RGB, _ t: Double) -> RGB {
        var result = self
        result.r = mix(r, other.r, t)
        result.g = mix(g, other.g, t)
        result.b = mix(b, other.b, t)
        return result
    }

    /// Lighter above 0, darker below.
    func shaded(_ amount: Double) -> RGB {
        var result = self
        for part in [\RGB.r, \RGB.g, \RGB.b] {
            result[keyPath: part] = amount > 0 ? mix(self[keyPath: part], 1, amount) : self[keyPath: part] * (1 + amount)
        }
        return result
    }
}

private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

/// Starts and stops gently. Anything outside 0 to 1 is held at the ends.
private func ease(_ t: Double) -> Double {
    let t = min(1, max(0, t))
    return t * t * (3 - 2 * t)
}

/// A value read off a line drawn through points.
private func along(_ x: Double, _ points: [(Double, Double)]) -> Double {
    guard let first = points.first, x > first.0 else { return points.first?.1 ?? 0 }
    for (a, b) in zip(points, points.dropFirst()) where x <= b.0 {
        return mix(a.1, b.1, (x - a.0) / (b.0 - a.0))
    }
    return points.last?.1 ?? 0
}
