import Foundation

/// A plant drawn from parts that each grow during their own share of the time.
/// `PlantView` draws it.
/// The shapes come from `tools/make_art.py`.
struct Plant: Decodable {
    struct Part: Decodable {
        enum Kind: String, Decodable { case stem, leaf, petal, bell, berry, cap, disc, oval }
        let k: Kind
        let x, y, l, w, a: Double
        let c: String
        let t: [Double]
        let q: [Double]?
        /// The stem it grows on and how far along, from 0 to 1. -1 is the soil.
        let on: [Double]
        /// On a flower's first petal: how long the petals are and when they open.
        let bud: [Double]?
        /// Part of a round flower that opens towards her.
        let head: Bool?

        /// Thinner stems are the rays of a seed head and grow like petals.
        var isStem: Bool { k == .stem && w >= 2.5 && (on[0] >= 0 || y >= 214) }
        var isFromSoil: Bool { isStem && y >= 214 }

        /// A point along a stem.
        func point(_ u: Double) -> CGPoint {
            guard let q else { return CGPoint(x: x, y: y) }
            let a = (1 - u) * (1 - u), b = 2 * u * (1 - u), c = u * u
            return CGPoint(x: a * x + b * q[0] + c * q[2], y: a * y + b * q[1] + c * q[3])
        }
    }

    /// Where the plant and its visitor live, on the 2600 x 1000 meadow.
    struct Spot: Decodable {
        struct Visitor: Decodable {
            let art: String
            let x, y, size: Double
        }
        let x, y, scale: Double
        let visitor: Visitor
    }

    let name: String
    let colors: [[String]]
    let parts: [Part]
    let spot: Spot

    static let all: [Plant] = loadResource("plants")

    /// "a tulip", "an allium".
    var introduction: String { "You grew \("aeiou".contains(name.first ?? "x") ? "an" : "a") \(name)." }
}
