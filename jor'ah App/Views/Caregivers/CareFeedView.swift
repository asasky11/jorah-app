import PhotosUI
import SwiftUI
import UIKit

/// سجل العائلة اللحظي كما يراه الشريك أو المريض في التطبيق الكامل: من أعطى الدواء ومتى، التوثيق بالصورة،
/// رسائل الطمأنة، الملاحظات السلوكية، ومن سيرافق المريض في المواعيد.
struct CareFeedCard: View {
    let events: [CareFeedEvent]
    /// أدوات الإرسال (رسالة طمأنة، خطتي اليوم، ملاحظة) تظهر عند توفر حساب سحابي فقط.
    /// النافذة نفسها تعرضها الشاشة عبر `careComposeWindows` لا البطاقة.
    var onCompose: ((CareComposeWindow) -> Void)? = nil

    @State private var expandedPhotoID: String?
    @State private var audioPlayer = VoiceClipPlayer()


    private let arabic = Locale(identifier: "ar")

    var body: some View {
        FormCard(title: "سجل العائلة", symbolName: "person.3.fill", tint: JorahColor.tint) {
            if let onCompose {
                HStack(spacing: 8) {
                    ComposerButton(title: "رسالة طمأنة", symbolName: "mic.fill", tint: JorahColor.appointment) { onCompose(.voiceDrop) }
                    ComposerButton(title: "خطتي اليوم", symbolName: "calendar.badge.clock", tint: Color(hex: 0x6B4E9E)) { onCompose(.plan) }
                    ComposerButton(title: "ملاحظة", symbolName: "note.text.badge.plus", tint: JorahColor.warning) { onCompose(.note) }
                }
                .padding(.bottom, 8)
            }

            if events.isEmpty {
                Text("لا أحداث بعد. كل تأكيد جرعة أو رسالة أو ملاحظة من أي فرد في العائلة تظهر هنا للجميع.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                ForEach(Array(events.prefix(30).enumerated()), id: \.element.id) { index, event in
                    CareFeedRow(
                        event: event,
                        isPhotoExpanded: expandedPhotoID == event.id,
                        isPlayingAudio: audioPlayer.playingID == event.id,
                        onTogglePhoto: { withAnimation(.spring(duration: 0.3)) { expandedPhotoID = expandedPhotoID == event.id ? nil : event.id } },
                        onPlayAudio: {
                            if audioPlayer.playingID == event.id { audioPlayer.stop() } else if let data = event.mediaData { audioPlayer.play(data, id: event.id) }
                        }
                    )

                    if index < min(events.count, 30) - 1 { FormDivider() }
                }
            }
        }
    }
}

/// نوافذ الإرسال إلى سجل العائلة.
enum CareComposeWindow: String, Identifiable {
    case voiceDrop, textCard, plan, note

    var id: String { rawValue }
}

extension View {
    /// يعرض نوافذ الإرسال في وسط الشاشة. يجب تطبيقه على جذر الشاشة (لا على البطاقة داخل قائمة التمرير)،
    /// وإلا انحصرت النافذة في إطار البطاقة فظهر محتواها فوق الشاشة دون خلفيتها.
    func careComposeWindows(_ window: Binding<CareComposeWindow?>, composer: CareFeedComposer?) -> some View {
        centeredModal(item: window) { kind in
            if let composer {
                let dismiss = { window.wrappedValue = nil }
                switch kind {
                case .voiceDrop: VoiceDropComposerWindow(composer: composer, onDismiss: dismiss)
                case .textCard: TextCardComposerWindow(composer: composer, onDismiss: dismiss)
                case .plan: FamilyPlanWindow(composer: composer, onDismiss: dismiss)
                case .note: BehaviorNoteWindow(composer: composer, onDismiss: dismiss)
                }
            }
        }
    }
}

/// هوية المرسل وخدمة النشر، تُمرَّر إلى أدوات الإرسال.
struct CareFeedComposer {
    let patientUID: String
    let authorUID: String
    let authorName: String
    var authorPhotoData: Data? = nil
    let service: CareFeedService
    let store: CareFeedStore

    /// ينشر الحدث ويحفظه محلياً فوراً حتى يظهر في السجل دون انتظار السحاب.
    func send(_ event: CareFeedEvent) async -> Bool {
        store.insert(event, for: patientUID)
        return await service.publish(event, patientUID: patientUID)
    }

    func makeEvent(kind: CareFeedKind) -> CareFeedEvent {
        CareFeedEvent(kind: kind, authorUID: authorUID, authorName: authorName)
    }
}

private struct ComposerButton: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}

/// صف حدث واحد: أيقونة النوع، الجملة، الوقت، والصورة المصغّرة للتوثيق تتوسع بلمسة.
private struct CareFeedRow: View {
    let event: CareFeedEvent
    let isPhotoExpanded: Bool
    var isPlayingAudio = false
    let onTogglePhoto: () -> Void
    var onPlayAudio: () -> Void = {}


    private let arabic = Locale(identifier: "ar")

    private var tint: Color {
        switch event.kind {
        case .doseTaken, .photoProof: JorahColor.success
        case .voiceDrop, .voiceReminder: JorahColor.appointment
        case .helpRequest, .voiceMessage, .familyPlan, .agentAlert, .textCard: Color(hex: 0x6B4E9E)

        case .appointmentClaim: JorahColor.tint
        case .note: JorahColor.warning
        }
    }


    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: event.kind.symbolName)
                    .font(.body)
                    .foregroundStyle(tint)
                    .frame(width: 24)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.headline)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text(event.date, format: .relative(presentation: .named).locale(arabic))
                        Text("·")
                        Text(event.date, format: Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic))
                    }
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
                    if event.kind == .voiceMessage, let transcript = event.transcript, !transcript.isEmpty {
                        Text("قال: «\(transcript)»")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if [.helpRequest, .voiceMessage].contains(event.kind), let latitude = event.latitude, let longitude = event.longitude {
                        HelpLocationLink(latitude: latitude, longitude: longitude, battery: event.batteryLevel)
                    }
                }
                Spacer(minLength: 0)
                if event.mediaType == "audio", event.mediaData != nil {
                    Button(action: onPlayAudio) {
                        Image(systemName: isPlayingAudio ? "stop.circle.fill" : "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(tint)
                            .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(isPlayingAudio ? "إيقاف التسجيل" : "تشغيل التسجيل الصوتي")
                }
                if event.kind == .photoProof, event.mediaData != nil {

                    Button(action: onTogglePhoto) {
                        Image(systemName: isPhotoExpanded ? "photo.fill" : "photo")
                            .font(.body)
                            .foregroundStyle(JorahColor.success)
                            .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("عرض صورة التوثيق")
                }
            }
            if isPhotoExpanded, let data = event.mediaData, let image = PlatformImage.make(from: data) {
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 6)
    }
}

private struct HelpLocationLink: View {
    let latitude: Double
    let longitude: Double
    let battery: Double?

    @Environment(\.openInMaps) private var openInMaps

    var body: some View {
        HStack(spacing: 10) {
            Button {
                openInMaps(.show(latitude: latitude, longitude: longitude, label: "موقع المريض"))
            } label: {
                Label("موقعه على الخريطة", systemImage: "mappin.and.ellipse")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.appointment)
            }
            .buttonStyle(.pressable)
            if let battery {
                Label("\(Int(battery * 100))٪", systemImage: battery < 0.2 ? "battery.25" : "battery.75")
                    .font(.caption)
                    .foregroundStyle(battery < 0.2 ? JorahColor.alert : JorahColor.textSecondary)
            }
        }
        .padding(.top, 2)
    }
}

// MARK: - رسالة الطمأنة الصوتية

/// تسجيل مقطع ١٢ ثانية وإرساله كبطاقة كبيرة بصورة المرسل إلى هاتف المريض.
struct VoiceDropComposerWindow: View {
    let composer: CareFeedComposer
    let onDismiss: () -> Void
    /// عند التحديد يُرسل كتذكير بصوت القريب لهذا الدواء بدل رسالة طمأنة عابرة.
    var medicationName: String? = nil

    @State private var recorder = VoiceClipRecorder(maxDuration: 12)
    @State private var isSending = false
    @State private var errorMessage: String?

    private var title: LocalizedStringKey { medicationName == nil ? "رسالة طمأنة صوتية" : "تذكير بصوتك" }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: title, onCancel: { recorder.discard(); onDismiss() })

            VStack(spacing: JorahMetrics.cardSpacing) {
                FormCard(title: "سجّل مقطعاً قصيراً", symbolName: "mic.fill", tint: JorahColor.appointment) {
                    Text(medicationName.map { "مثال: «يا الغالي، حان وقت حبة \($0). خذها مع كوب الماء الذي بجانبك.» سيُشغَّل صوتك على هاتفه عند وقت الجرعة بدل الرنة." }
                         ?? "مثال: «يا الغالي، أنا في الدوام وسأمرّ عليك بعد العصر إن شاء الله.» تصل كبطاقة كبيرة بصورتك ويسمعها بلمسة.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 10) {
                        Text(recorder.isRecording ? "جارٍ التسجيل… \(Int(recorder.elapsed)) / \(Int(recorder.maxDuration)) ث" : (recorder.clipData == nil ? "اضغط للتسجيل (حتى \(Int(recorder.maxDuration)) ثانية)" : "تم التسجيل ✓"))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(recorder.isRecording ? JorahColor.alert : JorahColor.textPrimary)
                        Button {
                            if recorder.isRecording { recorder.stop() } else { recorder.start() }
                        } label: {
                            Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 84, height: 84)
                                .background(recorder.isRecording ? JorahColor.alert : JorahColor.appointment, in: Circle())
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel(recorder.isRecording ? "إيقاف التسجيل" : "بدء التسجيل")
                        if recorder.clipData != nil {
                            HStack(spacing: 10) {
                                Button {
                                    if recorder.isPlaying { recorder.stopPlaying() } else { recorder.play() }
                                } label: {
                                    Label(recorder.isPlaying ? "إيقاف" : "استماع", systemImage: recorder.isPlaying ? "stop.circle" : "play.circle")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.appointment)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: JorahMetrics.minTouchTarget)
                                        .background(JorahColor.appointment.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.pressable)
                                Button {
                                    recorder.discard()
                                } label: {
                                    Label("إعادة", systemImage: "arrow.counterclockwise")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.textSecondary)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: JorahMetrics.minTouchTarget)
                                        .background(Color.primary.opacity(0.06), in: Capsule())
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)

                    if let message = recorder.errorMessage ?? errorMessage {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.alert)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                PrimaryButton(title: isSending ? "جارٍ الإرسال…" : "إرسال إلى هاتفه", symbolName: "paperplane.fill", tint: JorahColor.appointment) {
                    send()
                }
                .disabled(recorder.clipData == nil || isSending)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func send() {
        guard let data = recorder.clipData else { return }
        isSending = true
        var event = composer.makeEvent(kind: medicationName == nil ? .voiceDrop : .voiceReminder)
        event = CareFeedEvent(
            id: event.id, kind: event.kind, authorUID: event.authorUID, authorName: event.authorName,
            medicationName: medicationName, media: data, mediaType: "audio", authorPhoto: composer.authorPhotoData
        )
        Task {
            let ok = await composer.send(event)
            isSending = false
            if ok {
                recorder.discard()
                onDismiss()
            } else {
                errorMessage = "تعذّر الإرسال. تأكد من الاتصال بالإنترنت وحاول مجدداً."
            }
        }
    }
}

// MARK: - الملاحظة السلوكية

/// ملاحظة يومية بلمسة واحدة (أرق، نسيان، شهية…) مع نص اختياري، تُطبع لاحقاً في تقرير الطبيب.
struct BehaviorNoteWindow: View {
    let composer: CareFeedComposer
    let onDismiss: () -> Void

    @State private var tag: BehaviorTag = .forgetfulness
    @State private var text = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var transcriber = SpeechTranscriber(maxDuration: 30)


    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "ملاحظة للطبيب", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "ماذا لاحظت اليوم؟", symbolName: "note.text", tint: JorahColor.warning) {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(BehaviorTag.allCases) { option in
                                let isSelected = option == tag
                                Button {
                                    withAnimation(.spring(duration: 0.25)) { tag = option }
                                } label: {
                                    Label(option.title, systemImage: option.symbolName)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: JorahMetrics.minTouchTarget)
                                        .background(
                                            isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        )
                                }
                                .buttonStyle(.pressable)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 6)
                        FormDivider()
                        HStack(spacing: 8) {
                            IconTextField(symbolName: "text.alignright", placeholder: "تفصيل اختياري (مثال: استيقظ ثلاث مرات ليلاً)", text: $text)
                                .adaptiveTextDirection(for: text)
                            // إملاء صوتي في ثوانٍ: «اليوم الوالد كان عصبياً قبل المغرب ورفض العشاء».
                            Button {
                                if transcriber.isRecording { transcriber.stop() } else { transcriber.start() }
                            } label: {
                                Image(systemName: transcriber.isRecording ? "stop.fill" : (transcriber.phase == .transcribing ? "ellipsis" : "mic.fill"))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 40, height: 40)
                                    .background(transcriber.isRecording ? JorahColor.alert : JorahColor.warning, in: Circle())
                                    .contentTransition(.symbolEffect(.replace))
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(transcriber.isRecording ? "إيقاف الإملاء" : "إملاء صوتي")
                        }
                        .onChange(of: transcriber.phase) { _, phase in
                            if phase == .done, !transcriber.transcript.isEmpty {
                                text = text.isEmpty ? transcriber.transcript : "\(text) \(transcriber.transcript)"
                                if let guessed = BehaviorTag.guess(from: transcriber.transcript) { tag = guessed }
                            } else if case .failed(let message) = phase {
                                errorMessage = message
                            }
                        }
                        Text("تظهر الملاحظة لكل العائلة وتُجمع في «تقرير الطبيب» لزيارة طبيب الأعصاب القادمة.")

                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                        if let errorMessage {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.alert)
                        }
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isSending ? "جارٍ الحفظ…" : "حفظ الملاحظة", symbolName: "checkmark", tint: JorahColor.warning) {
                send()
            }
            .disabled(isSending)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func send() {
        isSending = true
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = composer.makeEvent(kind: .note)
        let event = CareFeedEvent(id: base.id, kind: .note, authorUID: base.authorUID, authorName: base.authorName, text: trimmed.isEmpty ? nil : trimmed, tag: tag)
        Task {
            let ok = await composer.send(event)
            isSending = false
            if ok { onDismiss() } else { errorMessage = "تعذّر الحفظ في السحاب؛ حُفظت الملاحظة على هذا الجهاز وستظهر للعائلة عند عودة الاتصال." }
        }
    }
}

// MARK: - التوثيق بالكاميرا

/// يلتقط المرافق صورة سريعة لعلبة الدواء عند إعطائه؛ تصل للعائلة كإشعار مطمئن وتُسجَّل الجرعة مأخوذة على هاتف المريض.
struct PhotoProofWindow: View {
    let composer: CareFeedComposer
    let dose: ReminderItem
    let onDismiss: () -> Void

    @State private var photoData: Data?
    @State private var isShowingCamera = false
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var librarySelection: PhotosPickerItem?

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "توثيق بالصورة", onCancel: onDismiss)

            VStack(spacing: JorahMetrics.cardSpacing) {
                FormCard(title: LocalizedStringKey(dose.title), symbolName: "camera.fill", tint: JorahColor.success) {
                    Text("التقط صورة لعلبة الدواء أو الحبة في يد المريض. ستصل للعائلة فوراً وتُسجَّل الجرعة مأخوذة باسمك على هاتفه.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let photoData, let image = PlatformImage.make(from: photoData) {
                        image
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(.vertical, 8)
                    }

                    HStack(spacing: 10) {
                        Button {
                            isShowingCamera = true
                        } label: {
                            Label(photoData == nil ? "التقاط صورة" : "إعادة الالتقاط", systemImage: "camera.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: JorahMetrics.buttonHeight)
                                .background(JorahColor.success, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                        .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                        PhotosPicker(selection: $librarySelection, matching: .images) {
                            Label("من الصور", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.success)
                                .frame(maxWidth: .infinity)
                                .frame(height: JorahMetrics.buttonHeight)
                                .background(JorahColor.success.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                    }
                    .padding(.top, 8)

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.alert)
                            .padding(.top, 6)
                    }
                }

                PrimaryButton(title: isSending ? "جارٍ الإرسال…" : "إرسال وتأكيد الجرعة", symbolName: "checkmark.circle.fill", tint: JorahColor.success) {
                    send()
                }
                .disabled(photoData == nil || isSending)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraCaptureView { image in
                photoData = CameraCaptureView.compressed(image)
            }
            .ignoresSafeArea()
        }
        .onChange(of: librarySelection) {
            guard let librarySelection else { return }
            Task { photoData = await ProfileImageLoader.thumbnailData(from: librarySelection, maxSize: 720) }
        }
        .tint(JorahColor.tint)
    }

    private func send() {
        guard let photoData else { return }
        guard photoData.count <= CareFeedEvent.maxMediaBytes else {
            errorMessage = "الصورة كبيرة جداً، حاول مجدداً."
            return
        }
        isSending = true
        let base = composer.makeEvent(kind: .photoProof)
        let event = CareFeedEvent(id: base.id, kind: .photoProof, authorUID: base.authorUID, authorName: base.authorName, itemID: dose.id, itemTitle: dose.title, media: photoData, mediaType: "image")
        Task {
            let ok = await composer.send(event)
            isSending = false
            if ok { onDismiss() } else { errorMessage = "تعذّر الإرسال. تأكد من الاتصال بالإنترنت." }
        }
    }
}

/// كاميرا النظام لالتقاط صورة واحدة.
struct CameraCaptureView: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    /// يصغّر الصورة إلى ٧٢٠ نقطة ويضغطها لتناسب التضمين في مستند السجل.
    static func compressed(_ image: UIImage, maxSize: CGFloat = 720) -> Data? {
        let scale = min(1, maxSize / max(image.size.width, image.size.height))
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        var quality: CGFloat = 0.7
        var data = resized.jpegData(compressionQuality: quality)
        while let current = data, current.count > CareFeedEvent.maxMediaBytes, quality > 0.3 {
            quality -= 0.1
            data = resized.jpegData(compressionQuality: quality)
        }
        return data
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraCaptureView

        init(parent: CameraCaptureView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onCapture(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - خطة اليوم

/// معلومة سريعة من القريب («سأمرّ بعد صلاة العصر») يردّ بها الوكيل على المريض كلما سأل عنه.
struct FamilyPlanWindow: View {
    let composer: CareFeedComposer
    let onDismiss: () -> Void

    @State private var text = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    private let suggestions = ["سأمرّ عليك بعد صلاة العصر", "سأتصل بك بعد المغرب", "أنا في العمل حتى الخامسة ثم أمرّ عليك", "سأزورك غداً صباحاً", "سأرافقك إلى المستشفى في موعدك"]

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "خطتي اليوم", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "ماذا يقول الوكيل عندما يسأل عنك؟", symbolName: "calendar.badge.clock", tint: Color(hex: 0x6B4E9E)) {
                        Text("كلما سأل المريض «متى يجي \(composer.authorName)؟» يردّ عليه الوكيل بصوت هادئ بهذه الجملة بدل أن يقلق أو يتصل بك في وقت انشغالك.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(suggestions, id: \.self) { suggestion in
                                    Button {
                                        text = suggestion
                                    } label: {
                                        Text(suggestion)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(text == suggestion ? .white : JorahColor.textPrimary)
                                            .padding(.horizontal, 12)
                                            .frame(height: 36)
                                            .background(text == suggestion ? AnyShapeStyle(Color(hex: 0x6B4E9E)) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                                    }
                                    .buttonStyle(.pressable)
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                        .padding(.vertical, 8)
                        FormDivider()
                        IconTextField(symbolName: "text.bubble", placeholder: "أو اكتب خطتك بكلماتك", text: $text)
                            .adaptiveTextDirection(for: text)
                        if let errorMessage {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.alert)
                        }
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isSending ? "جارٍ الحفظ…" : "حفظ خطة اليوم", symbolName: "checkmark", tint: Color(hex: 0x6B4E9E)) {
                send()
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func send() {
        isSending = true
        let base = composer.makeEvent(kind: .familyPlan)
        let event = CareFeedEvent(id: base.id, kind: .familyPlan, authorUID: base.authorUID, authorName: base.authorName, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
        Task {
            let ok = await composer.send(event)
            isSending = false
            if ok { onDismiss() } else { errorMessage = "تعذّر الحفظ في السحاب. تأكد من الاتصال بالإنترنت." }
        }
    }
}

extension BehaviorTag {
    /// يخمّن الوسم من نص الملاحظة المُملى.
    static func guess(from text: String) -> BehaviorTag? {
        let normalized = CareAgent.normalize(text)
        if ["نام", "نوم", "ارق", "سهر"].contains(where: { normalized.contains($0) }) { return .insomnia }
        if ["نسي", "نسيان", "ما تذكر", "ما يتذكر"].contains(where: { normalized.contains($0) }) { return .forgetfulness }
        if ["اكل", "شهي", "عشا", "غدا", "فطور", "رفض"].contains(where: { normalized.contains($0) }) { return .appetite }
        if ["عصبي", "انفعل", "متوتر", "زعل", "غضب"].contains(where: { normalized.contains($0) }) { return .agitation }
        if ["تحسن", "احسن", "افضل", "ممتاز"].contains(where: { normalized.contains($0) }) { return .improvement }
        if ["ضايع", "تاه", "تشوش", "خرج", "تجول"].contains(where: { normalized.contains($0) }) { return .wandering }
        return nil
    }
}

// MARK: - البطاقة النصية

/// بطاقة نصية قصيرة تظهر على شاشة المريض بخط كبير جداً ويقرؤها النظام بصوت مسموع.
struct TextCardComposerWindow: View {
    let composer: CareFeedComposer
    let onDismiss: () -> Void

    @State private var text = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    private let suggestions = ["أنا بخير وسأمرّ عليك قريباً", "لا تنسَ شرب الماء يا الغالي", "اتصل بي عندما تستيقظ", "الغداء في الثلاجة، سخّنه وكُل", "أحبك، ونحن معك دائماً"]

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "بطاقة نصية", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "ماذا تريد أن يقرأ؟", symbolName: "text.bubble.fill", tint: Color(hex: 0x6B4E9E)) {
                        Text("تظهر على شاشته كبطاقة كبيرة بخط ضخم ويقرؤها الهاتف بصوت مسموع فور وصولها، دون أن يحتاج لفتح أي شيء.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(suggestions, id: \.self) { suggestion in
                                    Button { text = suggestion } label: {
                                        Text(suggestion)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(text == suggestion ? .white : JorahColor.textPrimary)
                                            .padding(.horizontal, 12)
                                            .frame(height: 36)
                                            .background(text == suggestion ? AnyShapeStyle(Color(hex: 0x6B4E9E)) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                                    }
                                    .buttonStyle(.pressable)
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                        .padding(.vertical, 8)
                        FormDivider()
                        IconTextField(symbolName: "text.alignright", placeholder: "أو اكتب رسالتك بكلماتك", text: $text)
                            .adaptiveTextDirection(for: text)
                        if let errorMessage {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.alert)
                        }
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isSending ? "جارٍ الإرسال…" : "إرسال إلى شاشته", symbolName: "paperplane.fill", tint: Color(hex: 0x6B4E9E)) { send() }
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func send() {
        isSending = true
        let base = composer.makeEvent(kind: .textCard)
        let event = CareFeedEvent(id: base.id, kind: .textCard, authorUID: base.authorUID, authorName: base.authorName, text: String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)), authorPhoto: composer.authorPhotoData)
        Task {
            let ok = await composer.send(event)
            isSending = false
            if ok { onDismiss() } else { errorMessage = "تعذّر الإرسال. تأكد من الاتصال بالإنترنت." }
        }
    }
}

// MARK: - مركز التواصل السريع

/// بطاقة لوحة مقدم الرعاية: رسالة صوتية تُشغَّل تلقائياً، وبطاقة نصية تُقرأ بصوت مسموع، وخطة اليوم.
struct QuickCommsCard: View {
    let patientName: String
    /// تطلب نافذة الإرسال؛ تعرضها الشاشة عبر `careComposeWindows`.
    let onCompose: (CareComposeWindow) -> Void

    var body: some View {
        FormCard(title: "مركز التواصل السريع", symbolName: "bubble.left.and.waveform.fill", tint: Color(hex: 0x6B4E9E)) {
            Text("يصل إلى شاشة \(patientName) بلمسة واحدة دون أن يحتاج لفتح أي شيء أو الكتابة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                CommsButton(title: "رسالة صوتية", subtitle: "تُشغَّل بصوتك", symbolName: "mic.fill", tint: JorahColor.appointment) { onCompose(.voiceDrop) }
                CommsButton(title: "بطاقة نصية", subtitle: "بخط كبير وتُقرأ", symbolName: "text.bubble.fill", tint: Color(hex: 0x6B4E9E)) { onCompose(.textCard) }
                CommsButton(title: "خطتي اليوم", subtitle: "يردّ بها الوكيل", symbolName: "calendar.badge.clock", tint: JorahColor.warning) { onCompose(.plan) }
            }
            .padding(.top, 8)
        }
    }
}

private struct CommsButton: View {
    let title: String
    let subtitle: String
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(tint, in: Circle())
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}
