import SwiftUI
import AuthenticationServices

/// نافذة وسطية لحذف الحساب نهائياً: تشرح ما سيُحذف، وتطلب إقراراً صريحاً، ثم تعيد التحقق من الهوية
/// بطريقة دخول المستخدم (كلمة المرور للبريد، زر Apple، أو نافذة Google) قبل أي حذف.
struct DeleteAccountWindow: View {
    let auth: AuthModel
    /// ينفّذ الحذف الفعلي ويعيد نجاحه؛ يملكه الاستدعاء لأنه يحتاج بيانات خارج النموذج (المرضى المرتبطون، نسخة iCloud).
    let onConfirm: (_ password: String?, _ apple: ASAuthorization?) async -> Bool
    let onDismiss: () -> Void

    @State private var hasAcknowledged = false
    @State private var password = ""
    @State private var isWorking = false

    private var provider: AuthModel.Provider? { auth.account?.provider }
    private var needsPassword: Bool { provider == .email && auth.isCloudAvailable && auth.account?.firebaseUID != nil }
    private var needsApple: Bool { provider == .apple && auth.isCloudAvailable && auth.account?.firebaseUID != nil }
    private var canDelete: Bool { hasAcknowledged && !isWorking && (!needsPassword || !password.isEmpty) }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "حذف الحساب", onCancel: onDismiss)

            FitOrScroll {
                VStack(alignment: .leading, spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "ما الذي سيُحذف؟", symbolName: "trash.fill", tint: JorahColor.alert) {
                        VStack(alignment: .leading, spacing: 8) {
                            bullet("حسابك وبياناتك السحابية كلها: الأدوية والمواعيد والملف الطبي والأعراض والقياسات.")
                            bullet("ارتباطك بشركاء الرعاية، ومشاركة موقعك وجدولك معهم.")
                            bullet("كل ما على هذا الجهاز من بيانات التطبيق، ونسخة iCloud الاحتياطية إن وُجدت.")
                            Label("الحذف نهائي ولا يمكن التراجع عنه أو استعادة البيانات.", systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(JorahColor.alert)
                                .padding(.top, 4)
                        }
                    }

                    Toggle(isOn: $hasAcknowledged) {
                        Text("أفهم أن الحذف نهائي وأرغب في المتابعة")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                    }
                    .tint(JorahColor.alert)

                    if needsPassword {
                        FormCard(title: "تأكيد الهوية", symbolName: "lock.fill", tint: JorahColor.tint) {
                            SecureField("كلمة المرور", text: $password)
                                .textContentType(.password)
                                .padding(12)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    if let message = auth.errorMessage {
                        Text(message)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            confirmArea
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
        .onAppear { auth.errorMessage = nil }
    }

    // MARK: - زر التأكيد حسب طريقة الدخول

    @ViewBuilder
    private var confirmArea: some View {
        if isWorking {
            ProgressView("جارٍ حذف الحساب…")
                .frame(maxWidth: .infinity, minHeight: 52)
        } else if needsApple {
            // Apple تشترط تفويضاً جديداً؛ الزر نفسه هو التأكيد.
            SignInWithAppleButton(.continue) { request in
                auth.errorMessage = nil
                auth.prepareAppleRequest(request)
            } onCompletion: { result in
                guard case .success(let authorization) = result else { return }
                run(apple: authorization)
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 52)
            .disabled(!hasAcknowledged)
            .opacity(hasAcknowledged ? 1 : 0.4)
        } else {
            PrimaryButton(title: "حذف حسابي نهائياً", symbolName: "trash", tint: JorahColor.alert) {
                run(apple: nil)
            }
            .disabled(!canDelete)
        }
    }

    private func run(apple: ASAuthorization?) {
        guard hasAcknowledged else { return }
        isWorking = true
        auth.errorMessage = nil
        Task {
            let succeeded = await onConfirm(needsPassword ? password : nil, apple)
            isWorking = false
            if !succeeded { password = "" }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(JorahColor.alert).frame(width: 6, height: 6).padding(.top, 7)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
