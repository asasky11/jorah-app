import Foundation

/// يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
/// («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والموقع والتاريخ والوقت
/// ورابطاً مرفقاً إن وُجد (موقع على الخريطة أو رابط تأكيد).
///
/// لا توجد صيغة موحّدة واحدة؛ كل مصدر يكتب رسالته بشكل مختلف قليلاً (راجع الأمثلة الثلاثة الحقيقية
/// التي بُني عليها هذا المحلّل)، لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
/// يُستخدم أيضاً مع نص مستخرج من صورة شاشة (OCR)، لذا يتسامح مع فواصل الأسطر والرموز الزائدة.
enum MOHAppointmentSMSParser {
    struct ParsedAppointment: Equatable {
        var specialty: String
        var location: String?
        var date: Date
        /// هل ذكرت الرسالة وقتاً صريحاً؛ إن لم تذكره يبقى وقت الموعد على منتصف الليل ويُترك للمستخدم ضبطه.
        var hasTime: Bool = false
        /// رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد.
        var attachedURL: URL?
    }

    /// التخصص الافتراضي حين تحوي الرسالة تاريخ موعد دون ذكر العيادة («موعد طبي»).
    static let fallbackSpecialty = "طبي"

    private static let gregorianMonths: [String: Int] = [
        "يناير": 1, "فبراير": 2, "مارس": 3, "أبريل": 4, "إبريل": 4, "ابريل": 4, "مايو": 5,
        "يونيو": 6, "يونية": 6, "يوليو": 7, "يولية": 7, "أغسطس": 8, "اغسطس": 8,
        "سبتمبر": 9, "أكتوبر": 10, "اكتوبر": 10, "نوفمبر": 11, "ديسمبر": 12,
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12
    ]

    /// يتعرّف على رسالة موعد؛ لا شيء إن لم يحوِ النص الدلائل اللازمة (كلمة موعد + تاريخ صالح).
    static func parse(_ text: String) -> ParsedAppointment? {
        let normalized = normalize(text)
        let lowered = normalized.lowercased()
        guard normalized.contains("موعد") || lowered.contains("appointment"),
              let (date, hasTime) = extractDate(from: normalized) else { return nil }

        var specialty = fallbackSpecialty
        var location = labeledValue(#"(?:المنشأة|المنشاة|المستشفى|المركز الصحي|الموقع|المكان)"#, in: normalized)
        if let specialtyLine = extractSpecialtyLine(from: normalized) {
            let split = splitSpecialtyLocation(specialtyLine)
            specialty = split.specialty
            location = location ?? split.location
        }
        let attachedURL = firstGroup(#"(https?://[^\s]+)"#, in: normalized).flatMap { URL(string: $0) }

        return ParsedAppointment(specialty: specialty, location: location, date: date, hasTime: hasTime, attachedURL: attachedURL)
    }

    // MARK: - التخصص والموقع

    /// يجرّب أنماطاً بالترتيب الأكثر تحديداً أولاً: بعد كلمة «تخصص» صراحة (موعدي)، ثم «العيادة:»،
    /// وإلا بعد «في» حتى نهاية السطر أو كلمة «بتاريخ» (صحتي وتأكيدات التجمعات الصحية التي لا تذكر كلمة «تخصص» إطلاقاً).
    private static func extractSpecialtyLine(from text: String) -> String? {
        let end = #"(?:\s*(?:بتاريخ|التاريخ|يوم|الموافق|الساعة|في تمام)|\n|$)"#
        let candidate = firstGroup(#"تخصص\s*[:：]?\s*([^\n]+?)"# + end, in: text)
            ?? labeledValue(#"(?:العيادة|عيادة)"#, in: text)
            ?? firstGroup(#"(?:^|\s)في\s+([^\n]+?)"# + end, in: text)
        guard let candidate else { return nil }
        // لا نقبل سطراً يبدأ بتاريخ أو رقم (مثل "في 05/11/2026") كاسم عيادة.
        let cleaned = candidate.trimmingCharacters(in: CharacterSet(charactersIn: " .,:،"))
        guard let first = cleaned.first, !first.isNumber else { return nil }
        return cleaned
    }

    /// قيمة بعد عنوان صريح مثل "العيادة: الباطنية" أو "المنشأة : مستشفى الملك فهد".
    private static func labeledValue(_ label: String, in text: String) -> String? {
        guard let value = firstGroup(label + #"\s*[:：]\s*([^\n]+)"#, in: text)?
            .trimmingCharacters(in: CharacterSet(charactersIn: " .,،")),
              !value.isEmpty, !value.contains("http") else { return nil }
        return value
    }

    /// يفصل سطر "البصريات - باقدو- الدويخلة" إلى التخصص الأول والموقع (بقية الأجزاء)؛ بلا فاصل "-"
    /// يُعاد السطر كاملاً كتخصص (يراجعه المستخدم ويعدّله قبل الحفظ على أي حال).
    private static func splitSpecialtyLocation(_ line: String) -> (specialty: String, location: String?) {
        let parts = line.components(separatedBy: "-").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let first = parts.first else {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return (trimmed, nil)
        }
        let rest = parts.dropFirst().joined(separator: " - ")
        return (first, rest.isEmpty ? nil : rest)
    }

    // MARK: - التاريخ والوقت

    /// يجرّب صيغ التاريخ المعروفة: "٠٥-نوفمبر-٢٠٢٦" (موعدي)، "05/11/2026" يوم/شهر/سنة (صحتي والتجمعات)،
    /// "2026-11-05" سنة/شهر/يوم، أو "5 نوفمبر 2026". السنوات الهجرية (١٤xx) تُحوَّل من تقويم أم القرى،
    /// ويُفضَّل التاريخ الميلادي إن ذكرت الرسالة التاريخين معاً.
    private static func extractDate(from text: String) -> (Date, hasTime: Bool)? {
        let candidates = namedMonthDates(in: text) + yearFirstNumericDates(in: text) + dayFirstNumericDates(in: text)
        guard let parts = candidates.first(where: { $0.year >= 1600 }) ?? candidates.first else { return nil }

        let time = extractTime(from: text)
        var components = DateComponents()
        components.year = parts.year
        components.month = parts.month
        components.day = parts.day
        components.hour = time?.hour ?? 0
        components.minute = time?.minute ?? 0

        let calendar = Calendar(identifier: parts.year < 1600 ? .islamicUmmAlQura : .gregorian)
        guard let date = calendar.date(from: components),
              calendar.component(.day, from: date) == parts.day else { return nil }
        return (date, time != nil)
    }

    private typealias DateParts = (day: Int, month: Int, year: Int)

    /// "05-نوفمبر-2026" أو "5 نوفمبر 2026" أو "05-Nov-2026": يوم ثم اسم شهر ثم سنة.
    private static func namedMonthDates(in text: String) -> [DateParts] {
        allGroups(#"(\d{1,2})\s*[-/ ]\s*([^\d\s\-/]+)\s*[-/ ]\s*(\d{4})"#, in: text, count: 3).compactMap { groups in
            guard let day = Int(groups[0]), let year = Int(groups[2]),
                  let month = gregorianMonths[groups[1]] ?? gregorianMonths[String(groups[1].lowercased().prefix(3))],
                  (1...31).contains(day) else { return nil }
            return (day, month, year)
        }
    }

    /// "2026-11-05" أو "1448/05/12": سنة ثم شهر ثم يوم.
    private static func yearFirstNumericDates(in text: String) -> [DateParts] {
        allGroups(#"(\d{4})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})(?!\d)"#, in: text, count: 3).compactMap { groups in
            guard let year = Int(groups[0]), let month = Int(groups[1]), let day = Int(groups[2]),
                  (1...12).contains(month), (1...31).contains(day) else { return nil }
            return (day, month, year)
        }
    }

    /// "05/11/2026" أو "05-11-2026": يوم/شهر/سنة بالأرقام (الاصطلاح السعودي، وليس الأمريكي شهر/يوم/سنة).
    private static func dayFirstNumericDates(in text: String) -> [DateParts] {
        allGroups(#"(?<!\d)(\d{1,2})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{4})"#, in: text, count: 3).compactMap { groups in
            guard let day = Int(groups[0]), let month = Int(groups[1]), let year = Int(groups[2]),
                  (1...12).contains(month), (1...31).contains(day) else { return nil }
            return (day, month, year)
        }
    }

    /// "10:30 ص"، "10:30 مساءً"، "10:30 PM"، أو "14:30" بنظام ٢٤ ساعة.
    private static func extractTime(from text: String) -> (hour: Int, minute: Int)? {
        guard let groups = groups(#"(\d{1,2})\s*[:：]\s*(\d{2})(?:\s*[:：]\s*\d{2})?\s*(ص|م|am|pm|a\.m\.|p\.m\.)?"#, in: text.lowercased(), count: 3, optionalLast: true),
              var hour = Int(groups[0]), let minute = Int(groups[1]),
              (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        let isPM = ["م", "pm", "p.m."].contains(groups[2])
        let isAM = ["ص", "am", "a.m."].contains(groups[2])
        if isPM && hour < 12 { hour += 12 }
        if isAM && hour == 12 { hour = 0 }
        return (hour, minute)
    }

    // MARK: - تطبيع النص

    /// يزيل علامات الاتجاه الخفية (التي تضيفها تطبيقات الرسائل عند النسخ) والتطويل، ويوحّد الأرقام العربية
    /// والفارسية إلى لاتينية، ويحوّل الشرطات المختلفة إلى "-"؛ بدون ذلك تفشل أنماط التاريخ على نص يبدو سليماً.
    static func normalize(_ text: String) -> String {
        let invisible: Set<Character> = ["\u{200E}", "\u{200F}", "\u{061C}", "\u{200B}", "\u{200C}", "\u{200D}", "\u{FEFF}",
                                         "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}",
                                         "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", "\u{0640}"]
        let map: [Character: Character] = [
            "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4", "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
            "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4", "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9",
            "–": "-", "—": "-", "−": "-", "‐": "-", "٫": ":", "\u{00A0}": " ", "\r": "\n"
        ]
        let mapped = String(text.precomposedStringWithCompatibilityMapping.compactMap { character -> Character? in
            if invisible.contains(character) { return nil }
            return map[character] ?? character
        })
        return mapped.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - أدوات مطابقة عامة

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        groups(pattern, in: text, count: 1)?.first
    }

    /// مجموعات كل المطابقات بالترتيب؛ ليُجرَّب المرشح التالي إن لم يكن الأول تاريخاً صالحاً.
    private static func allGroups(_ pattern: String, in text: String, count: Int) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard match.numberOfRanges > count else { return nil }
            var result: [String] = []
            for index in 1...count {
                guard let swiftRange = Range(match.range(at: index), in: text) else { return nil }
                result.append(String(text[swiftRange]).trimmingCharacters(in: .whitespaces))
            }
            return result
        }
    }

    /// مجموعات المطابقة الأولى؛ مع `optionalLast` تُعاد المجموعة الأخيرة نصاً فارغاً إن لم تُطابَق.
    private static func groups(_ pattern: String, in text: String, count: Int, optionalLast: Bool = false) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > count else { return nil }
        var result: [String] = []
        for index in 1...count {
            guard let swiftRange = Range(match.range(at: index), in: text) else {
                if optionalLast && index == count { result.append(""); continue }
                return nil
            }
            result.append(String(text[swiftRange]).trimmingCharacters(in: .whitespaces))
        }
        return result
    }
}
