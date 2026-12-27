import SwiftUI

/// A meadow with one plant per lesson. It is the menu and the only reward.
struct HomeView: View {
    let open: (Visit) -> Void

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @State private var showGrownUps = false

    private let curriculum = Curriculum.shared

    var body: some View {
        let progress = store.progress
        let resting = progress.isRestingToday(ReadingProgress.day())
        let next = progress.nextVisit(in: curriculum)

        GeometryReader { geo in
            let plant = min(geo.size.width / 4.6, geo.size.height / 7.2)
            ZStack {
                MeadowBackground()
                ForEach(curriculum.lessons.indices, id: \.self) { i in
                    let isNext = next?.lesson == i && !resting
                    let done = progress.stagesDone(i)
                    Button {
                        if isNext, let next {
                            open(next)
                        } else if done > 0 {
                            open(Visit(lesson: i, stage: curriculum.lessons[i].stages[done - 1]))
                        }
                    } label: {
                        PlantView(kind: i, stage: done, of: curriculum.lessons[i].stages.count, isNext: isNext)
                            .frame(width: plant, height: plant)
                    }
                    .buttonStyle(QuietPress())
                    .disabled(!isNext && done == 0)
                    .accessibilityLabel(isNext ? "Next lesson" : "Lesson \(i + 1)")
                    .accessibilityIdentifier(isNext ? "Next lesson" : "Lesson \(i + 1)")
                    .position(place(i, in: geo.size))
                }
            }
            .overlay(alignment: .topTrailing) { grownUpsButton }
        }
        .onAppear {
            if next == nil {
                voice.say(.text("Your meadow is full. Pick any flower to read again."))
            } else if resting {
                voice.say(.text("The meadow is resting now. You can visit a flower you know."))
            }
        }
        .sheet(isPresented: $showGrownUps) { GrownUpsView() }
    }

    /// Four across, five down, nudged off the grid so it feels planted by hand.
    private func place(_ i: Int, in size: CGSize) -> CGPoint {
        let row = i / 4
        let column = row.isMultiple(of: 2) ? i % 4 : 3 - i % 4
        let nudge = CGFloat((i * 37) % 11 - 5) / 5
        return CGPoint(
            x: size.width * (0.14 + 0.24 * CGFloat(column)) + nudge * size.width * 0.02,
            y: size.height * (0.93 - 0.155 * CGFloat(row)) - nudge * size.height * 0.015 - size.height * 0.03)
    }

    private var grownUpsButton: some View {
        Text("Grown-ups: hold")
            .font(.footnote)
            .foregroundStyle(Palette.inkSoft)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Capsule().fill(Palette.card.opacity(0.7)))
            .padding(12)
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: 2) { showGrownUps = true }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { showGrownUps = true }
            .accessibilityIdentifier("Grown-ups")
    }
}

struct MeadowBackground: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.sky))
            let hills: [(CGFloat, CGFloat, Color)] = [
                (0.17, 0.05, Color(red: 0.80, green: 0.84, blue: 0.79)),
                (0.33, -0.04, Color(red: 0.80, green: 0.84, blue: 0.755)),
                (0.55, 0.05, Color(red: 0.78, green: 0.825, blue: 0.73)),
            ]
            for (top, bend, color) in hills {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: size.height * top))
                path.addCurve(
                    to: CGPoint(x: size.width, y: size.height * (top + bend * 0.5)),
                    control1: CGPoint(x: size.width * 0.3, y: size.height * (top - bend)),
                    control2: CGPoint(x: size.width * 0.7, y: size.height * (top + bend)))
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.addLine(to: CGPoint(x: 0, y: size.height))
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Seed, then sprout, then bud, then flower. One step per visit.
struct PlantView: View {
    let kind: Int
    let stage: Int
    let of: Int
    var isNext = false

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let ground = CGPoint(x: w / 2, y: h * 0.78)
            let growth = of == 0 ? 0 : CGFloat(min(stage, of)) / CGFloat(of)

            if isNext {
                let ring = CGRect(x: w * 0.05, y: h * 0.05, width: w * 0.9, height: h * 0.9)
                context.fill(Path(ellipseIn: ring), with: .color(Palette.card.opacity(0.85)))
            }
            context.fill(
                Path(ellipseIn: CGRect(x: w * 0.38, y: ground.y - h * 0.05, width: w * 0.24, height: h * 0.08)),
                with: .color(Palette.clay.opacity(isNext || stage > 0 ? 0.9 : 0.35)))
            if stage == 0, isNext {
                // A seed, waiting.
                context.fill(
                    Path(ellipseIn: CGRect(x: w * 0.43, y: h * 0.42, width: w * 0.14, height: h * 0.2)),
                    with: .color(Palette.sageDeep))
            }
            guard growth > 0 else { return }

            let top = CGPoint(x: w / 2 + w * 0.04 * CGFloat(kind % 3 - 1), y: ground.y - h * (0.12 + 0.34 * growth))
            var stem = Path()
            stem.move(to: ground)
            stem.addQuadCurve(to: top, control: CGPoint(x: w * 0.47, y: (ground.y + top.y) / 2))
            context.stroke(stem, with: .color(Palette.sageDeep), style: StrokeStyle(lineWidth: w * 0.035, lineCap: .round))

            for side in [-1.0, 1.0] {
                let base = CGPoint(x: w / 2, y: ground.y - h * 0.12)
                let tip = CGPoint(x: base.x + side * w * 0.2, y: base.y - h * 0.1)
                var leaf = Path()
                leaf.move(to: base)
                leaf.addQuadCurve(to: tip, control: CGPoint(x: base.x + side * w * 0.05, y: base.y - h * 0.13))
                leaf.addQuadCurve(to: base, control: CGPoint(x: base.x + side * w * 0.17, y: base.y + h * 0.02))
                context.fill(leaf, with: .color(Palette.sageDeep.opacity(0.85)))
            }

            let color = Palette.petals[kind % Palette.petals.count]
            if stage >= of {
                let count = 5 + kind % 4
                let r = w * 0.115
                for p in 0..<count {
                    let angle = Double(p) / Double(count) * 2 * .pi
                    let c = CGPoint(x: top.x + cos(angle) * r * 1.15, y: top.y + sin(angle) * r * 1.15)
                    context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
                }
                let m = r * 0.85
                context.fill(
                    Path(ellipseIn: CGRect(x: top.x - m, y: top.y - m, width: 2 * m, height: 2 * m)),
                    with: .color(Palette.clay))
            } else if stage == of - 1 {
                let r = w * 0.08
                context.fill(
                    Path(ellipseIn: CGRect(x: top.x - r, y: top.y - r * 1.6, width: 2 * r, height: 2.8 * r)),
                    with: .color(color))
            }
        }
    }
}
