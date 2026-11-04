import Foundation

/// يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
/// («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والطبيب والموقع والتاريخ والوقت
/// ورابطاً مرفقاً إن وُجد (موقع على الخريطة أو رابط تأكيد).
///
/// لا توجد صيغة موحّدة واحدة؛ كل مصدر يكتب رسالته بشكل مختلف قليلاً (راجع الأمثلة الثلاثة الحقيقية
/// التي بُني عليها هذا المحلّل)، لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
/// يُستخدم أيضاً مع نص مستخرج من صورة شاشة (OCR)، مثل شاشة «تفاصيل الموعد» في صحتي حيث يأتي كل عنوان
/// («المنشأة»، «العيادة:»، «الطبيب»…) في سطر وقيمته في السطر التالي.
///
/// الموقع يبقى اسم المكان المقصود فقط، لأنه يُفتح في الخرائط ويُستخدم لرصد الوصول؛ وما سواه من تفاصيل
/// ثانوية (نوع الموعد، رمزه، اسم المراجع، الرابط) يذهب إلى الملاحظات.
/// النسخة المقابلة في تطبيق أندرويد: mobile/src/lib/appointmentSMS.ts — أي تغيير هنا يُنقل إليها.
nonisolated enum MOHAppointmentSMSParser {
    struct ParsedAppointment: Equatable {
        var specialty: String
        /// اسم الطبيب كما ورد («د. محمد القحطاني»)، إن ذُكر.
        var doctor: String?
        /// اسم المكان المقصود فقط (المستشفى أو المركز وحيّه)، أو رابط خرائط إن لم يُذكر اسم.
        var location: String?
        var date: Date
        /// هل ذكرت الرسالة وقتاً صريحاً؛ إن لم تذكره يبقى وقت الموعد على منتصف الليل ويُترك للمستخدم ضبطه.
        var hasTime: Bool = false
        /// رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد.
        var attachedURL: URL?
        /// تفاصيل ثانوية لحقل الملاحظات (نوع الموعد، رمزه، اسم المراجع، والرابط إن لم يكن هو الموقع).
        var notes: String?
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

        let fields = labeledFields(in: normalized)
        var specialty = fallbackSpecialty
        var location = fields[.location] ?? labeledValue("(?:\(locationLabels))", in: normalized)
        if let clinic = fields[.clinic] {
            specialty = clinic
        } else if let specialtyLine = extractSpecialtyLine(from: normalized) {
            let split = splitSpecialtyLocation(specialtyLine)
            specialty = split.specialty
            location = location ?? split.location
        }
        location = location.flatMap(cleanLocation)
        let doctor = fields[.doctor]
            ?? firstGroup(#"مع\s+((?:الدكتورة|الدكتور|د\s*\.)\s*[^\n،,]+?)(?=\s+في\s|\s*[،,]|"# + fieldEnd + ")", in: normalized)
                .flatMap(cutAtFieldEnd)

        let attachedURL = firstGroup(#"(https?://[^\s]+)"#, in: normalized).flatMap { URL(string: $0) }
        // رابط الخرائط يصلح موقعاً حين لا تذكر الرسالة اسم المكان؛ وإلا يبقى في الملاحظات.
        if location == nil, let url = attachedURL?.absoluteString, isMapsLink(url) { location = url }

        var notes: [String] = []
        if let type = fields[.type] { notes.append("نوع الموعد: \(type)") }
        if let code = fields[.code] { notes.append("رمز الموعد: \(code)") }
        if let patient = fields[.patient] { notes.append("المراجع: \(patient)") }
        if let url = attachedURL?.absoluteString, url != location { notes.append("رابط من الرسالة: \(url)") }

        return ParsedAppointment(specialty: specialty, doctor: doctor, location: location, date: date, hasTime: hasTime,
                                 attachedURL: attachedURL, notes: notes.isEmpty ? nil : notes.joined(separator: "، "))
    }

    // MARK: - الحقول المعنونة (صورة شاشة صحتي)

    private enum Field { case location, clinic, doctor, type, code, patient, other }

    private static let locationLabels = "المنشأة|المنشاة|المستشفى|المركز الصحي|الموقع|المكان|العنوان|مكان الموعد"

    /// العناوين المعروفة، الأطول أولاً حيث يتداخل عنوانان. `other` عنوان بلا قيمة نحتاجها، يُعرَّف فقط
    /// كي لا يُؤخذ سطره قيمةً لعنوان قبله.
    private static let fieldLabels: [(Field, String)] = [
        (.location, locationLabels),
        (.clinic, "العيادة|عيادة|القسم"),
        (.doctor, "اسم الطبيب|الطبيبة|الطبيب|الدكتورة|الدكتور"),
        (.type, "نوع الموعد|نوع الزيارة"),
        (.code, "رمز الموعد|رقم الموعد|رقم الحجز|رمز الحجز"),
        (.patient, "اسم المراجع|المراجع|اسم المريض|المريض"),
        (.other, "التاريخ والوقت|تاريخ الموعد|التاريخ|الوقت|حالة الموعد|الحالة")
    ]

    /// يقرأ "العنوان: القيمة" في سطر واحد، أو العنوان وحده في سطر وقيمته في السطر التالي.
    private static func labeledFields(in text: String) -> [Field: String] {
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var result: [Field: String] = [:]
        for (index, line) in lines.enumerated() {
            guard let (field, inline) = labelMatch(line), field != .other, result[field] == nil else { continue }
            var value = inline
            if value == nil, index + 1 < lines.count, labelMatch(lines[index + 1]) == nil {
                value = lines[index + 1]
            }
            if let cleaned = value.flatMap(cutAtFieldEnd) { result[field] = cleaned }
        }
        return result
    }

    /// العنوان الذي يبدأ به السطر وقيمته المضمّنة إن وُجدت؛ لا شيء إن لم يكن السطر سطر عنوان.
    /// بلا نقطتين يُقبل العنوان فقط إن كان وحده في سطره، كي لا يُقطع اسم مثل «المستشفى التخصصي».
    private static func labelMatch(_ line: String) -> (Field, String?)? {
        for (field, labels) in fieldLabels {
            guard let regex = try? NSRegularExpression(pattern: #"^(?:"# + labels + #")\s*([:：])?\s*(.*)$"#),
                  let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let restRange = Range(match.range(at: 2), in: line) else { continue }
            let hasColon = match.range(at: 1).location != NSNotFound
            let rest = String(line[restRange]).trimmingCharacters(in: .whitespaces)
            // بقايا التعرف الضوئي بعد العنوان (مثل "العيادة:V") ليست قيمة.
            if firstGroup(#"^([^ء-ي\d]{0,2})$"#, in: rest) != nil { return (field, nil) }
            if hasColon { return (field, rest) }
        }
        return nil
    }

    // MARK: - التخصص والموقع

    /// نهاية حقل داخل جملة: كلمة تبدأ حقلاً آخر (التاريخ أو الوقت) أو نهاية السطر.
    private static let fieldEnd = #"(?:\s*(?:بتاريخ|التاريخ|يوم|الموافق|الساعة|في تمام)|\n|$)"#

    /// يقطع القيمة عند أول كلمة تبدأ حقلاً آخر أو تعليمات، ويزيل علامات الترقيم من طرفيها.
    private static func cutAtFieldEnd(_ value: String) -> String? {
        let stops = #"(?:بتاريخ|التاريخ|يوم\s|الموافق|الساعة|في تمام|رقم الموعد|رمز الموعد|رقم الحجز|يرجى|نرجو|الرجاء|للاستفسار|لإلغاء|لالغاء|للإلغاء|للتأكيد|لتأكيد|https?://|\n)"#
        var cut = value
        if let regex = try? NSRegularExpression(pattern: stops),
           let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
           let range = Range(match.range, in: value) {
            cut = String(value[..<range.lowerBound])
        }
        let trimmed = cut.trimmingCharacters(in: CharacterSet(charactersIn: " .,:،-()"))
        return trimmed.isEmpty ? nil : trimmed
    }

    /// الموقع اسم المكان فقط: يُقطع عند بداية حقل آخر، ويُرفض إن بقي فيه تاريخ أو وقت أو كان أطول من عنوان معقول.
    private static func cleanLocation(_ raw: String) -> String? {
        guard let cut = cutAtFieldEnd(raw), cut.count <= 80,
              firstGroup(#"(\d{1,2}\s*[:：]\s*\d{2}|\d{1,4}\s*[/\-.]\s*\d{1,2}\s*[/\-.]\s*\d{1,4})"#, in: cut) == nil
        else { return nil }
        return cut
    }

    private static func isMapsLink(_ url: String) -> Bool {
        let lowered = url.lowercased()
        return lowered.contains("maps") || lowered.contains("goo.gl")
    }

    /// يجرّب أنماطاً بالترتيب الأكثر تحديداً أولاً: بعد كلمة «تخصص» صراحة (موعدي)، وإلا بعد «في» حتى نهاية
    /// السطر أو كلمة «بتاريخ» (صحتي وتأكيدات التجمعات الصحية التي لا تذكر كلمة «تخصص» إطلاقاً).
    /// «العيادة» المعنونة تُقرأ قبل ذلك في `labeledFields`.
    private static func extractSpecialtyLine(from text: String) -> String? {
        let candidate = firstGroup(#"تخصص\s*[:：]?\s*([^\n]+?)"# + fieldEnd, in: text)
            ?? firstGroup(#"(?:^|\s)في\s+([^\n]+?)"# + fieldEnd, in: text)
        guard let candidate else { return nil }
        // لا نقبل سطراً يبدأ بتاريخ أو رقم (مثل "في 05/11/2026") ولا بعنوان حقل آخر (مثل "في المكان: …") كاسم عيادة.
        let cleaned = candidate.trimmingCharacters(in: CharacterSet(charactersIn: " .,:،"))
        guard let first = cleaned.first, !first.isNumber, labelMatch(cleaned) == nil else { return nil }
        return cleaned
    }

    /// قيمة بعد عنوان صريح في وسط سطر، مثل "موعدك في المنشأة: مستشفى الملك فهد".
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
    /// "2026-11-05" سنة/شهر/يوم، أو "5 نوفمبر, 2026". السنوات الهجرية (١٤xx) تُحوَّل من تقويم أم القرى،
    /// ويُفضَّل التاريخ الميلادي إن ذكرت الرسالة التاريخين معاً.
    private static func extractDate(from text: String) -> (Date, hasTime: Bool)? {
        let candidates = namedMonthDates(in: text) + yearFirstNumericDates(in: text) + dayFirstNumericDates(in: text)
        guard let parts = candidates.first(where: { $0.year >= 1600 }) ?? candidates.first else { return nil }

        let time = extractTime(from: text, dateLine: line(in: text, at: parts.offset))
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

    /// `offset`: موضع آخر حرف من التاريخ في النص (UTF-16)، لمعرفة سطره والبحث عن الوقت فيه أولاً.
    private typealias DateParts = (day: Int, month: Int, year: Int, offset: Int)

    /// "05-نوفمبر-2026" أو "5 نوفمبر, 2026" أو "05-Nov-2026": يوم ثم اسم شهر ثم سنة. إن لم تتبع السنة الشهر مباشرة
    /// تؤخذ أول سنة في بقية السطر، لأن التعرف الضوئي يخلط ترتيب "05 نوفمبر, 2026 , (10:00 ص" إلى "05 نوفمبر 10:00) 2026 ص".
    private static func namedMonthDates(in text: String) -> [DateParts] {
        let nsText = text as NSString
        return allMatches(#"(?<!\d)(\d{1,2})\s*[-/ ]\s*([^\d\s\-/,،()]+)"#, in: text, count: 2).compactMap { groups, range in
            guard let day = Int(groups[0]), (1...31).contains(day),
                  let month = gregorianMonths[groups[1]] ?? gregorianMonths[String(groups[1].lowercased().prefix(3))] else { return nil }
            let after = nsText.substring(from: NSMaxRange(range))
            let restOfLine = after.components(separatedBy: "\n").first ?? ""
            guard let year = (firstGroup(#"\A\s*[-/ ,،]?\s*(\d{4})(?!\d)"#, in: after)
                ?? firstGroup(#"(?<!\d)((?:1[34]|20)\d{2})(?!\d)"#, in: restOfLine)).flatMap(Int.init) else { return nil }
            return (day, month, year, NSMaxRange(range) - 1)
        }
    }

    /// "2026-11-05" أو "1448/05/12": سنة ثم شهر ثم يوم.
    private static func yearFirstNumericDates(in text: String) -> [DateParts] {
        allMatches(#"(\d{4})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})(?!\d)"#, in: text, count: 3).compactMap { groups, range in
            guard let year = Int(groups[0]), let month = Int(groups[1]), let day = Int(groups[2]),
                  (1...12).contains(month), (1...31).contains(day) else { return nil }
            return (day, month, year, NSMaxRange(range) - 1)
        }
    }

    /// "05/11/2026" أو "05-11-2026": يوم/شهر/سنة بالأرقام (الاصطلاح السعودي، وليس الأمريكي شهر/يوم/سنة).
    private static func dayFirstNumericDates(in text: String) -> [DateParts] {
        allMatches(#"(?<!\d)(\d{1,2})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{4})"#, in: text, count: 3).compactMap { groups, range in
            guard let day = Int(groups[0]), let month = Int(groups[1]), let year = Int(groups[2]),
                  (1...12).contains(month), (1...31).contains(day) else { return nil }
            return (day, month, year, NSMaxRange(range) - 1)
        }
    }

    private static func line(in text: String, at offset: Int) -> String {
        let nsText = text as NSString
        return nsText.substring(with: nsText.lineRange(for: NSRange(location: offset, length: 0)))
    }

    /// الوقت في سطر التاريخ أولاً (مثل "(10:00 ص - 10:08 ص)" فيؤخذ وقت البداية)، وإلا في بقية النص
    /// بعد تجاهل سطر أول لا يحوي إلا وقتاً: في صورة الشاشة هو ساعة شريط الحالة لا وقت الموعد.
    private static func extractTime(from text: String, dateLine: String) -> (hour: Int, minute: Int)? {
        if let time = time(in: dateLine, suffixAnywhereInLine: true) { return time }
        var lines = text.components(separatedBy: "\n")
        if let first = lines.first, firstGroup(#"^\s*(\d{1,2}\s*[:：]\s*\d{2})\s*$"#, in: first) != nil {
            lines.removeFirst()
        }
        return time(in: lines.joined(separator: "\n"), suffixAnywhereInLine: false)
    }

    /// "10:30 ص"، "10:30 مساءً"، "10:30 PM"، أو "14:30" بنظام ٢٤ ساعة. مع `suffixAnywhereInLine` يُقبل «ص/م»
    /// منفصلاً في أي موضع من السطر، لأن التعرف الضوئي قد يفصل اللاحقة عن الوقت.
    private static func time(in text: String, suffixAnywhereInLine: Bool) -> (hour: Int, minute: Int)? {
        let lowered = text.lowercased()
        guard let groups = groups(#"(\d{1,2})\s*[:：]\s*(\d{2})(?:\s*[:：]\s*\d{2})?\s*(ص|م|am|pm|a\.m\.|p\.m\.)?"#, in: lowered, count: 3, optionalLast: true),
              var hour = Int(groups[0]), let minute = Int(groups[1]),
              (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        var suffix = groups[2]
        if suffix.isEmpty, suffixAnywhereInLine {
            suffix = firstGroup(#"(?:^|[\s(),])(ص|م|am|pm)(?=$|[\s(),.])"#, in: lowered) ?? ""
        }
        let isPM = ["م", "pm", "p.m."].contains(suffix)
        let isAM = ["ص", "am", "a.m."].contains(suffix)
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

    /// مجموعات كل المطابقات ومدى كل مطابقة بالترتيب؛ ليُجرَّب المرشح التالي إن لم يكن الأول تاريخاً صالحاً.
    private static func allMatches(_ pattern: String, in text: String, count: Int) -> [([String], NSRange)] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard match.numberOfRanges > count else { return nil }
            var result: [String] = []
            for index in 1...count {
                guard let swiftRange = Range(match.range(at: index), in: text) else { return nil }
                result.append(String(text[swiftRange]).trimmingCharacters(in: .whitespaces))
            }
            return (result, match.range)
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
