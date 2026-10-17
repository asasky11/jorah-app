import PhotosUI
import SwiftUI

/// «المنبه العاطفي» في تفاصيل الدواء: يسجّل القريب من هاتف المريض رسالة بصوته لهذا الدواء،
/// ويضيف صورة حقيقية للحبة وصورة وجهه؛ فتظهر وتُسمع عند وقت الجرعة في الوضع المبسّط وفي الإشعار.
struct FamiliarVoiceCard: View {
    let medicationName: String
    /// أسماء الشركاء لاختيار صاحب الصوت.
    var caregiverNames: [String] = []
    let store: FamiliarVoiceStore

    @State private var selectedName: String = ""
    @State private var pillSelection: PhotosPickerItem?
    @State private var faceSelection: PhotosPickerItem?
    @State private var isShowingCamera = false
    @State private var elapsed = 0
    @State private var timerTask: Task<Void, Never>?

    private var asset: FamiliarVoiceAsset { store.asset(for: medicationName) }

    var body: some View {
        FormCard(title: "المنبه العاطفي", symbolName: "person.wave.2.fill", tint: JorahColor.appointment) {
            Text("بدل رنة المنبه: يرى المريض وجه قريبه وصورة الحبة الحقيقية ويسمع صوتاً يحبه عند وقت الجرعة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            FormDivider()

            // صاحب الصوت
            if !caregiverNames.isEmpty {
                FormRow(symbolName: "person.fill", title: "صاحب الصوت") {
                    Picker("صاحب الصوت", selection: $selectedName) {
                        ForEach(caregiverNames, id: \.self) { name in Text(name).tag(name) }
                    }
                    .labelsHidden()
                }
                FormDivider()
            }

            // التسجيل
            HStack(spacing: 12) {
                Button {
                    toggleRecording()
                } label: {
                    Image(systemName: store.isRecording ? "stop.fill" : "mic.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(store.isRecording ? JorahColor.alert : JorahColor.appointment, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(store.isRecording ? "إيقاف التسجيل" : "تسجيل رسالة صوتية")
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isRecording ? "جارٍ التسجيل… \(elapsed) ث (حتى ٢٠)" : (asset.hasVoice ? "رسالة مسجّلة\(asset.caregiverName.map { " بصوت \($0)" } ?? "")" : "لا تسجيل بعد"))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(store.isRecording ? JorahColor.alert : JorahColor.textPrimary)
                    Text("مثال: «يا أبوي، حان وقت حبة الضغط البيضاء، اشربها مع كاس الموية اللي جنبك».")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            if asset.hasVoice, !store.isRecording {
                HStack(spacing: 10) {
                    Button {
                        if store.isPlaying { store.stop() } else { store.play(for: medicationName) }
                    } label: {
                        Label(store.isPlaying ? "إيقاف" : "استماع", systemImage: store.isPlaying ? "stop.circle" : "play.circle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.appointment)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .background(JorahColor.appointment.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    Button {
                        store.deleteVoice(for: medicationName)
                    } label: {
                        Label("حذف", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .background(JorahColor.alert.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                }
            }

            FormDivider()

            // الصور
            HStack(spacing: 14) {
                PhotoSlot(title: "صورة الحبة", symbolName: "pills.fill", data: store.pillPhotoData(for: medicationName)) {
                    HStack(spacing: 6) {
                        PhotosPicker(selection: $pillSelection, matching: .images) {
                            Label("من الصور", systemImage: "photo")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.pressable)
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                isShowingCamera = true
                            } label: {
                                Label("كاميرا", systemImage: "camera")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }
                PhotoSlot(title: "وجه القريب", symbolName: "person.crop.circle", data: store.facePhotoData(for: medicationName)) {
                    PhotosPicker(selection: $faceSelection, matching: .images) {
                        Label("اختيار صورة", systemImage: "photo")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.top, 4)
        }
        .onAppear {
            if selectedName.isEmpty { selectedName = asset.caregiverName ?? caregiverNames.first ?? "" }
        }
        .onChange(of: pillSelection) {
            guard let pillSelection else { return }
            Task {
                if let data = await ProfileImageLoader.thumbnailData(from: pillSelection, maxSize: 480) { store.savePillPhoto(data, for: medicationName) }
            }
        }
        .onChange(of: faceSelection) {
            guard let faceSelection else { return }
            Task {
                if let data = await ProfileImageLoader.thumbnailData(from: faceSelection, maxSize: 240) { store.saveFacePhoto(data, for: medicationName) }
            }
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraCaptureView { image in
                if let data = CameraCaptureView.compressed(image, maxSize: 480) { store.savePillPhoto(data, for: medicationName) }
            }
            .ignoresSafeArea()
        }
        .onDisappear {
            store.stop()
            timerTask?.cancel()
        }
    }

    private func toggleRecording() {
        if store.isRecording {
            store.stopRecording(for: medicationName, caregiverName: selectedName.isEmpty ? nil : selectedName)
            timerTask?.cancel()
            return
        }
        store.stop()
        store.startRecording(for: medicationName)
        elapsed = 0
        timerTask?.cancel()
        timerTask = Task {
            while !Task.isCancelled, elapsed < 20 {
                try? await Task.sleep(for: .seconds(1))
                guard store.isRecording else { break }
                elapsed += 1
            }
            if store.isRecording { store.stopRecording(for: medicationName, caregiverName: selectedName.isEmpty ? nil : selectedName) }
        }
    }
}

/// خانة صورة مربعة مع عنوان وأزرار الاختيار.
private struct PhotoSlot<Actions: View>: View {
    let title: String
    let symbolName: String
    let data: Data?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if let data, let image = PlatformImage.make(from: data) {
                    image.resizable().scaledToFill()
                } else {
                    Image(systemName: symbolName)
                        .font(.title)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.primary.opacity(0.05))
                }
            }
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            actions
                .foregroundStyle(JorahColor.tint)
        }
        .frame(maxWidth: .infinity)
    }
}
