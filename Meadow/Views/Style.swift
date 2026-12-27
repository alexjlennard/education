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
    static let petals: [Color] = [
        Color(red: 0.82, green: 0.65, blue: 0.60),
        Color(red: 0.86, green: 0.77, blue: 0.56),
        Color(red: 0.68, green: 0.67, blue: 0.78),
        Color(red: 0.92, green: 0.89, blue: 0.83),
        Color(red: 0.62, green: 0.73, blue: 0.78),
    ]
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

/// A picture that arrives only after the reading, so it can't be used to guess.
struct SoftPicture: View {
    let picture: String
    var size: CGFloat = 84

    var body: some View {
        Text(picture)
            .font(.system(size: size))
            .minimumScaleFactor(0.4)
            .lineLimit(1)
            .saturation(0.65)
            .accessibilityHidden(true)
    }
}
