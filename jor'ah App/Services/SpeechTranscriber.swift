import AVFoundation
import Foundation
import Observation
import Speech

/// يسجّل كلام المريض (أو ملاحظة القريب) ويحوّله إلى نص عربي على الجهاز، مع سمات صوتية بسيطة للنبرة.
///
/// التسجيل يُحفظ كملف m4a صغير (يُرسل للعائلة كما هو) ثم يُمرَّر إلى محرك التعرف على الكلام؛ يُفضَّل التعرف
/// على الجهاز إن كان متاحاً للغة العربية، ويُستخدم الخادم كبديل عند الحاجة.
@Observable
final class SpeechTranscriber: NSObject, AVAudioRecorderDelegate {
    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
        case done
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var elapsed: TimeInterval = 0
    private(set) var transcript = ""
    private(set) var audioData: Data?
    private(set) var features = CareAgent.AudioFeatures()

    let maxDuration: TimeInterval

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var powerSamples: [Float] = []
    @ObservationIgnored private var peak: Float = -160
    @ObservationIgnored private var task: SFSpeechRecognitionTask?

    init(maxDuration: TimeInterval = 20) {
        self.maxDuration = maxDuration
        fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("speech-\(UUID().uuidString).m4a")
        super.init()
    }

    var isRecording: Bool { phase == .recording }

    /// هل التعرف على الكلام العربي متاح على هذا الجهاز؟
    static var isAvailable: Bool {
        SFSpeechRecognizer(locale: Locale(identifier: "ar-SA"))?.isAvailable ?? false
    }

    func start() {
        reset()
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                guard let self else { return }
                guard granted else {
                    DispatchQueue.main.async { self.phase = .failed("لم يُسمح باستخدام الميكروفون. فعّله من الإعدادات.") }
                    return
                }
                guard status == .authorized else {
                    DispatchQueue.main.async { self.phase = .failed("لم يُسمح بالتعرف على الكلام. فعّله من الإعدادات ← جرعة.") }
                    return
                }
                Task { await self.beginRecording() }
            }
        }
    }

    @MainActor
    private func beginRecording() async {
        guard await Self.activateSession() else {
            phase = .failed("تعذّر بدء التسجيل.")
            return
        }
        guard let newRecorder = try? AVAudioRecorder(url: fileURL, settings: VoiceClipRecorder.recordingSettings) else {
            phase = .failed("تعذّر بدء التسجيل.")
            return
        }
        newRecorder.delegate = self
        newRecorder.isMeteringEnabled = true
        guard newRecorder.record(forDuration: maxDuration) else {
            phase = .failed("تعذّر بدء التسجيل.")
            return
        }
        recorder = newRecorder
        phase = .recording
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self, let recorder = self.recorder else { return }
            recorder.updateMeters()
            self.elapsed = recorder.currentTime
            let average = recorder.averagePower(forChannel: 0)
            if average > -50 { self.powerSamples.append(average) }
            self.peak = max(self.peak, recorder.peakPower(forChannel: 0))
        }
    }

    /// تفعيل جلسة الصوت يُحجب الخيط الذي يستدعيه، لذا يُنفَّذ خارج الخيط الرئيسي (تحذير
    /// SessionCore عند تفعيلها من الخيط الرئيسي). إنشاء المسجّل وبدء التسجيل يبقيان على
    /// الخيط الرئيسي لأن مندوب AVAudioRecorder يحتاج حلقة تشغيل نشطة لتلقي نداءاته
    /// (كإيقاف التسجيل تلقائياً عند بلوغ الحد الأقصى للمدة).
    @concurrent
    private nonisolated static func activateSession() async -> Bool {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .duckOthers])
        if #available(iOS 27, *) {
            return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                session.activate(options: []) { activated, _ in continuation.resume(returning: activated) }
            }
        } else {
            return (try? session.setActive(true)) != nil
        }
    }

    /// إلغاء تفعيل الجلسة يُحجب الخيط أيضاً، فيُنفَّذ خارج الخيط الرئيسي كما في activateSession().
    @concurrent
    private nonisolated static func deactivateSession() async {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func stop() {
        recorder?.stop()
    }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        timer?.invalidate()
        timer = nil
        let duration = recorder.currentTime > 0 ? recorder.currentTime : elapsed
        self.recorder = nil
        Task { await Self.deactivateSession() }
        guard flag, let data = try? Data(contentsOf: fileURL), duration >= 0.6 else {
            phase = .failed("التسجيل قصير جداً. تحدث لثوانٍ ثم اضغط للإيقاف.")
            return
        }
        audioData = data
        let average = powerSamples.isEmpty ? -40 : powerSamples.reduce(0, +) / Float(powerSamples.count)
        features = CareAgent.AudioFeatures(duration: elapsed, averagePower: average, peakPower: peak)
        transcribe()
    }

    private func transcribe() {
        phase = .transcribing
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-SA")), recognizer.isAvailable else {
            phase = .failed("التعرف على الكلام العربي غير متاح على هذا الجهاز.")
            return
        }
        let request = SFSpeechURLRecognitionRequest(url: fileURL)
        request.shouldReportPartialResults = false
        request.taskHint = .dictation
        // يبقى صوت المريض على الجهاز متى دعم الجهاز ذلك؛ لا يُرسل إلى خوادم Apple إلا على الأجهزة التي لا تدعم المعالجة المحلية.
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result, result.isFinal {
                    self.transcript = result.bestTranscription.formattedString
                    self.phase = self.transcript.isEmpty ? .failed("لم أفهم الكلام، حاول مرة أخرى بصوت أوضح.") : .done
                } else if let error {
                    // بلا كلام مفهوم يعيد المحرك خطأً؛ نعرض رسالة لطيفة بدل رمز الخطأ.
                    self.phase = .failed(self.transcript.isEmpty ? "لم أفهم الكلام، حاول مرة أخرى بصوت أوضح." : error.localizedDescription)
                }
            }
        }
    }

    func reset() {
        task?.cancel()
        task = nil
        recorder?.stop()
        recorder = nil
        Task { await Self.deactivateSession() }
        timer?.invalidate()
        timer = nil
        phase = .idle
        elapsed = 0
        transcript = ""
        audioData = nil
        powerSamples = []
        peak = -160
        features = CareAgent.AudioFeatures()
        try? FileManager.default.removeItem(at: fileURL)
    }
}
