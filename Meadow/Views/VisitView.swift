import SwiftUI

/// One short visit. She moves on when she presses the arrow, never on a timer.
struct VisitView: View {
    let visit: Visit
    let close: () -> Void

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    /// Kept as state: the view is rebuilt whenever progress is saved, and the
    /// shuffled letters must not change under her finger.
    @State private var steps: [Step]
    @State private var index = 0
    @State private var ready = false

    init(visit: Visit, progress: ReadingProgress, close: @escaping () -> Void) {
        self.visit = visit
        self.close = close
        var rng = SystemRandomNumberGenerator()
        _steps = State(initialValue: VisitPlan(curriculum: .shared, progress: progress).steps(for: visit, using: &rng))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Palette.paper.ignoresSafeArea()
                if index < steps.count {
                    VStack(spacing: 0) {
                        topBar
                        stepView(steps[index], size: geo.size)
                            .frame(maxWidth: 920, maxHeight: .infinity)
                            .frame(maxWidth: .infinity)
                            .id(index)
                            .transition(.opacity)
                        RoundButton(icon: "arrow.right", label: "Next", filled: true, size: 80, action: advance)
                            .opacity(ready ? 1 : 0)
                            .disabled(!ready)
                            .accessibilityHidden(!ready)
                            .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 20)
                } else {
                    EndView(lesson: visit.lesson, close: leave)
                        .transition(.opacity)
                }
            }
            .environment(\.roomScale, min(geo.size.width, geo.size.height) > 700 ? 1.5 : 1)
            .animation(.easeInOut(duration: 0.4), value: index)
            .animation(.easeInOut(duration: 0.4), value: ready)
        }
        .onDisappear { voice.stop() }
    }

    private var topBar: some View {
        HStack(spacing: 16) {
            RoundButton(icon: "xmark", label: "Leave", size: 44, action: leave)
            GeometryReader { bar in
                Capsule().fill(Palette.line.opacity(0.5))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Palette.sage)
                            .frame(width: bar.size.width * CGFloat(index + 1) / CGFloat(max(steps.count, 1)))
                    }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        }
        .padding(.top, 12)
    }

    @ViewBuilder
    private func stepView(_ step: Step, size: CGSize) -> some View {
        let done = { ready = true }
        let answer: (String, Bool) -> Void = { store.progress.recordAnswer($0, firstTry: $1) }
        switch step {
        case .meet(let g): MeetView(grapheme: g, done: done)
        case .trace(let g): TraceView(grapheme: g, done: done)
        case .find(let target, let options): FindView(target: target, options: options, answer: answer, done: done)
        case .blend(let word): BlendView(word: word, width: min(size.width - 40, 920), done: done)
        case .build(let word, let tray):
            BuildView(word: word, tray: tray, width: min(size.width - 40, 920), answer: answer, done: done)
        case .heart(let word): HeartView(word: word, done: done)
        case .page(let page):
            PageView(page: page, hearts: Curriculum.shared.heartWords(through: visit.lesson), done: done)
        }
    }

    private func advance() {
        voice.stop()
        ready = false
        index += 1
        if index == steps.count { store.progress.finish(visit, on: ReadingProgress.day()) }
    }

    private func leave() {
        voice.stop()
        close()
    }
}

struct EndView: View {
    let lesson: Int
    let close: () -> Void

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice

    var body: some View {
        let stages = Curriculum.shared.lessons[lesson].stages.count
        VStack(spacing: 48) {
            PlantView(kind: lesson, stage: store.progress.stagesDone(lesson), of: stages)
                .frame(width: 260, height: 260)
            RoundButton(icon: "checkmark", label: "All done", filled: true, size: 80, action: close)
        }
        .onAppear { voice.say(.pause(0.5), .text("Your plant grew. All done.")) }
    }
}
