import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

/// نافذة مركزية تعرض رمز الربط كـ QR ونص، مع نسخه أو مشاركة رابط الدعوة.
struct InviteWindow: View {
    let invite: InviteCode
    let patientName: String
    let onDismiss: () -> Void

    @State private var qrImage: Image?
    @State private var didCopy = false

    private var shareMessage: String {
        "انضم لمتابعة رعاية \(patientName) في تطبيق جرعة.\nرمز الربط: \(invite.code)\n\(invite.link)"
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "رمز الربط", onCancel: onDismiss)

            VStack(spacing: 18) {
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
                .accessibilityLabel("رمز QR للدعوة")

                VStack(spacing: 6) {
                    Text(formattedCode)
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(JorahColor.textPrimary)
                        .tracking(2)
                    Text("صالح حتى \(Text(invite.expiresAt, format: .dateTime.weekday(.wide).hour().minute()))")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }

                Text("اطلب من قريبك فتح تطبيق جرعة واختيار «الانضمام كشريك رعاية» ثم مسح الرمز أو كتابته.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 10) {
                    Button {
                        copyCode()
                    } label: {
                        Label(didCopy ? "تم النسخ" : "نسخ الرمز", systemImage: didCopy ? "checkmark" : "doc.on.doc")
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

                    ShareLink(item: shareMessage) {
                        Label("مشاركة الرابط", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(JorahColor.success, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .task(id: invite.code) {
            qrImage = QRCodeGenerator.image(for: invite.link)
        }
    }

    /// يقسم الرمز إلى مجموعتين لتسهيل القراءة: ABC 123.
    private var formattedCode: String {
        let code = invite.code
        guard code.count == 6 else { return code }
        return code.prefix(3) + " " + code.suffix(3)
    }

    private func copyCode() {
        #if canImport(UIKit)
        UIPasteboard.general.string = invite.code
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(invite.code, forType: .string)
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
            InviteWindow(invite: InviteCode.generate(), patientName: "عبدالله", onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
