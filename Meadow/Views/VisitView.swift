import SwiftUI

/// One short visit. Her plant stands at the bottom of the screen and grows a
/// little with every answer. She moves on when she presses the arrow, never on a timer.
struct VisitView: View {
    /// Settled when the visit opens. The view is rebuilt whenever progress is
    /// saved, and the shuffled letters must not change under her finger.
    private struct Start {
        let steps: [Step]
        let isReread: Bool
        let before: Double
        let after: Double
    }

    let visit: Visit
    let close: () -> Void

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @State private var start: Start
    @State private var index = 0
    @State private var ready = false
    @State private var solved = 0

    init(visit: Visit, progress: ReadingProgress, close: @escaping () -> Void) {
        self.visit = visit
        self.close = close
        let curriculum = Curriculum.shared
        var rng = SystemRandomNumberGenerator()
        let stages = Double(curriculum.lessons[visit.lesson].stages.count)
        let done = progress.stagesDone(visit.lesson)
        _start = State(initialValue: Start(
            steps: VisitPlan(curriculum: curriculum, progress: progress).steps(for: visit, using: &rng),
            isReread: !visit.isPractice && done > visit.stage.rawValue,
            before: progress.growth(visit.lesson, in: curriculum),
            after: Double(max(done, visit.stage.rawValue + 1)) / stages))
    }

    /// Half of the growing waits for the watering can, so she sees it happen.
    private var growth: Double {
        start.before + (start.after - start.before) * 0.5 * Double(solved) / Double(max(start.steps.count, 1))
    }

    /// In a practice visit the plant is already grown. It perks up instead.
    private var thirst: Double {
        visit.isPractice ? 1 - 0.5 * Double(solved) / Double(max(start.steps.count, 1)) : 0
    }

    var body: some View {
        GeometryReader { geo in
            let k: CGFloat = min(geo.size.width, geo.size.height) > 700 ? 1.5 : 1
            let ground = min(170 * k, geo.size.height * 0.23)
            ZStack(alignment: .bottom) {
                Backdrop(ground: ground)
                if index < start.steps.count {
                    VStack(spacing: 0) {
                        HStack {
                            RoundButton(icon: "xmark", label: "Leave", size: 44, action: leave)
                            Spacer()
                        }
                        .padding(.top, 12)
                        stepView(start.steps[index], width: min(geo.size.width - 40, 920))
                            .frame(maxWidth: 920, maxHeight: .infinity)
                            .frame(maxWidth: .infinity)
                            .onAppear { note(start.steps[index]) }
                            .id(index)
                            .transition(.opacity)
                        bed(height: ground, k: k)
                    }
                    .padding(.horizontal, 20)
                } else {
                    WaterView(lesson: visit.lesson, color: seed, from: growth, to: start.after,
                              isReread: start.isReread, isPractice: visit.isPractice, close: leave)
                        .transition(.opacity)
                }
            }
            .environment(\.roomScale, k)
            .animation(.easeInOut(duration: 0.4), value: index)
            .animation(.easeInOut(duration: 0.4), value: ready)
        }
        .onAppear { log.plan(start.steps.count) }
        .onDisappear { voice.stop() }
    }

    private func note(_ step: Step) {
        switch step {
        case .seed: log.show("seed")
        case .meet(let g): log.show("meet", sounds: [g])
        case .trace(let g): log.show("trace", sounds: [g])
        case .find(let target, _): log.show("find", sounds: [target])
        case .starts(let word, _): log.show("starts", sounds: [word.graphemes[0]], word: word.text)
        case .blend(let word): log.show("blend", sounds: word.graphemes, word: word.text)
        case .match(let word, _): log.show("match", sounds: word.graphemes, word: word.text)
        case .build(let word, _): log.show("build", sounds: word.graphemes, word: word.text)
        case .heart(let word): log.show("heart", word: word)
        case .page(let page): log.show("page", word: page.text)
        }
    }

    private var seed: Int { store.progress.seeds[visit.lesson] ?? 0 }

    private func bed(height: CGFloat, k: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            PlantInBed(plant: Plant.all[visit.lesson], color: seed, growth: growth, thirst: thirst)
                .frame(height: height * 1.05)
                .animation(.easeInOut(duration: 1.4), value: solved)
                .frame(maxWidth: .infinity, alignment: .leading)
            if ready {
                RoundButton(icon: "arrow.right", label: "Next", filled: true, size: 80 * min(k, 1.25), action: advance)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }
        }
        .frame(height: height)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func stepView(_ step: Step, width: CGFloat) -> some View {
        let allow = { ready = true }
        let done = {
            log.finishStep()
            ready = true
            solved = index + 1
        }
        let answer: (String, Bool) -> Void = {
            store.progress.recordAnswer($0, firstTry: $1)
            if !$1 { log.missed($0) }
        }
        switch step {
        case .seed:
            SeedView(plant: Plant.all[visit.lesson], chosen: store.progress.seeds[visit.lesson]) {
                store.progress.seeds[visit.lesson] = $0
                done()
            }
        case .meet(let g): MeetView(grapheme: g, done: done)
        case .trace(let g): TraceView(grapheme: g, allow: allow, done: done)
        case .find(let target, let options):
            FindView(target: target, options: options, word: nil, answer: answer, done: done)
        case .starts(let word, let options):
            FindView(target: word.graphemes[0], options: options, word: word, answer: answer, done: done)
        case .blend(let word): BlendView(word: word, width: width, done: done)
        case .match(let word, let options): MatchView(word: word, options: options, width: width, done: done)
        case .build(let word, let tray): BuildView(word: word, tray: tray, width: width, answer: answer, done: done)
        case .heart(let word): HeartView(word: word, done: done)
        case .page(let page):
            PageView(page: page, hearts: Curriculum.shared.heartWords(through: visit.lesson), done: done)
        }
    }

    private func advance() {
        voice.stop()
        ready = false
        index += 1
        solved = max(solved, index)
        if index == start.steps.count { store.progress.finish(visit, on: ReadingProgress.day()) }
    }

    private func leave() {
        voice.stop()
        voice.stopEffect()
        close()
    }
}

/// Paper sky and a low green hill for the plant to stand on.
struct Backdrop: View {
    let ground: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.paper
            Canvas { context, size in
                for (lift, bend, color) in [(ground * 0.82, 26.0, Palette.grass), (ground * 0.5, -18.0, Palette.grassDeep)] {
                    let y = size.height - lift
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addCurve(to: CGPoint(x: size.width, y: y), control1: CGPoint(x: size.width * 0.3, y: y - bend),
                                  control2: CGPoint(x: size.width * 0.7, y: y + bend))
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.addLine(to: CGPoint(x: 0, y: size.height))
                    path.closeSubpath()
                    context.fill(path, with: .color(color))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Her plant in its patch of soil. Touch it and it rustles.
struct PlantInBed: View {
    let plant: Plant
    let color: Int
    let growth: Double
    var thirst = 0.0
    /// Damp soil is darker.
    var damp = 0.0
    @State private var rustle = 0.0

    var body: some View {
        Living { time in
            PlantView(plant: plant, color: color, growth: growth, thirst: thirst, time: time, rustle: rustle)
        }
        .aspectRatio(200 / 240, contentMode: .fit)
        .background(alignment: .bottom) {
            GeometryReader { geo in
                ZStack {
                    Ellipse().fill(Palette.soil)
                    Ellipse().fill(Color(hex: "#7d5c44")).opacity(damp * 0.7)
                }
                .frame(width: geo.size.width * 0.42, height: geo.size.height * 0.09)
                .position(x: geo.size.width / 2, y: geo.size.height * 225 / 240)
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { brush() })
        .onChange(of: growth) { brush(0.35) }
        .accessibilityElement()
        .accessibilityLabel("Your \(plant.name)")
        .accessibilityIdentifier("Plant")
    }

    private func brush(_ strength: Double = 1) {
        guard rustle == 0 else { return }
        Task {
            withAnimation(.easeOut(duration: 0.25)) { rustle = strength }
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation(.easeOut(duration: 2.2)) { rustle = 0 }
        }
    }
}

/// A few petals that float away when a plant comes into bloom. They fall once.
struct FallingPetals: View {
    let color: Color
    @State private var fallen = false

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<9, id: \.self) { i in
                let start = CGPoint(x: geo.size.width * (0.3 + 0.05 * Double(i * 5 % 9)), y: geo.size.height * (0.12 + 0.03 * Double(i * 4 % 9)))
                Ellipse().fill(color)
                    .frame(width: geo.size.width * 0.028, height: geo.size.width * 0.045)
                    .rotationEffect(.degrees(fallen ? Double(i * 97 % 360) + 200 : Double(i * 40)))
                    .position(x: start.x + (fallen ? geo.size.width * (0.1 + 0.05 * Double(i % 4)) * (i % 3 == 0 ? -1 : 1) : 0),
                              y: fallen ? geo.size.height * (0.93 + 0.012 * Double(i % 5)) : start.y)
                    .opacity(fallen ? 0 : 0.9)
                    .animation(.easeInOut(duration: 5 + Double(i % 4) * 0.8).delay(1.2 + Double(i) * 0.35), value: fallen)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fallen = true }
    }
}

/// She picks the colour her plant will be.
struct SeedView: View {
    let plant: Plant
    let chosen: Int?
    let choose: (Int) -> Void
    @EnvironmentObject private var voice: Voice
    @State private var asked = false
    @Environment(\.roomScale) private var k

    var body: some View {
        HStack(spacing: 18 * k) {
            ForEach(plant.colors.indices, id: \.self) { i in
                Button { choose(i) } label: {
                    Seed(color: Color(hex: plant.colors[i][0]))
                        .frame(width: 44 * k, height: 60 * k)
                        .frame(width: 104 * k, height: 128 * k)
                        .background(RoundedRectangle(cornerRadius: 26 * k).fill(chosen == i ? Palette.sage : Palette.card))
                        .overlay(RoundedRectangle(cornerRadius: 26 * k).stroke(Palette.line, lineWidth: 1.5))
                }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Seed \(i + 1)")
                .accessibilityIdentifier("Seed \(i + 1)")
            }
        }
        .waits(for: $asked)
        .animation(.easeInOut(duration: 0.3), value: chosen)
        .onAppear { voice.say(.pause(0.4), .line(.seed), .then { asked = true }) }
    }
}

/// The end of a visit. She holds the watering can over the plant and it grows
/// as she pours. A finished plant brings an animal to the meadow.
struct WaterView: View {
    let lesson: Int
    let color: Int
    let from: Double
    let to: Double
    let isReread: Bool
    let isPractice: Bool
    let close: () -> Void

    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var water = 0.0
    @State private var can: CGPoint?
    @State private var pouring: Task<Void, Never>?
    @State private var visitorArrived = false
    @State private var visitorWalking = false
    @State private var finished = false

    private var bloomed: Bool { to >= 1 && !isReread && !isPractice }

    var body: some View {
        GeometryReader { geo in
            let plantHeight = min(geo.size.height * 0.48, geo.size.width * 0.95)
            // A young plant is drawn closer up, so she can see it grow.
            let shown = plantHeight * (1 + 0.6 * (1 - to))
            let canSize = 120 * k
            let foot = geo.size.height - min(170 * k, geo.size.height * 0.23) * 0.55
            ZStack {
                PlantInBed(plant: Plant.all[lesson], color: color, growth: from + (to - from) * water,
                           thirst: isReread ? 0 : pow(1 - water, 1.5) * (isPractice ? 0.5 : 1), damp: water)
                    .overlay { if bloomed || isPractice, finished, Drift.allowed { FallingPetals(color: Color(hex: Plant.all[lesson].colors[color % 3][0])) } }
                    .frame(width: shown * 200 / 240, height: shown)
                    .position(x: geo.size.width / 2, y: foot - shown * 0.44)
                if bloomed {
                    let size = plantHeight * 0.42
                    ArrivingAnimal(animal: Plant.all[lesson].spot.visitor.art, isWalking: visitorWalking)
                        .frame(width: size, height: size)
                        .position(x: visitorArrived ? geo.size.width / 2 - plantHeight * 0.3 : -size, y: foot + 4 - size * 0.4)
                }
                if !finished {
                    let rest = CGPoint(x: geo.size.width * 0.24, y: geo.size.height * 0.2)
                    let place = can ?? rest
                    if pouring != nil { Drops(from: CGPoint(x: place.x + canSize * 0.44, y: place.y - canSize * 0.05), to: foot, size: k) }
                    Art("can")
                        .frame(width: canSize, height: canSize)
                        .rotationEffect(.degrees(pouring == nil ? 0 : 24))
                        .position(place)
                        .animation(.easeOut(duration: 0.25), value: pouring == nil)
                }
                VStack {
                    Spacer()
                    if finished {
                        RoundButton(icon: "checkmark", label: "All done", filled: true, size: 80 * min(k, 1.25), action: close)
                            .padding(.bottom, 24)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 20)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !finished else { return }
                        can = CGPoint(x: value.location.x - canSize * 0.3, y: value.location.y - canSize * 0.2)
                        startPouring()
                    }
                    .onEnded { _ in stopPouring() })
            .accessibilityAction(named: "Water the plant") { finish() }
        }
        .animation(.easeInOut(duration: 0.5), value: finished)
        .onAppear {
            if isReread {
                water = 1
                finished = true
            } else {
                voice.say(.pause(0.5), .line(.thirsty))
            }
        }
        .onDisappear {
            pouring?.cancel()
            voice.stopEffect()
        }
    }

    private func startPouring() {
        guard pouring == nil else { return }
        voice.play(.water)
        pouring = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled else { return }
                water = min(1, water + 0.013)
                if water >= 1 { finish() }
            }
        }
    }

    private func stopPouring() {
        pouring?.cancel()
        pouring = nil
        voice.stopEffect()
    }

    private func finish() {
        guard !finished else { return }
        stopPouring()
        water = 1
        finished = true
        voice.play(.grow)
        // Its plant perks up and drops a few petals. It hasn't grown, so nothing says so.
        if isPractice { return }
        guard bloomed else {
            voice.say(.pause(1.2), .line(.grew))
            return
        }
        let plant = Plant.all[lesson]
        voice.say(.pause(1.2), .text(plant.introduction), .pause(0.6), .line(.visitor), .pause(0.2), .text(plant.spot.visitor.art))
        visitorWalking = true
        withAnimation(.easeInOut(duration: 2.6).delay(2.6)) { visitorArrived = true } completion: { visitorWalking = false }
    }
}

struct Drops: View {
    let from: CGPoint
    let to: CGFloat
    let size: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { context, _ in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<9 {
                    let phase = (time * 1.1 + Double(i) / 9).truncatingRemainder(dividingBy: 1)
                    let x = from.x + CGFloat(i % 3 - 1) * 9 * size + CGFloat(phase) * 14 * size
                    let y = from.y + (to - from.y) * CGFloat(phase * phase)
                    let drop = CGRect(x: x - 3 * size, y: y, width: 6 * size, height: 11 * size)
                    context.fill(Path(ellipseIn: drop), with: .color(Color(hex: "#8fb0bd").opacity(0.85)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
