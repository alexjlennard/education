import AVFoundation

/// Everything the app says. Letter sounds use a grown-up's recording when there
/// is one, and the device's own voice otherwise. Nothing on screen waits for it.
@MainActor
final class Voice: NSObject, ObservableObject {
    enum Part {
        case text(String)
        case sound(String)
        case pause(Double)
    }

    @Published private(set) var recordingSound: String?
    @Published private(set) var recordedSounds: Set<String> = []
    @Published var microphoneDenied = false

    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var recorder: AVAudioRecorder?
    private var queue: Task<Void, Never>?
    private var waiting: (id: ObjectIdentifier, continuation: CheckedContinuation<Void, Never>)?
    private lazy var speechVoice = Self.bestVoice()

    override init() {
        super.init()
        synthesizer.delegate = self
        usePlayback()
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
            for part in parts {
                guard let self, !Task.isCancelled else { return }
                switch part {
                case .text(let text): await self.speak(AVSpeechUtterance(string: text))
                case .sound(let grapheme): await self.playSound(grapheme)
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
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        resume()
    }

    private func speak(_ utterance: AVSpeechUtterance) async {
        utterance.voice = speechVoice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.8
        await withCheckedContinuation { continuation in
            waiting = (ObjectIdentifier(utterance), continuation)
            synthesizer.speak(utterance)
        }
    }

    private func playSound(_ text: String) async {
        guard let grapheme = Curriculum.shared.grapheme(text) else { return }
        if recordedSounds.contains(grapheme.sound),
           let player = try? AVAudioPlayer(contentsOf: Self.file(for: grapheme.sound)) {
            self.player = player
            player.delegate = self
            await withCheckedContinuation { continuation in
                waiting = (ObjectIdentifier(player), continuation)
                if !player.play() { resume() }
            }
        } else {
            let key = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
            let spoken = NSAttributedString(string: grapheme.text, attributes: [key: grapheme.ipa])
            await speak(AVSpeechUtterance(attributedString: spoken))
        }
    }

    private func resume(_ id: ObjectIdentifier? = nil) {
        guard let waiting, id == nil || id == waiting.id else { return }
        self.waiting = nil
        waiting.continuation.resume()
    }

    private static func bestVoice() -> AVSpeechSynthesisVoice? {
        let preferred = AVSpeechSynthesisVoice.currentLanguageCode()
        let language = preferred.hasPrefix("en") ? preferred : "en-US"
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == language && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .max { $0.quality.rawValue < $1.quality.rawValue }
            .flatMap { $0.quality == .default ? nil : $0 }
            ?? AVSpeechSynthesisVoice(language: language)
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
            usePlayback()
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
        usePlayback()
    }

    func deleteRecording(_ sound: String) {
        try? FileManager.default.removeItem(at: Self.file(for: sound))
        recordedSounds.remove(sound)
    }

    private func usePlayback() {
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
