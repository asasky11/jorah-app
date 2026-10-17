import SwiftUI
import UIKit
import AVFoundation
import VisionKit

/// صفحة مستقلة لمسح رمز دعوة شريك الرعاية قبل عرض شاشة التفويض.
struct QRInviteScannerPage: View {
    let onCodeRead: (String) -> Void
    let onDismiss: () -> Void

    @State private var isPreparingCamera = true
    @State private var isCameraReady = false
    @State private var errorMessage: String?
    @State private var hasScanned = false

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                HStack {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .frame(width: 44, height: 44)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }
                    .accessibilityLabel("إغلاق ماسح رمز QR")
                    Spacer()
                }

                Spacer(minLength: 20)

                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(JorahColor.success)
                    .padding(.bottom, 12)

                Text("مسح رمز الدعوة")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)

                Text("وجّه الكاميرا نحو رمز الربط الظاهر على هاتف المريض. بعد قراءته ستراجع تفاصيل المشاركة وتوافق عليها قبل ربط الحساب.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.bottom, 24)

                scannerContent
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)

                Spacer(minLength: 20)

                Text("لا تتم مشاركة أي بيانات قبل موافقتك في الشاشة التالية.")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                Button("العودة وإدخال الرمز يدوياً", action: onDismiss)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .task { await prepareCamera() }
    }

    @ViewBuilder
    private var scannerContent: some View {
        if !DataScannerViewController.isSupported {
            statusCard(
                symbol: "camera.slash",
                message: "هذا الجهاز لا يدعم مسح الرموز. ارجع واكتب رمز الدعوة يدوياً."
            )
        } else if isPreparingCamera {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(JorahColor.success)
                Text("جارٍ تجهيز الكاميرا…")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 320)
        } else if isCameraReady && DataScannerViewController.isAvailable {
            QRScannerView(
                onPayload: handlePayload,
                onUnavailable: { message in
                    errorMessage = message
                    isCameraReady = false
                }
            )
            .frame(height: 320)
            .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(JorahColor.success, lineWidth: 2)
                    .padding(18)
                    .allowsHitTesting(false)
            }
            .glassCard(cornerRadius: JorahMetrics.cardCornerRadius)
            .accessibilityLabel("معاينة الكاميرا لمسح رمز الدعوة")
        } else if isCameraReady {
            // الإذن ممنوح لكن مسح الرموز معطّل على مستوى النظام غالباً بسبب قيود «وقت الاستخدام»
            // (Screen Time ← قيود المحتوى والخصوصية ← الكاميرا)، لا بسبب تطبيق آخر يستخدم الكاميرا.
            VStack(spacing: 14) {
                statusCard(
                    symbol: "camera.slash",
                    message: "تعذّر تشغيل الكاميرا رغم منح الإذن. قد يكون السبب قيود «وقت الاستخدام»: الإعدادات ← وقت الاستخدام ← قيود المحتوى والخصوصية ← الكاميرا."
                )
                Button {
                    Task { await prepareCamera() }
                } label: {
                    Label("إعادة المحاولة", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.success)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
            }
        } else {
            VStack(spacing: 14) {
                statusCard(
                    symbol: "exclamationmark.camera",
                    message: errorMessage ?? "تعذّر تشغيل الكاميرا. يمكنك كتابة رمز الدعوة يدوياً."
                )
                if let settingsURL = URL(string: UIApplication.openSettingsURLString),
                   errorMessage?.contains("الكاميرا") == true {
                    Link(destination: settingsURL) {
                        Label("فتح إعدادات الكاميرا", systemImage: "gear")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                    }
                }
                Button {
                    hasScanned = false
                    errorMessage = nil
                    Task { await prepareCamera() }
                } label: {
                    Label("إعادة المحاولة", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.success)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
            }
        }
    }

    private func statusCard(symbol: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(JorahColor.warning)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 180)
        .glassCard()
    }

    @MainActor
    private func prepareCamera() async {
        isPreparingCamera = true
        defer { isPreparingCamera = false }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isCameraReady = true
        case .notDetermined:
            if await AVCaptureDevice.requestAccess(for: .video) {
                isCameraReady = true
            } else {
                errorMessage = "لم يُسمح باستخدام الكاميرا. اسمح لجرعة باستخدامها من إعدادات التطبيق، أو اكتب رمز الدعوة يدوياً."
                isCameraReady = false
            }
        case .denied, .restricted:
            errorMessage = "الكاميرا غير مسموح بها لتطبيق جرعة. اسمح باستخدامها من إعدادات التطبيق، أو اكتب رمز الدعوة يدوياً."
            isCameraReady = false
        @unknown default:
            errorMessage = "تعذّر التحقق من صلاحية الكاميرا. اكتب رمز الدعوة يدوياً."
            isCameraReady = false
        }
    }

    private func handlePayload(_ payload: String) {
        guard !hasScanned else { return }
        guard let code = InviteCode.code(fromScanned: payload) else {
            hasScanned = true
            isCameraReady = false
            errorMessage = "هذا الرمز ليس رمز دعوة صالحاً من تطبيق جرعة."
            return
        }
        hasScanned = true
        onCodeRead(code)
    }
}
