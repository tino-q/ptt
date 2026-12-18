import AVFoundation
import Testing
@testable import PTT

struct RecognizerTests {
    private func samples(_ name: String) throws -> [Float] {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "wav"))
        let file = try AVAudioFile(forReading: url)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let data = try #require(buffer.floatChannelData?[0])
        return Array(UnsafeBufferPointer(start: data, count: Int(buffer.frameLength)))
    }

    @Test func switchesModelsAndKeepsTheSpokenLanguage() async throws {
        let recognizer = Recognizer()
        let en = try samples("english")
        let es = try samples("spanish")
        let nanoEnglish = try await recognizer.text(for: en, model: .nano, language: .auto)
        let nanoSpanish = try await recognizer.text(for: es, model: .nano, language: .auto)
        let fullSpanish = try await recognizer.text(for: es, model: .full, language: .auto)
        let fullEnglish = try await recognizer.text(for: en, model: .full, language: .auto)
        #expect(nanoEnglish.localizedCaseInsensitiveContains("students to become more analytical"))
        #expect(nanoSpanish.localizedCaseInsensitiveContains("viaje a la capital del estado"))
        #expect(fullSpanish.localizedCaseInsensitiveContains("viaje a la capital del estado"))
        #expect(fullEnglish.localizedCaseInsensitiveContains("students to become more analytical"))
    }

    @Test func silenceDoesNotProduceText() async throws {
        let text = try await Recognizer().text(for: [Float](repeating: 0, count: 16_000), model: .nano, language: .auto)
        #expect(text.isEmpty)
    }
}
