import SwiftUI

/// «تحدث إلى عائلتك»: المريض يضغط الميكروفون الكبير ويتحدث بعفوية؛ الوكيل يحوّل كلامه إلى نص، يفهم نبرته
/// وشكواه وسؤاله، يجيبه فوراً بصوت دافئ من جدول اليوم وخطط العائلة، ويرسل للعائلة التسجيل الأصلي مع ملخص مرتب.
struct PatientVoiceWindow: View {
    let context: CareAgent.Context
    /// يُستدعى بعد التحليل لإرسال الرسالة للعائلة وتسجيل الأسئلة المتكررة.
    let onAnalyzed: (CareAgent.Analysis, Data?) -> Void
    let onDismiss: () -> Void

    @State private var transcriber = SpeechTranscriber(maxDuration: 20)
    @State private var voice = VoiceGuide()
    @State private var analysis: CareAgent.Analysis?
    @State private var didSend = false

    private let purple = Color(hex: 0x6B4E9E)

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تحدث إلى عائلتك", onCancel: { finish() })

            VStack(spacing: 18) {
                switch transcriber.phase {
                case .idle, .recording:
                    recordingStage
                case .transcribing:
                    VStack(spacing: 12) {
                        ProgressView().controlSize(.large)
                        Text("أفهم ما قلته…")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                case .done:
                    if let analysis { resultStage(analysis) }
                case .failed(let message):
                    VStack(spacing: 14) {
                        Image(systemName: "exclamationmark.bubble")
                            .font(.system(size: 44))
                            .foregroundStyle(JorahColor.warning)
                        Text(message)
                            .font(.title3)
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        BigButton(title: "حاول مرة أخرى", symbolName: "mic.fill", tint: purple) { transcriber.start() }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .environment(\.colorScheme, .light)
        .onChange(of: transcriber.phase) { _, phase in
            if case .failed(let message) = phase { AgentSupervisor.shared.log(.careAgent, "تعرف على الكلام", outcome: .failed, detail: message) }
            guard phase == .done, analysis == nil else { return }

            let result = CareAgent.analyze(transcript: transcriber.transcript, audio: transcriber.features, context: context)
            analysis = result
            AgentSupervisor.shared.log(
                .careAgent, "تحليل كلام",
                outcome: result.symptoms.isEmpty && result.questions.isEmpty ? .overridden : .accepted,
                detail: (result.isUrgent ? "عاجل · " : "") + "نبرة \(result.tone.title) · أعراض \(result.symptoms.count) · أسئلة \(result.questions.count)"
            )

            voice.speak(result.reply)
            if !didSend {
                didSend = true
                onAnalyzed(result, transcriber.audioData)
            }
        }
        .onDisappear { voice.stop(); transcriber.reset() }
    }

    private var recordingStage: some View {
        VStack(spacing: 16) {
            Text(transcriber.isRecording ? "أنا أسمعك… تكلّم براحتك" : "اضغط الزر وتحدث بعفوية: كيف تشعر؟ عمّن تسأل؟")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if transcriber.isRecording { transcriber.stop() } else { transcriber.start() }
            } label: {
                ZStack {
                    Circle()
                        .fill(transcriber.isRecording ? JorahColor.alert : purple)
                        .frame(width: 150, height: 150)
                        .shadow(color: (transcriber.isRecording ? JorahColor.alert : purple).opacity(0.35), radius: 18, y: 6)
                    Image(systemName: transcriber.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 60, weight: .bold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(transcriber.isRecording ? "إيقاف والإرسال" : "ابدأ الكلام")
            Text(transcriber.isRecording ? "اضغط مرة أخرى عندما تنتهي · \(Int(transcriber.elapsed)) ث" : "مثال: «أحس بدوخة شوي، ومتى يجي أحمد؟»")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(Color(hex: 0x5B6B78))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func resultStage(_ analysis: CareAgent.Analysis) -> some View {
        VStack(spacing: 16) {
            Image(systemName: analysis.isUrgent ? "bell.badge.waveform.fill" : "checkmark.message.fill")
                .font(.system(size: 52))
                .foregroundStyle(analysis.isUrgent ? JorahColor.alert : Color(hex: 0x3E9A5C))
            Text(analysis.reply)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Label(analysis.isUrgent ? "أبلغت عائلتك فوراً وسيتصلون بك" : "وصلت رسالتك إلى عائلتك", systemImage: "paperplane.fill")
                .font(.headline)
                .foregroundStyle(purple)
            HStack(spacing: 10) {
                BigButton(title: voice.isSpeaking ? "إيقاف" : "اسمع الرد", symbolName: voice.isSpeaking ? "stop.fill" : "speaker.wave.2.fill", tint: Color(hex: 0x2F6FA8)) {
                    if voice.isSpeaking { voice.stop() } else { voice.speak(analysis.reply) }
                }
                BigButton(title: "حسناً", symbolName: "checkmark", tint: Color(hex: 0x3E9A5C)) { finish() }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func finish() {
        voice.stop()
        transcriber.reset()
        onDismiss()
    }
}

/// زر كبير لنوافذ الوضع المبسّط.
private struct BigButton: View {
    let title: String
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .font(.system(size: 20, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 62)
                .background(tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}
