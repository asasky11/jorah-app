import Foundation
import Observation

/// رمز ربط وصل عبر رابط `jorah://invite/CODE` (من مسح QR بكاميرا iPhone أو رسالة)، بانتظار عرضه.
struct PendingInviteCode: Identifiable, Equatable {
    let code: String
    var id: String { code }
}

/// يستقبل روابط الدعوة التي تفتح التطبيق ويحتفظ بها حتى يعرضها الجذر بعد تسجيل الدخول.
@Observable
final class InviteLinkRouter {
    static let shared = InviteLinkRouter()

    var pending: PendingInviteCode?

    private init() {}

    /// يحاول قراءة رمز ربط من الرابط؛ يعيد ما إذا كان الرابط يخص الدعوات.
    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "jorah" else { return false }
        if let code = InviteCode.code(fromScanned: url.absoluteString) {
            pending = PendingInviteCode(code: code)
        }
        return true
    }
}
