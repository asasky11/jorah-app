import AVFoundation
import AudioToolbox

/// يشغّل عيّنة من نغمة التنبيه عند اختيارها في الإعدادات، بصوت مسموع حتى مع وضع الصامت
/// لأن الهدف التأكد من أن التنبيه سيُسمع.
final class TonePreviewPlayer {
    static let shared = TonePreviewPlayer()

    /// يملك مشغّل الصوت وجلسة الصوت معاً خارج الخيط الرئيسي.
    private let engine = PlaybackEngine()
    private let voice = VoiceGuide()

    /// آخر عملية مُرسلة إلى المحرّك، لتُنفَّذ العمليات بالترتيب نفسه الذي ضغط به المستخدم.
    private var pending: Task<Void, Never>?

    private init() {}

    /// يشغّل عيّنة النغمة بدرجة الصوت المحددة (٠ إلى ١). نغمة النظام لا تتأثر لأن النظام يتحكم بها.
    func preview(_ tone: NotificationTone, volume: Float = 1) {
        voice.stop()
        voice.volume = volume
        let previous = pending
        switch tone {
        case .familiarVoice:
            pending = Task {
                await previous?.value
                await engine.stop()
            }
            voice.speak("حان وقت الدواء. هكذا سيُقرأ التذكير بصوت مسموع عندما يصل والتطبيق مفتوح.")
        case .system:
            pending = Task {
                await previous?.value
                await engine.stop()
            }
            // نغمة النظام نفسها التي يستخدمها الإشعار الافتراضي.
            AudioServicesPlayAlertSound(SystemSoundID(1007))
        case .gentleBell, .waterDrops, .softChime:
            guard let url = tone.soundFileURL else { return }
            pending = Task {
                await previous?.value
                await engine.play(url, volume: volume)
            }
        }
    }
}

/// كل ما يلمس `AVAudioSession` أو `AVAudioPlayer` (التفعيل، الإنشاء، التشغيل، الإيقاف، وحتى
/// تحرير المشغّل) عمليات قد تحجب الخيط الذي تعمل عليه، لذا يحتفظ هذا الـ actor بالمشغّل
/// داخله ولا يخرج أبداً إلى الخيط الرئيسي.
private actor PlaybackEngine {
    private var player: AVAudioPlayer?

    func play(_ url: URL, volume: Float) async {
        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        // على iOS 27 تُستخدم واجهة التفعيل غير المتزامنة التي يوصي بها النظام، وعلى الإصدارات
        // الأقدم يُنفَّذ الاستدعاء الحاجب هنا داخل الـ actor، أي خارج الخيط الرئيسي.
        if #available(iOS 27, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.activate(options: []) { _, _ in
                    continuation.resume()
                }
            }
        } else {
            try? session.setActive(true)
        }

        guard let newPlayer = try? AVAudioPlayer(contentsOf: url) else { return }
        newPlayer.volume = volume
        newPlayer.prepareToPlay()
        newPlayer.play()
        player = newPlayer
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
