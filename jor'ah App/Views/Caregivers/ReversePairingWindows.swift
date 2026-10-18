import SwiftUI

/// الربط العكسي (مواصفة وضع مقدم الرعاية ٣.٠): هاتف الشريك يولّد رمز QR آمناً، والمريض يمسحه بكاميرا جواله
/// فيُربط الجهازان فوراً. تنافس الربط التقليدي (المريض يولّد والشريك يمسح) ولا يلغيه.

// MARK: - جهة الشريك: عرض الرمز

/// نافذة على هاتف الشريك: رمز QR صالح عشر دقائق، وتنتظر مسح المريض له ثم تربطه تلقائياً.
struct CaregiverCodeWindow: View {
    let caregiverUID: String?
    let caregiverName: String
    let onLinked: (LinkedPatient) -> Void
    let onDismiss: () -> Void

    @Environment(LocationShareService.self) private var share: LocationShareService?
    @State private var invite: InviteCode?
    @State private var errorMessage: String?
    @State private var linkedName: String?

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "رمزي ليمسحه المريض", onCancel: onDismiss)

            VStack(spacing: JorahMetrics.cardSpacing) {
                if let linkedName {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(JorahColor.success)
                        Text("تم الربط مع \(linkedName)")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("سيصلك موقعه وجدول أدويته وتنبيهاته تلقائياً.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .multilineTextAlignment(.center)
                        PrimaryButton(title: "فتح شاشة المتابعة", symbolName: "figure.walk.motion", tint: JorahColor.success, height: 48) { onDismiss() }
                    }
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()
                } else if let invite {
                    FormCard(title: "اطلب من المريض مسح هذا الرمز", symbolName: "qrcode", tint: JorahColor.appointment) {
                        Text("على هاتف المريض: ملفي ← شركاء الرعاية ← «مسح رمز القريب». يُربط الجهازان فوراً دون كتابة.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, 8)
                        InviteShareTabs(invite: invite)
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("بانتظار مسح المريض للرمز…")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                } else if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.alert)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(JorahMetrics.cardPadding)
                        .glassCard()
                } else {
                    ProgressView("جارٍ إنشاء الرمز…")
                        .frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .task { await createAndWait() }
        .tint(JorahColor.tint)
    }

    private func createAndWait() async {
        guard let share, share.isAvailable else {
            errorMessage = "المزامنة السحابية غير مفعّلة على هذا الجهاز."
            return
        }
        guard let caregiverUID else {
            errorMessage = "سجّل الدخول بحسابك أولاً ليُربط المريض بك."
            return
        }
        let code = InviteCode.generate()
        do {
            try await share.registerCaregiverInvite(code, caregiverUID: caregiverUID, caregiverName: caregiverName)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            return
        }
        invite = code
        for await redemption in share.caregiverInviteRedemptionUpdates(code: code.code) {
            guard let redemption else { continue }
            let patient = LinkedPatient(uid: redemption.patientUID, name: redemption.patientName, code: code.code, linkedAt: .now)
            withAnimation(.spring(duration: 0.35)) { linkedName = redemption.patientName }
            onLinked(patient)
            break
        }
    }
}

// MARK: - جهة المريض: مسح رمز الشريك

/// على هاتف المريض: مسح رمز QR الذي يعرضه القريب، فيُضاف شريكاً نشطاً فوراً.
struct ScanCaregiverCodeWindow: View {
    let patientUID: String?
    let patientName: String
    let onAccepted: (LocationShareService.AcceptedCaregiver) -> Void
    let onDismiss: () -> Void

    @Environment(LocationShareService.self) private var share: LocationShareService?
    @State private var isShowingScanner = false
    @State private var code = ""
    @State private var isAccepting = false
    @State private var errorMessage: String?
    @State private var acceptedName: String?

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "مسح رمز القريب", onCancel: onDismiss)

            VStack(spacing: JorahMetrics.cardSpacing) {
                if let acceptedName {
                    VStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 56))
                            .foregroundStyle(JorahColor.success)
                        Text("أصبح \(acceptedName) شريك رعايتك")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .multilineTextAlignment(.center)
                        Text("سيصله موقعك وجدول أدويتك وتنبيهاتك تلقائياً. يمكنك ضبط تنبيهاته من بطاقته.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .multilineTextAlignment(.center)
                        PrimaryButton(title: "تم", symbolName: "checkmark", tint: JorahColor.success, height: 48) { onDismiss() }
                    }
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()
                } else {
                    FormCard(title: "وجّه الكاميرا إلى رمز القريب", symbolName: "qrcode.viewfinder", tint: JorahColor.appointment) {
                        Text("يفتح قريبك «رمزي ليمسحه المريض» من شركاء الرعاية في هاتفه، ثم تمسح الرمز هنا. لا حاجة لكتابة أي شيء.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        PrimaryButton(title: isAccepting ? "جارٍ الربط…" : "فتح الكاميرا", symbolName: "camera.viewfinder", tint: JorahColor.appointment, height: 52) {
                            isShowingScanner = true
                        }
                        .disabled(isAccepting)
                        .padding(.top, 10)
                        FormDivider()
                        IconTextField(symbolName: "number", placeholder: "أو الصق الرمز / الرابط", text: $code)
                        Button {
                            Task { await accept(code) }
                        } label: {
                            Label("ربط بالرمز المكتوب", systemImage: "link")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.tint)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                        }
                        .buttonStyle(.pressable)
                        .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty || isAccepting)
                        if let errorMessage {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.alert)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .fullScreenCover(isPresented: $isShowingScanner) {
            QRInviteScannerPage(
                onCodeRead: { scanned in
                    isShowingScanner = false
                    Task { await accept(scanned) }
                },
                onDismiss: { isShowingScanner = false }
            )
        }
        .tint(JorahColor.tint)
    }

    private func accept(_ raw: String) async {
        guard let share else {
            errorMessage = "المزامنة السحابية غير مفعّلة على هذا الجهاز."
            return
        }
        isAccepting = true
        defer { isAccepting = false }
        do {
            let accepted = try await share.acceptCaregiverInvite(code: raw, patientUID: patientUID, patientName: patientName)
            withAnimation(.spring(duration: 0.35)) { acceptedName = accepted.caregiverName }
            onAccepted(accepted)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
