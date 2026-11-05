import SwiftUI

/// نافذة اختيار نوع الإضافة في وسط الشاشة، مع تعتيم الخلفية لتركيز الانتباه على الخيارين،
/// وخيار ثالث أسفلهما لتفعيل الوضع المبسّط (الزهايمر، كبار السن، الأمراض المزمنة).
struct AddOptionsPopup: View {
    let onSelect: (ReminderType) -> Void
    let onDismiss: () -> Void
    let onImportPrescription: () -> Void
    /// تسجيل عرض أو أثر جانبي (كان زراً في الشريط السفلي).
    let onLogSymptom: () -> Void
    let onActivateSimplifiedMode: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCardVisible = false
    @State private var isConfirmingSimplifiedMode = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }
                .accessibilityHidden(true)

            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text("ماذا تريد أن تضيف؟")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("اختر نوع التذكير الجديد")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }

                HStack(spacing: 12) {
                    ForEach(ReminderType.allCases) { type in
                        AddOptionTile(type: type) { onSelect(type) }
                    }
                }

                FormDivider()

                Button(action: onImportPrescription) {
                    HStack(spacing: 10) {
                        Image(systemName: "doc.text.viewfinder")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(JorahColor.appointment, in: Circle())
                        Text("من صورة وصفة")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityHint("يستخرج عدة أدوية من صورة شاشة الوصفة ويضيفها دفعة واحدة")

                Button(action: onLogSymptom) {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(JorahColor.warning, in: Circle())
                        Text("تسجيل عرض أو أثر جانبي")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityHint("يفتح نافذة لتسجيل ما تشعر به ليظهر للطبيب في التقرير")

                Button {
                    isConfirmingSimplifiedMode = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "brain.head.profile")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(JorahColor.success, in: Circle())
                        Text("تفعيل الوضع المبسّط")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityHint("يبسّط الواجهة لمن يحتاجها: الزهايمر، كبار السن، أصحاب الأمراض المزمنة")

                Button {
                    onDismiss()
                } label: {
                    Text("إلغاء")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
            .padding(20)
            .frame(maxWidth: 340)
            .glassCard()
            .padding(.horizontal, 28)
            .scaleEffect(isCardVisible || reduceMotion ? 1 : 0.9)
            .opacity(isCardVisible || reduceMotion ? 1 : 0)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
                isCardVisible = true
            }
        }
        .alert("تفعيل الوضع المبسّط؟", isPresented: $isConfirmingSimplifiedMode) {
            Button("تفعيل") { onActivateSimplifiedMode() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("تناسب الزهايمر وكبار السن وأصحاب الأمراض المزمنة: واجهة بثلاثة عناصر كبيرة فقط وربط بمقدم رعاية. يمكن لمقدم الرعاية فتح التطبيق الكامل أو إيقاف الوضع من زر «لمقدم الرعاية».")
        }
    }
}

/// بطاقة خيار واحدة: أيقونة كبيرة في دائرة ملونة ونص قصير تحتها.
private struct AddOptionTile: View {
    let type: ReminderType
    let action: () -> Void

    private var tint: Color {
        switch type {
        case .medication: JorahColor.success
        case .appointment: JorahColor.appointment
        }
    }

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 10) {
                Image(systemName: type.symbolName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(tint, in: Circle())
                Text(type.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 124)
            .background(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .fill(tint.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .strokeBorder(tint.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.pressable)
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        AddOptionsPopup(onSelect: { _ in }, onDismiss: {}, onImportPrescription: {}, onLogSymptom: {}, onActivateSimplifiedMode: {})
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
