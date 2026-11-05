import Foundation

/// الشكل الصيدلاني للدواء؛ يحدد وحدة الجرعة وطريقة حساب المخزون والتوجيه المرافق.
enum DosageForm: String, Codable, CaseIterable, Identifiable, Equatable {
    case tablet
    case syrup
    case drops
    case powder
    case ointment
    case injection

    var id: Self { self }

    var title: String {
        switch self {
        case .tablet: "حبوب / كبسولات"
        case .syrup: "شراب"
        case .drops: "قطرة"
        case .powder: "بودرة / أكياس"
        case .ointment: "مرهم / كريم"
        case .injection: "حقن / إبر"
        }
    }

    var symbolName: String {
        switch self {
        case .tablet: "pills.fill"
        case .syrup: "testtube.2"
        case .drops: "drop.fill"
        case .powder: "shippingbox.fill"
        case .ointment: "hand.raised.fingers.spread.fill"
        case .injection: "syringe.fill"
        }
    }

    /// وحدة الجرعة الواحدة.
    var doseUnit: String {
        switch self {
        case .tablet: "حبة"
        case .syrup: "مل"
        case .drops: "نقطة"
        case .powder: "كيس"
        case .ointment: "مسحة"
        case .injection: "حقنة"
        }
    }

    /// وحدة سعة العبوة.
    var packageUnit: String {
        switch self {
        case .tablet: "حبة"
        case .syrup: "مل"
        case .drops: "نقطة"
        case .powder: "كيس"
        case .ointment: "يوم"
        case .injection: "حقنة"
        }
    }

    var packageLabel: String {
        switch self {
        case .tablet: "عدد الحبات في العلبة أو الشريط"
        case .syrup: "سعة الزجاجة بالمليلتر"
        case .drops: "عدد النقط التقريبي في العبوة (نحو ٢٠ نقطة لكل مل)"
        case .powder: "عدد الأكياس في العلبة"
        case .ointment: "عدد أيام الاستخدام المحددة من الطبيب"
        case .injection: "عدد الحقن أو الأقلام في العلبة"
        }
    }

    var defaultPackageSize: Int {
        switch self {
        case .tablet: 30
        case .syrup: 100
        case .drops: 100
        case .powder: 10
        case .ointment: 7
        case .injection: 4
        }
    }

    var defaultDoseAmount: Double {
        switch self {
        case .tablet: 1
        case .syrup: 5
        case .drops: 1
        case .powder: 1
        case .ointment: 1
        case .injection: 1
        }
    }

    /// خيارات سريعة لمقدار الجرعة.
    var doseAmountOptions: [Double] {
        switch self {
        case .tablet: [0.5, 1, 2]
        case .syrup: [2.5, 5, 10, 15]
        case .drops: [1, 2, 3]
        case .powder: [1, 2]
        case .ointment: [1]
        case .injection: [1, 2]
        }
    }

    /// هل يُخصم من المخزون مع كل جرعة (المرهم يُتابَع بالأيام لا بالكمية)؟
    var tracksQuantity: Bool { self != .ointment }

    /// صلاحية العبوة بعد الفتح بالأيام (القطرات ٢٨ يوماً).
    var expiryAfterOpeningDays: Int? { self == .drops ? 28 : nil }

    /// التوجيه المرافق لكل جرعة.
    var usageGuidance: String {
        switch self {
        case .tablet: "اشرب كوب ماء كاملاً مع الجرعة."
        case .syrup: "رجّ الزجاجة جيداً قبل الاستخدام، واستعمل المكيال الطبي لا ملعقة الطعام."
        case .drops: "اغسل يديك أولاً، ولا تلامس فوهة القطّارة العين أو الجلد."
        case .powder: "أذِب محتوى الكيس في نصف كوب ماء بدرجة حرارة الغرفة واشربه فور الذوبان."
        case .ointment: "نظّف المنطقة وجففها قبل الدهان، واغسل يديك بعد الاستخدام."
        case .injection: "اغسل يديك وعقّم مكان الحقن، وبدّل موضع الحقن في كل مرة، واستعمل إبرة جديدة لكل جرعة، وتخلّص منها في حاوية الأدوات الحادة."
        }
    }

    /// صياغة مقدار الجرعة: «حبة واحدة»، «نصف حبة»، «٥ مل»، «نقطتان في العين اليمنى».
    func doseText(amount: Double, site: DropSite? = nil) -> String {
        let base: String
        switch self {
        case .tablet:
            base = amount == 0.5 ? "نصف حبة" : (amount == 1 ? "حبة واحدة" : (amount == 2 ? "حبتان" : "\(Self.format(amount)) حبات"))
        case .syrup:
            base = "\(Self.format(amount)) مل" + (amount == 5 ? " (ملعقة صغيرة)" : (amount == 15 ? " (ملعقة كبيرة)" : ""))
        case .drops:
            base = amount == 1 ? "نقطة واحدة" : (amount == 2 ? "نقطتان" : "\(Self.format(amount)) نقط")
        case .powder:
            base = amount == 1 ? "كيس واحد" : (amount == 2 ? "كيسان" : "\(Self.format(amount)) أكياس")
        case .ointment:
            base = "مسحة رقيقة (وحدة طرف الإصبع)"
        case .injection:
            base = amount == 1 ? "حقنة واحدة" : (amount == 2 ? "حقنتان" : "\(Self.format(amount)) حقن")
        }
        if let site, self == .drops { return "\(base) في \(site.title)" }
        return base
    }

    static func format(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(value))" : String(format: "%.1f", value)
    }
}

/// موضع القطرة.
enum DropSite: String, Codable, CaseIterable, Identifiable, Equatable {
    case rightEye, leftEye, bothEyes, ear, nose

    var id: Self { self }

    var title: String {
        switch self {
        case .rightEye: "العين اليمنى"
        case .leftEye: "العين اليسرى"
        case .bothEyes: "كلتا العينين"
        case .ear: "الأذن"
        case .nose: "الأنف"
        }
    }
}

// MARK: - تغطية المخزون

/// نتيجة خوارزمية المخزون: هل تكفي العبوة كامل مدة العلاج، ومتى تنفد، ومتى يُنبَّه لإعادة الصرف.
struct InventoryStatus: Equatable {
    let initialStock: Int
    let unit: String
    /// إجمالي الكمية المطلوبة لمدة العلاج (`nil` للأدوية المزمنة بلا مدة).
    let totalNeeded: Int?
    let isSufficient: Bool
    /// اليوم الذي تنفد فيه العبوة بالمعدل الحالي.
    let runOutDate: Date?
    /// موعد تنبيه إعادة الصرف: قبل النفاد بـ ٤٨ ساعة أو عند بقاء ٣ جرعات.
    let refillWarningDate: Date?
    let courseEndDate: Date?
    /// موعد إتلاف العبوة بعد الفتح (القطرات).
    let discardDate: Date?

    var message: String {
        if let totalNeeded {
            if isSufficient { return "العبوة تكفي كامل مدة العلاج (\(totalNeeded) \(unit) مطلوبة من \(initialStock))." }
            if let runOutDate {
                return "العبوة لا تكفي: تحتاج \(totalNeeded) \(unit) والمتوفر \(initialStock). ستنفد \(runOutDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar")))), وسنذكّرك بإعادة الصرف قبلها بيومين."
            }
            return "العبوة لا تكفي كامل المدة."
        }
        if let runOutDate {
            return "بالمعدل الحالي تنفد العبوة \(runOutDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar")))); سنذكّرك بإعادة الصرف قبلها بيومين."
        }
        return "سيُخصم من العبوة مع كل جرعة وسنذكّرك عند اقتراب النفاد."
    }

    /// يحسب التغطية من الشكل الصيدلاني والمخزون ومقدار الجرعة وعدد المرات ومدة العلاج.
    static func compute(
        form: DosageForm,
        initialStock: Int,
        doseAmount: Double,
        dosesPerDay: Int,
        durationDays: Int?,
        startDate: Date = .now,
        openedAt: Date? = nil,
        calendar: Calendar = .current
    ) -> InventoryStatus {
        let start = calendar.startOfDay(for: startDate)
        let perDay = max(0.0001, doseAmount * Double(max(1, dosesPerDay)))
        let courseEnd = durationDays.flatMap { calendar.date(byAdding: .day, value: max(0, $0 - 1), to: start) }
        let discard = (openedAt ?? (form.expiryAfterOpeningDays != nil ? startDate : nil))
            .flatMap { opened in form.expiryAfterOpeningDays.flatMap { calendar.date(byAdding: .day, value: $0, to: opened) } }

        guard form.tracksQuantity else {
            return InventoryStatus(initialStock: initialStock, unit: form.packageUnit, totalNeeded: durationDays, isSufficient: true, runOutDate: nil, refillWarningDate: nil, courseEndDate: courseEnd, discardDate: discard)
        }
        let totalNeeded = durationDays.map { Int((Double($0) * perDay).rounded(.up)) }
        let daysOfStock = Double(initialStock) / perDay
        let runOut = calendar.date(byAdding: .day, value: Int(daysOfStock.rounded(.down)), to: start)
        let sufficient = totalNeeded.map { initialStock >= $0 } ?? true
        var warning: Date? = nil
        if !sufficient || totalNeeded == nil, let runOut {
            // قبل النفاد بـ ٤٨ ساعة، أو عندما يتبقى ٣ جرعات إن كان ذلك أقرب.
            let twoDaysBefore = runOut.addingTimeInterval(-48 * 3600)
            let threeDosesLeft = calendar.date(byAdding: .day, value: Int(((Double(initialStock) - 3 * doseAmount) / perDay).rounded(.down)), to: start) ?? runOut
            warning = max(start, min(twoDaysBefore, threeDosesLeft))
        }
        return InventoryStatus(initialStock: initialStock, unit: form.packageUnit, totalNeeded: totalNeeded, isSufficient: sufficient, runOutDate: runOut, refillWarningDate: warning, courseEndDate: courseEnd, discardDate: discard)
    }
}

// MARK: - مخرجات الوكيل (القالب الثابت)

/// القالب الثابت لمخرجات وكيل الجدولة كما في ملف التعليمات (JSON Response Format)، لتبادله مع بقية الوكلاء والمشرف.
struct SchedulePlanOutput: Codable, Equatable {
    struct DrugInfo: Codable, Equatable {
        var tradeName: String
        var scientificName: String?
        var dosageForm: String
        var strength: String?
        var isAntibiotic: Bool
        var isDuplicate: Bool
    }

    struct SchedulePlan: Codable, Equatable {
        var dosesPerDay: Int
        var intervalHours: Int
        var times: [String]
        var foodInstruction: String
        var durationDays: Int?
        var isTimingOptimal: Bool
    }

    struct Inventory: Codable, Equatable {
        var initialStock: Int
        var unit: String
        var totalNeeded: Int?
        var isSufficient: Bool
        var refillWarningDate: String?
        var expiryAfterOpeningDays: Int?
        var courseEndDate: String?
    }

    struct PatientMessage: Codable, Equatable {
        var title: String
        var message: String
        var caregiverAlert: String?
    }

    var drugInfo: DrugInfo
    var schedulePlan: SchedulePlan
    var inventoryStatus: Inventory
    var patientMessage: PatientMessage

    enum CodingKeys: String, CodingKey {
        case drugInfo = "drug_info", schedulePlan = "schedule_plan", inventoryStatus = "inventory_status", patientMessage = "patient_message"
    }

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
