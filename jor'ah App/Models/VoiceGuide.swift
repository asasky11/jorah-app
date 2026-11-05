import AVFoundation
import Observation

/// قراءة التذكيرات بصوت عربي مسموع، لمرضى الزهايمر وضعاف البصر.
///
/// يستخدم مزامنة الصوت المدمجة في النظام دون اتصال، ويشغّل الصوت حتى مع وضع الصامت
/// لأن التذكير بالدواء أهم من الإزعاج.
@Observable
final class VoiceGuide: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false

    /// درجة صوت النطق من ٠ إلى ١.
    var volume: Float = 1

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// ينطق النص بالعربية، أو يوقف النطق الجاري إن ضُغط الزر أثناء الكلام.
    func speak(_ text: String) {
        if isSpeaking || synthesizer.isSpeaking {
            stop()
            return
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "ar-SA") ?? AVSpeechSynthesisVoice(language: "ar")
        // أبطأ قليلاً من المعدل الافتراضي ليكون أوضح لكبار السن.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        utterance.volume = volume
        utterance.preUtteranceDelay = 0.1
        isSpeaking = true

        // تفعيل جلسة الصوت يحجب الخيط الذي يستدعيه، لذا يُنفَّذ خارج الخيط الرئيسي
        // ثم يبدأ النطق بعد اكتمال التفعيل.
        Task {
            await Self.activateSession()
            // قد يكون المستخدم أوقف النطق أثناء انتظار التفعيل.
            guard isSpeaking else { return }
            await Self.startSpeaking(utterance, on: synthesizer)
        }
    }

    /// يبدأ النطق خارج الخيط الرئيسي، لأن المُركِّب يفعّل جلسة الصوت داخلياً من الخيط
    /// الذي يستدعيه، وهو ما يطلق تحذير تجميد الواجهة إن حدث على الخيط الرئيسي.
    @concurrent
    private nonisolated static func startSpeaking(_ utterance: AVSpeechUtterance, on synthesizer: AVSpeechSynthesizer) async {
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    // MARK: - Audio session

    /// يضبط فئة الجلسة ويفعّلها دون حجب الخيط الرئيسي.
    ///
    /// على iOS 27 يُستخدم واجهة التفعيل غير المتزامنة التي يوصي بها النظام، وعلى الإصدارات
    /// الأقدم يُنفَّذ الاستدعاء الحاجب على خيط خلفي بدلاً من الخيط الرئيسي.
    @concurrent
    private nonisolated static func activateSession() async {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])

        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in
                    continuation.resume()
                }
            }
        } else {
            try? session.setActive(true)
        }
    }

    /// يلغي تفعيل الجلسة دون حجب الخيط الرئيسي ويُعلم التطبيقات الأخرى لتستأنف صوتها.
    @concurrent
    private nonisolated static func deactivateSession() async {
        let session = AVAudioSession.sharedInstance()

        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.deactivate(options: .notifyOthersOnDeactivation) { _, _ in
                    continuation.resume()
                }
            }
        } else {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finish() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finish() }
    }

    private func finish() {
        isSpeaking = false
        // إلغاء تفعيل الجلسة عملية متزامنة قد تجمّد الواجهة، لذا تُنفَّذ خارج الخيط الرئيسي.
        Task(priority: .utility) { await Self.deactivateSession() }
    }
}
