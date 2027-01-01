import SwiftUI

/// The paper sky, the hill, a way out and an arrow, shared by everything she
/// can do in the meadow. Like a lesson, nothing moves on until she says so.
struct ActivityScreen<Content: View>: View {
    var ready = false
    var next: () -> Void = {}
    let leave: () -> Void
    @ViewBuilder let content: (CGSize) -> Content
    @EnvironmentObject private var voice: Voice

    var body: some View {
        GeometryReader { geo in
            let k: CGFloat = min(geo.size.width, geo.size.height) > 700 ? 1.5 : 1
            let ground = min(170 * k, geo.size.height * 0.23)
            ZStack(alignment: .bottom) {
                Backdrop(ground: ground)
                VStack(spacing: 0) {
                    HStack {
                        RoundButton(icon: "xmark", label: "Leave", size: 44, action: leave)
                        Spacer()
                    }
                    .padding(.top, 12)
                    content(CGSize(width: min(geo.size.width - 40, 920), height: geo.size.height - ground - 60))
                        .frame(maxWidth: 920, maxHeight: .infinity)
                        .frame(maxWidth: .infinity)
                    HStack {
                        Spacer()
                        if ready {
                            RoundButton(icon: "arrow.right", label: "Next", filled: true, size: 80 * min(k, 1.25), action: next)
                                .transition(.opacity)
                        }
                    }
                    .frame(height: ground, alignment: .bottom)
                    .padding(.bottom, 28)
                }
                .padding(.horizontal, 20)
            }
            .environment(\.roomScale, k)
            .animation(.easeInOut(duration: 0.4), value: ready)
        }
        .onDisappear { voice.stop() }
    }
}

/// What an activity left behind in the meadow.
struct ActivityEnd: View {
    let art: String
    let words: [Voice.Part]
    let close: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var shown = false

    var body: some View {
        VStack(spacing: 48 * k) {
            Art(art).frame(width: 220 * k, height: 220 * k)
                .scaleEffect(shown ? 1 : 0.5)
                .opacity(shown ? 1 : 0)
            RoundButton(icon: "checkmark", label: "All done", filled: true, size: 80 * min(k, 1.25), action: close)
        }
        .onAppear {
            voice.play(.grow)
            voice.say([.pause(0.8)] + words)
            withAnimation(.easeOut(duration: 1.4)) { shown = true }
        }
    }
}

// MARK: Listening with the robin

/// Games with no letters in them: she listens, taps beats and chooses pictures.
struct ListeningView: View {
    let visit: Int
    let close: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var store: ProgressStore
    @State private var steps: [ListeningGames.Step]
    /// Only changes between questions, never while she is answering one.
    @State private var help: ListeningGames.FirstSoundHelp
    @State private var index = 0
    @State private var ready = false

    init(visit: Int, help: ListeningGames.FirstSoundHelp, close: @escaping () -> Void) {
        self.visit = visit
        _help = State(initialValue: help)
        self.close = close
        var rng = SystemRandomNumberGenerator()
        _steps = State(initialValue: ListeningGames.shared.steps(for: visit, using: &rng))
    }

    var body: some View {
        ActivityScreen(ready: ready, next: advance, leave: close) { size in
            ZStack {
                if index < steps.count {
                    Group {
                        switch steps[index] {
                        case .beats(let beats):
                            BeatsView(beats: beats) {
                                log.finishStep()
                                ready = true
                            }
                            .onAppear { log.show("beats", word: beats.word) }
                        case .choose(let kind, let prompt, let target, let options):
                            ChoosePictureView(kind: kind, prompt: prompt, target: target,
                                              options: kind == .first ? help.trim(options, keeping: target) : options,
                                              saysSoundFirst: kind == .first && help.saysSoundFirst, width: size.width) {
                                store.progress.recordListening(kind, firstTry: $0)
                                log.finishStep()
                                ready = true
                            }
                            .onAppear { log.show(kind.rawValue, word: target) }
                        }
                    }
                    .id(index)
                    .transition(.opacity)
                } else {
                    ActivityEnd(art: "blossom", words: [.line(.listened), .pause(0.3), .line(.blossom)], close: close)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: index)
        }
        .onAppear { log.plan(steps.count) }
    }

    private func advance() {
        ready = false
        help = store.progress.firstSoundHelp
        index += 1
        if index == steps.count { store.progress.finishListening(visit, on: ReadingProgress.day()) }
    }
}

/// One tap on the drum for each part of a word: but, ter, fly.
struct BeatsView: View {
    let beats: ListeningGames.Beats
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tapped = 0
    @State private var asked = false

    var body: some View {
        VStack(spacing: 32 * k) {
            Button {
                log.replay()
                voice.say(asked ? [.text(beats.word)] : question)
            } label: { PictureCard(picture: beats.word, size: 170 * k) }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Hear it again")
            HStack(spacing: 18 * k) {
                ForEach(beats.parts.indices, id: \.self) { i in
                    Circle().fill(i < tapped ? Palette.sageDeep : Palette.card)
                        .overlay(Circle().stroke(Palette.line, lineWidth: 1.5))
                        .frame(width: 34 * k, height: 34 * k)
                }
            }
            .accessibilityHidden(true)
            Button(action: tap) { Art("drum").frame(width: 170 * k, height: 170 * k) }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Drum")
                .accessibilityIdentifier("Drum")
                .waits(for: $asked)
        }
        .animation(.easeInOut(duration: 0.2), value: tapped)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: tapped)
        .onAppear { voice.say([.pause(0.4)] + question) }
    }

    private var question: [Voice.Part] { [.text(beats.word), .pause(0.4), .line(.drum), .then { asked = true }] }

    private func tap() {
        // After the last beat, the drum starts the word again.
        if tapped == beats.parts.count { tapped = 0 }
        let part = beats.parts[tapped]
        tapped += 1
        if tapped == beats.parts.count {
            voice.say(.beat(part), .pause(0.5), .text(beats.word))
            done()
        } else {
            voice.say(.beat(part))
        }
    }
}

/// Pictures are named one by one, then she picks the one that fits what she hears.
struct ChoosePictureView: View {
    let kind: ListeningGames.Kind
    let prompt: String
    let target: String
    let options: [String]
    /// While she is learning first sounds: "sss, sun. sss, dog. sss, map."
    var saysSoundFirst = false
    let width: CGFloat
    /// Called once, with whether her first try was right.
    let answer: (Bool) -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var named: String?
    @State private var tried: Set<String> = []
    @State private var found = false
    @State private var asked = false

    var body: some View {
        let count = CGFloat(options.count)
        let card = min(170 * k, (width - 16 * (count - 1)) / count)
        VStack(spacing: 44 * k) {
            Button {
                log.replay()
                voice.say(asked && !saysSoundFirst ? question : names + question)
            } label: {
                if kind == .rhyme {
                    PictureCard(picture: ListeningGames.picture(for: prompt), size: 150 * k, fill: Palette.sky)
                } else {
                    RestingAnimal(animal: "robin", size: 150 * k)
                        .offset(y: found ? -26 * k : 0)
                }
            }
            .buttonStyle(QuietPress())
            .accessibilityLabel("Hear it again")
            HStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    Button { choose(option) } label: {
                        PictureCard(picture: ListeningGames.picture(for: option), size: card,
                                    fill: found && option == target ? Palette.sage : named == option ? Palette.sky : Palette.card,
                                    faded: tried.contains(option) || (found && option != target))
                            .easyToTap(8)
                    }
                    .buttonStyle(QuietPress())
                    .disabled(found || tried.contains(option))
                    .accessibilityLabel("Picture of \(option)")
                    .accessibilityIdentifier(option == target ? "Right picture" : "Other picture")
                }
            }
            .waits(for: $asked, dims: false, atMost: saysSoundFirst ? 20 : 15)
        }
        .animation(.easeInOut(duration: 0.3), value: named)
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.4), value: found)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
        .onAppear { voice.say([.pause(0.4)] + names + question) }
    }

    /// Each picture lights up as it is named, so she knows what it is.
    private var names: [Voice.Part] {
        options.filter { !tried.contains($0) }.flatMap { option -> [Voice.Part] in
            let sound: [Voice.Part] = saysSoundFirst ? [.sound(prompt), .pause(0.3)] : []
            return [.then { named = option }] + sound + [.text(option), .pause(saysSoundFirst ? 0.6 : 0.35)]
        } + [.then { named = nil }, .pause(0.3)]
    }

    private var slowWord: [Voice.Part] {
        Curriculum.shared.split(prompt).flatMap { [.sound($0), .pause(0.45)] }
    }

    /// Nothing can be chosen until this has been said.
    private var question: [Voice.Part] { clue + [.then { asked = true }] }

    private var clue: [Voice.Part] {
        switch kind {
        case .first: return [.line(.whichStarts), .sound(prompt), .pause(0.3), .sound(prompt)]
        case .rhyme: return [.line(.whichRhymes), .text(prompt)]
        case .slow, .beats: return [.line(.slowly), .pause(0.4)] + slowWord + [.line(.whichOne)]
        }
    }

    private func choose(_ option: String) {
        named = nil
        guard option == target else {
            tried.insert(option)
            log.miss()
            asked = false
            let why: [Voice.Part] = kind == .first
                ? [.text(option), .line(.startsWith), .sound(ListeningGames.firstSound(option))] : [.text(option)]
            voice.say(why + [.pause(0.6)] + (saysSoundFirst ? names : []) + question)
            return
        }
        found = true
        switch kind {
        case .first: voice.say(.text(option), .line(.startsWith), .sound(prompt))
        case .rhyme: voice.say(.text(prompt), .pause(0.2), .text(option), .pause(0.4), .line(.rhymes))
        case .slow, .beats: voice.say(slowWord + [.text(option)])
        }
        answer(tried.isEmpty)
    }
}

// MARK: Her name

/// She can already spell her name. Here she hears the sound each letter makes in
/// it, then puts the letters on the sign.
struct NameView: View {
    let letters: [NameLetter]
    let close: () -> Void
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @State private var tray: [Int]
    /// How many letters she has heard, then how many she has placed.
    @State private var heard = 0
    @State private var placed: [Int] = []
    @State private var misses = 0
    @State private var asked = false

    init(letters: [NameLetter], close: @escaping () -> Void) {
        self.letters = letters
        self.close = close
        _tray = State(initialValue: Array(letters.indices).shuffled())
    }

    private var listening: Bool { heard < letters.count }
    private var complete: Bool { placed.count == letters.count }

    var body: some View {
        ActivityScreen(leave: close) { size in
            NameSign(count: letters.count, width: size.width) { i, tile in
                let lit = listening ? i < heard : i < placed.count
                LetterTile(text: letters[i].text, size: tile, fill: lit ? Palette.sage : Palette.paper)
                    .opacity(lit ? 1 : listening ? 0.45 : 0.14)
            } below: { k in
                if listening {
                    Button(action: hear) { LetterTile(text: letters[heard].text, size: 170 * k) }
                        .buttonStyle(QuietPress())
                        .accessibilityLabel("Hear the sound \(letters[heard].text)")
                        .accessibilityIdentifier("Name letter")
                        .id(heard)
                        .transition(.opacity)
                } else if complete {
                    RoundButton(icon: "checkmark", label: "All done", filled: true, size: 80 * min(k, 1.25), action: close)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96 * k), spacing: 0)], spacing: 0) {
                        ForEach(tray, id: \.self) { i in
                            Button { place(i) } label: {
                                LetterTile(text: letters[i].text, size: 88 * k, fill: hint(i) ? Palette.sky : Palette.card).easyToTap(4)
                            }
                            .buttonStyle(QuietPress())
                            .opacity(placed.contains(i) ? 0 : 1)
                            .disabled(placed.contains(i))
                            .accessibilityIdentifier("Name tile \(letters[i].text)")
                        }
                    }
                    .frame(maxWidth: 330 * k)
                    .waits(for: $asked)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: heard)
            .animation(.easeInOut(duration: 0.3), value: placed)
        }
        .onAppear {
            log.plan(1)
            log.show("name", sounds: letters.compactMap(\.sound))
            voice.say([.pause(0.4), .line(.nameSounds), .pause(0.3)] + sound(0))
        }
    }

    private func sound(_ i: Int) -> [Voice.Part] { letters[i].sound.map { [.sound($0)] } ?? [] }

    /// She taps the big letter, hears it, and it goes up on the sign.
    private func hear() {
        let now = sound(heard)
        heard += 1
        voice.say(now + [.pause(0.5)] + (listening ? sound(heard) : [.line(.buildName), .then { asked = true }]))
    }

    private func hint(_ i: Int) -> Bool { misses >= 2 && letters[i] == letters[placed.count] }

    private func place(_ i: Int) {
        guard !complete else { return }
        guard letters[i].text == letters[placed.count].text else {
            misses += 1
            log.miss()
            if misses == 2 { log.hint() }
            voice.say(sound(i))
            return
        }
        misses = 0
        log.answered()
        placed.append(i)
        guard complete else { return voice.say(sound(i)) }
        log.finishStep()
        store.progress.nameBuilt = true
        voice.play(.grow)
        voice.say(sound(i) + [.pause(0.6)] + letters.indices.flatMap { sound($0) } + [.pause(0.3), .line(.yourName)])
    }
}

/// A wooden board with a place for each letter.
private struct NameSign<Tile: View, Below: View>: View {
    let count: Int
    let width: CGFloat
    @ViewBuilder let tile: (Int, CGFloat) -> Tile
    @ViewBuilder let below: (CGFloat) -> Below
    @Environment(\.roomScale) private var k

    var body: some View {
        let size = min(76 * k, (width - 36 - 6 * CGFloat(count - 1)) / CGFloat(max(count, 1)))
        VStack(spacing: 44 * k) {
            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { tile($0, size) }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 24).fill(Palette.soil))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Name sign")
            below(k).frame(minHeight: 200 * k)
        }
    }
}

// MARK: The pond

/// Fish carry letters. She catches the one that makes the sound she hears.
/// Letters she has missed in lessons swim by first.
struct PondView: View {
    struct Round { let target: String; let options: [String] }

    let close: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var store: ProgressStore
    @State private var rounds: [Round]
    @State private var index = 0
    @State private var ready = false

    init(progress: ReadingProgress, close: @escaping () -> Void) {
        self.close = close
        var rng = SystemRandomNumberGenerator()
        _rounds = State(initialValue: Self.rounds(for: progress, using: &rng))
    }

    static func rounds<R: RandomNumberGenerator>(for progress: ReadingProgress, using rng: inout R) -> [Round] {
        let curriculum = Curriculum.shared
        let met = progress.metGraphemes(in: curriculum)
        let tricky = met.shuffled(using: &rng).sorted { (progress.needsPractice[$0] ?? 0) > (progress.needsPractice[$1] ?? 0) }
        return tricky.prefix(4).map { target in
            var sounds: Set = [curriculum.sound(of: target)]
            var options = [target]
            for other in met.shuffled(using: &rng) where options.count < 4 {
                if sounds.insert(curriculum.sound(of: other)).inserted { options.append(other) }
            }
            return Round(target: target, options: options.shuffled(using: &rng))
        }
    }

    var body: some View {
        ActivityScreen(ready: ready, next: advance, leave: close) { size in
            ZStack {
                if index < rounds.count {
                    PondRound(round: rounds[index], size: size) {
                        store.progress.recordAnswer(rounds[index].target, firstTry: $0)
                        if !$0 { log.missed(rounds[index].target) }
                        log.finishStep()
                        ready = true
                    }
                    .onAppear { log.show("pond", sounds: [rounds[index].target]) }
                    .id(index)
                    .transition(.opacity)
                } else {
                    ActivityEnd(art: "waterlily", words: [.line(.waterLily)], close: close).transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: index)
        }
        .onAppear { log.plan(rounds.count) }
    }

    private func advance() {
        ready = false
        index += 1
        guard index == rounds.count else { return }
        store.progress.waterLilies += 1
        store.progress.countPlay(.pond, on: ReadingProgress.day())
    }
}

private struct PondRound: View {
    let round: PondView.Round
    let size: CGSize
    let answer: (Bool) -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tried: Set<String> = []
    @State private var found = false
    @State private var asked = false

    var body: some View {
        let fish = min(size.width * 0.44, 230 * k, size.height * 0.34)
        VStack(spacing: 20 * k) {
            RoundButton(icon: "ear", label: "Hear it again", size: 80 * k) {
                log.replay()
                voice.say(asked ? clue : question)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 60 * k).fill(Color(hex: "#a9c4ca"))
                    .overlay(RoundedRectangle(cornerRadius: 60 * k).stroke(Color(hex: "#d6c8a4"), lineWidth: 8 * k))
                LazyVGrid(columns: [GridItem(.fixed(fish), spacing: 0), GridItem(.fixed(fish), spacing: 0)], spacing: 0) {
                    ForEach(round.options.indices, id: \.self) { i in
                        let option = round.options[i]
                        Button { choose(option) } label: {
                            LetterFish(text: option, size: fish * 0.94, faces: i % 2 == 0)
                                .frame(width: fish, height: fish * 0.86)
                                .contentShape(Rectangle())
                                .opacity(tried.contains(option) || (found && option != round.target) ? 0.3 : 1)
                                .scaleEffect(found && option == round.target ? 1.08 : 1)
                                .drift(.swim, seed: i * 2)
                        }
                        .buttonStyle(QuietPress())
                        .disabled(found || tried.contains(option))
                        .accessibilityLabel(option)
                        .accessibilityIdentifier(option == round.target ? "Right fish" : "Other fish")
                    }
                }
                .padding(.vertical, 16 * k)
                .waits(for: $asked)
            }
            .frame(width: min(size.width, fish * 2 + 40 * k))
            .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.5), value: found)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
        .onAppear { voice.say([.pause(0.4)] + question) }
    }

    private var clue: [Voice.Part] { [.sound(round.target), .pause(0.2), .example(round.target)] }
    private var question: [Voice.Part] { [.line(.catchFish)] + clue + [.then { asked = true }] }

    private func choose(_ option: String) {
        if option == round.target {
            found = true
            voice.say(.sound(option))
            answer(tried.isEmpty)
        } else {
            tried.insert(option)
            log.miss()
            asked = false
            voice.say([.line(.thatSays), .sound(option), .pause(0.5)] + question)
        }
    }
}

struct LetterFish: View {
    let text: String
    let size: CGFloat
    var faces = true

    var body: some View {
        Art("carp")
            .scaleEffect(x: faces ? 1 : -1)
            .frame(width: size, height: size)
            .overlay {
                Text(text)
                    .font(.reading(size * 0.34))
                    .foregroundStyle(Palette.ink)
                    .offset(x: size * (faces ? -0.05 : 0.05), y: size * 0.015)
            }
    }
}

// MARK: The word hunt

/// She reads a word, finds that thing in the long grass, and keeps one to put
/// in the meadow, where it wears its word as a label.
struct HuntView: View {
    struct Round { let word: Word; let options: [Word] }

    let close: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @State private var rounds: [Round]
    @State private var index = 0
    @State private var ready = false

    init(progress: ReadingProgress, close: @escaping () -> Void) {
        self.close = close
        var rng = SystemRandomNumberGenerator()
        _rounds = State(initialValue: Self.rounds(for: progress, using: &rng))
    }

    /// Animals and people don't get hidden in the grass or carried about.
    private static let alive: Set<String> = [
        "ant", "nap", "dad", "man", "sad", "dog", "pig", "cat", "kid", "ten", "duck", "rat", "hen", "bug", "crab", "frog", "fog",
        "hill", "puff", "six", "swim", "buzz", "yak", "squid", "quack", "path", "moth", "chick", "king", "wing", "song", "fish", "camp",
    ]

    static func things(for progress: ReadingProgress) -> [Word] {
        var seen: Set<String> = []
        return progress.readWords(in: .shared).filter {
            !$0.picture.isEmpty && !alive.contains($0.text) && seen.insert($0.text).inserted
        }
    }

    /// Things she hasn't got yet come first.
    static func rounds<R: RandomNumberGenerator>(for progress: ReadingProgress, using rng: inout R) -> [Round] {
        let things = things(for: progress).shuffled(using: &rng)
        let kept = Set(progress.treasures.values)
        let fresh = things.filter { !kept.contains($0.text) } + things.filter { kept.contains($0.text) }
        return fresh.prefix(3).map { word in
            var options = [word]
            for other in things.shuffled(using: &rng) where options.count < 4 {
                if options.allSatisfy({ !VisitPlan.lookAlike($0.text, other.text) }) { options.append(other) }
            }
            return Round(word: word, options: options.shuffled(using: &rng))
        }
    }

    var body: some View {
        ActivityScreen(ready: ready, next: advance, leave: close) { size in
            ZStack {
                if index < rounds.count {
                    HuntRound(round: rounds[index], size: size) {
                        log.finishStep()
                        ready = true
                    }
                        .onAppear { log.show("hunt", sounds: rounds[index].word.graphemes, word: rounds[index].word.text) }
                        .id(index)
                        .transition(.opacity)
                } else {
                    KeepView(words: rounds.map(\.word), width: size.width) { word in
                        store.progress.inHand = word.text
                        close()
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: index)
        }
        .onAppear { log.plan(rounds.count) }
    }

    private func advance() {
        ready = false
        index += 1
        if index == rounds.count { store.progress.countPlay(.hunt, on: ReadingProgress.day()) }
    }
}

private struct HuntRound: View {
    let round: HuntView.Round
    let size: CGSize
    let done: () -> Void
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tried: Set<Word> = []
    @State private var found = false
    @State private var asked = false

    var body: some View {
        let cell = min(size.width / 2, 250 * k, size.height * 0.33)
        VStack(spacing: 24 * k) {
            Button {
                guard asked else { return }
                log.replay()
                voice.say(sounds)
            } label: {
                Text(round.word.text)
                    .font(.reading(76 * k))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 40 * k)
                    .background(RoundedRectangle(cornerRadius: 30 * k).fill(Palette.card))
            }
            .buttonStyle(QuietPress())
            .accessibilityIdentifier("Word")
            LazyVGrid(columns: [GridItem(.fixed(cell), spacing: 0), GridItem(.fixed(cell), spacing: 0)], spacing: 0) {
                ForEach(round.options.indices, id: \.self) { i in
                    let option = round.options[i]
                    let isIt = found && option == round.word
                    Button { choose(option) } label: {
                        ZStack(alignment: .bottom) {
                            Art(option.picture)
                                .frame(width: cell * 0.68, height: cell * 0.68)
                                .offset(y: isIt ? -cell * 0.16 : -cell * 0.05)
                            Art("tallgrass").frame(width: cell * 0.98, height: cell * 0.98)
                                .frame(height: cell * 0.5, alignment: .bottom)
                                .opacity(isIt ? 0.35 : 1)
                        }
                        .frame(width: cell, height: cell * 0.92, alignment: .bottom)
                        .contentShape(Rectangle())
                        .opacity(tried.contains(option) || (found && option != round.word) ? 0.35 : 1)
                    }
                    .buttonStyle(QuietPress())
                    .disabled(found || tried.contains(option))
                    .accessibilityLabel("Picture of \(option.text)")
                    .accessibilityIdentifier(option == round.word ? "Right thing" : "Other thing")
                }
            }
            .waits(for: $asked)
        }
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.6), value: found)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
        .onAppear { voice.say(.pause(0.4), .line(.hunt), .then { asked = true }) }
    }

    private var sounds: [Voice.Part] { round.word.graphemes.map { .sound($0) } }

    private func choose(_ option: Word) {
        if option == round.word {
            found = true
            voice.play(.leaves)
            voice.say(sounds + [.pause(0.3), .text(option.text)])
            done()
        } else {
            tried.insert(option)
            log.miss()
            voice.say([.text(option.text), .pause(0.6)] + sounds)
        }
    }
}

/// The things she found, each with its word.
private struct KeepView: View {
    let words: [Word]
    let width: CGFloat
    let choose: (Word) -> Void
    @EnvironmentObject private var voice: Voice
    @State private var asked = false
    @Environment(\.roomScale) private var k

    var body: some View {
        let card = min(180 * k, width / CGFloat(max(words.count, 1)) - 16)
        HStack(spacing: 0) {
            ForEach(words, id: \.self) { word in
                Button { choose(word) } label: {
                    VStack(spacing: 6 * k) {
                        PictureCard(picture: word.picture, size: card)
                        Text(word.text).font(.reading(34 * k)).foregroundStyle(Palette.ink)
                    }
                    .easyToTap(8)
                }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Keep the \(word.text)")
                .accessibilityIdentifier("Keep")
            }
        }
        .waits(for: $asked)
        .onAppear { voice.say(.pause(0.4), .line(.keep), .then { asked = true }) }
    }
}
