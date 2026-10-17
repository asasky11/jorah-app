import SwiftUI

/// شاشة الطوارئ التي تظهر للمريض عند تجاوز النطاق الآمن بمفرده: توجيه عاطفي هادئ بدل إنذار مرعب.
/// نافذة وسطية بأسلوب وضع الزهايمر الميسّر: صورة المنزل، رسالة طمأنة بصوت القريب تُشغَّل تلقائياً،
/// وزرّان عملاقان: الاتصال الفوري، والعودة إلى البيت.
struct ReturnHomeView: View {
    let caregiverName: String
    let caregiverPhone: String
    let mediaStore: ReturnHomeMediaStore
    let onTakeMeHome: () -> Void
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var actionErrorMessage: String?
    @State private var voice = VoiceGuide()

    private var reassuranceText: String {
        "يا غالي، أنت ابتعدت شوي عن البيت. التفت وراك وارجع مع الطريق، نحن في انتظارك."
    }

    var body: some View {
        VStack(spacing: 18) {
            Text("أنت ابتعدت عن المنزل")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)

            homePhoto
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text(reassuranceText)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            GiantButton(
                title: "اتصل بـ\(caregiverName) الآن",
                symbolName: "phone.fill",
                tint: Color(hex: 0x2F6FA8),
                leading: { Image(systemName: "phone.circle.fill").font(.title) }
            ) {
                PhoneDialer.call(caregiverPhone, using: openURL) { message in actionErrorMessage = message }
            }
            .disabled(caregiverPhone.isEmpty)
            .opacity(caregiverPhone.isEmpty ? 0.5 : 1)

            GiantButton(
                title: "طريقي إلى البيت",
                symbolName: "house.fill",
                tint: Color(hex: 0xC98A1E),
                leading: { Image(systemName: "location.fill").font(.title2) }
            ) {
                onTakeMeHome()
            }

            Button("إغلاق", action: onDismiss)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(hex: 0x5B6B78))
                .frame(minHeight: JorahMetrics.minTouchTarget)
        }
        .padding(JorahMetrics.screenMargin)
        .background(Color(hex: 0xF9EFE6), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .alert("تعذّر الاتصال", isPresented: Binding(get: { actionErrorMessage != nil }, set: { if !$0 { actionErrorMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(actionErrorMessage ?? "")
        }
        .onAppear(perform: playReassurance)
        .onDisappear {
            mediaStore.stopPlaying()
            voice.stop()
        }
    }

    @ViewBuilder
    private var homePhoto: some View {
        if let data = mediaStore.homePhotoData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(hex: 0xC98A1E).opacity(0.15)
                Image(systemName: "house.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Color(hex: 0xC98A1E))
            }
        }
    }

    /// يشغّل رسالة القريب المسجّلة إن وُجدت، وإلا ينطق جملة الطمأنة آلياً.
    private func playReassurance() {
        if mediaStore.hasRecording {
            mediaStore.play()
        } else {
            voice.speak(reassuranceText)
        }
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            ReturnHomeView(
                caregiverName: "أحمد",
                caregiverPhone: "0500000000",
                mediaStore: ReturnHomeMediaStore(),
                onTakeMeHome: {},
                onDismiss: {}
            )
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
