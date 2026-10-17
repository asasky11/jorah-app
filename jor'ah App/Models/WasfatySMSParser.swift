import Foundation

/// يتعرّف على رسائل «وصفتي» النصية المتعلقة بوصفة طبية (صدور وصفة جديدة أو تذكير بإعادة صرفها).
///
/// رسائل وصفتي الفعلية لا تذكر اسم الدواء ولا تاريخاً محدداً، فقط رمزاً مرجعياً للوصفة؛
/// لذا التعرّف هنا تنبيهي عام فقط، دون أي محاولة لربطها بدواء بعينه في جدول المريض.
enum WasfatySMSParser {
    /// إشعار وصفتي المتعرّف عليه (وصفة جديدة أو تذكير إعادة صرف)؛ الرمز المرجعي قد يغيب إن تعذّر استخراجه.
    struct RefillNotice: Identifiable, Equatable {
        var referenceCode: String?
        var id: String { referenceCode ?? "notice" }
    }

    /// يتعرّف على أي رسالة وصفتي تذكر وصفة طبية، مثل «صدرت لك وصفة عبر وصفتي» أو «حان موعد إعادة صرف الوصفة»؛
    /// لا شيء إن لم يطابق النص هذا النمط. الشرط الثاني «وصفة» عام عمداً لتغطية صيغ وصفتي المختلفة.
    static func parseRefillNotice(_ text: String) -> RefillNotice? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.contains("وصفتي") || normalized.lowercased().contains("wasfaty"),
              normalized.contains("وصفة") else { return nil }
        return RefillNotice(referenceCode: referenceCode(in: normalized))
    }

    /// يستخرج أول رمز مرجعي يبدأ بحرف ويتبعه أرقام (مثل j8318851)، كما تصيغه وصفتي.
    private static func referenceCode(in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"\b[a-zA-Z][0-9]{5,}\b"#) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), let swiftRange = Range(match.range, in: text) else { return nil }
        return String(text[swiftRange])
    }
}
