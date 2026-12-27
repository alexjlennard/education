import Foundation

/// Starting and stopping sound waits for the system's audio service, which can
/// take many seconds when it is busy or unavailable. It all happens here, in
/// order and off the main thread, so the screen never freezes.
enum AudioWork {
    private static let queue = DispatchQueue(label: "meadow.audio", qos: .userInitiated)

    static func add(_ work: @escaping () -> Void) { queue.async(execute: work) }

    static func run<T>(_ work: @escaping () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }
}
