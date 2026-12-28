import AVFoundation

/// Notices when a voice starts and stops, compared with the room.
struct VoiceGate {
    private(set) var hasSpoken = false
    private(set) var isSpeaking = false
    private(set) var quietFor = 0.0
    /// All the time she has spoken, to notice when there is more to listen to.
    private(set) var spokenFor = 0.0
    private var floor: Float = 0.02
    private var heardFor = 0.0
    private var age = 0.0

    /// `level` is the loudness (RMS) of a slice of sound lasting `seconds`.
    mutating func add(_ level: Float, seconds: Double) {
        age += seconds
        if age < 0.25 {
            floor = min(floor, max(level, 0.001))
            return
        }
        let loud = level > max(floor * 2.6, 0.006)
        if loud {
            heardFor += seconds
            spokenFor += seconds
            quietFor = 0
        } else {
            floor += (level - floor) * 0.05
            quietFor += seconds
            if quietFor > 0.12 { heardFor = 0 }
        }
        isSpeaking = loud
        if heardFor >= 0.06 { hasSpoken = true }
    }
}

/// Runs the microphone and keeps what it hears until her turn is over. Lives
/// outside the main actor because sound arrives on other threads.
private final class Microphone: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples: [Float] = []
    private var rate = 48_000.0

    func start(level: @escaping @Sendable (Float, Double) -> Void) -> Bool {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        rate = format.sampleRate
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData?[0] else { return }
            let slice = UnsafeBufferPointer(start: data, count: Int(buffer.frameLength))
            guard !slice.isEmpty else { return }
            let power = slice.reduce(Float(0)) { $0 + $1 * $1 } / Float(slice.count)
            self.lock.withLock {
                if self.samples.count < Int(self.rate * 45) { self.samples.append(contentsOf: slice) }
            }
            level(power.squareRoot(), Double(slice.count) / format.sampleRate)
        }
        engine.prepare()
        do { try engine.start() } catch {
            stop()
            return false
        }
        return true
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    /// Everything after the first `start` seconds, for the speech model.
    func sound(from start: Double = 0) -> (samples: [Float], rate: Double) {
        (lock.withLock { Array(samples.dropFirst(Int(start * rate))) }, rate)
    }

    var seconds: Double { lock.withLock { Double(samples.count) } / rate }

    /// Saves just the part where she spoke, so she can hear herself. It is
    /// overwritten each time and deleted after it has been played.
    func saveVoice() -> URL? {
        let all = lock.withLock { samples }
        let window = Int(rate * 0.02)
        guard all.count > window * 10 else { return nil }
        let levels = stride(from: 0, to: all.count - window, by: window).map { i in
            (all[i..<i + window].reduce(Float(0)) { $0 + $1 * $1 } / Float(window)).squareRoot()
        }
        guard let top = levels.max(), top > 0.004 else { return nil }
        let edge = top * 0.12
        guard let first = levels.firstIndex(where: { $0 > edge }), let last = levels.lastIndex(where: { $0 > edge }) else { return nil }
        let from = max(0, (first - 6) * window), to = min(all.count, (last + 10) * window)
        let peak = all[from..<to].map(abs).max() ?? 1
        let gain = min(0.7 / max(peak, 0.001), 12)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(to - from)),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(to - from)
        for i in from..<to { out[i - from] = all[i] * gain }
        let url = Listener.recording
        try? FileManager.default.removeItem(at: url)
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: buffer)
        } catch { return nil }
        return url
    }
}

/// Listens when the app has asked her to say something. It never tells her she
/// is wrong: it notices when she speaks, and when it recognizes what she read.
@MainActor
final class Listener: ObservableObject {
    struct Result {
        var spoke = false
        var match = ReadingMatcher.Match.none
        var recording: URL?
    }

    /// How loud she is, from 0 to 1, for the ring around the ear.
    @Published private(set) var level = 0.0
    @Published private(set) var isListening = false
    /// Set by a grown-up, who also gives permission to use the microphone.
    var isOn = false { didSet { if isOn { prepare() } } }
    /// Whether the speech model is ready. Until then she is heard, but her
    /// words aren't recognized.
    private var isReady = false
    private var isPreparing = false

    nonisolated static let recording = FileManager.default.temporaryDirectory.appending(path: "her-turn.caf")

    private var gate = VoiceGate()
    private var microphone: Microphone?
    private var turn = 0

    static var isAllowed: Bool { AVAudioApplication.shared.recordPermission == .granted }

    static func askPermission() async -> Bool {
        #if DEBUG
        // The UI tests can't answer the system's questions.
        if ProcessInfo.processInfo.arguments.contains("-fresh") { return false }
        #endif
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Opens the speech model in the background, before it is needed.
    func prepare() {
        #if DEBUG
        if Self.pretends { return }
        #endif
        guard !isReady, !isPreparing else { return }
        isPreparing = true
        Task {
            isReady = await Ear.shared.load()
            isPreparing = false
        }
    }

    /// Gives the model's memory back when the device runs short.
    func rest() {
        isReady = false
        Task { await Ear.shared.unload() }
    }

    private func phones(in microphone: Microphone, from start: Double = 0) async -> PhoneFrames? {
        guard isReady else { return nil }
        let (samples, rate) = microphone.sound(from: start)
        return await Ear.shared.listen(to: samples, at: rate)
    }

    enum Wanted {
        /// A letter sound on its own.
        case sound(String)
        /// A word, as the letters it is spelled with.
        case word([String])

        fileprivate func match(in frames: PhoneFrames) -> ReadingMatcher.Match {
            switch self {
            case .sound(let sound): ReadingMatcher.sound(sound, in: frames)
            case .word(let graphemes): ReadingMatcher.word(graphemes, in: frames)
            }
        }
    }

    /// One sound or word. Finishes soon after she stops speaking.
    func hear(_ wanted: Wanted, for seconds: Double) async -> Result {
        var result = Result()
        var checked = 0.0
        #if DEBUG
        if Self.pretends { return await pretend() ? Result(spoke: true, match: .exact) : result }
        #endif
        func check(_ microphone: Microphone) async {
            checked = gate.spokenFor
            guard let frames = await phones(in: microphone) else { return }
            let match = wanted.match(in: frames)
            if match.rawValue > result.match.rawValue { result.match = match }
        }
        await listen(seconds: seconds) { [self] microphone in
            guard gate.hasSpoken else { return false }
            result.spoke = true
            // Each time she pauses, see whether that was it.
            if gate.quietFor > 0.4, gate.spokenFor > checked { await check(microphone) }
            // She may be sounding it out, so there is time for another go.
            return result.match == .exact || gate.quietFor > 1.5
        } finally: { [self] microphone in
            guard result.spoke else { return }
            if result.match != .exact, gate.spokenFor > checked { await check(microphone) }
            result.recording = microphone.saveVoice()
        }
        return result
    }

    /// A line of a story. `progress` is called as words are recognized.
    func follow(_ line: [String], for seconds: Double, progress: (Set<Int>) -> Bool) async {
        var found: Set<Int> = [], next = 0
        var checked = 0.0, from = 0.0
        #if DEBUG
        if Self.pretends {
            if await pretend() { _ = progress(Set(line.indices)) }
            return
        }
        #endif
        await listen(seconds: seconds) { [self] microphone in
            let isNew = gate.spokenFor > checked
            guard gate.hasSpoken, isNew, gate.quietFor > 0.3 || gate.spokenFor > checked + 0.8 else { return false }
            checked = gate.spokenFor
            // The model listens to 8 seconds at a time.
            let until = microphone.seconds
            from = max(from, until - 7.9)
            guard let frames = await phones(in: microphone, from: from) else { return false }
            let heard = ReadingMatcher.follow(line, from: next, in: frames)
            guard let last = heard.found.last else { return false }
            found.formUnion(heard.found)
            next = last + 1
            from = min(from + Double(max(0, heard.end - frames.before)) * PhoneFrames.secondsPerFrame, until)
            return progress(found)
        } finally: { _ in }
    }

    private func listen(seconds: Double, until isDone: (Microphone) async -> Bool, finally: (Microphone) async -> Void) async {
        guard isOn else { return }
        prepare()
        turn += 1
        let mine = turn
        gate = VoiceGate()
        guard Self.isAllowed else { return }
        let microphone = Microphone()
        let onLevel: @Sendable (Float, Double) -> Void = { [weak self] level, seconds in
            Task { @MainActor in
                guard let self, self.turn == mine else { return }
                self.gate.add(level, seconds: seconds)
                self.level = min(1, Double(level) * 9)
            }
        }
        // Set before the microphone starts, so the voice doesn't begin meanwhile.
        Voice.microphoneIsOpen = true
        let started = await AudioWork.run {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
            try? session.setActive(true)
            return microphone.start(level: onLevel)
        }
        if started, !Task.isCancelled, turn == mine {
            self.microphone = microphone
            isListening = true
            let start = Date()
            while !Task.isCancelled, turn == mine, Date().timeIntervalSince(start) < seconds {
                if await isDone(microphone) { break }
                try? await Task.sleep(for: .milliseconds(60))
            }
        }
        await AudioWork.run { microphone.stop() }
        if !Task.isCancelled, turn == mine { await finally(microphone) }
        // A newer turn may already be using the microphone.
        guard turn == mine else { return }
        self.microphone = nil
        isListening = false
        level = 0
        // The voice starts after this, because both wait in the same line.
        Voice.usePlayback()
        Voice.microphoneIsOpen = false
    }

    #if DEBUG
    /// Lets the UI tests act as if she read every word: `-pretend-reading`.
    private static let pretends = ProcessInfo.processInfo.arguments.contains("-pretend-reading")

    private func pretend() async -> Bool {
        guard isOn else { return false }
        isListening = true
        try? await Task.sleep(for: .seconds(2.5))
        isListening = false
        return !Task.isCancelled
    }
    #endif
}
