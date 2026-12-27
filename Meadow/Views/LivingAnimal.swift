import SwiftUI

/// Draws its content again and again as time passes, and holds still when
/// movement is turned off.
struct Living<Content: View>: View {
    /// Things that are out of sight don't need to move.
    var isInView = true
    @ViewBuilder let content: (Double?) -> Content
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        if let moment = Self.fixedMoment {
            content(moment)
        } else if isInView, Drift.allowed, store.progress.gentleMovement {
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                content(timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            content(nil)
        }
    }

    /// Lets the UI tests photograph the meadow in mid-movement: `-moment 20`.
    private static var fixedMoment: Double? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-moment"), i + 1 < args.count else { return nil }
        return Double(args[i + 1])
        #else
        return nil
        #endif
    }
}

/// An animal's drawing in one pose, without the distance it has travelled.
struct AnimalArt: View {
    let animal: String
    let pose: AnimalPose

    var body: some View {
        Art(drawing)
            .scaleEffect(x: pose.facesLeft ? -pose.width : pose.width, y: pose.height, anchor: .bottom)
            .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
    }

    private var drawing: String {
        if pose.step > 0, Gait.steppers.contains(animal) { return "\(animal)-walk\(pose.step)" }
        if pose.eyesClosed, Gait.sleepers.contains(animal) { return "\(animal)-asleep" }
        return animal
    }
}

/// An animal from a finished lesson. It wanders to the other side of its plant
/// and back. Tap it and it hops and says its name.
struct VisitorView: View {
    let spot: Plant.Spot
    let unit: CGFloat
    let seed: Int
    let light: Daylight
    let isInView: Bool
    @EnvironmentObject private var voice: Voice
    @State private var hop = false

    var body: some View {
        let visitor = spot.visitor
        let gait = Gait.of(visitor.art)
        let size = visitor.size * unit
        // Animals with a drawing of themselves asleep use it at night.
        let asleep = light == .night && Gait.sleepers.contains(visitor.art)
        Living(isInView: isInView) { time in
            let pose = time.map { AnimalPose.at($0, gait: gait, span: span(gait), seed: seed, asleep: asleep) }
                ?? AnimalPose(eyesClosed: asleep)
            Button(action: greet) { AnimalArt(animal: visitor.art, pose: pose) }
                .buttonStyle(QuietPress())
                .frame(width: size, height: size)
                .accessibilityLabel(visitor.art)
                .accessibilityIdentifier("Visitor \(visitor.art)")
                .offset(x: pose.x * unit, y: pose.y * unit + (hop ? -size * 0.18 : 0))
        }
        .frame(width: size, height: size)
        .position(x: visitor.x * unit, y: visitor.y * unit - size * 0.45)
        // Walkers pass behind their plant. Swimmers and fliers are nearer than it.
        .zIndex(gait == .swim || gait == .bounce ? visitor.y + 1 : gait == .flutter ? spot.y + 1 : spot.y - 1)
    }

    private func span(_ gait: Gait) -> Double {
        switch spot.visitor.art {
        case "duck": return -56
        case "swan": return 48
        default: return (spot.x - spot.visitor.x) * 2
        }
    }

    private func greet() {
        voice.say(.text(spot.visitor.art))
        Task {
            withAnimation(.easeOut(duration: 0.28)) { hop = true }
            try? await Task.sleep(for: .seconds(0.28))
            withAnimation(.easeIn(duration: 0.3)) { hop = false }
        }
    }
}

/// An animal that stays where it is but breathes, blinks and now and then hops.
struct RestingAnimal: View {
    let animal: String
    let size: CGFloat
    var seed = 0

    var body: some View {
        Living { time in
            let pose = time.map { AnimalPose.at($0, gait: .bounce, span: 0, seed: seed) } ?? AnimalPose()
            AnimalArt(animal: animal, pose: pose)
                .frame(width: size, height: size)
                .offset(y: pose.y * size / 100)
        }
        .frame(width: size, height: size)
    }
}

/// Takes steps on its way in, then stands and breathes.
struct ArrivingAnimal: View {
    let animal: String
    let isWalking: Bool

    var body: some View {
        Living { time in
            let pose = time.map { now -> AnimalPose in
                var pose = AnimalPose.at(now, gait: .perch, span: 0, seed: 0)
                pose.tilt = 0
                if isWalking {
                    pose.step = [1, 0, 2, 0][Int(now * 5) % 4]
                    pose.tilt = 1.5 * sin(now * 5 * .pi / 2)
                }
                return pose
            } ?? AnimalPose()
            AnimalArt(animal: animal, pose: pose)
        }
    }
}
