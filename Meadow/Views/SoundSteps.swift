import SwiftUI

struct MeetView: View {
    let grapheme: String
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k

    var body: some View {
        VStack(spacing: 28) {
            Button(action: speak) { LetterTile(text: grapheme, size: 240 * k) }
                .buttonStyle(QuietPress())
                .accessibilityLabel("Hear the sound \(grapheme)")
                .accessibilityIdentifier("Letter")
            if grapheme.count == 1 {
                // Her stories use capitals, so show the big one quietly alongside.
                Text(grapheme.uppercased())
                    .font(.reading(54 * k))
                    .foregroundStyle(Palette.inkSoft)
                    .accessibilityLabel("Capital \(grapheme)")
            }
        }
        .onAppear {
            voice.say(.pause(0.4), .text("This says"), .sound(grapheme), .pause(0.6), .sound(grapheme),
                      .pause(0.4), .text("You say it."))
            done()
        }
    }

    private func speak() { voice.say(.sound(grapheme)) }
}

/// Free tracing over a pale letter. It isn't graded.
struct TraceView: View {
    let grapheme: String
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var strokes: [[CGPoint]] = []
    @State private var drawing = false

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 36).fill(Palette.card)
                Text(grapheme)
                    .font(.reading((grapheme.count > 1 ? 190 : 260) * k))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(Palette.line.opacity(0.7))
                Canvas { context, _ in
                    for stroke in strokes {
                        guard let first = stroke.first else { continue }
                        var path = Path()
                        path.move(to: first)
                        if stroke.count == 1 { path.addLine(to: first) }
                        stroke.dropFirst().forEach { path.addLine(to: $0) }
                        context.stroke(path, with: .color(Palette.sageDeep),
                                       style: StrokeStyle(lineWidth: 16 * k, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .frame(maxWidth: 420 * k, maxHeight: 420 * k)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !drawing {
                            drawing = true
                            strokes.append([])
                        }
                        strokes[strokes.count - 1].append(value.location)
                    }
                    .onEnded { _ in
                        drawing = false
                        voice.say(.sound(grapheme))
                    })
            .accessibilityElement()
            .accessibilityLabel("Trace the letter \(grapheme)")
            .accessibilityIdentifier("Trace")
            RoundButton(icon: "arrow.counterclockwise", label: "Start again", size: 56) { strokes = [] }
                .opacity(strokes.isEmpty ? 0 : 1)
        }
        .onAppear {
            voice.say(.pause(0.4), .text("Trace it with your finger."))
            done()
        }
    }
}

/// Hear a sound, choose its letter. A wrong tile says its own sound and fades.
struct FindView: View {
    let target: String
    let options: [String]
    let answer: (String, Bool) -> Void
    let done: () -> Void
    @EnvironmentObject private var voice: Voice
    @Environment(\.roomScale) private var k
    @State private var tried: Set<String> = []
    @State private var found = false

    var body: some View {
        VStack(spacing: 56 * k) {
            RoundButton(icon: "ear", label: "Hear it again", size: 96 * k, action: ask)
            HStack(spacing: 16) {
                ForEach(options, id: \.self) { option in
                    Button { choose(option) } label: {
                        LetterTile(text: option, size: 104 * k,
                                   fill: found && option == target ? Palette.sage : Palette.card,
                                   faded: tried.contains(option) || (found && option != target))
                    }
                    .buttonStyle(QuietPress())
                    .disabled(found || tried.contains(option))
                    .accessibilityLabel(option)
                    .accessibilityIdentifier(option == target ? "Right tile" : "Other tile")
                }
            }
        }
        .animation(.easeInOut(duration: 0.4), value: tried)
        .animation(.easeInOut(duration: 0.4), value: found)
        .onAppear { voice.say(.pause(0.4), .text("Find"), .sound(target)) }
    }

    private func ask() { voice.say(.sound(target)) }

    private func choose(_ option: String) {
        if option == target {
            found = true
            answer(target, tried.isEmpty)
            voice.say(.sound(target))
            done()
        } else {
            tried.insert(option)
            voice.say(.text("That says"), .sound(option), .pause(0.4), .text("Find"), .sound(target))
        }
    }
}
