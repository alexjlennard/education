import AVFoundation

/// The things the app says that aren't lesson words. Each has a recording.
enum Line: String, CaseIterable {
    case thisLetter = "This letter says."
    case theseLetters = "These letters say."
    case youSay = "Now you say it."
    case trace = "Trace the letter, and help the vine grow."
    case which = "Which one says."
    case thatSays = "That one says."
    case starts = "What sound does this start with?"
    case blend = "Slide your finger along. What's the word?"
    case match = "Read the word. Then find its picture."
    case build = "Let's build."
    case thisWord = "This word is."
    case byHeart = "We learn this one by heart."
    case readPage = "You read it. Then open the leaves."
    case thirsty = "Your plant is thirsty. Hold the watering can over it."
    case grew = "Look how much it grew!"
    case seed = "Choose a seed to plant."
    case resting = "The meadow is resting now. Come back tomorrow."
    case full = "Your meadow is full. Tap any plant to read its story again."
    case visitor = "Someone has come to live in your meadow."
    case welcome = "Welcome to your meadow. Tap the seed to begin."
    case welcomeRobin = "Welcome to your meadow. Tap the robin to play a listening game."
    case whichStarts = "Which one starts with."
    case startsWith = "starts with."
    case whichRhymes = "Which one rhymes with."
    case rhymes = "They rhyme. They sound the same at the end."
    case slowly = "I'll say a word very slowly."
    case whichOne = "Which one is it?"
    case drum = "Tap the drum for each part of the word."
    case listened = "The robin liked listening with you."
    case blossom = "Look, a new blossom on the tree."
    case askName = "Ask a grown-up to write your name on the sign."
    case nameSounds = "This sign is for your name. Listen to the sounds in it."
    case buildName = "Now put your name on the sign. Which letter comes first?"
    case yourName = "That's your name!"
    case catchFish = "Catch the fish that says."
    case waterLily = "Look, a water lily opened on your pond."
    case hunt = "Read the word. Then find it in the grass."
    case keep = "Choose one to keep in your meadow."
    case place = "Where should it live? Tap a spot."
}

/// Everything the app says, from recordings made ahead of time by
/// `tools/make_voice.py`. A grown-up can record the letter sounds over them.
/// Nothing on screen waits for the voice.
@MainActor
final class Voice: NSObject, ObservableObject {
    enum Part {
        case line(Line)
        case text(String)
        case sound(String)
        /// "as in tap"
        case example(String)
        case pause(Double)
        /// One beat of a longer word, like "but" in "butterfly".
        case beat(String)
        /// Runs when the voice gets this far, to point at what is being named.
        case then(@MainActor () -> Void)
        /// What she just said, played once and then deleted.
        case hers(URL)
    }

    @Published private(set) var recordingSound: String?
    @Published private(set) var recordedSounds: Set<String> = []
    @Published var microphoneDenied = false
    var softSounds = true

    /// While she is being listened to, the app waits for the microphone to close
    /// before it speaks, so the two never overlap.
    static var microphoneIsOpen = false

    static let recordings: [String: String] = loadResource("voice")

    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var effect: AVAudioPlayer?
    private var recorder: AVAudioRecorder?
    private var queue: Task<Void, Never>?
    private var waiting: (id: ObjectIdentifier, continuation: CheckedContinuation<Void, Never>)?

    override init() {
        super.init()
        synthesizer.delegate = self
        Self.usePlayback()
        recordedSounds = Set(Curriculum.shared.graphemes.map(\.sound).filter {
            FileManager.default.fileExists(atPath: Self.file(for: $0).path)
        })
    }

    // MARK: Speaking

    func say(_ parts: Part...) { say(parts) }

    func say(_ parts: [Part]) {
        stop()
        guard recordingSound == nil else { return }
        queue = Task { [weak self] in
            for _ in 0..<20 where Self.microphoneIsOpen { try? await Task.sleep(for: .milliseconds(30)) }
            for part in parts {
                guard let self, !Task.isCancelled else { return }
                switch part {
                case .line(let line): await self.speak(line.rawValue)
                case .text(let text): await self.speak(text)
                case .sound(let grapheme): await self.playSound(grapheme)
                case .example(let grapheme): await self.speak(Self.example(for: grapheme))
                case .beat(let beat): await self.speak("beat " + beat)
                case .then(let act): act()
                case .hers(let url):
                    await self.play(url)
                    try? FileManager.default.removeItem(at: url)
                case .pause(let seconds): try? await Task.sleep(for: .seconds(seconds))
                }
            }
        }
    }

    func stop() {
        queue?.cancel()
        queue = nil
        player?.stop()
        player = nil
        synthesizer.stopSpeaking(at: .immediate)
        resume()
    }

    static func example(for text: String) -> String {
        let atEnd = ["x", "ng", "ck", "ff", "ll", "ss", "zz"].contains(text)
        return (atEnd ? "like the end of " : "as in ") + (Curriculum.shared.grapheme(text)?.example ?? "")
    }

    static func recording(of text: String) -> URL? {
        guard let name = recordings[text] ?? recordings[text.lowercased()] else { return nil }
        return Bundle.main.url(forResource: name, withExtension: "m4a")
    }

    static func recording(ofSound sound: String) -> URL? {
        Bundle.main.url(forResource: "v-sound-\(sound)", withExtension: "m4a")
    }

    private func speak(_ text: String) async {
        if let url = Self.recording(of: text) {
            await play(url)
            return
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.8
        await withCheckedContinuation { continuation in
            waiting = (ObjectIdentifier(utterance), continuation)
            synthesizer.speak(utterance)
        }
    }

    private func playSound(_ text: String) async {
        let sound = Curriculum.shared.sound(of: text)
        if recordedSounds.contains(sound) {
            await play(Self.file(for: sound))
        } else if let url = Self.recording(ofSound: sound) {
            await play(url)
        }
    }

    private func play(_ url: URL) async {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        self.player = player
        player.delegate = self
        await withCheckedContinuation { continuation in
            waiting = (ObjectIdentifier(player), continuation)
            if !player.play() { resume() }
        }
    }

    private func resume(_ id: ObjectIdentifier? = nil) {
        guard let waiting, id == nil || id == waiting.id else { return }
        self.waiting = nil
        waiting.continuation.resume()
    }

    // MARK: Quiet effects

    enum Effect: String { case water, leaves, grow }

    func play(_ effect: Effect) {
        guard softSounds, let url = Bundle.main.url(forResource: "fx-\(effect.rawValue)", withExtension: "wav") else { return }
        self.effect = try? AVAudioPlayer(contentsOf: url)
        self.effect?.numberOfLoops = effect == .water ? -1 : 0
        self.effect?.play()
    }

    func stopEffect() {
        effect?.setVolume(0, fadeDuration: 0.3)
    }

    // MARK: Recording a grown-up's voice

    func toggleRecording(_ sound: String) {
        if recordingSound != nil {
            finishRecording()
            return
        }
        Task {
            guard await AVAudioApplication.requestRecordPermission() else {
                microphoneDenied = true
                return
            }
            startRecording(sound)
        }
    }

    private func startRecording(_ sound: String) {
        stop()
        let url = Self.file(for: sound)
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
        try? session.setActive(true)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
        ]
        recorder = try? AVAudioRecorder(url: url, settings: settings)
        guard recorder?.record(forDuration: 4) == true else {
            recorder = nil
            Self.usePlayback()
            return
        }
        recorder?.delegate = self
        recordingSound = sound
    }

    func finishRecording() {
        guard let sound = recordingSound else { return }
        recorder?.stop()
        recorder = nil
        recordingSound = nil
        recordedSounds.insert(sound)
        Self.usePlayback()
    }

    func deleteRecording(_ sound: String) {
        try? FileManager.default.removeItem(at: Self.file(for: sound))
        recordedSounds.remove(sound)
    }

    /// A grown-up's recordings, to save in a copy.
    func savedRecordings() -> [String: Data] {
        var result: [String: Data] = [:]
        for sound in recordedSounds { result[sound] = try? Data(contentsOf: Self.file(for: sound)) }
        return result
    }

    /// Replaces the recordings with the ones in a saved copy. Only real letter
    /// sounds are written, so a file can't put anything elsewhere.
    func restore(_ recordings: [String: Data]) {
        stop()
        finishRecording()
        recordedSounds.forEach(deleteRecording)
        for sound in Set(Curriculum.shared.graphemes.map(\.sound)) {
            guard let data = recordings[sound] else { continue }
            let url = Self.file(for: sound)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? data.write(to: url, options: .atomic)) != nil { recordedSounds.insert(sound) }
        }
    }

    static func usePlayback() {
        // .playback keeps the sounds audible when the mute switch is on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
    }

    private static func file(for sound: String) -> URL {
        URL.applicationSupportDirectory.appending(path: "Sounds/\(sound).m4a")
    }
}

extension Voice: AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate, AVAudioRecorderDelegate {
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.resume(id) }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.resume(id) }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.resume(id) }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in self.finishRecording() }
    }
}
