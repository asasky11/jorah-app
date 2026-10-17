import SwiftUI

/// شاشة القفل التي تغطي التطبيق حتى ينجح التحقق بـ Face ID أو رمز الجهاز،
/// وتعمل أيضاً حاجباً للمحتوى عندما يكون التطبيق غير نشط.
struct LockScreenView: View {
    let lock: AppLockService
    /// حجب فقط (التطبيق غير نشط) دون أزرار أو طلب مصادقة.
    let isShieldOnly: Bool

    var body: some View {
        ZStack {
            AmbientBackground()
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                AppLogoView(size: 88)
                    .shadow(color: .black.opacity(0.15), radius: 14, y: 6)
                Text("جرعة")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)

                if !isShieldOnly {
                    Text("التطبيق مقفل لحماية بياناتك الصحية")
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)

                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        Label("فتح بـ \(lock.biometry.title)", systemImage: lock.biometry.symbolName)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: 280)
                            .frame(height: 54)
                            .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                    .disabled(lock.isAuthenticating)
                    .padding(.top, 8)

                    if let message = lock.errorMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(JorahColor.alert)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .transition(.opacity)
                    }
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .animation(.spring(duration: 0.3), value: lock.errorMessage)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isShieldOnly ? "جرعة" : "التطبيق مقفل")
    }
}

#Preview {
    LockScreenView(lock: AppLockService(defaults: UserDefaults(suiteName: "preview") ?? .standard), isShieldOnly: false)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
