import Foundation
import NetworkExtension

/// يقرأ اسم شبكة الواي فاي الحالية لمطابقتها مع شبكة المنزل المحفوظة، فتُهمل قفزات GPS الكاذبة
/// بينما الجهاز ما زال متصلاً بواي فاي البيت.
enum HomeWiFiService {
    /// يعيد SSID الشبكة الحالية، أو `nil` إن لم يكن هناك اتصال واي فاي أو تعذّرت القراءة.
    /// لا يعمل على المحاكي؛ يحتاج اختباراً على جهاز فعلي متصل فعلاً بالمنزل.
    static func currentSSID() async -> String? {
        await withCheckedContinuation { continuation in
            NEHotspotNetwork.fetchCurrent { network in
                continuation.resume(returning: network?.ssid)
            }
        }
    }

    static func matches(current: String?, saved: String?) -> Bool {
        guard let current, let saved, !saved.isEmpty else { return false }
        return current == saved
    }
}
