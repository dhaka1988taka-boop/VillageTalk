import Foundation
import AVFoundation

/// Records short voice clips (voice notes + walkie-talkie) and plays received ones.
final class Audio: NSObject, ObservableObject {
    @Published var recording = false
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent("clip.m4a")

    func setup() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
        try? s.setActive(true)
        if #available(iOS 17.0, *) { AVAudioApplication.requestRecordPermission { _ in } }
        else { s.requestRecordPermission { _ in } }
    }
    func start() {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16000,
                                       AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 24000]
        recorder = try? AVAudioRecorder(url: file, settings: settings)
        recorder?.record(forDuration: 30)
        recording = recorder != nil
    }
    func stop() -> Data? {
        recorder?.stop(); recording = false; defer { recorder = nil }
        guard let d = try? Data(contentsOf: file), d.count > 1500 else { return nil }
        return d
    }
    func play(_ d: Data) { player = try? AVAudioPlayer(data: d); player?.play() }
}
