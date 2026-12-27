import SwiftUI

/// The robin's tree, her name sign, the pond and the word hunt. Positions are in
/// meadow units, 2600 x 1000.
struct MeadowPlaces: View {
    let unit: CGFloat
    let listening: Int?
    let resting: Bool
    let play: (Activity) -> Void
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice

    private static let blossoms: [CGPoint] = [
        (48, 392), (96, 368), (140, 412), (70, 438), (22, 440), (112, 420), (152, 450), (88, 402),
    ].map { CGPoint(x: $0.0, y: $0.1) }

    private static let lilies: [CGPoint] = [
        (1180, 588), (1300, 574), (1408, 604), (1236, 612), (1360, 580), (1444, 590),
    ].map { CGPoint(x: $0.0, y: $0.1) }

    static func pondIsOpen(_ progress: ReadingProgress) -> Bool { progress.metGraphemes(in: .shared).count >= 4 }
    static func huntIsOpen(_ progress: ReadingProgress) -> Bool { HuntView.things(for: progress).count >= 3 }

    /// Something to do once the day's lessons are over.
    static func hasMore(_ progress: ReadingProgress, on day: String) -> Bool {
        (pondIsOpen(progress) && progress.canPlay(.pond, on: day)) || (huntIsOpen(progress) && progress.canPlay(.hunt, on: day))
    }

    private var placing: Bool { store.progress.inHand != nil }

    var body: some View {
        let progress = store.progress
        let day = ReadingProgress.day()
        ZStack(alignment: .topLeading) {
            ForEach(0..<min(progress.listened, Self.blossoms.count), id: \.self) { i in
                Art("blossom").frame(width: 34 * unit, height: 34 * unit).position(at(Self.blossoms[i]))
            }
            place("robin", id: "Robin", label: "The robin's listening game", at: CGPoint(x: 128, y: 612), size: 104,
                  glows: listening != nil && !resting, drift: nil) {
                if let listening, !resting {
                    play(.listening(listening))
                } else if !resting, progress.canPlay(.listening(0), on: day) {
                    store.progress.countPlay(.listening(0), on: day)
                    play(.listening(Int.random(in: 3..<ListeningGames.visits.count)))
                } else {
                    voice.say(.line(.resting))
                }
            }
            nameSign
            ForEach(0..<min(progress.waterLilies, Self.lilies.count), id: \.self) { i in
                Art("waterlily").frame(width: 58 * unit, height: 58 * unit).position(at(Self.lilies[i]))
            }
            if Self.pondIsOpen(progress) {
                place("carp", id: "Pond", label: "Catch a letter fish", at: CGPoint(x: 1375, y: 638), size: 96,
                      glows: resting && progress.canPlay(.pond, on: day), drift: .swim) { start(.pond, day) }
            }
            if Self.huntIsOpen(progress) {
                place("post", id: "Word hunt", label: "Go on a word hunt", at: CGPoint(x: 660, y: 606), size: 112,
                      glows: resting && progress.canPlay(.hunt, on: day), drift: nil) { start(.hunt, day) }
            }
        }
        .frame(width: 2600 * unit, height: 1000 * unit, alignment: .topLeading)
    }

    private func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * unit, y: p.y * unit) }

    private func start(_ activity: Activity, _ day: String) {
        if store.progress.canPlay(activity, on: day) { play(activity) } else { voice.say(.line(.resting)) }
    }

    /// `at` is where the drawing stands.
    private func place(
        _ art: String, id: String, label: String, at foot: CGPoint, size: CGFloat, glows: Bool, drift: Drift.Kind?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                if glows {
                    Circle().fill(Palette.card.opacity(0.7))
                        .frame(width: size * 1.3 * unit, height: size * 1.3 * unit)
                        .drift(.glow)
                }
                if art == "robin" {
                    RestingAnimal(animal: art, size: size * unit)
                } else if let drift {
                    Art(art).frame(width: size * unit, height: size * unit).drift(drift)
                } else {
                    Art(art).frame(width: size * unit, height: size * unit)
                }
            }
            .frame(width: size * 1.3 * unit, height: size * 1.3 * unit)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietPress())
        .disabled(placing)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
        .position(x: foot.x * unit, y: (foot.y - size * 0.45) * unit)
    }

    private var nameSign: some View {
        let letters = NameLetter.letters(in: store.progress.name)
        let size = 150 * unit
        return Button {
            if letters.isEmpty { voice.say(.line(.askName)) } else { play(.name) }
        } label: {
            Art("sign")
                .overlay(alignment: .top) {
                    Text(letters.isEmpty ? "?" : letters.map(\.text).joined())
                        .font(.reading(size * 0.27))
                        .minimumScaleFactor(0.3)
                        .lineLimit(1)
                        .foregroundStyle(Palette.ink.opacity(store.progress.nameBuilt ? 1 : 0.35))
                        .frame(width: size * 0.8, height: size * 0.34)
                        .padding(.top, size * 0.225)
                }
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietPress())
        .disabled(placing)
        .accessibilityLabel(letters.isEmpty ? "A sign for her name" : "\(store.progress.name)'s sign")
        .accessibilityIdentifier("Name sign")
        .position(x: 240 * unit, y: 500 * unit)
    }
}

/// The things she has found, each with its word, and the open spots while she
/// chooses where a new one lives. These stand in front of the plants.
struct FoundThings: View {
    let unit: CGFloat
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice

    /// Clear spots along the path, away from plants and animals.
    static let slots: [CGPoint] = [
        (182, 772), (306, 795), (430, 824), (554, 833), (926, 722), (1050, 713), (1174, 729),
        (1546, 843), (1918, 785), (2042, 748), (2166, 725), (2290, 721), (2538, 761),
    ].map { CGPoint(x: $0.0, y: $0.1) }

    private var placing: Bool { store.progress.inHand != nil }

    var body: some View {
        let progress = store.progress
        ZStack(alignment: .topLeading) {
            ForEach(progress.treasures.sorted { $0.key < $1.key }, id: \.key) { slot, word in
                if Self.slots.indices.contains(slot) { treasure(word).position(at(Self.slots[slot])) }
            }
            if let word = progress.inHand { openSpots(for: word) }
        }
        .frame(width: 2600 * unit, height: 1000 * unit, alignment: .topLeading)
    }

    private func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * unit, y: p.y * unit) }

    /// A found thing and its word. Tapping it sounds the word out.
    private func treasure(_ word: String) -> some View {
        Button {
            voice.say(Curriculum.shared.split(word).map { .sound($0) } + [.pause(0.3), .text(word)])
        } label: {
            VStack(spacing: -4 * unit) {
                Art(ListeningGames.picture(for: word)).frame(width: 78 * unit, height: 78 * unit)
                Text(word)
                    .font(.reading(24 * unit))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 10 * unit)
                    .background(Capsule().fill(Palette.card))
            }
        }
        .buttonStyle(QuietPress())
        .disabled(placing)
        .accessibilityLabel(word)
        .accessibilityIdentifier("Found \(word)")
    }

    private func openSpots(for word: String) -> some View {
        let free = Self.slots.indices.filter { store.progress.treasures[$0] == nil }
        // When every spot is taken, the new thing can go in place of an old one.
        return ForEach(free.isEmpty ? Array(Self.slots.indices) : free, id: \.self) { slot in
            Button {
                store.progress.treasures[slot] = word
                store.progress.inHand = nil
                voice.play(.leaves)
                voice.say(.pause(0.3), .text(word))
            } label: {
                Circle().fill(Palette.card.opacity(0.8))
                    .overlay(Circle().stroke(Palette.sageDeep, style: StrokeStyle(lineWidth: 2.5, dash: [7, 6])))
                    .overlay(Art(ListeningGames.picture(for: word)).padding(20 * unit).opacity(0.35))
                    .frame(width: 104 * unit, height: 104 * unit)
                    .drift(.glow, seed: slot)
            }
            .buttonStyle(QuietPress())
            .accessibilityLabel("Put it here")
            .accessibilityIdentifier("Spot \(slot)")
            .position(at(Self.slots[slot]))
        }
    }
}
