import SwiftUI

/// إجراء المكالمات: يطبّع الرقم (الأرقام العربية والمسافات والشرطات) ويفتح تطبيق الهاتف،
/// ويعيد رسالة واضحة إن تعذّر الاتصال (كما في المحاكي أو iPad بلا خدمة هاتف).
enum PhoneDialer {
    /// يحوّل أي أرقام (عربية أو غربية) إلى أرقام غربية ويُبقي علامة + فقط.
    static func normalizedDigits(_ phone: String) -> String {
        String(phone.compactMap { character -> Character? in
            if let value = character.wholeNumberValue { return Character(String(value)) }
            return character == "+" ? character : nil
        })
    }

    static func url(for phone: String) -> URL? {
        let digits = normalizedDigits(phone)
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel:\(digits)")
    }

    /// يحاول الاتصال، ويستدعي `onFailure` برسالة عربية إن لم يُقبل الرابط.
    static func call(_ phone: String, using openURL: OpenURLAction, onFailure: @escaping (String) -> Void) {
        guard let url = url(for: phone) else {
            onFailure("رقم الجوال غير صالح. عدّل الرقم من الملف الطبي أو شركاء الرعاية.")
            return
        }
        openURL(url) { accepted in
            if !accepted {
                onFailure("تعذّر فتح تطبيق الهاتف على هذا الجهاز. جرّب من iPhone حقيقي، الرقم: \(normalizedDigits(phone))")
            }
        }
    }
}
