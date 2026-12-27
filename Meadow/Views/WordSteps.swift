import SwiftUI

/// Slide a finger under the word. Each letter says its sound as she passes it.
struct BlendView: View {
    let word: Word
    let width: CGFloat
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var current: Int?
    @State private var touched: Set<Int> = []
    @State private var revealed = false

    private var tile: CGFloat { min(130 * k, (width - 8 * CGFloat(word.graphemes.count - 1)) / CGFloat(word.graphemes.count)) }

    var body: some View {
        VStack(spacing: 36) {
            ZStack {
                if revealed, !word.picture.isEmpty { SoftPicture(picture: word.picture, size: 110 * k).transition(.opacity) }
            }
            .frame(height: 140 * k)
            HStack(spacing: 8) {
                ForEach(word.graphemes.indices, id: \.self) { i in
                    LetterTile(text: word.graphemes[i], size: tile,
                               fill: current == i || revealed ? Palette.sage : Palette.card)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { touch(Int(($0.location.x / (tile + 8)).rounded(.down))) }
                    .onEnded { _ in current = nil })
            .accessibilityElement()
            .accessibilityLabel(word.graphemes.joined(separator: ", "))
            .accessibilityIdentifier("Sound tiles")
            .accessibilityAction {
                touched = Set(word.graphemes.indices)
                voice.say(word.graphemes.map { .sound($0) })
            }
            RoundButton(icon: "ear", label: "Hear the word", size: 80 * k, action: reveal)
                .opacity(touched.count == word.graphemes.count ? 1 : 0)
                .disabled(touched.count != word.graphemes.count)
        }
        .animation(.easeInOut(duration: 0.4), value: revealed)
        .animation(.easeInOut(duration: 0.25), value: touched)
        .onAppear { voice.say(.pause(0.4), .text("Slide your finger. What word is it?")) }
    }

    private func touch(_ i: Int) {
        guard word.graphemes.indices.contains(i), i != current else { return }
        current = i
        touched.insert(i)
        voice.say(.sound(word.graphemes[i]))
    }

    private func reveal() {
        revealed = true
        voice.say(.text(word.text))
        done()
    }
}

/// Hear a word, then spell it, one box per sound.
struct BuildView: View {
    let word: Word
    let tray: [String]
    let width: CGFloat
    let answer: (String, Bool) -> Void
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var used: [Int] = []
    @State private var misses = 0

    private var complete: Bool { used.count == word.graphemes.count }

    var body: some View {
        let count = word.graphemes.count
        let box = min(104 * k, (width - 8 * CGFloat(count - 1)) / CGFloat(count))
        VStack(spacing: 32) {
            ZStack {
                if complete, !word.picture.isEmpty {
                    SoftPicture(picture: word.picture, size: 80 * k).transition(.opacity)
                } else {
                    RoundButton(icon: "ear", label: "Hear it again", size: 88 * k) { voice.say(.text(word.text)) }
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84 * k), spacing: 12)], spacing: 12) {
                ForEach(tray.indices, id: \.self) { i in
                    Button { place(i) } label: {
                        LetterTile(text: tray[i], size: 84 * k, fill: hint(i) ? Palette.sky : Palette.card)
                    }
                    .buttonStyle(QuietPress())
                    .opacity(used.contains(i) || complete ? 0 : 1)
                    .disabled(used.contains(i) || complete)
                    .accessibilityLabel(tray[i])
                    .accessibilityIdentifier("Tray \(tray[i])")
                }
            }
            .frame(maxWidth: 380 * k)
        }
        .animation(.easeInOut(duration: 0.3), value: used)
        .onAppear { voice.say(.pause(0.4), .text("Build"), .pause(0.2), .text(word.text)) }
    }

    /// After two misses the right letter gets a soft tint.
    private func hint(_ i: Int) -> Bool {
        misses >= 2 && !complete && tray[i] == word.graphemes[used.count]
    }

    private func place(_ i: Int) {
        guard !complete, !used.contains(i) else { return }
        let wanted = word.graphemes[used.count]
        guard tray[i] == wanted else {
            misses += 1
            voice.say(.text("That says"), .sound(tray[i]), .pause(0.4), .text(word.text))
            return
        }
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
            voice.say(.pause(0.4), .text("This word is"), .text(word), .pause(0.4), .text("We learn it by heart."))
            done()
        }
    }
}

/// One line of a story. The picture stays hidden until she has read it.
struct PageView: View {
    let page: Page
    let hearts: Set<String>
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var turned = false

    var body: some View {
        VStack(spacing: 44) {
            Button {
                turned = true
                voice.say(.text(page.text))
                done()
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 36).fill(turned ? Palette.card : Palette.sage.opacity(0.6))
                    if turned {
                        SoftPicture(picture: page.picture, size: 100 * k).padding(20)
                    } else {
                        Image(systemName: "leaf").font(.system(size: 44)).foregroundStyle(Palette.sageDeep)
                    }
                }
                .frame(maxWidth: 420 * k)
                .frame(height: 220 * k)
            }
            .buttonStyle(QuietPress())
            .accessibilityLabel(turned ? "Hear the page" : "Show the picture")
            .accessibilityIdentifier("Picture")
            FlowLayout(spacing: 16) {
                let words = page.text.split(separator: " ").map(String.init)
                ForEach(words.indices, id: \.self) { i in
                    Button { help(words[i]) } label: {
                        Text(words[i]).font(.reading(46 * k)).foregroundStyle(Palette.ink)
                    }
                    .buttonStyle(QuietPress())
                }
            }
        }
        .animation(.easeInOut(duration: 0.5), value: turned)
        .onAppear { voice.say(.pause(0.4), .text("You read it. Then tap the leaf.")) }
    }

    /// Tapping a word sounds it out first, then says it.
    private func help(_ raw: String) {
        let word = raw.trimmingCharacters(in: .punctuationCharacters)
        if hearts.contains(word.lowercased()) {
            voice.say(.text(word))
        } else {
            voice.say(Curriculum.shared.split(word).map { .sound($0) } + [.pause(0.4), .text(word)])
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
