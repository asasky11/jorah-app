import SwiftUI

/// حقل نصي لشاشة المصادقة بارتفاع 50 نقطة وأيقونة دلالية.
struct AuthTextField: View {
    let symbolName: String
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var contentType: TextContentType?
    var keyboard: KeyboardType = .default

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            TextField(placeholder, text: $text)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
                .textContentType(contentType)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .authFieldChrome()
    }
}

/// حقل كلمة مرور مع أيقونة إظهار/إخفاء بمساحة لمس 44 نقطة.
struct AuthSecureField: View {
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var contentType: TextContentType = .password

    @State private var isRevealed = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock")
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)

            // نُبقي الحقلين في الهيكل ونبدّل الظاهر منهما حتى لا يفقد النص عند التبديل.
            ZStack {
                TextField(placeholder, text: $text)
                    .opacity(isRevealed ? 1 : 0)
                    .accessibilityHidden(!isRevealed)
                SecureField(placeholder, text: $text)
                    .opacity(isRevealed ? 0 : 1)
                    .accessibilityHidden(isRevealed)
            }
            .font(.body)
            .foregroundStyle(JorahColor.textPrimary)
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            IconButton(
                symbolName: isRevealed ? "eye.slash" : "eye",
                label: isRevealed ? "إخفاء كلمة المرور" : "إظهار كلمة المرور",
                tint: JorahColor.textSecondary
            ) {
                isRevealed.toggle()
            }
            .padding(.trailing, -10)
        }
        .authFieldChrome()
    }
}

/// المظهر المشترك لحقول المصادقة: ارتفاع 50 نقطة، خلفية ناعمة، وزوايا 14 نقطة.
private struct AuthFieldChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(
                Color.primary.opacity(0.06),
                in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
            )
    }
}

private extension View {
    func authFieldChrome() -> some View {
        modifier(AuthFieldChrome())
    }
}

// MARK: - توافق الأنظمة

#if canImport(UIKit)
typealias TextContentType = UITextContentType
typealias KeyboardType = UIKeyboardType
#else
/// على macOS لا توجد لوحة مفاتيح برمجية، فنوفّر أنواعاً بديلة فارغة لتبقى الواجهة مشتركة.
typealias TextContentType = NSTextContentType
enum KeyboardType { case `default`, emailAddress, phonePad }

private extension View {
    func keyboardType(_ type: KeyboardType) -> some View { self }
    func textInputAutocapitalization(_ style: Any?) -> some View { self }
}
#endif
