import SwiftUI

/// She meets a letter, hears its sound and says it back. When the app is allowed
/// to listen, she then hears herself, followed by the sound again to compare.
struct MeetView: View {
    let grapheme: String
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @EnvironmentObject private var listener: Listener
    @State private var turn: Task<Void, Never>?
    @State private var asked = false
    @Environment(\.roomScale) private var k

    var body: some View {
        VStack(spacing: 24 * k) {
            Button {
                guard asked else { return }
                turn?.cancel()
                log.replay()
                voice.say(.sound(grapheme), .then { herTurn() })
            } label: { LetterTile(text: grapheme, size: 220 * k) }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Hear the sound \(grapheme)")
                .accessibilityIdentifier("Letter")
            HStack(spacing: 28 * k) {
                if grapheme.count == 1 {
                    // Her stories use capitals, so show the big one quietly alongside.
                    Text(grapheme.uppercased())
                        .font(.reading(54 * k))
                        .foregroundStyle(Palette.inkSoft)
                        .accessibilityLabel("Capital \(grapheme)")
                }
                if let picture = Curriculum.shared.grapheme(grapheme)?.picture {
                    Button { voice.say(.example(grapheme)) } label: { Art(picture).frame(width: 96 * k, height: 96 * k) }
                        .buttonStyle(QuietPress())
                        .accessibilityLabel(Voice.example(for: grapheme))
                        .disabled(!asked)
                }
            }
            if listener.isOn { ListeningEar() }
        }
        .onDisappear { turn?.cancel() }
        .task {
            // In case the voice is cut off.
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled, !asked { finishAsking() }
        }
        .onAppear {
            voice.say(.pause(0.4), .line(grapheme.count > 1 ? .theseLetters : .thisLetter), .sound(grapheme), .pause(0.3),
                      .example(grapheme), .pause(0.5), .sound(grapheme), .pause(0.4), .line(.youSay),
                      .then { finishAsking() })
        }
    }

    private func finishAsking() {
        asked = true
        if listener.isOn { herTurn() } else { done() }
    }

    private func herTurn() {
        guard listener.isOn else { return }
        turn?.cancel()
        turn = Task {
            let result = await listener.hear(.sound(Curriculum.shared.sound(of: grapheme)), for: 6)
            guard !Task.isCancelled else { return }
            // Only noted. Single sounds are hard to tell apart, so she always
            // hears herself next to the right sound.
            if result.match == .exact { log.readAloud() }
            if let recording = result.recording {
                voice.say(.hers(recording), .pause(0.35), .sound(grapheme))
            } else {
                voice.say(.sound(grapheme))
            }
            done()
        }
    }
}

/// She draws the letter in the order it is written, and a vine grows behind her
/// finger. A ladybird shows where to go next.
struct TraceView: View {
    let grapheme: String
    let allow: () -> Void
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tracer: Tracer

    init(grapheme: String, allow: @escaping () -> Void, done: @escaping () -> Void) {
        self.grapheme = grapheme
        self.allow = allow
        self.done = done
        _tracer = State(initialValue: Tracer(grapheme))
    }

    var body: some View {
        GeometryReader { geo in
            let margin: CGFloat = 22
            let unit = min(geo.size.width / (tracer.width + margin * 2), geo.size.height / (Tracer.height + margin * 2), 3 * k)
            let origin = CGPoint(x: (geo.size.width - tracer.width * unit) / 2, y: (geo.size.height - Tracer.height * unit) / 2)
            ZStack {
                Canvas { context, _ in
                    context.translateBy(x: origin.x, y: origin.y)
                    context.scaleBy(x: unit, y: unit)
                    drawLetter(context)
                }
                if let tip = tracer.tip {
                    Art("bug")
                        .frame(width: 20 * unit, height: 20 * unit)
                        .position(x: origin.x + tip.x * unit, y: origin.y + tip.y * unit)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let finished = tracer.move(to: CGPoint(
                            x: (value.location.x - origin.x) / unit, y: (value.location.y - origin.y) / unit))
                        if finished, tracer.isDone {
                            voice.say(.sound(grapheme))
                            done()
                        }
                    }
                    .onEnded { _ in tracer.lift() })
        }
        .accessibilityElement()
        .accessibilityLabel("Trace the letter \(grapheme)")
        .accessibilityIdentifier("Trace")
        .onAppear {
            voice.say(.pause(0.4), .line(.trace))
            allow()
        }
    }

    private func drawLetter(_ context: GraphicsContext) {
        for (i, points) in tracer.strokes.enumerated() {
            context.stroke(path(points[...]), with: .color(Palette.card), style: StrokeStyle(lineWidth: 19, lineCap: .round, lineJoin: .round))
            context.stroke(path(points[...]), with: .color(Palette.line), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [0.5, 6]))
            let grown = i < tracer.stroke ? points.count - 1 : i == tracer.stroke ? tracer.reached : 0
            guard grown > 0 else { continue }
            context.stroke(path(points[...grown]), with: .color(Palette.sageDeep), style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round))
            for j in stride(from: 3, through: grown, by: 4) {
                let a = points[j - 1], b = points[j]
                let angle = atan2(b.y - a.y, b.x - a.x) + (j / 4 % 2 == 0 ? 1 : -1) * 0.95
                let size = min(1, CGFloat(grown - j) / 5 + 0.3)
                var leaf = context
                leaf.translateBy(x: b.x, y: b.y)
                leaf.rotate(by: .radians(angle))
                leaf.scaleBy(x: size, y: size)
                var shape = Path()
                shape.move(to: .zero)
                shape.addQuadCurve(to: CGPoint(x: 14, y: 0), control: CGPoint(x: 6, y: -7))
                shape.addQuadCurve(to: .zero, control: CGPoint(x: 6, y: 7))
                leaf.fill(shape, with: .color(Color(hex: j / 4 % 2 == 0 ? "#8fab84" : "#6c8d6e")))
            }
        }
    }

    private func path(_ points: ArraySlice<CGPoint>) -> Path {
        var path = Path()
        path.addLines(Array(points))
        return path
    }
}

/// Hear a sound, or a picture's name, and choose the letter that makes it.
/// A wrong tile says its own sound and fades.
struct FindView: View {
    let target: String
    let options: [String]
    /// When set, she listens for this word's first sound.
    let word: Word?
    let answer: (String, Bool) -> Void
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tried: Set<String> = []
    @State private var found = false
    @State private var asked = false

    var body: some View {
        VStack(spacing: 44 * k) {
            if let word {
                Button { hearAgain() } label: { PictureCard(picture: word.picture, size: 190 * k) }
                    .buttonStyle(QuietPress())
                    .accessibilityLabel("Hear it again")
            } else {
                RoundButton(icon: "ear", label: "Hear it again", size: 96 * k) { hearAgain() }
            }
            HStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    Button { choose(option) } label: {
                        LetterTile(text: option, size: 104 * k,
                                   fill: found && option == target ? Palette.sage : Palette.card,
                                   faded: tried.contains(option) || (found && option != target))
                            .easyToTap(7)
                    }
                    .buttonStyle(QuietPress())
                    .disabled(found || tried.contains(option))
                    .accessibilityLabel(option)
                    .accessibilityIdentifier(option == target ? "Right tile" : "Other tile")
                }
            }
            .waits(for: $asked)
        }
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.4), value: found)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
        .onAppear { voice.say([.pause(0.4)] + question) }
    }

    private var clue: [Voice.Part] {
        if let word { return [.text(word.text)] }
        return [.sound(target), .pause(0.2), .example(target)]
    }

    /// Nothing can be chosen until this has been said.
    private var question: [Voice.Part] {
        (word == nil ? [.line(.which)] + clue : clue + [.pause(0.3), .line(.starts)]) + [.then { asked = true }]
    }

    private func hearAgain() {
        log.replay()
        voice.say(asked ? clue : question)
    }

    private func choose(_ option: String) {
        if option == target {
            found = true
            answer(target, tried.isEmpty)
            voice.say([.sound(target)] + (word.map { [.pause(0.3), .text($0.text)] } ?? []))
            done()
        } else {
            tried.insert(option)
            log.miss()
            asked = false
            voice.say([.line(.thatSays), .sound(option), .pause(0.5)] + question)
        }
    }
}
