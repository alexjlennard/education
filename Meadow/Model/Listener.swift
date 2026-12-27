import AVFoundation
import Speech

/// Compares what was heard with the words on the screen.
struct ReadingMatcher {
    enum Match { case exact, near, none }

    /// Words that sound the same, so the recognizer can't tell which she read.
    private static let same: [Set<String>] = [
        ["tin", "10", "ten"], ["ten", "10"], ["six", "6"], ["sun", "son"], ["to", "two", "too", "2"], ["i", "eye"], ["the", "a", "uh"],
        ["mat", "matt"], ["pat", "pats", "patt"], ["ted", "teddy"], ["nan", "nana", "nam"], ["at", "add"], ["bee", "be", "b"], ["we", "wee"],
        ["cot", "caught"], ["jet", "jett"], ["wet", "whet"], ["plum", "plumb"], ["quack", "quak"], ["kit", "kitt"], ["dad", "dads"],
        ["ring", "wring"], ["thick", "sick"], ["thin", "fin"], ["bath", "baff"], ["moth", "moss"], ["yam", "yams"], ["king", "kings"],
    ]

    static func words(in text: String) -> [String] {
        text.lowercased().split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }

    static func compare(_ heard: String, with wanted: String) -> Match {
        let a = heard.lowercased(), b = wanted.lowercased()
        if a == b || same.contains(where: { $0.contains(a) && $0.contains(b) }) { return .exact }
        // Young children's words are often misheard by one sound.
        return b.count > 2 && a.count > 1 && distance(a, b) <= 1 ? .near : .none
    }

    static func best(in heard: [String], for wanted: String) -> Match {
        var best = Match.none
        for word in heard {
            switch compare(word, with: wanted) {
            case .exact: return .exact
            case .near: best = .near
            case .none: break
            }
        }
        return best
    }

    /// Which words of a line have been read so far, in order. She may repeat
    /// herself, or the recognizer may miss a short word along the way.
    static func progress(of line: [String], in heard: [String]) -> Set<Int> {
        var found: Set<Int> = []
        var next = 0
        for word in heard {
            for i in next..<min(next + 3, line.count) where compare(word, with: line[i]) != .none {
                found.insert(i)
                next = i + 1
                break
            }
        }
        return found
    }

    private static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var row = Array(0...b.count)
        for i in a.indices {
            var last = row[0]
            row[0] = i + 1
            for j in b.indices {
                let old = row[j + 1]
                row[j + 1] = a[i] == b[j] ? last : 1 + min(last, old, row[j])
                last = old
            }
        }
        return row[b.count]
    }
}

/// Notices when a voice starts and stops, compared with the room.
struct VoiceGate {
    private(set) var hasSpoken = false
    private(set) var isSpeaking = false
    private(set) var quietFor = 0.0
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

/// Runs the microphone and Apple's speech recognition, which works on the
/// device. Lives outside the main actor because sound arrives on other threads.
private final class Microphone: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let lock = NSLock()
    private var samples: [Float] = []
    private var rate = 48_000.0

    func start(words: [String], level: @escaping @Sendable (Float, Double) -> Void, heard: @escaping @Sendable (String) -> Void) -> Bool {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        rate = format.sampleRate
        if !words.isEmpty, let recognizer = Listener.recognizer, recognizer.isAvailable {
            let request = SFSpeechAudioBufferRecognitionRequest()
            // Her voice is never sent anywhere.
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            request.contextualStrings = words
            request.taskHint = words.count > 1 ? .dictation : .confirmation
            self.request = request
            task = recognizer.recognitionTask(with: request) { result, _ in
                guard let result else { return }
                // The other guesses matter for single short words.
                let guesses = words.count > 1 ? [result.bestTranscription] : Array(result.transcriptions.prefix(6))
                heard(guesses.map(\.formattedString).joined(separator: " "))
            }
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData?[0] else { return }
            let slice = UnsafeBufferPointer(start: data, count: Int(buffer.frameLength))
            guard !slice.isEmpty else { return }
            let power = slice.reduce(Float(0)) { $0 + $1 * $1 } / Float(slice.count)
            self.lock.withLock {
                self.request?.append(buffer)
                if self.samples.count < Int(self.rate * 12) { self.samples.append(contentsOf: slice) }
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
        lock.withLock {
            request?.endAudio()
            request = nil
        }
        task?.cancel()
        task = nil
    }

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
    var isOn = false

    nonisolated static let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    nonisolated static let recording = FileManager.default.temporaryDirectory.appending(path: "her-turn.caf")

    private var gate = VoiceGate()
    private var heard: [String] = []
    private var microphone: Microphone?
    private var turn = 0

    /// Whether this device can recognize words without sending sound away.
    static var canRecognizeWords: Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized && recognizer?.supportsOnDeviceRecognition == true
    }

    static var isAllowed: Bool { AVAudioApplication.shared.recordPermission == .granted }

    static func askPermission() async -> Bool {
        #if DEBUG
        // The UI tests can't answer the system's questions.
        if ProcessInfo.processInfo.arguments.contains("-fresh") { return false }
        #endif
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        await requestSpeech()
        return true
    }

    private nonisolated static func requestSpeech() async {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { _ in continuation.resume() }
        }
    }

    /// One sound or word. Finishes soon after she stops speaking.
    func hear(_ word: String?, for seconds: Double) async -> Result {
        var result = Result()
        await listen(for: word.map { [$0] } ?? [], seconds: seconds) { [self] in
            if let word { result.match = ReadingMatcher.best(in: heard, for: word) }
            result.spoke = gate.hasSpoken
            if result.match == .exact { return true }
            // Give the recognizer a moment to make up its mind.
            return gate.hasSpoken && gate.quietFor > (word == nil ? 0.7 : 1.5)
        } finally: { microphone in
            if result.spoke { result.recording = microphone.saveVoice() }
        }
        return result
    }

    /// A line of a story. `progress` is called as words are recognized.
    func follow(_ line: [String], for seconds: Double, progress: @escaping (Set<Int>) -> Bool) async {
        await listen(for: line, seconds: seconds) { [self] in
            progress(ReadingMatcher.progress(of: line, in: heard))
        } finally: { _ in }
    }

    private func listen(for words: [String], seconds: Double, until isDone: () -> Bool, finally: (Microphone) -> Void) async {
        guard isOn else { return }
        turn += 1
        let mine = turn
        gate = VoiceGate()
        heard = []
        #if DEBUG
        if Self.pretends {
            isListening = true
            try? await Task.sleep(for: .seconds(2.5))
            isListening = false
            guard !Task.isCancelled else { return }
            heard = words
            for _ in 0..<40 { gate.add(0.001, seconds: 0.02) }
            for _ in 0..<20 { gate.add(0.2, seconds: 0.02) }
            for _ in 0..<100 { gate.add(0.001, seconds: 0.02) }
            _ = isDone()
            return
        }
        #endif
        guard Self.isAllowed else { return }
        let microphone = Microphone()
        let hints = Self.canRecognizeWords ? words : []
        let onLevel: @Sendable (Float, Double) -> Void = { [weak self] level, seconds in
            Task { @MainActor in
                guard let self, self.turn == mine else { return }
                self.gate.add(level, seconds: seconds)
                self.level = min(1, Double(level) * 9)
            }
        }
        let onHeard: @Sendable (String) -> Void = { [weak self] text in
            Task { @MainActor in
                guard let self, self.turn == mine else { return }
                self.heard = ReadingMatcher.words(in: text)
            }
        }
        // Set before the microphone starts, so the voice doesn't begin meanwhile.
        Voice.microphoneIsOpen = true
        let started = await AudioWork.run {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
            try? session.setActive(true)
            return microphone.start(words: hints, level: onLevel, heard: onHeard)
        }
        if started, !Task.isCancelled, turn == mine {
            self.microphone = microphone
            isListening = true
            let start = Date()
            while !Task.isCancelled, turn == mine, Date().timeIntervalSince(start) < seconds, !isDone() {
                try? await Task.sleep(for: .milliseconds(60))
            }
        }
        await AudioWork.run { microphone.stop() }
        if !Task.isCancelled, turn == mine { finally(microphone) }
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
    #endif
}
