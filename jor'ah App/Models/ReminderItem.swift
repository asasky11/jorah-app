import Foundation

/// نوع التذكير: دواء أو موعد طبي.
enum ReminderType: String, Equatable, Codable, CaseIterable, Identifiable {
    case medication
    case appointment

    var id: String { rawValue }

    /// العنوان المعروض في قوائم الاختيار.
    var title: String {
        switch self {
        case .medication: "دواء / جرعة"
        case .appointment: "موعد عيادة / طبيب"
        }
    }

    var symbolName: String {
        switch self {
        case .medication: "pills.fill"
        case .appointment: "stethoscope"
        }
    }
}

/// حالة الجرعة أو الموعد.
enum DoseStatus: String, Equatable, Codable {
    case pending
    case taken
    case skipped
}

/// سبب تخطّي الجرعة. يُحفظ مع الحالة `skipped` نفسها حتى تبقى مفهومة للإصدارات الأقدم من التطبيقين،
/// ويميّز العرض بين «تخطّيتها» و«نفد المخزون» و«أوقفه الطبيب». يُحفظ في Firestore باسم `skipReason`.
enum SkipReason: String, Equatable, Codable, CaseIterable, Identifiable {
    case forgot
    case sideEffects
    case notNeeded
    case outOfStock
    case stoppedByDoctor
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .forgot: "نسيت"
        case .sideEffects: "أعراض جانبية"
        case .notNeeded: "لم أحتج إليها"
        case .outOfStock: "نفد المخزون"
        case .stoppedByDoctor: "أوقفه الطبيب"
        case .other: "سبب آخر"
        }
    }

    var symbolName: String {
        switch self {
        case .outOfStock: "shippingbox"
        case .stoppedByDoctor: "hand.raised.fill"
        default: "xmark"
        }
    }

    /// الأسباب التي يختارها المريض بنفسه في ورقة الإجراءات؛ الباقي تُسجَّل من إجراءات مخصصة.
    static let patientChoices: [SkipReason] = [.forgot, .sideEffects, .notNeeded, .other]

    /// هل يُعرض هذا السبب كعنوان حالة بدل «تم التخطي»؟
    var replacesStatusTitle: Bool { self == .outOfStock || self == .stoppedByDoctor || self == .sideEffects }
}

/// فترة اليوم المشتقة من وقت التذكير، تُستخدم للأيقونة الدلالية في البطاقات.
enum DayPeriod: Equatable {
    case morning
    case afternoon
    case evening
    case night

    init(date: Date, calendar: Calendar = .current) {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<21: self = .evening
        default: self = .night
        }
    }

    var title: String {
        switch self {
        case .morning: "الصباح"
        case .afternoon: "الظهيرة"
        case .evening: "المساء"
        case .night: "الليل"
        }
    }

    var symbolName: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }

    /// صيغة ظرفية للتوجيه الزمني البسيط: «الأحد صباحاً».
    var adverb: String {
        switch self {
        case .morning: "صباحاً"
        case .afternoon: "ظهراً"
        case .evening: "مساءً"
        case .night: "ليلاً"
        }
    }
}

/// عنصر واحد في جدول اليوم: جرعة دواء أو موعد طبي.
struct ReminderItem: Identifiable, Equatable {
    let id: UUID
    var title: String
    /// الجرعة (مثل: قرص واحد بعد الأكل) أو اسم الطبيب والتخصص للمواعيد.
    var detail: String
    var time: Date
    var type: ReminderType
    var status: DoseStatus
    /// عنوان العيادة أو المستشفى للمواعيد فقط.
    var location: String?
    /// الأدوية الحرجة (قلب، أنسولين) تُعرض بلون التنبيه.
    var isCritical: Bool
    /// تعليمات إضافية مثل "صيام ٨ ساعات قبل الموعد".
    var notes: String?
    /// المدة التي يُرسل قبلها تنبيه مسبق للموعد (بالثواني)، أو لا شيء.
    var reminderLeadTime: TimeInterval?
    /// المرفقات الطبية (صور، تقارير PDF) المربوطة بهذا العنصر.
    var attachments: [Attachment]
    /// وقت تأكيد التناول أو التخطي فعلياً، لدراسة التأخر عن الموعد.
    var completedAt: Date?
    /// سبب التخطّي عند الحالة `skipped`؛ لا شيء يعني تخطّياً عادياً.
    var skipReason: SkipReason?
    /// عدد مرات تأجيل هذه الجرعة.
    var snoozeCount: Int
    /// الملف الطبي (المستشفى ورقم الملف) المرتبط بهذا الموعد؛ انظر `MedicalProfile.hospitalRecords`.
    var hospitalRecordID: UUID?
    /// اسم من أكّد الجرعة عن بُعد (مرافق وثّقها بالصورة من هاتفه)؛ لا شيء عند التأكيد من هاتف المريض.
    var confirmedBy: String?
    /// إحداثيات وجهة الموعد (المستشفى) بعد تحويل العنوان، لكشف الوصول التلقائي.
    var destinationLatitude: Double?
    var destinationLongitude: Double?
    /// وقت تأكيد الوصول إلى موقع الموعد.
    var arrivedAt: Date?

    init(


        id: UUID = UUID(),
        title: String,
        detail: String,
        time: Date,
        type: ReminderType,
        status: DoseStatus = .pending,
        location: String? = nil,
        isCritical: Bool = false,
        notes: String? = nil,
        reminderLeadTime: TimeInterval? = nil,
        attachments: [Attachment] = [],
        completedAt: Date? = nil,
        skipReason: SkipReason? = nil,
        snoozeCount: Int = 0,
        hospitalRecordID: UUID? = nil,
        confirmedBy: String? = nil,
        destinationLatitude: Double? = nil,
        destinationLongitude: Double? = nil,
        arrivedAt: Date? = nil
    ) {


        self.id = id
        self.title = title
        self.detail = detail
        self.time = time
        self.type = type
        self.status = status
        self.location = location
        self.isCritical = isCritical
        self.notes = notes
        self.reminderLeadTime = reminderLeadTime
        self.attachments = attachments
        self.completedAt = completedAt
        self.skipReason = skipReason
        self.snoozeCount = snoozeCount
        self.hospitalRecordID = hospitalRecordID
        self.confirmedBy = confirmedBy
        self.destinationLatitude = destinationLatitude
        self.destinationLongitude = destinationLongitude
        self.arrivedAt = arrivedAt
    }

    /// هل للموعد وجهة جغرافية معروفة؟
    var hasDestination: Bool { destinationLatitude != nil && destinationLongitude != nil }



    /// التأخر بالدقائق بين موعد الجرعة وتأكيد تناولها (للجرعات المتناولة فقط).
    var delayMinutes: Double? {
        guard status == .taken, let completedAt else { return nil }
        return completedAt.timeIntervalSince(time) / 60
    }

    var period: DayPeriod { DayPeriod(date: time) }

    /// المدة التي تُتاح فيها أزرار الجرعة (تناول، تأجيل، تخطٍّ) قبل موعدها؛ صفر: لا إجراء قبل حلول الموعد.
    static let doseActionLeadTime: TimeInterval = 0

    /// هل يمكن التصرف في هذه الجرعة الآن؟ المعلّقة التي حان وقتها أو فات (المتأخرة والفائتة تبقى قابلة للتأكيد).
    func isActionable(at now: Date) -> Bool {
        status == .pending && time.addingTimeInterval(-Self.doseActionLeadTime) <= now
    }

    /// جرعة معلّقة لم يحن وقتها بعد: تُعرض للعلم فقط بلا أزرار.
    func isUpcoming(at now: Date) -> Bool {
        status == .pending && !isActionable(at: now)
    }

    /// بعد ربع ساعة من الموعد تُعدّ الجرعة المعلّقة متأخرة.
    static let overdueGrace: TimeInterval = 15 * 60

    func isOverdue(at now: Date) -> Bool {
        status == .pending && time.addingTimeInterval(Self.overdueGrace) < now
    }

    /// عنوان الحالة للبطاقات والسجل: يميّز سبب التخطّي (نفد المخزون، أوقفه الطبيب) عن التخطّي العادي.
    func statusTitle(at now: Date) -> String {
        switch status {
        case .taken: return "تم التناول"
        case .skipped:
            if let skipReason, skipReason.replacesStatusTitle { return skipReason.title }
            return "تم التخطي"
        case .pending:
            if isOverdue(at: now) { return "متأخرة" }
            return isActionable(at: now) ? "حان وقتها" : "قادمة"
        }
    }
}

/// جرعات اليوم مقسّمة لتجربة المريض: ما يجب أخذه الآن، وما لم يحن وقته بعد (يبقى مطوياً حتى موعده)، وما حُسم.
struct DoseGroups: Equatable {
    var dueNow: [ReminderItem] = []
    var upcoming: [ReminderItem] = []
    var done: [ReminderItem] = []

    init(doses: [ReminderItem], now: Date) {
        let sorted = doses.sorted { $0.time < $1.time }
        dueNow = sorted.filter { $0.isActionable(at: now) }
        upcoming = sorted.filter { $0.isUpcoming(at: now) }
        done = sorted.filter { $0.status != .pending }
    }
}

// MARK: - الترميز للمزامنة السحابية

/// ترميز خالٍ من المرفقات (الصور وملفات PDF تبقى على الجهاز لحجمها).
extension ReminderItem: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, title, detail, time, type, status, location, isCritical, notes, reminderLeadTime, completedAt, snoozeCount, hospitalRecordID, confirmedBy
        case destinationLatitude, destinationLongitude, arrivedAt, skipReason
    }



    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            title: try container.decode(String.self, forKey: .title),
            detail: try container.decodeIfPresent(String.self, forKey: .detail) ?? "",
            time: try container.decode(Date.self, forKey: .time),
            type: try container.decode(ReminderType.self, forKey: .type),
            status: try container.decodeIfPresent(DoseStatus.self, forKey: .status) ?? .pending,
            location: try container.decodeIfPresent(String.self, forKey: .location),
            isCritical: try container.decodeIfPresent(Bool.self, forKey: .isCritical) ?? false,
            notes: try container.decodeIfPresent(String.self, forKey: .notes),
            reminderLeadTime: try container.decodeIfPresent(TimeInterval.self, forKey: .reminderLeadTime),
            completedAt: try container.decodeIfPresent(Date.self, forKey: .completedAt),
            // سبب غير معروف (من إصدار أحدث) يُعامل كتخطٍّ عادي.
            skipReason: try? container.decodeIfPresent(SkipReason.self, forKey: .skipReason),
            snoozeCount: try container.decodeIfPresent(Int.self, forKey: .snoozeCount) ?? 0,
            hospitalRecordID: try container.decodeIfPresent(UUID.self, forKey: .hospitalRecordID),
            confirmedBy: try container.decodeIfPresent(String.self, forKey: .confirmedBy),
            destinationLatitude: try container.decodeIfPresent(Double.self, forKey: .destinationLatitude),
            destinationLongitude: try container.decodeIfPresent(Double.self, forKey: .destinationLongitude),
            arrivedAt: try container.decodeIfPresent(Date.self, forKey: .arrivedAt)
        )


    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(detail, forKey: .detail)
        try container.encode(time, forKey: .time)
        try container.encode(type, forKey: .type)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(location, forKey: .location)
        try container.encode(isCritical, forKey: .isCritical)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encodeIfPresent(reminderLeadTime, forKey: .reminderLeadTime)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
        try container.encodeIfPresent(skipReason, forKey: .skipReason)
        try container.encode(snoozeCount, forKey: .snoozeCount)
        try container.encodeIfPresent(hospitalRecordID, forKey: .hospitalRecordID)
        try container.encodeIfPresent(confirmedBy, forKey: .confirmedBy)
        try container.encodeIfPresent(destinationLatitude, forKey: .destinationLatitude)
        try container.encodeIfPresent(destinationLongitude, forKey: .destinationLongitude)
        try container.encodeIfPresent(arrivedAt, forKey: .arrivedAt)
    }


}

// MARK: - بيانات تجريبية

extension ReminderItem {
    /// توقيعات «العنوان|التفاصيل» للبيانات التجريبية التي كانت تُزرع عند أول تشغيل في الإصدارات السابقة.
    /// تُستخدم لتنظيف البيانات المحفوظة مرة واحدة مع الإبقاء على ما أضافه المستخدم بنفسه.
    static let sampleSignatures: Set<String> = [
        "كونكور ٥ ملغ|قرص واحد قبل الإفطار",
        "فيتامين د|كبسولة واحدة مع العشاء",
        "بنادول ٥٠٠ ملغ|قرص واحد بعد الأكل",
        "أوميغا ٣|كبسولتان قبل النوم",
        "مراجعة طبيب الأسنان|د. أحمد الحربي – طب الأسنان",
        "تحليل دم شامل|مختبر البرج – صيام ٨ ساعات",
    ]

    /// هل هذا العنصر من البيانات التجريبية القديمة (وليس مما أدخله المستخدم)؟
    var isSampleData: Bool {
        Self.sampleSignatures.contains("\(title)|\(detail)")
    }

    /// بيانات عرض للمعاينات فقط؛ لم تعد تُزرع في بيانات المستخدم.
    static func sampleItems(calendar: Calendar = .current, now: Date = .now) -> [ReminderItem] {
        func today(_ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now
        }
        func days(_ offset: Int, hour: Int, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        // جرعة حان وقتها قبل دقيقتين لإظهار حالة "مستحقة الآن" في البطاقة البارزة.
        let dueNow = now.addingTimeInterval(-120)

        // سجل الأيام الستة الماضية ليستند مساعد الرعاية الذكي إلى أنماط حقيقية:
        // كونكور يُؤخذ متأخراً نحو نصف ساعة، وفيتامين د يُفوَّت في بعض الأمسيات.
        var history: [ReminderItem] = []
        for offset in 1...6 {
            let concorTime = days(-offset, hour: 7, minute: 30)
            history.append(ReminderItem(
                title: "كونكور ٥ ملغ", detail: "قرص واحد قبل الإفطار", time: concorTime,
                type: .medication, status: .taken, isCritical: true,
                completedAt: concorTime.addingTimeInterval(Double(20 + offset * 3) * 60),
                snoozeCount: offset % 2 == 0 ? 1 : 0
            ))
            let vitaminTime = days(-offset, hour: 20, minute: 30)
            let missedEvening = offset % 2 == 1
            history.append(ReminderItem(
                title: "فيتامين د", detail: "كبسولة واحدة مع العشاء", time: vitaminTime,
                type: .medication, status: missedEvening ? .skipped : .taken,
                completedAt: missedEvening ? vitaminTime.addingTimeInterval(90 * 60) : vitaminTime.addingTimeInterval(5 * 60)
            ))
        }

        return history + [
            ReminderItem(
                title: "كونكور ٥ ملغ",
                detail: "قرص واحد قبل الإفطار",
                time: today(7, 30),
                type: .medication,
                status: .taken,
                isCritical: true,
                completedAt: today(7, 55)
            ),
            ReminderItem(
                title: "بنادول ٥٠٠ ملغ",
                detail: "قرص واحد بعد الأكل",
                time: dueNow,
                type: .medication
            ),
            ReminderItem(
                title: "فيتامين د",
                detail: "كبسولة واحدة مع العشاء",
                time: today(20, 30),
                type: .medication
            ),
            ReminderItem(
                title: "أوميغا ٣",
                detail: "كبسولتان قبل النوم",
                time: today(22),
                type: .medication
            ),
            ReminderItem(
                title: "مراجعة طبيب الأسنان",
                detail: "د. أحمد الحربي – طب الأسنان",
                time: today(16, 30),
                type: .appointment,
                location: "مجمع الشفاء الطبي، حي العليا"
            ),
            ReminderItem(
                title: "تحليل دم شامل",
                detail: "مختبر البرج – صيام ٨ ساعات",
                time: days(3, hour: 9),
                type: .appointment,
                location: "مختبرات البرج، طريق الملك فهد"
            ),
            ReminderItem(
                title: "كونكور ٥ ملغ",
                detail: "قرص واحد قبل الإفطار",
                time: days(1, hour: 7, minute: 30),
                type: .medication,
                isCritical: true
            )
        ]
    }
}
