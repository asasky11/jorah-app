import AVFoundation
import Foundation
import Observation
import UserNotifications

/// مسجّل مقاطع صوتية قصيرة (رسالة طمأنة أو تذكير بصوت القريب) بحد أقصى للمدة، يعيد البيانات جاهزة للإرسال.
@Observable
final class VoiceClipRecorder: NSObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    private(set) var isRecording = false
    private(set) var isPlaying = false
    private(set) var elapsed: TimeInterval = 0
    /// آخر تسجيل مكتمل.
    private(set) var clipData: Data?
    private(set) var errorMessage: String?

    let maxDuration: TimeInterval

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let fileURL: URL

    init(maxDuration: TimeInterval = 12) {
        self.maxDuration = maxDuration
        fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("voiceClip-\(UUID().uuidString).m4a")
        super.init()
    }

    /// إعدادات AAC أحادي بمعدل منخفض: ١٢ ثانية ≈ ٦٠ كيلوبايت، تناسب التضمين في مستند Firestore.
    static let recordingSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 22050,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 32000,
        AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
    ]

    func start() {
        errorMessage = nil
        let session = AVAudioSession.sharedInstance()
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                DispatchQueue.main.async { self.errorMessage = "لم يُسمح باستخدام الميكروفون. فعّله من الإعدادات." }
                return
            }
            // تهيئة جلسة الصوت تُحجب على خيط الصوت كي لا تُجمَّد الواجهة.
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try? session.setActive(true)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.recorder = try? AVAudioRecorder(url: self.fileURL, settings: Self.recordingSettings)
                    self.recorder?.delegate = self
                    self.recorder?.record(forDuration: self.maxDuration)
                    self.isRecording = self.recorder?.isRecording ?? false
                    self.elapsed = 0
                    self.clipData = nil
                    self.timer?.invalidate()
                    self.timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                        guard let self else { return }
                        self.elapsed = self.recorder?.currentTime ?? 0
                    }
                }
            }
        }
    }

    func stop() {
        recorder?.stop()
    }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        timer?.invalidate()
        timer = nil
        isRecording = false
        self.recorder = nil
        clipData = flag ? (try? Data(contentsOf: fileURL)) : nil

        if let clipData, clipData.count > CareFeedEvent.maxMediaBytes {
            self.clipData = nil
            errorMessage = "التسجيل كبير جداً، حاول تسجيل مقطع أقصر."
        }
    }

    func play() {
        guard let clipData else { return }
        isPlaying = true
        Task { await beginPlaying(data: clipData) }
    }

    @MainActor
    private func beginPlaying(data: Data) async {
        guard let newPlayer = await Self.startPlaybackSession(data: data) else {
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
    private nonisolated static func startPlaybackSession(data: Data) async -> AVAudioPlayer? {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in continuation.resume() }
            }
        } else {
            try? session.setActive(true)
        }
        return try? AVAudioPlayer(data: data)
    }

    func stopPlaying() {
        player?.stop()
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
    }

    func discard() {
        stopPlaying()
        clipData = nil
        elapsed = 0
        try? FileManager.default.removeItem(at: fileURL)
    }
}

/// مشغّل بسيط لبيانات صوتية (رسائل الطمأنة الواردة) بصوت مرتفع مناسب لكبار السن.
@Observable
final class VoiceClipPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying = false
    private(set) var playingID: String?

    @ObservationIgnored private var player: AVAudioPlayer?

    func play(_ data: Data, id: String) {
        stop()
        playingID = id
        isPlaying = true
        Task { await beginPlaying(data: data, id: id) }
    }

    @MainActor
    private func beginPlaying(data: Data, id: String) async {
        guard let newPlayer = await Self.startPlaybackSession(data: data) else {
            if playingID == id { isPlaying = false; playingID = nil }
            return
        }
        guard playingID == id else { return }
        newPlayer.volume = 1
        newPlayer.delegate = self
        player = newPlayer
        isPlaying = newPlayer.play()
        if !isPlaying { playingID = nil }
    }

    /// تفعيل جلسة الصوت وإنشاء المشغّل يحجبان الخيط الذي يستدعيهما، لذا تُنفَّذ هذه العملية
    /// خارج الخيط الرئيسي (تحذير SessionCore عند استدعائها من الخيط الرئيسي أثناء تفعيل الجلسة).
    @concurrent
    private nonisolated static func startPlaybackSession(data: Data) async -> AVAudioPlayer? {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in continuation.resume() }
            }
        } else {
            try? session.setActive(true)
        }
        return try? AVAudioPlayer(data: data)
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        playingID = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
        playingID = nil
    }
}

/// أصول «المنبه العاطفي» لدواء واحد: تسجيل بصوت القريب، صورة حبة الدواء الحقيقية، وصورة وجه القريب.
struct FamiliarVoiceAsset: Equatable {
    var caregiverName: String?
    var hasVoice: Bool
    var hasPillPhoto: Bool
    var hasFacePhoto: Bool
    /// اسم ملف الصوت في Library/Sounds للإشعار، إن أمكن تحويله.
    var notificationSoundName: String?
    /// صورة الإشعار (وجه القريب أو الحبة) لإرفاقها بإشعار الجرعة.
    var notificationImageData: Data?

    var isEmpty: Bool { !hasVoice && !hasPillPhoto && !hasFacePhoto }
}


/// يحفظ المنبه العاطفي لكل دواء محلياً على هاتف المريض: الصوت المسجّل بصوت القريب (من هذا الهاتف أو
/// وصل عن بُعد عبر سجل العائلة)، وصورة الحبة، ووجه القريب. ويصدّر الصوت إلى Library/Sounds حتى يُشغَّل
/// في إشعار الجرعة نفسه بدل الرنة التقليدية.
@Observable
final class FamiliarVoiceStore: NSObject, AVAudioPlayerDelegate {
    /// نسخة تتغير مع كل تعديل ليُعاد حساب الواجهات والإشعارات.
    private(set) var version = 0
    private(set) var isPlaying = false
    private(set) var isRecording = false

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let soundsDirectory: URL

    /// المفتاح العام المستخدم عندما لا يوجد تسجيل خاص بالدواء.
    nonisolated static let generalKey = "general"

    override init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FamiliarVoice", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        directory = base
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        soundsDirectory = library
        super.init()
    }

    // MARK: - المفاتيح والمسارات

    nonisolated static func key(for medicationName: String) -> String {
        let normalized = DrugCatalog.normalizedKey(medicationName)
        let safe = normalized.unicodeScalars.map { scalar -> String in
            if CharacterSet.alphanumerics.contains(scalar) { return String(scalar) }
            return String(format: "%04x", scalar.value)
        }.joined()
        return safe.isEmpty ? generalKey : String(safe.prefix(60))
    }

    private func audioURL(_ key: String) -> URL { directory.appendingPathComponent("\(key).m4a") }
    private func pillURL(_ key: String) -> URL { directory.appendingPathComponent("\(key)-pill.jpg") }
    private func faceURL(_ key: String) -> URL { directory.appendingPathComponent("\(key)-face.jpg") }
    private func metaURL(_ key: String) -> URL { directory.appendingPathComponent("\(key).json") }
    private func soundURL(_ key: String) -> URL { soundsDirectory.appendingPathComponent("familiar-\(key).caf") }

    private struct Meta: Codable { var caregiverName: String? }

    /// المفتاح الفعّال لدواء: الخاص به إن وُجد تسجيل، وإلا العام.
    private func effectiveKey(for medicationName: String) -> String {
        let key = Self.key(for: medicationName)
        if FileManager.default.fileExists(atPath: audioURL(key).path) || FileManager.default.fileExists(atPath: pillURL(key).path) {
            return key
        }
        return Self.generalKey
    }

    // MARK: - القراءة

    func asset(for medicationName: String) -> FamiliarVoiceAsset {
        _ = version
        let own = Self.key(for: medicationName)
        let key = effectiveKey(for: medicationName)
        let meta = (try? Data(contentsOf: metaURL(key))).flatMap { try? JSONDecoder().decode(Meta.self, from: $0) }
        let hasVoice = FileManager.default.fileExists(atPath: audioURL(key).path)
        // صورة الحبة خاصة بالدواء دائماً؛ لا تؤخذ من المفتاح العام.
        let hasPill = FileManager.default.fileExists(atPath: pillURL(own).path)
        let hasFace = FileManager.default.fileExists(atPath: faceURL(key).path) || FileManager.default.fileExists(atPath: faceURL(Self.generalKey).path)
        return FamiliarVoiceAsset(
            caregiverName: meta?.caregiverName,
            hasVoice: hasVoice,
            hasPillPhoto: hasPill,
            hasFacePhoto: hasFace,
            notificationSoundName: hasVoice ? exportNotificationSound(for: key) : nil,
            notificationImageData: facePhotoData(for: medicationName) ?? pillPhotoData(for: medicationName)
        )
    }

    /// أصول كل الأدوية دفعة واحدة لخطة الإشعارات.
    func assets(for medicationNames: [String]) -> [String: FamiliarVoiceAsset] {
        var result: [String: FamiliarVoiceAsset] = [:]
        for name in medicationNames {
            let asset = asset(for: name)
            if !asset.isEmpty { result[name] = asset }
        }
        return result
    }


    func pillPhotoData(for medicationName: String) -> Data? {
        _ = version
        return try? Data(contentsOf: pillURL(Self.key(for: medicationName)))
    }

    func facePhotoData(for medicationName: String) -> Data? {
        _ = version
        let key = effectiveKey(for: medicationName)
        return (try? Data(contentsOf: faceURL(key))) ?? (try? Data(contentsOf: faceURL(Self.generalKey)))
    }

    /// صورة مؤقتة لإرفاقها بإشعار الجرعة (الإشعار ينقل الملف، فتُنسخ كل مرة).
    func notificationImageURL(for medicationName: String) -> URL? {
        guard let data = facePhotoData(for: medicationName) ?? pillPhotoData(for: medicationName) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("familiar-\(UUID().uuidString).jpg")
        try? data.write(to: url)
        return url
    }

    // MARK: - الكتابة

    func saveVoice(_ data: Data, for medicationName: String?, caregiverName: String?) {
        let key = medicationName.map { Self.key(for: $0) } ?? Self.generalKey
        try? data.write(to: audioURL(key), options: .atomic)
        if let caregiverName, let meta = try? JSONEncoder().encode(Meta(caregiverName: caregiverName)) {
            try? meta.write(to: metaURL(key), options: .atomic)
        }
        try? FileManager.default.removeItem(at: soundURL(key))
        version += 1
    }

    func savePillPhoto(_ data: Data, for medicationName: String) {
        try? data.write(to: pillURL(Self.key(for: medicationName)), options: .atomic)
        version += 1
    }

    func saveFacePhoto(_ data: Data, for medicationName: String?) {
        let key = medicationName.map { Self.key(for: $0) } ?? Self.generalKey
        try? data.write(to: faceURL(key), options: .atomic)
        version += 1
    }

    func deleteVoice(for medicationName: String?) {
        let key = medicationName.map { Self.key(for: $0) } ?? Self.generalKey
        try? FileManager.default.removeItem(at: audioURL(key))
        try? FileManager.default.removeItem(at: soundURL(key))
        version += 1
    }

    func deletePillPhoto(for medicationName: String) {
        try? FileManager.default.removeItem(at: pillURL(Self.key(for: medicationName)))
        version += 1
    }

    // MARK: - التسجيل من هاتف المريض

    func startRecording(for medicationName: String?) {
        let key = medicationName.map { Self.key(for: $0) } ?? Self.generalKey
        let session = AVAudioSession.sharedInstance()
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            guard let self, granted else { return }
            // تهيئة جلسة الصوت تُحجب على خيط الصوت كي لا تُجمَّد الواجهة.
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try? session.setActive(true)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.recorder = try? AVAudioRecorder(url: self.audioURL(key), settings: VoiceClipRecorder.recordingSettings)
                    self.recorder?.record(forDuration: 20)
                    self.isRecording = self.recorder?.isRecording ?? false
                }
            }
        }
    }

    func stopRecording(for medicationName: String?, caregiverName: String?) {
        recorder?.stop()
        recorder = nil
        isRecording = false
        let key = medicationName.map { Self.key(for: $0) } ?? Self.generalKey
        if let caregiverName, let meta = try? JSONEncoder().encode(Meta(caregiverName: caregiverName)) {
            try? meta.write(to: metaURL(key), options: .atomic)
        }
        try? FileManager.default.removeItem(at: soundURL(key))
        version += 1
    }

    // MARK: - التشغيل

    /// يشغّل تسجيل القريب للدواء (أو التسجيل العام)؛ يعيد `false` إن لم يوجد.
    @discardableResult
    func play(for medicationName: String) -> Bool {
        let key = effectiveKey(for: medicationName)
        let url = audioURL(key)
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        stop()
        isPlaying = true
        Task { await beginPlaying(url: url) }
        return true
    }

    @MainActor
    private func beginPlaying(url: URL) async {
        guard let newPlayer = await Self.startPlaybackSession(url: url) else {
            isPlaying = false
            return
        }
        newPlayer.volume = 1
        newPlayer.delegate = self
        player = newPlayer
        isPlaying = newPlayer.play()
    }

    /// تفعيل جلسة الصوت وإنشاء المشغّل يحجبان الخيط الذي يستدعيهما، لذا تُنفَّذ هذه العملية
    /// خارج الخيط الرئيسي (تحذير SessionCore عند استدعائها من الخيط الرئيسي أثناء تفعيل الجلسة).
    @concurrent
    private nonisolated static func startPlaybackSession(url: URL) async -> AVAudioPlayer? {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in continuation.resume() }
            }
        } else {
            try? session.setActive(true)
        }
        return try? AVAudioPlayer(contentsOf: url)
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
    }

    // MARK: - صوت الإشعار

    /// يحوّل التسجيل إلى CAF بترميز PCM (الصيغة التي يقبلها النظام لأصوات الإشعارات، بحد ٣٠ ثانية)
    /// في Library/Sounds، ويعيد اسم الملف؛ لا يعيد التحويل إن كان الملف موجوداً.
    private func exportNotificationSound(for key: String) -> String? {
        let destination = soundURL(key)
        if FileManager.default.fileExists(atPath: destination.path) { return destination.lastPathComponent }
        guard let source = try? AVAudioFile(forReading: audioURL(key)) else { return nil }
        let format = source.processingFormat
        let frames = AVAudioFrameCount(min(source.length, Int64(format.sampleRate * 29)))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        do {
            try source.read(into: buffer, frameCount: frames)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatLinearPCM),
                AVSampleRateKey: format.sampleRate,
                AVNumberOfChannelsKey: Int(format.channelCount),
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false
            ]
            let output = try AVAudioFile(forWriting: destination, settings: settings, commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            try output.write(from: buffer)
            return destination.lastPathComponent
        } catch {
            try? FileManager.default.removeItem(at: destination)
            return nil
        }
    }
}
