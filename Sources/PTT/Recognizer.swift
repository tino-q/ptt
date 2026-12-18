import FluidAudio
import Foundation

enum SpeechModel: String, CaseIterable, Sendable {
    case nano, full

    var title: String {
        self == .nano ? "Transcribe 2 Nano" : "Transcribe 2 (2B)"
    }

    var directory: URL {
        URL.applicationSupportDirectory.appending(path: "PTT/Models").appending(path: self == .nano
            ? "cohere-transcribe-2.0-nano-coreml/q8" : "cohere-transcribe-2.0-coreml/f16")
    }
}

enum SpeechLanguage: String, CaseIterable, Sendable {
    case auto = "Auto", english = "English", spanish = "Spanish"

    var hint: CohereAsrConfig.Language? {
        switch self {
        case .auto: nil
        case .english: .english
        case .spanish: .spanish
        }
    }
}

actor Recognizer {
    private var loaded: CoherePipeline.LoadedModels?
    private let pipeline = CoherePipeline()

    func text(for samples: [Float], model: SpeechModel, language: SpeechLanguage) async throws -> String {
        guard !samples.isEmpty, !CoherePipeline.isEffectivelySilent(samples[...]) else { return "" }
        let checkpoint: CohereAsrConfig.Model = model == .nano ? .transcribe2Nano : .transcribe2
        let models: CoherePipeline.LoadedModels
        if let loaded, loaded.model == checkpoint {
            models = loaded
        } else {
            loaded = nil
            let dir = model.directory
            models = try await CoherePipeline.loadModels(
                encoderDir: dir, decoderDir: dir, vocabDir: dir, model: checkpoint, wordTimestamps: false)
            loaded = models
        }
        let result = try await pipeline.transcribeLong(audio: samples, models: models, language: language.hint,
                                                       skipSilentWindows: true)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
