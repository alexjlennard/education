import CoreGraphics
import Foundation

/// Follows a finger along the strokes of a letter, in the order it is written.
struct Tracer {
    let strokes: [[CGPoint]]
    let width: CGFloat
    private(set) var stroke = 0
    private(set) var reached = 0
    private var last: CGPoint?

    static let height: CGFloat = 140
    /// How far a small finger may stray, where a letter is 100 wide.
    private static let reach: CGFloat = 28

    private static let letters: [String: [[[CGFloat]]]] = loadResource("strokes")

    init(_ text: String) {
        var all: [[CGPoint]] = []
        for (i, letter) in text.enumerated() {
            for stroke in Self.letters[String(letter)] ?? [] {
                all.append(stroke.map { CGPoint(x: $0[0] + CGFloat(i) * 96, y: $0[1]) })
            }
        }
        strokes = all
        width = 100 + 96 * CGFloat(text.count - 1)
    }

    var isDone: Bool { stroke >= strokes.count }

    /// Where the finger should go next.
    var tip: CGPoint? { isDone ? nil : strokes[stroke][reached] }

    mutating func lift() { last = nil }

    /// Returns true when a stroke has just been finished.
    mutating func move(to point: CGPoint) -> Bool {
        let from = last ?? point
        last = point
        let hops = max(1, Int(hypot(point.x - from.x, point.y - from.y) / 4))
        for hop in 1...hops {
            let t = CGFloat(hop) / CGFloat(hops)
            if advance(CGPoint(x: from.x + (point.x - from.x) * t, y: from.y + (point.y - from.y) * t)) { return true }
        }
        return false
    }

    private mutating func advance(_ p: CGPoint) -> Bool {
        guard !isDone else { return false }
        let points = strokes[stroke]
        // Only look a little way ahead, so she can't jump across the letter.
        let window = reached...min(reached + 5, points.count - 1)
        guard let next = window.min(by: { distance(points[$0], p) < distance(points[$1], p) }),
              distance(points[next], p) < Self.reach else { return false }
        reached = next
        guard distance(points[points.count - 1], p) < Self.reach * 0.65, reached >= points.count - 4 else { return false }
        stroke += 1
        reached = 0
        last = nil
        return true
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
}
