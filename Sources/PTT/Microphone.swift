@preconcurrency import AVFoundation
import CoreMedia

struct PTTError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

// One instance per key hold. The session queue orders start and stop. Only the audio queue owns the samples.
final class Microphone: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "ptt.microphone", qos: .userInitiated)
    private let audioQueue = DispatchQueue(label: "ptt.samples", qos: .userInitiated)
    private var startError: Error?
    private var audioError: Error?
    private var samples: [Float] = []

    func start() {
        sessionQueue.async {
            do {
                guard let device = AVCaptureDevice.default(for: .audio) else {
                    throw PTTError("No microphone is available. Check Sound settings.")
                }
                let input = try AVCaptureDeviceInput(device: device)
                let output = AVCaptureAudioDataOutput()
                guard self.session.canAddInput(input) else { throw PTTError("Cannot open the selected microphone.") }
                self.session.addInput(input)
                guard self.session.canAddOutput(output) else { throw PTTError("Cannot capture microphone audio.") }
                self.session.addOutput(output)
                output.audioSettings = [AVFormatIDKey: kAudioFormatLinearPCM, AVNumberOfChannelsKey: 1,
                                        AVSampleRateKey: 16_000, AVLinearPCMBitDepthKey: 32,
                                        AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false,
                                        AVLinearPCMIsNonInterleaved: false]
                output.setSampleBufferDelegate(self, queue: self.audioQueue)
                self.session.startRunning()
                guard self.session.isRunning else { throw PTTError("The microphone did not start.") }
            } catch {
                self.startError = error
            }
        }
    }

    func stop() async throws -> [Float] {
        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async {
                self.session.stopRunning()
                let startError = self.startError
                self.audioQueue.async {
                    if let error = startError ?? self.audioError {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: self.samples)
                    }
                    self.samples = []
                }
            }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        var list = AudioBufferList()
        var storage: CMBlockBuffer?
        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer, bufferListSizeNeededOut: nil, bufferListOut: &list,
            bufferListSize: MemoryLayout<AudioBufferList>.size, blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil, flags: 0, blockBufferOut: &storage)
        guard status == noErr, let data = list.mBuffers.mData else {
            audioError = PTTError("Cannot read the microphone audio (\(status)).")
            return
        }
        withExtendedLifetime(storage) {
            samples.append(contentsOf: UnsafeBufferPointer(start: data.assumingMemoryBound(to: Float.self),
                                                          count: Int(list.mBuffers.mDataByteSize) / MemoryLayout<Float>.size))
        }
    }
}
