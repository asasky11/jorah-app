import SwiftUI

/// بطاقة لصق رسالة «وصفتي»: تتعرّف على إشعار وصفة طبية (جديدة أو تحتاج إعادة صرف) وتعرض تنبيهاً عاماً،
/// دون ربطها بدواء بعينه (الرسالة الفعلية من وصفتي لا تذكر اسم الدواء أصلاً).
struct WasfatyRefillCard: View {
    @State private var notice: WasfatySMSParser.RefillNotice?
    @State private var showsUnrecognizedAlert = false

    var body: some View {
        FormCard(title: "رسائل وصفتي", symbolName: "envelope.badge", tint: JorahColor.appointment) {
            Text("وصلتك رسالة وصفة طبية من «وصفتي»؟ انسخها ثم الصقها هنا ليتعرّف عليها جرعة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)

            Button {
                paste()
            } label: {
                Label("لصق", systemImage: "doc.on.clipboard")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: JorahMetrics.innerCornerRadius))
            .tint(JorahColor.appointment)
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity)
        }
        .alert("لم يتم التعرّف على الرسالة", isPresented: $showsUnrecognizedAlert) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("تأكد أن النص المنسوخ هو رسالة وصفة طبية من «وصفتي».")
        }
        .centeredModal(item: $notice) { notice in
            WasfatyRefillNoticeWindow(notice: notice, onDismiss: { self.notice = nil })
        }
    }

    /// يقرأ الحافظة مباشرة بدل PasteButton: Transferable الخاص بـ PasteButton قد يعيد مصفوفة فارغة
    /// لنصوص منسوخة من رسائل تحمل تنسيقاً غنياً، فيبدو الزر وكأنه لا يفعل شيئاً بعد موافقة المستخدم.
    private func paste() {
        guard let text = UIPasteboard.general.string else {
            showsUnrecognizedAlert = true
            return
        }
        if let parsed = WasfatySMSParser.parseRefillNotice(text) {
            notice = parsed
        } else {
            showsUnrecognizedAlert = true
        }
    }
}

/// نافذة تأكيد التعرّف على رسالة وصفتي: تنبيه عام بوجود وصفة طبية (جديدة أو تحتاج إعادة صرف).
private struct WasfatyRefillNoticeWindow: View {
    let notice: WasfatySMSParser.RefillNotice
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إشعار وصفتي", onCancel: onDismiss)
            VStack(spacing: 16) {
                Image(systemName: "pills.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(JorahColor.appointment)

                Text("لديك وصفة طبية من وصفتي")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)

                if let code = notice.referenceCode {
                    Text("الرمز المرجعي: \(code)")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .environment(\.layoutDirection, .leftToRight)
                }

                Text("لم تحدّد الرسالة اسم دواء، فلم تُربط بدواء معيّن في جدولك. راجع تطبيق وصفتي لمتابعة الصرف.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if let url = URL(string: "https://ul.wasfaty.sa") {
                    Button {
                        openURL(url)
                    } label: {
                        Label("فتح وصفتي", systemImage: "arrow.up.right.square")
                            .font(.headline)
                            .foregroundStyle(JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                }

                PrimaryButton(title: "حسناً", symbolName: "checkmark", tint: JorahColor.appointment, height: 50) {
                    onDismiss()
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        VStack { WasfatyRefillCard() }
            .padding()
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
