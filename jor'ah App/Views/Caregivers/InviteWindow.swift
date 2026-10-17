import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

/// نافذة موحّدة لمشاركة رمز الربط: تبويبا QR والرابط السريع، صلاحية الشريك، وحالة الانتظار.
/// تُستخدم لإنشاء رمز جديد (زر «رمز الربط») ولعرض رمز دعوة منشأ مسبقاً (بعد «إضافة شخص»).
struct ShareAndLinkWindow: View {
    let invite: InviteCode
    let patientName: String
    /// يسمح بتغيير الصلاحية فتُنشأ دعوة جديدة بها؛ بلا دالة تُعرض الصلاحية للقراءة فقط (دعوة مُسندة مسبقاً لشخص بعينه).
    var onRoleChange: ((CaregiverRole) -> Void)? = nil
    let onDismiss: () -> Void

    private var shareMessage: String {
        "انضم لمتابعة رعاية \(patientName) في تطبيق جرعة.\nالصلاحية: \(invite.role.title).\nالرابط صالح لعشر دقائق ولمرة واحدة:\n\(invite.link)"
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "مشاركة الحساب والربط", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: 18) {
                    VStack(spacing: 6) {
                        Text("اربط حسابك بشريك رعاية")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("امسح الرمز أو شارك الرابط لربط حساب شريك الرعاية فوراً ومزامنة الجرعات والمواعيد. يمكنك تكرار هذا لربط أكثر من شخص (كل قريب برمز منفصل).")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    InviteShareTabs(invite: invite)

                    roleRow

                    ShareLink(item: shareMessage) {
                        Label("إرسال رابط دعوة", systemImage: "paperplane.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(JorahColor.success, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.pressable)

                    Label("في انتظار مسح الرمز أو قبول الدعوة…", systemImage: "hourglass")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(JorahMetrics.screenMargin)
            }
        }
    }

    /// صلاحية الشريك: قائمة قابلة للتغيير عند إنشاء رمز جديد، أو تسمية للقراءة فقط عند مشاركة دعوة شخص مُحدَّد مسبقاً.
    @ViewBuilder
    private var roleRow: some View {
        if let onRoleChange {
            Menu {
                ForEach(CaregiverRole.allCases) { role in
                    Button {
                        onRoleChange(role)
                    } label: {
                        Label(role.title, systemImage: role.symbolName)
                    }
                }
            } label: {
                roleRowLabel(showsChevron: true)
            }
            .buttonStyle(.pressable)
        } else {
            roleRowLabel(showsChevron: false)
        }
    }

    private func roleRowLabel(showsChevron: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: invite.role.symbolName)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text("صلاحية الشريك: \(invite.role.shortTitle)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            if showsChevron {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 64)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
    }
}

/// محتوى مشاركة الدعوة القابل لإعادة الاستخدام: تبويبا QR والرابط السريع مع عدّاد تنازلي حي لصلاحية الرمز.
struct InviteShareTabs: View {
    let invite: InviteCode

    private enum Tab { case qr, link }

    @State private var selectedTab: Tab = .qr
    @State private var qrImage: Image?

    var body: some View {
        VStack(spacing: 14) {
            Picker("", selection: $selectedTab) {
                Label("رمز الاستجابة QR", systemImage: "qrcode").tag(Tab.qr)
                Label("الرابط السريع", systemImage: "link").tag(Tab.link)
            }
            .pickerStyle(.segmented)
            .labelStyle(.titleAndIcon)

            Group {
                switch selectedTab {
                case .qr: qrContent
                case .link: linkContent
                }
            }
            .frame(minHeight: 220)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = max(0, invite.expiresAt.timeIntervalSince(context.date))
                countdownLabel(remaining: remaining)
            }
        }
        .task(id: invite.code) {
            qrImage = QRCodeGenerator.image(for: invite.link)
        }
    }

    private var qrContent: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.white)
            if let qrImage {
                qrImage
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(12)
            } else {
                ProgressView()
            }
        }
        .frame(width: 220, height: 220)
        .frame(maxWidth: .infinity)
        .accessibilityLabel("رمز QR للدعوة")
    }

    private var linkContent: some View {
        VStack(spacing: 12) {
            Text(invite.link)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
                .environment(\.layoutDirection, .leftToRight)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .truncationMode(.middle)
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            CopyLinkButton(link: invite.link)
        }
        .frame(maxWidth: .infinity)
    }

    private func countdownLabel(remaining: TimeInterval) -> some View {
        let isExpired = remaining <= 0
        let total = Int(remaining.rounded(.up))
        let text = isExpired
            ? "انتهت صلاحية الرمز. أنشئ رمزاً جديداً."
            : "تنتهي صلاحية الرمز خلال \(String(format: "%02d:%02d", total / 60, total % 60))"
        return Label(text, systemImage: "hourglass")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(isExpired ? JorahColor.alert : JorahColor.textSecondary)
    }
}

/// زر نسخ الرابط مع تأكيد مرئي مؤقت.
private struct CopyLinkButton: View {
    let link: String

    @State private var didCopy = false

    var body: some View {
        Button {
            copy()
        } label: {
            Label(didCopy ? "تم نسخ الرابط" : "نسخ الرابط", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                .font(.headline)
                .foregroundStyle(didCopy ? JorahColor.success : JorahColor.textPrimary)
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

    private func copy() {
        #if canImport(UIKit)
        UIPasteboard.general.string = link
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
        #endif
        withAnimation(.spring(duration: 0.25)) { didCopy = true }
    }
}

/// يولّد صورة QR من نص باستخدام CoreImage.
enum QRCodeGenerator {
    static func image(for text: String) -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return Image(decorative: cgImage, scale: 1)
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            ShareAndLinkWindow(invite: InviteCode.generate(), patientName: "عبدالله", onRoleChange: { _ in }, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
