import SwiftUI

/// Slide a finger along the word. Each letter says its sound as she passes it.
/// Then she has a moment to say the word herself before she hears it.
struct BlendView: View {
    let word: Word
    let width: CGFloat
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var current: Int?
    @State private var touched: Set<Int> = []
    @State private var lifted = false
    @State private var revealed = false
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var listener: Listener

    private var waiting: Bool { lifted && !revealed && touched.count == word.graphemes.count }

    private var tile: CGFloat { min(130 * k, (width - 8 * CGFloat(word.graphemes.count - 1)) / CGFloat(word.graphemes.count)) }

    var body: some View {
        VStack(spacing: 36) {
            ZStack {
                if revealed, !word.picture.isEmpty { Art(word.picture).transition(.opacity) }
            }
            .frame(height: 140 * k)
            HStack(spacing: 8) {
                ForEach(word.graphemes.indices, id: \.self) { i in
                    LetterTile(text: word.graphemes[i], size: tile,
                               fill: current == i || revealed ? Palette.sage : Palette.card)
                }
            }
            .contentShape(Rectangle().inset(by: -36))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged {
                        lifted = false
                        touch(Int(($0.location.x / (tile + 8)).rounded(.down)))
                    }
                    .onEnded { _ in
                        current = nil
                        lifted = true
                    })
            .accessibilityElement()
            .accessibilityLabel(word.graphemes.joined(separator: ", "))
            .accessibilityIdentifier("Sound tiles")
            .accessibilityAction {
                touched = Set(word.graphemes.indices)
                lifted = true
                voice.say(word.graphemes.map { .sound($0) })
            }
            .overlay(alignment: .bottom) {
                if touched.isEmpty { SlideHint(distance: (tile + 8) * CGFloat(word.graphemes.count - 1)).offset(y: 34) }
            }
            RoundButton(icon: "ear", label: "Hear the word", filled: !revealed, size: 80 * k) {
                log.replay()
                reveal()
            }
                .opacity(touched.count == word.graphemes.count ? 1 : 0)
                .disabled(touched.count != word.graphemes.count)
            if listener.isOn { ListeningEar() }
        }
        .animation(.easeInOut(duration: 0.4), value: revealed)
        .animation(.easeInOut(duration: 0.25), value: touched)
        .onAppear { voice.say(.pause(0.4), .line(.blend)) }
        .task(id: waiting) {
            guard waiting else { return }
            guard listener.isOn else {
                if (try? await Task.sleep(for: .seconds(4))) != nil { reveal() }
                return
            }
            // Let the last letter finish, then it's her turn to say the word.
            guard (try? await Task.sleep(for: .seconds(0.7))) != nil else { return }
            let result = await listener.hear(.word(word.graphemes), for: 8)
            guard !Task.isCancelled, !revealed else { return }
            if result.match == .exact {
                store.progress.readAloud[word.text, default: 0] += 1
                log.readAloud()
            }
            reveal(after: result.match == .none ? result.recording : nil)
        }
    }

    private func touch(_ i: Int) {
        guard word.graphemes.indices.contains(i), i != current else { return }
        current = i
        touched.insert(i)
        voice.say(.sound(word.graphemes[i]))
    }

    private func reveal() { reveal(after: nil) }

    /// If the app wasn't sure what she said, she hears herself and then the word.
    private func reveal(after recording: URL?) {
        revealed = true
        voice.say((recording.map { [.hers($0), .pause(0.35)] } ?? []) + [.text(word.text)])
        done()
    }
}

/// A dot that drifts slowly under the letters to show which way to slide.
private struct SlideHint: View {
    let distance: CGFloat
    @EnvironmentObject private var store: ProgressStore
    @State private var moved = false

    var body: some View {
        Circle().fill(Palette.sageDeep.opacity(0.55))
            .frame(width: 18, height: 18)
            .offset(x: moved ? distance / 2 : -distance / 2)
            .onAppear {
                guard Drift.allowed, store.progress.gentleMovement else { return }
                withAnimation(.easeInOut(duration: 2.2).delay(0.6).repeatForever(autoreverses: false)) { moved = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Hear a word, then spell it, one box per sound.
struct BuildView: View {
    let word: Word
    let tray: [String]
    let width: CGFloat
    let answer: (String, Bool) -> Void
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var used: [Int] = []
    @State private var misses = 0
    @State private var asked = false

    private var complete: Bool { used.count == word.graphemes.count }

    var body: some View {
        let count = word.graphemes.count
        let box = min(104 * k, (width - 8 * CGFloat(count - 1)) / CGFloat(count))
        VStack(spacing: 32) {
            ZStack {
                if complete, !word.picture.isEmpty {
                    Art(word.picture).transition(.opacity)
                } else {
                    RoundButton(icon: "ear", label: "Hear it again", size: 88 * k) {
                        log.replay()
                        voice.say(asked ? [.text(word.text)] : question)
                    }
                }
            }
            .frame(height: 110 * k)
            HStack(spacing: 8) {
                ForEach(0..<count, id: \.self) { i in
                    if i < used.count {
                        LetterTile(text: word.graphemes[i], size: box, fill: Palette.sage)
                    } else {
                        RoundedRectangle(cornerRadius: box * 0.2)
                            .strokeBorder(Palette.sageDeep.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
                            .frame(width: box, height: box)
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96 * k), spacing: 0)], spacing: 0) {
                ForEach(tray.indices, id: \.self) { i in
                    Button { place(i) } label: {
                        LetterTile(text: tray[i], size: 84 * k, fill: hint(i) ? Palette.sky : Palette.card).easyToTap(6)
                    }
                    .buttonStyle(QuietPress())
                    .opacity(used.contains(i) || complete ? 0 : 1)
                    .disabled(used.contains(i) || complete)
                    .accessibilityLabel(tray[i])
                    .accessibilityIdentifier("Tray \(tray[i])")
                }
            }
            .frame(maxWidth: 380 * k)
            .waits(for: $asked)
        }
        .animation(.easeInOut(duration: 0.3), value: used)
        .onAppear { voice.say([.pause(0.4)] + question) }
    }

    private var question: [Voice.Part] { [.line(.build), .pause(0.2), .text(word.text), .then { asked = true }] }

    /// After two misses the right letter gets a soft tint.
    private func hint(_ i: Int) -> Bool {
        misses >= 2 && !complete && tray[i] == word.graphemes[used.count]
    }

    private func place(_ i: Int) {
        guard !complete, !used.contains(i) else { return }
        let wanted = word.graphemes[used.count]
        guard tray[i] == wanted else {
            misses += 1
            log.miss()
            if misses == 2 { log.hint() }
            voice.say(.line(.thatSays), .sound(tray[i]), .pause(0.4), .text(word.text))
            return
        }
        log.answered()
        answer(wanted, misses == 0)
        misses = 0
        used.append(i)
        if complete {
            voice.say(.sound(wanted), .pause(0.3), .text(word.text))
            done()
        } else {
            voice.say(.sound(wanted))
        }
    }
}

/// A word with a part that doesn't follow the rules yet, learned as a whole.
struct HeartView: View {
    let word: String
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k

    var body: some View {
        Button { voice.say(.text(word)) } label: {
            VStack(spacing: 12) {
                Text(word).font(.reading(110 * k)).foregroundStyle(Palette.ink)
                Image(systemName: "heart").font(.system(size: 26)).foregroundStyle(Palette.clay)
            }
            .padding(.horizontal, 48)
            .padding(.vertical, 28)
            .background(RoundedRectangle(cornerRadius: 36).fill(Palette.card))
        }
        .buttonStyle(QuietPress())
        .accessibilityLabel(word)
        .onAppear {
            voice.say(.pause(0.4), .line(.thisWord), .text(word), .pause(0.4), .line(.byHeart))
            done()
        }
    }
}

/// Read a word by herself, then choose what it means.
struct MatchView: View {
    let word: Word
    let options: [Word]
    let width: CGFloat
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tried: Set<Word> = []
    @State private var found = false
    @State private var asked = false

    var body: some View {
        let card = min(150 * k, (width - 32) / 3)
        VStack(spacing: 48 * k) {
            Button {
                guard asked else { return }
                log.replay()
                voice.say(word.graphemes.map { .sound($0) })
            } label: {
                Text(word.text)
                    .font(.reading(84 * k))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 40 * k)
                    .background(RoundedRectangle(cornerRadius: 30 * k).fill(Palette.card))
            }
            .buttonStyle(QuietPress())
            .accessibilityIdentifier("Word")
            HStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    Button { choose(option) } label: {
                        PictureCard(picture: option.picture, size: card,
                                    fill: found && option == word ? Palette.sage : Palette.card,
                                    faded: tried.contains(option) || (found && option != word))
                            .easyToTap(8)
                    }
                    .buttonStyle(QuietPress())
                    .disabled(found || tried.contains(option))
                    .accessibilityLabel("Picture of \(option.text)")
                    .accessibilityIdentifier(option == word ? "Right picture" : "Other picture")
                }
            }
            .waits(for: $asked)
        }
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.4), value: found)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
        .onAppear { voice.say(.pause(0.4), .line(.match), .then { asked = true }) }
    }

    private func choose(_ option: Word) {
        if option == word {
            found = true
            voice.say(.text(word.text))
            done()
        } else {
            tried.insert(option)
            log.miss()
            // Name what she tapped, then sound out the word with her.
            voice.say([.text(option.text), .pause(0.6)] + word.graphemes.map { .sound($0) })
        }
    }
}

/// A drawn page from a story.
struct SceneView: View {
    let scene: StoryScene
    /// Animals in the picture breathe and blink once she has opened it.
    var isAlive = false

    var body: some View {
        GeometryReader { geo in
            let unit = geo.size.width / 300
            ZStack(alignment: .topLeading) {
                Art(scene.background).frame(width: geo.size.width, height: geo.size.width * 2 / 3)
                ForEach(scene.sprites.indices, id: \.self) { i in
                    let prop = scene.sprites[i]
                    drawing(prop.art, seed: i)
                        .frame(width: prop.size * unit, height: prop.size * unit)
                        .scaleEffect(x: prop.flip ? -1 : 1)
                        .rotationEffect(.degrees(prop.turn))
                        .position(x: prop.x * unit, y: (prop.y - prop.size / 2) * unit)
                }
            }
        }
        .aspectRatio(1.5, contentMode: .fit)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func drawing(_ art: String, seed: Int) -> some View {
        let animal = art.replacingOccurrences(of: "-asleep", with: "")
        if isAlive, Gait.steppers.contains(animal) || ["duck", "frog", "swan", "owl", "robin", "rat"].contains(animal) {
            Living { time in
                // They stay put, because the words say where they are.
                let pose = time.map { AnimalPose.at($0, gait: .perch, span: 0, seed: seed * 3, asleep: animal != art) } ?? AnimalPose()
                if animal == art {
                    AnimalArt(animal: animal, pose: pose)
                } else {
                    Art(art).scaleEffect(x: 1, y: pose.height, anchor: .bottom)
                }
            }
        } else {
            Art(art)
        }
    }
}

/// One line of a story. Leaves cover the picture until she has read it.
/// When the app may listen, each word turns green as it hears her read it, and
/// the leaves open by themselves when she reaches the end.
struct PageView: View {
    let page: Page
    let hearts: Set<String>
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var opened = false
    @State private var asked = false
    @State private var read: Set<Int> = []
    @State private var turn: Task<Void, Never>?
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var listener: Listener

    private var words: [String] { page.text.split(separator: " ").map(String.init) }

    var body: some View {
        VStack(spacing: 28 * k) {
            Button(action: openLeaves) {
                SceneView(scene: page.scene, isAlive: opened)
                    .overlay { LeafCurtain(opened: opened) }
                    .clipShape(RoundedRectangle(cornerRadius: 28 * k))
                    .overlay(RoundedRectangle(cornerRadius: 28 * k).stroke(Palette.card, lineWidth: 5 * k))
            }
            .buttonStyle(QuietPress())
            .waits(for: $asked, dims: false)
            .frame(maxWidth: 480 * k)
            .accessibilityLabel(opened ? "Hear the page" : "Show the picture")
            .accessibilityIdentifier("Picture")
            FlowLayout(spacing: 6 * k) {
                ForEach(words.indices, id: \.self) { i in
                    Button { help(words[i]) } label: {
                        Text(words[i]).font(.reading(42 * k)).foregroundStyle(Palette.ink)
                            .padding(.horizontal, 5 * k)
                            .background(RoundedRectangle(cornerRadius: 12 * k).fill(read.contains(i) ? Palette.sage : .clear))
                    }
                    .buttonStyle(QuietPress())
                }
            }
        }
        .overlay(alignment: .bottom) {
            if listener.isOn { ListeningEar().offset(y: 100 * k) }
        }
        .animation(.easeInOut(duration: 1.1), value: opened)
        .animation(.easeInOut(duration: 0.3), value: read)
        .onAppear { voice.say(.pause(0.4), .line(.readPage), .then { asked = true }) }
        .onChange(of: asked) { listen() }
        .onDisappear { turn?.cancel() }
    }

    private func openLeaves() {
        turn?.cancel()
        if !opened { voice.play(.leaves) }
        opened = true
        voice.say(.pause(0.5), .text(page.text))
        done()
    }

    private func listen() {
        guard listener.isOn, asked, !opened else { return }
        turn?.cancel()
        let line = words.map { $0.trimmingCharacters(in: .punctuationCharacters).lowercased() }
        let before = read
        turn = Task {
            await listener.follow(line, for: 40) { found in
                read = before.union(found)
                // Short words are easily missed, so nearly all of them is enough.
                return read.contains(line.count - 1) && Double(read.count) >= Double(line.count) * 0.7
            }
            guard !Task.isCancelled, !opened, read.contains(line.count - 1), Double(read.count) >= Double(line.count) * 0.7 else { return }
            for i in read { store.progress.readAloud[line[i], default: 0] += 1 }
            log.readAloud()
            openLeaves()
        }
    }

    /// Tapping a word sounds it out first, then says it.
    private func help(_ raw: String) {
        guard asked else { return }
        turn?.cancel()
        log.replay()
        let word = raw.trimmingCharacters(in: .punctuationCharacters)
        if hearts.contains(word.lowercased()) {
            voice.say(.text(word), .then { listen() })
        } else {
            voice.say(Curriculum.shared.split(word).map { .sound($0) } + [.pause(0.4), .text(word), .then { listen() }])
        }
    }
}

/// Two banks of leaves that part to show the picture.
struct LeafCurtain: View {
    let opened: Bool

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                bank(seed: 1).offset(x: opened ? -geo.size.width * 0.62 : 0)
                bank(seed: 2).offset(x: opened ? geo.size.width * 0.62 : 0)
            }
        }
        .allowsHitTesting(false)
    }

    private func bank(seed: Int) -> some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.sageDeep))
            let step = size.height / 6
            for row in 0..<8 {
                for column in -1..<6 {
                    let shift = CGFloat((row * 7 + column * 3 + seed) % 5) / 5
                    var leaf = context
                    leaf.translateBy(x: (CGFloat(column) + (row.isMultiple(of: 2) ? 0.5 : 0)) * step * 0.95, y: CGFloat(row) * step * 0.85)
                    leaf.rotate(by: .degrees(Double(shift) * 70 - 35))
                    var shape = Path()
                    shape.move(to: CGPoint(x: 0, y: step * 0.75))
                    shape.addQuadCurve(to: CGPoint(x: 0, y: -step * 0.75), control: CGPoint(x: -step * 0.72, y: 0))
                    shape.addQuadCurve(to: CGPoint(x: 0, y: step * 0.75), control: CGPoint(x: step * 0.72, y: 0))
                    let tones = ["#8fab84", "#7f9c78", "#a3bb95"]
                    leaf.fill(shape, with: .color(Color(hex: tones[abs(row * 2 + column + seed) % 3])))
                }
            }
        }
    }
}

/// Centred lines of words that wrap.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(width: width, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width.isFinite ? width : rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.midX - row.width / 2
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].items.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            let last = rows.count - 1
            rows[last].width += size.width + (rows[last].items.isEmpty ? 0 : spacing)
            rows[last].height = max(rows[last].height, size.height)
            rows[last].items.append(i)
        }
        return rows
    }
}
