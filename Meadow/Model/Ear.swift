import AVFoundation
import CoreML

/// The speech model. It was made for children's voices, writes down the sounds
/// it hears, and runs on the device. See `docs/speech-model.md`.
actor Ear {
    static let shared = Ear()
    static let rate = 16_000.0
    static let samplesPerFrame = 320
    /// Shorter sound is filled up to the next of these lengths: 2, 4 or 8 seconds.
    static let lengths = [32_000, 64_000, 128_000]

    private var parts: [MLModel] = []
    private var failed = false

    /// Takes a moment the first time, so it is done before it is needed.
    @discardableResult
    func load() -> Bool {
        guard parts.isEmpty, !failed else { return !failed }
        let configuration = MLModelConfiguration()
        #if targetEnvironment(simulator)
        configuration.computeUnits = .cpuOnly
        #else
        configuration.computeUnits = .cpuAndGPU
        #endif
        parts = ["EarA", "EarB", "EarC", "EarD"].compactMap { name in
            Bundle.main.url(forResource: name, withExtension: "mlmodelc").flatMap { try? MLModel(contentsOf: $0, configuration: configuration) }
        }
        failed = parts.count != 4
        if failed { parts = [] }
        return !failed
    }

    /// Gives the memory back. It loads again when it is next needed.
    func unload() { parts = [] }

    /// Listens to the last 8 seconds of `samples`.
    func listen(to samples: [Float], at rate: Double) -> PhoneFrames? {
        let samples = Self.resample(samples, from: rate).suffix(Self.lengths.last!)
        guard samples.count > 1600, load(), let length = Self.lengths.first(where: { $0 >= samples.count }),
              let input = try? MLMultiArray(shape: [1, NSNumber(value: length)], dataType: .float32) else { return nil }
        let mean = samples.reduce(0, +) / Float(samples.count)
        let power = samples.reduce(Float(0)) { $0 + ($1 - mean) * ($1 - mean) } / Float(samples.count)
        guard power > 0 else { return nil }
        let scale = 1 / power.squareRoot()
        // The filling goes in front. With a long silence after a word, the
        // model tends to forget the word's last sound.
        let filling = length - samples.count
        input.withUnsafeMutableBufferPointer(ofType: Float.self) { buffer, _ in
            // Not quite silent, because the model was never given pure zeros.
            for i in 0..<length { buffer[i] = Float.random(in: -0.0015...0.0015) }
            for (i, sample) in samples.enumerated() { buffer[filling + i] = (sample - mean) * scale }
        }
        var value = MLFeatureValue(multiArray: input)
        for part in parts {
            guard let features = try? MLDictionaryFeatureProvider(dictionary: ["x": value]),
                  let next = try? part.prediction(from: features).featureValue(for: "y") else { return nil }
            value = next
        }
        guard let output = value.multiArrayValue else { return nil }
        let all = MLShapedArray<Float>(output).scalars
        guard all.allSatisfy({ $0.isFinite }) else { return nil }
        // The model often puts the first sound of a word at the very start and
        // the last one at the very end, so the frames of the filling count too.
        return PhoneFrames(logits: all, before: filling / Self.samplesPerFrame)
    }

    /// Converts to the rate the model expects.
    static func resample(_ samples: [Float], from rate: Double) -> [Float] {
        guard rate != Self.rate, !samples.isEmpty else { return samples }
        guard let from = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let to = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 1),
              let converter = AVAudioConverter(from: from, to: to),
              let input = AVAudioPCMBuffer(pcmFormat: from, frameCapacity: AVAudioFrameCount(samples.count)),
              let output = AVAudioPCMBuffer(pcmFormat: to, frameCapacity: AVAudioFrameCount(Double(samples.count) * Self.rate / rate) + 1024),
              let source = input.floatChannelData?[0], let result = output.floatChannelData?[0] else { return [] }
        input.frameLength = AVAudioFrameCount(samples.count)
        for (i, sample) in samples.enumerated() { source[i] = sample }
        var isGiven = false
        converter.convert(to: output, error: nil) { _, status in
            status.pointee = isGiven ? .endOfStream : .haveData
            defer { isGiven = true }
            return isGiven ? nil : input
        }
        return Array(UnsafeBufferPointer(start: result, count: Int(output.frameLength)))
    }
}
