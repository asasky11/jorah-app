import Foundation

/// يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
/// («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والموقع والتاريخ والوقت
/// ورابطاً مرفقاً إن وُجد (موقع على الخريطة أو رابط تأكيد).
///
/// لا توجد صيغة موحّدة واحدة؛ كل مصدر يكتب رسالته بشكل مختلف قليلاً (راجع الأمثلة الثلاثة الحقيقية
/// التي بُني عليها هذا المحلّل)، لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
enum MOHAppointmentSMSParser {
    struct ParsedAppointment: Equatable {
        var specialty: String
        var location: String?
        var date: Date
        /// رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد.
        var attachedURL: URL?
    }

    private static let arabicGregorianMonths: [String: Int] = [
        "يناير": 1, "فبراير": 2, "مارس": 3, "أبريل": 4, "إبريل": 4, "مايو": 5,
        "يونيو": 6, "يونية": 6, "يوليو": 7, "يولية": 7, "أغسطس": 8,
        "سبتمبر": 9, "أكتوبر": 10, "نوفمبر": 11, "ديسمبر": 12
    ]

    /// يتعرّف على رسالة موعد؛ لا شيء إن لم يحوِ النص الدلائل اللازمة (موعد + تخصص/موقع + تاريخ صالح).
    static func parse(_ text: String) -> ParsedAppointment? {
        let normalized = normalizeDigits(text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard normalized.contains("موعد"),
              let specialtyLine = extractSpecialtyLine(from: normalized),
              let date = extractDate(from: normalized) else { return nil }

        let (specialty, location) = splitSpecialtyLocation(specialtyLine)
        let attachedURL = firstGroup(#"(https?://\S+)"#, in: normalized).flatMap { URL(string: $0) }

        return ParsedAppointment(specialty: specialty, location: location, date: date, attachedURL: attachedURL)
    }

    // MARK: - التخصص والموقع

    /// يجرّب أنماطاً بالترتيب الأكثر تحديداً أولاً: بعد كلمة «تخصص» صراحة (موعدي)، وإلا بعد «في» حتى
    /// نهاية السطر أو كلمة «بتاريخ» (صحتي وتأكيدات التجمعات الصحية التي لا تذكر كلمة «تخصص» إطلاقاً).
    private static func extractSpecialtyLine(from text: String) -> String? {
        firstGroup(#"تخصص\s*([^\n]+)"#, in: text)
            ?? firstGroup(#"في\s+([^\n]+?)(?:\s*بتاريخ|\n|$)"#, in: text)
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

    /// يجرّب صيغتي التاريخ المعروفتين: "٠٥-نوفمبر-٢٠٢٦" (موعدي)، أو "05/11/2026" يوم/شهر/سنة (صحتي والتجمعات الصحية).
    private static func extractDate(from text: String) -> Date? {
        guard let (day, month, year) = extractDashedArabicMonthDate(from: text)
            ?? extractSlashNumericDate(from: text) else { return nil }

        var hour = 0
        var minute = 0
        if let timeGroups = groups(#"(\d{1,2}):(\d{2})\s*([صم])"#, in: text, count: 3) {
            hour = Int(timeGroups[0]) ?? 0
            minute = Int(timeGroups[1]) ?? 0
            switch timeGroups[2] {
            case "م" where hour != 12: hour += 12
            case "ص" where hour == 12: hour = 0
            default: break
            }
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return Calendar(identifier: .gregorian).date(from: components)
    }

    /// "٠٥-نوفمبر-٢٠٢٦": يوم - اسم شهر عربي - سنة.
    private static func extractDashedArabicMonthDate(from text: String) -> (day: Int, month: Int, year: Int)? {
        guard let groups = groups(#"(\d{1,2})\s*-\s*([^\d\s-]+)\s*-\s*(\d{4})"#, in: text, count: 3),
              let day = Int(groups[0]), let month = arabicGregorianMonths[groups[1]], let year = Int(groups[2])
        else { return nil }
        return (day, month, year)
    }

    /// "05/11/2026": يوم/شهر/سنة بالأرقام (الاصطلاح السعودي، وليس الأمريكي شهر/يوم/سنة).
    private static func extractSlashNumericDate(from text: String) -> (day: Int, month: Int, year: Int)? {
        guard let groups = groups(#"(\d{1,2})/(\d{1,2})/(\d{4})"#, in: text, count: 3),
              let day = Int(groups[0]), let month = Int(groups[1]), let year = Int(groups[2]),
              (1...12).contains(month)
        else { return nil }
        return (day, month, year)
    }

    /// يحوّل الأرقام العربية (٠-٩) إلى لاتينية لتسهيل الاستخراج.
    private static func normalizeDigits(_ text: String) -> String {
        let map: [Character: Character] = [
            "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
            "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9"
        ]
        return String(text.map { map[$0] ?? $0 })
    }

    // MARK: - أدوات مطابقة عامة

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        groups(pattern, in: text, count: 1)?.first
    }

    private static func groups(_ pattern: String, in text: String, count: Int) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > count else { return nil }
        var result: [String] = []
        for index in 1...count {
            guard let swiftRange = Range(match.range(at: index), in: text) else { return nil }
            result.append(String(text[swiftRange]).trimmingCharacters(in: .whitespaces))
        }
        return result
    }
}
