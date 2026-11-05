import SwiftUI
import AuthenticationServices

/// شاشة تسجيل الدخول وإنشاء الحساب وفق المخطط الهندسي في المواصفات:
/// زر تخطي (44×44) أعلى اليسار، شعار 48، عنوان 24 ونص فرعي 14، شريط تبديل كبسولي 44،
/// حقول 50 بتباعد 12، زر رئيسي أخضر 54 بزوايا 16، ثم زرا Apple وGoogle جنباً إلى جنب بارتفاع 48.
struct LoginView: View {
    let model: AuthModel

    @State private var mode: AuthMode = .signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var isShowingResetConfirmation = false
    @State private var shownPolicy: LegalPolicy?
    @FocusState private var focusedField: Field?

    private enum Field { case name, email, password, confirmation }

    var body: some View {
        @Bindable var model = model

        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                SkipBar { model.continueAsGuest() }

                ScrollView {
                    VStack(spacing: 20) {
                        AuthBrandHeader(mode: mode)

                        AuthModeToggle(mode: $mode)

                        VStack(spacing: 16) {
                            VStack(spacing: 12) {
                                if mode == .register {
                                    AuthTextField(symbolName: "person", placeholder: "الاسم الكامل", text: $name, contentType: .name)
                                        .focused($focusedField, equals: .name)
                                        .adaptiveTextDirection(for: name)
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                }
                                AuthTextField(symbolName: "envelope", placeholder: "البريد الإلكتروني أو رقم الجوال", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                                    .focused($focusedField, equals: .email)
                                AuthSecureField(placeholder: "كلمة المرور", text: $password, contentType: mode == .register ? .newPassword : .password)
                                    .focused($focusedField, equals: .password)
                                if mode == .register {
                                    AuthSecureField(placeholder: "تأكيد كلمة المرور", text: $confirmation, contentType: .newPassword)
                                        .focused($focusedField, equals: .confirmation)
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                }
                            }

                            if mode == .signIn {
                                // الرابط على يسار الشاشة كما في المخطط.
                                HStack {
                                    Spacer()
                                    Button("نسيت كلمة المرور؟") { requestReset() }
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(JorahColor.link)
                                        .frame(minHeight: JorahMetrics.minTouchTarget)
                                }
                                .transition(.opacity)
                            }
                        }
                        .padding(JorahMetrics.cardPadding)
                        .glassCard()

                        PrimaryButton(
                            title: mode == .signIn ? "تسجيل الدخول" : "إنشاء حساب جديد",
                            symbolName: mode == .signIn ? "door.left.hand.open" : "person.badge.plus",
                            tint: JorahColor.success,
                            height: 54,
                            cornerRadius: 16
                        ) {
                            submit()
                        }

                        OrDivider()

                        HStack(spacing: 12) {
                            SignInWithAppleButton(mode == .signIn ? .signIn : .signUp) { request in
                                model.prepareAppleRequest(request)
                            } onCompletion: { result in
                                model.handleAppleAuthorization(result)
                            }
                            .signInWithAppleButtonStyle(.black)
                            .frame(height: 48)
                            .clipShape(Capsule())

                            GoogleSignInButton { model.signInWithGoogle() }
                        }

                        AuthFooter(mode: $mode, onShowPolicy: { shownPolicy = $0 })

                        // تجربة التطبيق دون حساب ببيانات تجريبية تُحذف عند تسجيل الدخول لاحقاً.
                        Button {
                            model.continueAsGuest()
                        } label: {
                            VStack(spacing: 4) {
                                Label("تجربة التطبيق كضيف", systemImage: "person.crop.circle.dashed")
                                    .font(.headline)
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text("ببيانات تجريبية جاهزة للاستكشاف، دون حفظ سحابي أو مشاركة")
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 64)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                        .accessibilityHint("يفتح التطبيق ببيانات تجريبية دون إنشاء حساب")
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                    .animation(.spring(duration: 0.3), value: mode)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
            }
        }
        .centeredModal(item: $shownPolicy) { policy in
            PolicyWindow(policy: policy, onDismiss: { shownPolicy = nil })
        }
        .alert("تنبيه", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .alert("استعادة كلمة المرور", isPresented: $isShowingResetConfirmation) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(model.isCloudAvailable
                 ? "أرسلنا رابط إعادة التعيين إلى \(email)."
                 : "سيصلك رابط إعادة التعيين على \(email) بعد تفعيل خدمة البريد.")
        }
        .tint(JorahColor.tint)
    }

    private func submit() {
        focusedField = nil
        Task {
            switch mode {
            case .signIn:
                await model.signIn(email: email, password: password)
            case .register:
                await model.register(name: name, email: email, password: password, confirmation: confirmation)
            }
        }
    }

    private func requestReset() {
        focusedField = nil
        Task {
            if await model.requestPasswordReset(email: email) {
                isShowingResetConfirmation = true
            }
        }
    }
}

/// وضعا الشاشة في شريط التبديل.
enum AuthMode: CaseIterable, Identifiable, Equatable {
    case signIn
    case register

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .signIn: "تسجيل الدخول"
        case .register: "إنشاء حساب جديد"
        }
    }

    var symbolName: String {
        switch self {
        case .signIn: "key.fill"
        case .register: "person.badge.plus"
        }
    }
}

/// الشريط العلوي (44 نقطة) بزر «تخطي» على اليسار بمساحة لمس 44×44.
private struct SkipBar: View {
    let onSkip: () -> Void

    var body: some View {
        HStack {
            Spacer()
            Button {
                onSkip()
            } label: {
                HStack(spacing: 4) {
                    Text("تخطي")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(JorahColor.textSecondary)
                .frame(minWidth: JorahMetrics.minTouchTarget, minHeight: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("تخطي تسجيل الدخول والمتابعة كضيف")
        }
        .frame(height: JorahMetrics.minTouchTarget)
        .padding(.horizontal, JorahMetrics.screenMargin)
    }
}

/// شعار التطبيق (64×64) ثم العنوان بخط 24 والنص الفرعي بخط 14 وبينهما 12 نقطة.
private struct AuthBrandHeader: View {
    let mode: AuthMode

    var body: some View {
        VStack(spacing: 12) {
            AppLogoView(size: 64)
                .accessibilityHidden(true)

            Text(mode.title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(JorahColor.textPrimary)
                .contentTransition(.opacity)
            Text("يرجى تسجيل الدخول أو إنشاء حساب لمتابعة رعاية صحتك")
                .font(.system(size: 14))
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }
}

/// شريط تبديل كبسولي بارتفاع 44 نقطة؛ الوضع النشط بالأخضر المريمي مع توهج خفيف.
private struct AuthModeToggle: View {
    @Binding var mode: AuthMode

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AuthMode.allCases) { option in
                let isActive = option == mode
                Button {
                    withAnimation(.spring(duration: 0.3)) { mode = option }
                } label: {
                    Label(option.title, systemImage: option.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isActive ? .white : JorahColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(
                            Capsule().fill(isActive ? AnyShapeStyle(JorahColor.success) : AnyShapeStyle(.clear))
                        )
                        .shadow(color: JorahColor.success.opacity(isActive ? 0.35 : 0), radius: 8, x: 0, y: 3)
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .frame(height: 44)
        .background(Color.primary.opacity(0.06), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

/// فاصل «أو من خلال» بين الزر الرئيسي وأزرار المزودين.
private struct OrDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(JorahColor.separator).frame(height: 1)
            Text("أو من خلال")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize()
            Rectangle().fill(JorahColor.separator).frame(height: 1)
        }
    }
}

/// زر Google بشكل كبسولة زجاجية بارتفاع 48 وشعار ملون.
private struct GoogleSignInButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 8) {
                GoogleLogo()
                    .frame(width: 20, height: 20)
                Text("Google")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(JorahColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("تسجيل الدخول عبر Google")
    }
}

/// شعار Google بألوانه الأربعة مرسوماً بأقواس حول حرف G.
struct GoogleLogo: View {
    var body: some View {
        ZStack {
            Circle().trim(from: 0.0, to: 0.25).stroke(Color(hex: 0x4285F4), lineWidth: 4)
            Circle().trim(from: 0.25, to: 0.5).stroke(Color(hex: 0x34A853), lineWidth: 4)
            Circle().trim(from: 0.5, to: 0.75).stroke(Color(hex: 0xFBBC05), lineWidth: 4)
            Circle().trim(from: 0.75, to: 0.95).stroke(Color(hex: 0xEA4335), lineWidth: 4)
            Rectangle()
                .fill(Color(hex: 0x4285F4))
                .frame(width: 9, height: 4)
                .offset(x: 4.5)
        }
        .rotationEffect(.degrees(-10))
        .accessibilityHidden(true)
    }
}

/// التذييل: رابط التبديل بين الوضعين، ثم نص الخصوصية بخط 11 نقطة.
private struct AuthFooter: View {
    @Binding var mode: AuthMode
    let onShowPolicy: (LegalPolicy) -> Void

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 4) {
                Text(mode == .signIn ? "ليس لديك حساب؟" : "لديك حساب بالفعل؟")
                    .foregroundStyle(JorahColor.textSecondary)
                Button(mode == .signIn ? "إنشاء حساب جديد" : "تسجيل الدخول") {
                    withAnimation(.spring(duration: 0.3)) {
                        mode = mode == .signIn ? .register : .signIn
                    }
                }
                .foregroundStyle(JorahColor.success)
                .fontWeight(.semibold)
            }
            .font(.footnote)
            .frame(minHeight: JorahMetrics.minTouchTarget)

            Label("بياناتك مشفرة بالكامل وتخضع لسياسة الخصوصية الطبية", systemImage: "lock.fill")
                .font(.system(size: 11))
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 6) {
                Button(LegalPolicy.privacy.title) { onShowPolicy(.privacy) }
                Text("·")
                Button(LegalPolicy.terms.title) { onShowPolicy(.terms) }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)
        }
    }
}

#Preview("الوضع الداكن") {
    LoginView(model: AuthModel(defaults: UserDefaults(suiteName: "preview") ?? .standard))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    LoginView(model: AuthModel(defaults: UserDefaults(suiteName: "preview") ?? .standard))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}
