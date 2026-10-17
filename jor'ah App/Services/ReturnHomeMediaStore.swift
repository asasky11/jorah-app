import Foundation
import Observation
import AVFoundation

/// يسجّل ويشغّل رسالة طمأنة بصوت القريب، ويحفظ صورة المنزل؛ كلاهما محلياً فقط على جهاز المريض.
@Observable
final class ReturnHomeMediaStore: NSObject {
    private(set) var hasRecording = false
    private(set) var homePhotoData: Data?
    private(set) var isRecording = false
    private(set) var isPlaying = false

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private let audioURL: URL
    @ObservationIgnored private let photoURL: URL

    override init() {
        let dir = Self.directory()
        audioURL = dir.appendingPathComponent("returnHomeMessage.m4a")
        photoURL = dir.appendingPathComponent("homePhoto.jpg")
        super.init()
        hasRecording = FileManager.default.fileExists(atPath: audioURL.path)
        homePhotoData = try? Data(contentsOf: photoURL)
    }

    private static func directory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ReturnHome", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    // MARK: - التسجيل

    func startRecording() {
        Task { await beginRecording() }
    }

    @MainActor
    private func beginRecording() async {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]
        recorder = await Self.startRecordingSession(url: audioURL, settings: settings)
        isRecording = recorder != nil
    }

    /// تفعيل جلسة الصوت وبدء التسجيل يحجبان الخيط الذي يستدعيهما، لذا تُنفَّذ هذه العملية
    /// خارج الخيط الرئيسي (تحذير SessionCore عند استدعائها من الخيط الرئيسي أثناء تفعيل الجلسة).
    @concurrent
    private nonisolated static func startRecordingSession(url: URL, settings: [String: Any]) async -> AVAudioRecorder? {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default)
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in continuation.resume() }
            }
        } else {
            try? session.setActive(true)
        }
        guard let recorder = try? AVAudioRecorder(url: url, settings: settings) else { return nil }
        recorder.record()
        return recorder
    }

    func stopRecording() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        hasRecording = FileManager.default.fileExists(atPath: audioURL.path)
    }

    func deleteRecording() {
        try? FileManager.default.removeItem(at: audioURL)
        hasRecording = false
    }

    // MARK: - التشغيل

    func play() {
        guard hasRecording else { return }
        Task { await beginPlaying() }
    }

    @MainActor
    private func beginPlaying() async {
        guard let newPlayer = await Self.startPlaybackSession(url: audioURL) else {
            isPlaying = false
            return
        }
        newPlayer.delegate = self
        player = newPlayer
        isPlaying = newPlayer.play()
    }

    /// تفعيل جلسة الصوت وإنشاء المشغّل يحجبان الخيط الذي يستدعيهما، لذا تُنفَّذ هذه العملية
    /// خارج الخيط الرئيسي (تحذير SessionCore عند استدعائها من الخيط الرئيسي أثناء تفعيل الجلسة).
    @concurrent
    private nonisolated static func startPlaybackSession(url: URL) async -> AVAudioPlayer? {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in continuation.resume() }
            }
        } else {
            try? session.setActive(true)
        }
        return try? AVAudioPlayer(contentsOf: url)
    }

    func stopPlaying() {
        player?.stop()
        isPlaying = false
    }

    // MARK: - صورة المنزل

    func saveHomePhoto(_ data: Data) {
        try? data.write(to: photoURL)
        homePhotoData = data
    }

    func deleteHomePhoto() {
        try? FileManager.default.removeItem(at: photoURL)
        homePhotoData = nil
    }
}

extension ReturnHomeMediaStore: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
    }
}
