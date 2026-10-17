import Foundation
import LocalAuthentication
import Observation

/// قفل التطبيق بـ Face ID أو Touch ID مع الرجوع إلى رمز الجهاز.
///
/// يُقفل عند الإقلاع وعند العودة من الخلفية إن كان الخيار مفعّلاً، ويحجب المحتوى في منتقي التطبيقات.
@Observable
final class AppLockService {
    enum Biometry: Equatable {
        case none, faceID, touchID, opticID

        var title: String {
            switch self {
            case .faceID: "Face ID"
            case .touchID: "Touch ID"
            case .opticID: "Optic ID"
            case .none: "رمز الجهاز"
            }
        }

        var symbolName: String {
            switch self {
            case .faceID: "faceid"
            case .touchID: "touchid"
            case .opticID: "opticid"
            case .none: "lock.fill"
            }
        }
    }

    private(set) var isLocked: Bool
    /// التطبيق غير نشط (منتقي التطبيقات، مركز التحكم): يُحجب المحتوى دون طلب مصادقة.
    private(set) var isShielded = false
    private(set) var isAuthenticating = false
    private(set) var errorMessage: String?

    /// يبدأ مقفلاً إن كان الخيار مفعّلاً في التفضيلات المحفوظة، حتى لا يظهر المحتوى قبل أول تحقق.
    init(defaults: UserDefaults = .standard) {
        if let data = defaults.data(forKey: "jorah.settings"),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            isLocked = settings.appLockWithBiometrics
        } else {
            isLocked = false
        }
    }

    /// نوع المصادقة الحيوية المتاح على الجهاز.
    var biometry: Biometry {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return .none }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .none
        }
    }

    /// هل يمكن التحقق أصلاً (بصمة أو وجه أو رمز جهاز)؟
    var canAuthenticate: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lock() {
        isLocked = true
    }

    func setShielded(_ shielded: Bool) {
        isShielded = shielded
    }

    /// يطلب المصادقة ويفتح التطبيق عند نجاحها.
    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        if await authenticate(reason: "فتح تطبيق جرعة لعرض أدويتك وبياناتك الصحية") {
            isLocked = false
            errorMessage = nil
        }
    }

    /// تحقق واحد قبل تفعيل الخيار من الإعدادات، حتى لا يُقفل المستخدم على نفسه.
    func verifyBeforeEnabling() async -> Bool {
        await authenticate(reason: "تأكيد تفعيل قفل تطبيق جرعة")
    }

    private func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "إلغاء"
        context.localizedFallbackTitle = "استخدام رمز الجهاز"
        var evaluationError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) else {
            errorMessage = Self.message(for: evaluationError)
            return false
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            let code = (error as? LAError)?.code
            // إلغاء المستخدم أو النظام ليس خطأً يستحق رسالة.
            if code == .userCancel || code == .appCancel || code == .systemCancel {
                errorMessage = nil
            } else {
                errorMessage = Self.message(for: error as NSError)
            }
            return false
        }
    }

    private static func message(for error: NSError?) -> String {
        guard let error, let code = LAError.Code(rawValue: error.code) else { return "تعذّر التحقق. أعد المحاولة." }
        switch code {
        case .biometryNotEnrolled: return "لم يُسجَّل Face ID أو Touch ID على هذا الجهاز. سجّله من إعدادات النظام أو استخدم رمز الجهاز."
        case .biometryNotAvailable: return "المصادقة الحيوية غير متاحة على هذا الجهاز."
        case .passcodeNotSet: return "لا يوجد رمز قفل للجهاز. عيّن رمزاً من إعدادات النظام لتفعيل قفل التطبيق."
        case .biometryLockout: return "أُغلق Face ID مؤقتاً بعد محاولات فاشلة. استخدم رمز الجهاز."
        case .authenticationFailed: return "لم يُتعرف عليك. أعد المحاولة."
        default: return error.localizedDescription
        }
    }
}
