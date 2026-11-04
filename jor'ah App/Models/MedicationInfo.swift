import Foundation

/// شكل حبة الدواء كما يختارها المستخدم ليتعرف عليها بصرياً.
enum PillShape: String, Codable, CaseIterable, Identifiable, Equatable {
    case round, oval, tablet, capsule

    var id: Self { self }

    var title: String {
        switch self {
        case .round: "دائرية"
        case .oval: "بيضاوية"
        case .tablet: "قرص"
        case .capsule: "كبسولة"
        }
    }
}

/// لون حبة الدواء بقيم سداسية ثابتة.
enum PillColor: String, Codable, CaseIterable, Identifiable, Equatable {
    case white, yellow, blue, red, green, orange, pink

    var id: Self { self }

    var title: String {
        switch self {
        case .white: "أبيض"
        case .yellow: "أصفر"
        case .blue: "أزرق"
        case .red: "أحمر"
        case .green: "أخضر"
        case .orange: "برتقالي"
        case .pink: "وردي"
        }
    }

    /// الصيغة المؤنثة لوصف الحبة في وضع الزهايمر: «حبة الصباح (الصفراء)».
    var feminineTitle: String {
        switch self {
        case .white: "البيضاء"
        case .yellow: "الصفراء"
        case .blue: "الزرقاء"
        case .red: "الحمراء"
        case .green: "الخضراء"
        case .orange: "البرتقالية"
        case .pink: "الوردية"
        }
    }

    var hex: UInt32 {
        switch self {
        case .white: 0xF2F2F2
        case .yellow: 0xF2C94C
        case .blue: 0x5B9BD5
        case .red: 0xE06464
        case .green: 0x6CBF84
        case .orange: 0xF2994A
        case .pink: 0xF08BB4
        }
    }
}

/// تعليمات تناول الدواء.
enum IntakeInstruction: String, Codable, CaseIterable, Identifiable, Equatable {
    case none, withFood, beforeFood, emptyStomach, beforeSleep, afterFood

    var id: Self { self }

    var title: String {
        switch self {
        case .none: "بدون تعليمات"
        case .withFood: "مع الأكل"
        case .beforeFood: "قبل الأكل"
        case .emptyStomach: "على الريق"
        case .beforeSleep: "قبل النوم"
        case .afterFood: "بعد الأكل"
        }
    }

    var symbolName: String {
        switch self {
        case .none: "minus.circle"
        case .withFood: "fork.knife"
        case .beforeFood: "clock.badge"
        case .emptyStomach: "sunrise"
        case .beforeSleep: "moon.zzz"
        case .afterFood: "fork.knife.circle"
        }
    }

    /// فك ترميز متسامح: قيمة غير معروفة (من إصدار أحدث) تُعامل كـ«بدون تعليمات».
    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = IntakeInstruction(rawValue: raw) ?? .none
    }

}

/// سبب إنهاء العلاج: أكمله المريض، أوقفه الطبيب، أو نفد المخزون. يُحفظ في Firestore باسم `courseEndReason`.
enum CourseEndReason: String, Codable, Equatable {
    case finished
    case stoppedByDoctor
    case outOfStock

    var title: String {
        switch self {
        case .finished: "انتهى العلاج"
        case .stoppedByDoctor: "أوقفه الطبيب"
        case .outOfStock: "نفد المخزون"
        }
    }

    var symbolName: String {
        switch self {
        case .finished: "checkmark.seal.fill"
        case .stoppedByDoctor: "hand.raised.fill"
        case .outOfStock: "shippingbox.fill"
        }
    }
}

/// بطاقة تعريفية لصنف دوائي واحد: شكله ولونه، تعليماته، ومخزونه في العلبة.
/// تُربط بجرعات `ReminderItem` عبر اسم الدواء.
struct MedicationInfo: Identifiable, Equatable, Codable {
    var id: String { name }

    let name: String
    var dosage: String
    var shape: PillShape
    var color: PillColor
    var instruction: IntakeInstruction
    /// عدد الحبات في العلبة الكاملة.
    var packageSize: Int
    /// الحبات المتبقية حالياً.
    var remainingCount: Int
    /// يُنبّه المستخدم عند الوصول إلى هذا العدد أو أقل.
    var lowStockThreshold: Int
    var isCritical: Bool
    /// تاريخ نهاية الاستخدام لدواء محدد المدة (كورس قصير)؛ `nil` يعني دواءً دائماً/مزمناً بلا نهاية محددة.
    var courseEndDate: Date?
    /// الجدول المحفوظ (الأوقات والتكرار) لتمديد الجرعات تلقائياً وتعديل الجدولة لاحقاً؛
    /// `nil` للأدوية المضافة قبل هذه الخاصية، ويُستنتج من جرعاتها عند أول فرصة.
    var schedule: MedicationSchedule?
    /// الشكل الصيدلاني (حبوب افتراضياً للبيانات القديمة).
    var dosageForm: DosageForm = .tablet
    /// مقدار الجرعة الواحدة بوحدة الشكل الصيدلاني (حبة، مل، نقطة، كيس).
    var doseAmount: Double = 1
    /// موضع القطرة.
    var dropSite: DropSite?
    /// تاريخ فتح العبوة لأول مرة (لصلاحية القطرات ٢٨ يوماً).
    var openedAt: Date?
    /// بداية الكورس العلاجي، لحساب التغطية وتهنئة الإتمام.
    var courseStartDate: Date?
    /// عدّاد أنصاف الحبات المستهلكة قبل خصم حبة كاملة.
    var consumedHalves: Int = 0
    /// لحظة إعلان المستخدم «انتهى العلاج»: لا جرعات قادمة ولا تذكير بإعادة الصرف، ويبقى الدواء وسجله ظاهرَين.
    /// `nil` يعني دواءً جارياً. تُمسح عند إعادة الصرف (استئناف العلاج). تُحفظ في Firestore باسم `courseEndedAt`.
    var courseEndedAt: Date?
    /// لماذا انتهى العلاج؛ غيابه مع `courseEndedAt` يعني «انتهى العلاج» (لقطات أقدم).
    var courseEndReason: CourseEndReason?
    /// ملاحظة المريض عند الإيقاف (اسم الطبيب أو سبب القرار)؛ تبقى في سجل الدواء.
    var courseEndNote: String?

    private enum CodingKeys: String, CodingKey {
        case name, dosage, shape, color, instruction, packageSize, remainingCount, lowStockThreshold, isCritical, courseEndDate, schedule
        case dosageForm, doseAmount, dropSite, openedAt, courseStartDate, consumedHalves, courseEndedAt, courseEndReason, courseEndNote
    }

    /// فك ترميز متسامح: كل حقل أُضيف بعد الإصدار الأول اختياري بقيمة افتراضية، حتى لا تفشل قراءة البيانات
    /// المحفوظة بإصدار أقدم (فشل القراءة كان يعني اختفاء كل الأدوية والجرعات بعد التحديث).
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        dosage = try container.decodeIfPresent(String.self, forKey: .dosage) ?? ""
        shape = (try? container.decodeIfPresent(PillShape.self, forKey: .shape)) ?? .round
        color = (try? container.decodeIfPresent(PillColor.self, forKey: .color)) ?? .white
        instruction = (try? container.decodeIfPresent(IntakeInstruction.self, forKey: .instruction)) ?? .none
        let size = try container.decodeIfPresent(Int.self, forKey: .packageSize) ?? 30
        packageSize = max(size, 1)
        remainingCount = min(try container.decodeIfPresent(Int.self, forKey: .remainingCount) ?? packageSize, packageSize)
        lowStockThreshold = try container.decodeIfPresent(Int.self, forKey: .lowStockThreshold) ?? 5
        isCritical = try container.decodeIfPresent(Bool.self, forKey: .isCritical) ?? false
        courseEndDate = try container.decodeIfPresent(Date.self, forKey: .courseEndDate)
        schedule = try? container.decodeIfPresent(MedicationSchedule.self, forKey: .schedule)
        dosageForm = (try? container.decodeIfPresent(DosageForm.self, forKey: .dosageForm)) ?? .tablet
        doseAmount = max(0.25, try container.decodeIfPresent(Double.self, forKey: .doseAmount) ?? 1)
        dropSite = try? container.decodeIfPresent(DropSite.self, forKey: .dropSite)
        openedAt = try container.decodeIfPresent(Date.self, forKey: .openedAt)
        courseStartDate = try container.decodeIfPresent(Date.self, forKey: .courseStartDate)
        consumedHalves = try container.decodeIfPresent(Int.self, forKey: .consumedHalves) ?? 0
        courseEndedAt = try? container.decodeIfPresent(Date.self, forKey: .courseEndedAt)
        courseEndReason = try? container.decodeIfPresent(CourseEndReason.self, forKey: .courseEndReason)
        courseEndNote = try? container.decodeIfPresent(String.self, forKey: .courseEndNote)
    }



    /// صلاحية العبوة بعد الفتح، للقطرات.
    var discardDate: Date? {
        guard let days = dosageForm.expiryAfterOpeningDays, let openedAt else { return nil }
        return Calendar.current.date(byAdding: .day, value: days, to: openedAt)
    }

    /// مدة الكورس بالأيام إن حُددت.
    var courseDays: Int? {
        guard let start = courseStartDate, let end = courseEndDate else { return nil }
        return (Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: start), to: Calendar.current.startOfDay(for: end)).day ?? 0) + 1
    }

    init(


        name: String,
        dosage: String = "",
        shape: PillShape = .round,
        color: PillColor = .white,
        instruction: IntakeInstruction = .none,
        packageSize: Int = 30,
        remainingCount: Int? = nil,
        lowStockThreshold: Int = 5,
        isCritical: Bool = false,
        courseEndDate: Date? = nil,
        schedule: MedicationSchedule? = nil,
        dosageForm: DosageForm = .tablet,
        doseAmount: Double = 1,
        dropSite: DropSite? = nil,
        openedAt: Date? = nil,
        courseStartDate: Date? = nil
    ) {


        self.name = name
        self.dosage = dosage
        self.shape = shape
        self.color = color
        self.instruction = instruction
        self.packageSize = max(packageSize, 1)
        self.remainingCount = min(remainingCount ?? packageSize, max(packageSize, 1))
        self.lowStockThreshold = lowStockThreshold
        self.isCritical = isCritical
        self.courseEndDate = courseEndDate
        self.schedule = schedule
        self.dosageForm = dosageForm
        self.doseAmount = max(0.25, doseAmount)
        self.dropSite = dropSite
        self.openedAt = openedAt
        self.courseStartDate = courseStartDate
    }



    /// الدواء المنتهي علاجه لا يُعدّ منخفض المخزون: لا تنبيه ولا بطاقة إعادة صرف ولا إشعار.
    var isLowStock: Bool { !isCourseFinished && remainingCount <= lowStockThreshold }
    var isOutOfStock: Bool { remainingCount == 0 }
    /// أعلن المستخدم انتهاء فترة العلاج المخططة؛ لا جرعات جديدة ولا تذكير بإعادة الصرف.
    var isCourseFinished: Bool { courseEndedAt != nil }
    /// أوقف الطبيب هذا الدواء: يُعرض بشارة مميزة ولا يُقترح استئنافه إلا بتوجيهه.
    var isStoppedByDoctor: Bool { isCourseFinished && courseEndReason == .stoppedByDoctor }
    /// عنوان نهاية العلاج بحسب سببه («انتهى العلاج» افتراضياً للقطات الأقدم).
    var courseEndTitle: String { (courseEndReason ?? .finished).title }
    var courseEndSymbolName: String { (courseEndReason ?? .finished).symbolName }

    /// نسبة المتبقي من العلبة بين 0 و1.
    var stockFraction: Double {
        guard packageSize > 0 else { return 0 }
        return min(1, max(0, Double(remainingCount) / Double(packageSize)))
    }

    /// إعادة الصرف تعني استئناف العلاج إن كان المستخدم قد أعلن انتهاءه.
    mutating func refill() {
        remainingCount = packageSize
        resumeCourse()
    }

    /// يُعلن انتهاء فترة العلاج: يتوقف التذكير بإعادة الصرف وتوليد الجرعات، ويبقى الدواء وسجله.
    mutating func finishCourse(at date: Date = .now, reason: CourseEndReason = .finished, note: String? = nil) {
        courseEndedAt = date
        courseEndReason = reason
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        courseEndNote = trimmed.isEmpty ? nil : trimmed
    }

    /// استئناف العلاج: يمسح نهاية العلاج وسببها وملاحظتها.
    mutating func resumeCourse() {
        courseEndedAt = nil
        courseEndReason = nil
        courseEndNote = nil
    }

    /// يخصم جرعة واحدة من المخزون بوحدة الشكل الصيدلاني (نصف حبة تُقرَّب إلى حبة عند تناوب الخصم).
    mutating func consumeOne() {
        guard dosageForm.tracksQuantity else { return }
        if doseAmount < 1 {
            // نصف حبة: تُخصم حبة كل جرعتين.
            consumedHalves += 1
            if consumedHalves >= Int((1 / doseAmount).rounded()) {
                consumedHalves = 0
                remainingCount = max(0, remainingCount - 1)
            }
            return
        }
        remainingCount = max(0, remainingCount - Int(doseAmount.rounded()))
    }

    /// يعيد جرعة واحدة إلى المخزون (تراجع عن تأكيد).
    mutating func restoreOne() {
        guard dosageForm.tracksQuantity else { return }
        remainingCount = min(packageSize, remainingCount + max(1, Int(doseAmount.rounded())))
    }

}

extension MedicationInfo {
    /// أسماء أدوية البيانات التجريبية القديمة، لتنظيف بطاقاتها عند إزالة جرعاتها.
    static let sampleNames: Set<String> = ["كونكور ٥ ملغ", "بنادول ٥٠٠ ملغ", "فيتامين د", "أوميغا ٣"]

    /// بيانات عرض للمعاينات؛ أي اسم آخر يحصل على قيم افتراضية.
    static func sample(for name: String, isCritical: Bool, dosage: String) -> MedicationInfo {
        switch name {
        case "كونكور ٥ ملغ":
            MedicationInfo(name: name, dosage: dosage, shape: .round, color: .white, instruction: .beforeFood, packageSize: 30, remainingCount: 12, isCritical: true)
        case "بنادول ٥٠٠ ملغ":
            MedicationInfo(name: name, dosage: dosage, shape: .tablet, color: .white, instruction: .withFood, packageSize: 20, remainingCount: 8)
        case "فيتامين د":
            MedicationInfo(name: name, dosage: dosage, shape: .capsule, color: .yellow, instruction: .withFood, packageSize: 30, remainingCount: 25)
        case "أوميغا ٣":
            MedicationInfo(name: name, dosage: dosage, shape: .oval, color: .orange, instruction: .beforeSleep, packageSize: 60, remainingCount: 4)
        default:
            MedicationInfo(name: name, dosage: dosage, isCritical: isCritical)
        }
    }
}

/// ملخص دواء واحد لقائمة الأدوية: معلوماته، جرعته التالية، أوقاته، ونمط تكراره.
struct MedicationOverview: Identifiable, Equatable {
    var id: String { info.id }
    let info: MedicationInfo
    let nextDose: Date?
    /// أوقات اليوم المميزة (ساعة ودقيقة) ممثلة بتاريخ واحد لكل وقت.
    let dailyTimes: [Date]
    let repeatSummary: String
    let totalDoses: Int
    let takenDoses: Int
}
