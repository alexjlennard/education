import Foundation

/// How an animal gets about. Each one spends most of its time standing still,
/// so only a few are ever moving at once.
enum Gait {
    case walk, hop, crawl, scuttle, flutter, swim, bounce, perch

    static func of(_ animal: String) -> Gait {
        switch animal {
        case "snail", "ant": return .crawl
        case "crab": return .scuttle
        case "bee", "butterfly", "moth": return .flutter
        case "duck", "swan": return .swim
        case "rabbit": return .hop
        case "frog", "robin": return .bounce
        case "owl": return .perch
        default: return .walk
        }
    }

    /// Animals with drawings of their legs in mid-step.
    static let steppers: Set<String> = ["pig", "cat", "dog", "hen", "sheep", "fox", "yak", "hedgehog", "chick", "rabbit"]
    /// Animals with a drawing of their eyes closed, for blinking and sleeping.
    static let sleepers: Set<String> = ["pig", "cat", "dog", "fox", "rabbit"]

    /// Seconds spent crossing to the other side, and then resting there.
    var times: (go: Double, rest: Double) {
        switch self {
        case .walk: return (9, 13)
        case .hop: return (7, 14)
        case .crawl: return (34, 12)
        case .scuttle: return (5, 14)
        case .swim: return (15, 11)
        case .bounce: return (2.4, 13)
        case .perch: return (4, 11)
        case .flutter: return (1, 0)
        }
    }
}

/// Where an animal is and how it holds itself at one moment. Everything is
/// worked out from the clock, so nothing has to be remembered or kept in step.
struct AnimalPose: Equatable {
    var x = 0.0
    var y = 0.0
    var tilt = 0.0
    var width = 1.0
    var height = 1.0
    var facesLeft = false
    /// 0 stands, 1 and 2 are the two halves of a stride.
    var step = 0
    var eyesClosed = false
    var isMoving = false

    /// `span` is how far it wanders from home, in meadow units. Negative is left.
    static func at(_ time: Double, gait: Gait, span: Double, seed: Int, asleep: Bool = false) -> AnimalPose {
        var pose = AnimalPose()
        let offset = Double(seed) * 7.3
        // Slow breathing, even when asleep.
        pose.height = 1 + 0.012 * sin((time + offset) * (asleep ? 0.9 : 1.5))
        if asleep {
            pose.eyesClosed = true
            return pose
        }
        if gait == .flutter {
            let s = time * 0.45 + offset
            pose.x = 40 * sin(s)
            pose.y = 16 * sin(s * 2) + 5 * sin(s * 3.1)
            pose.facesLeft = cos(s) < 0
            pose.tilt = 5 * sin(s * 1.3)
            pose.width = 0.86 + 0.14 * cos(time * 5 + offset)
            pose.height = 1
            pose.isMoving = true
            return pose
        }
        pose.eyesClosed = (time + offset).truncatingRemainder(dividingBy: 5.7) < 0.16

        // Rest at home, go, rest over there, come back.
        let (go, rest) = gait.times
        let half = go + rest
        let clock = (time + offset).truncatingRemainder(dividingBy: half * 2)
        let isReturn = clock >= half
        let sinceRest = clock - (isReturn ? half : 0) - rest
        let moving = sinceRest > 0
        let part = moving ? min(1, sinceRest / go) : 0
        pose.isMoving = moving

        func travel(_ progress: Double) {
            pose.x = span * (isReturn ? 1 - progress : progress)
            // It keeps looking the way it last went.
            pose.facesLeft = (span < 0) == (moving ? !isReturn : isReturn)
        }
        switch gait {
        case .walk, .crawl, .scuttle:
            travel(ease(part))
            guard moving else { break }
            let pace = gait == .walk ? 3.6 : gait == .crawl ? 1.2 : 7.0
            let beat = Int(sinceRest * pace) % 4
            pose.step = [1, 0, 2, 0][beat]
            pose.y = gait == .walk ? -1.6 * abs(sin(sinceRest * pace * .pi / 2)) : 0
            pose.tilt = (gait == .scuttle ? 3 : gait == .walk ? 1 : 0.6) * sin(sinceRest * pace * .pi / 2)
            if gait == .scuttle { pose.facesLeft = false }
        case .hop:
            let hops = 5.0
            let count = floor(part * hops), inHop = min(1, (part * hops - count) / 0.55)
            travel(min(1, (count + ease(inHop)) / hops))
            guard moving, inHop < 1 else { break }
            pose.y = -20 * sin(.pi * inHop)
            pose.step = 1
        case .swim:
            travel(ease(part))
            pose.y = 1.5 * sin(time * 1.1 + offset)
            pose.tilt = 1.5 * sin(time * 0.8 + offset)
        case .bounce:
            guard moving else { break }
            // Two hops on the spot, turning round between them.
            let inHop = min(1, (part * 2).truncatingRemainder(dividingBy: 1) / 0.6)
            pose.y = -22 * sin(.pi * inHop)
            pose.facesLeft = part > 0.25 && part < 0.75
        case .perch:
            pose.tilt = (isReturn ? -9 : 9) * sin(.pi * part)
        case .flutter:
            break
        }
        return pose
    }

    /// Starts and stops gently.
    private static func ease(_ t: Double) -> Double {
        let edge = 0.12
        let top = 1 / (1 - edge)
        if t < edge { return top * t * t / (2 * edge) }
        if t > 1 - edge { return 1 - top * (1 - t) * (1 - t) / (2 * edge) }
        return top * (t - edge / 2)
    }
}
