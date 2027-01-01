import SwiftUI

/// Muted, low-contrast-shift colours. Nothing in the app is brighter than these.
enum Palette {
    static let paper = Color(red: 0.957, green: 0.937, blue: 0.898)
    static let card = Color(red: 0.984, green: 0.973, blue: 0.949)
    static let ink = Color(red: 0.227, green: 0.271, blue: 0.255)
    static let inkSoft = Color(red: 0.39, green: 0.43, blue: 0.41)
    static let line = Color(red: 0.84, green: 0.81, blue: 0.75)
    static let sage = Color(red: 0.733, green: 0.784, blue: 0.698)
    static let sageDeep = Color(red: 0.373, green: 0.471, blue: 0.392)
    static let clay = Color(red: 0.796, green: 0.627, blue: 0.525)
    static let sky = Color(red: 0.859, green: 0.886, blue: 0.878)
    static let grass = Color(red: 0.698, green: 0.776, blue: 0.635)
    static let grassDeep = Color(red: 0.647, green: 0.737, blue: 0.580)
    static let soil = Color(red: 0.69, green: 0.54, blue: 0.42)
}

private struct RoomScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }

extension EnvironmentValues {
    /// Everything in a visit is drawn larger on an iPad.
    var roomScale: CGFloat {
        get { self[RoomScaleKey.self] }
        set { self[RoomScaleKey.self] = newValue }
    }
}

extension Font {
    /// Andika is drawn for new readers: a and g look the way children write them.
    static func reading(_ size: CGFloat) -> Font { .custom("Andika", fixedSize: size) }
}

struct RoundButton: View {
    let icon: String
    let label: String
    var filled = false
    var size: CGFloat = 72
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(filled ? Palette.card : Palette.sageDeep)
                .frame(width: size, height: size)
                .background(Circle().fill(filled ? Palette.sageDeep : Palette.card))
                .overlay(Circle().stroke(Palette.line, lineWidth: filled ? 0 : 1.5))
        }
        .buttonStyle(QuietPress())
        .accessibilityLabel(label)
        .accessibilityIdentifier(label)
    }
}

struct QuietPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct LetterTile: View {
    let text: String
    var size: CGFloat = 110
    var fill: Color = Palette.card
    var faded = false

    var body: some View {
        Text(text)
            .font(.reading(size * 0.56))
            .foregroundStyle(Palette.ink)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .offset(y: -size * 0.05)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.2).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: size * 0.2).stroke(Palette.line, lineWidth: 1.5))
            .opacity(faded ? 0.3 : 1)
    }
}

/// One drawing from the art catalog.
struct Art: View {
    let name: String

    init(_ name: String) { self.name = name }

    var body: some View {
        Image("Art/\(name)")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// A picture on a card, the same size as its neighbours.
struct PictureCard: View {
    let picture: String
    var size: CGFloat
    var fill: Color = Palette.card
    var faded = false

    var body: some View {
        Art(picture)
            .padding(size * 0.1)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.2).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: size * 0.2).stroke(Palette.line, lineWidth: 1.5))
            .opacity(faded ? 0.3 : 1)
    }
}

extension Color {
    init(hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}

/// Slow, small movement that never stops or asks for attention.
struct Drift: ViewModifier {
    enum Kind { case sway, bob, glow, swim }
    let kind: Kind
    var seed = 0
    @EnvironmentObject private var store: ProgressStore
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(kind == .sway ? (on ? 1.6 : -1.6) : 0), anchor: .bottom)
            .offset(x: kind == .swim ? (on ? 7 : -7) : 0, y: kind == .bob ? (on ? -3 : 2) : 0)
            .scaleEffect(kind == .glow ? (on ? 1.07 : 1) : 1)
            .onAppear {
                guard Self.allowed, store.progress.gentleMovement else { return }
                withAnimation(.easeInOut(duration: 2.8 + Double(seed % 5) * 0.4).repeatForever(autoreverses: true)) { on = true }
            }
    }

    static var allowed: Bool {
        !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.arguments.contains("-still")
    }
}

extension View {
    /// Choices wait, a little paler, until the question has been asked. If the
    /// voice is cut off, by a phone call for example, they open after a while.
    func waits(for asked: Binding<Bool>, dims: Bool = true, atMost limit: Double = 15) -> some View {
        disabled(!asked.wrappedValue)
            .opacity(asked.wrappedValue || !dims ? 1 : 0.5)
            .animation(.easeInOut(duration: 0.4), value: asked.wrappedValue)
            .task(id: asked.wrappedValue) {
                guard !asked.wrappedValue, (try? await Task.sleep(for: .seconds(limit))) != nil else { return }
                asked.wrappedValue = true
            }
            .background(AskedNote(asked: asked.wrappedValue))
    }

    /// Lets a tap that lands just outside still count.
    func easyToTap(_ margin: CGFloat) -> some View { padding(margin).contentShape(Rectangle()) }

    func drift(_ kind: Drift.Kind, seed: Int = 0) -> some View { modifier(Drift(kind: kind, seed: seed)) }
}

/// Notes when a question has been said, so her thinking time starts there.
private struct AskedNote: View {
    let asked: Bool
    @EnvironmentObject private var log: LearningLog

    var body: some View {
        Color.clear.onChange(of: asked) { if asked { log.questionAsked() } }
    }
}

/// Shows that the app is listening. The ring swells with her voice.
struct ListeningEar: View {
    @EnvironmentObject private var listener: Listener
    @Environment(\.roomScale) private var k

    var body: some View {
        ZStack {
            Circle().fill(Palette.sage.opacity(0.55))
                .frame(width: 58 * k, height: 58 * k)
                .scaleEffect(1 + 0.6 * listener.level)
            Circle().fill(Palette.sageDeep).frame(width: 58 * k, height: 58 * k)
            Image(systemName: "mic").font(.system(size: 24 * k, weight: .medium)).foregroundStyle(Palette.card)
        }
        .frame(height: 96 * k)
        .opacity(listener.isListening ? 1 : 0)
        .animation(.easeOut(duration: 0.12), value: listener.level)
        .animation(.easeInOut(duration: 0.3), value: listener.isListening)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(listener.isListening ? "Listening" : "")
        .accessibilityHidden(!listener.isListening)
        .accessibilityIdentifier("Listening")
    }
}
