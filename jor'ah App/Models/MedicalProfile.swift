import Foundation
import Observation

/// الفئة العمرية للمريض؛ تؤثر لاحقاً في أحجام الواجهة والتنبيهات.
enum AgeGroup: String, Codable, CaseIterable, Identifiable, Equatable {
    case under18
    case from18To39
    case from40To59
    case over60

    var id: Self { self }

    var title: String {
        switch self {
        case .under18: "أقل من ١٨ سنة"
        case .from18To39: "١٨ – ٣٩ سنة"
        case .from40To59: "٤٠ – ٥٩ سنة"
        case .over60: "٦٠ سنة فأكثر"
        }
    }
}

/// الأمراض المزمنة الشائعة التي يختار منها المريض.
enum ChronicCondition: String, Codable, CaseIterable, Identifiable, Equatable {
    case diabetes
    case hypertension
    case heart
    case asthma
    case kidney
    case thyroid
    case cholesterol
    case alzheimer
    case cancer

    var id: Self { self }

    var title: String {
        switch self {
        case .diabetes: "السكري"
        case .hypertension: "ضغط الدم"
        case .heart: "القلب"
        case .asthma: "الربو"
        case .kidney: "الكلى"
        case .thyroid: "الغدة الدرقية"
        case .cholesterol: "الكوليسترول"
        case .alzheimer: "الزهايمر"
        case .cancer: "السرطان"
        }
    }

    var symbolName: String {
        switch self {
        case .diabetes: "drop.fill"
        case .hypertension: "waveform.path.ecg"
        case .heart: "heart.fill"
        case .asthma: "lungs.fill"
        case .kidney: "cross.vial.fill"
        case .thyroid: "circle.hexagongrid.fill"
        case .cholesterol: "chart.line.uptrend.xyaxis"
        case .alzheimer: "brain.head.profile"
        case .cancer: "cross.case.fill"
        }
    }
}

/// فصيلة الدم كما تظهر في بطاقة التعريف الطبية وفي «التفاصيل الصحية» بتطبيق صحتي.
enum BloodType: String, Codable, CaseIterable, Identifiable, Equatable {
    case aPositive = "A+", aNegative = "A-"
    case bPositive = "B+", bNegative = "B-"
    case abPositive = "AB+", abNegative = "AB-"
    case oPositive = "O+", oNegative = "O-"

    var id: Self { self }

    /// الرمز اللاتيني كما يُكتب طبياً.
    var title: String { rawValue }
}

extension AgeGroup {
    /// الفئة العمرية المطابقة لعمر محدد بالسنوات.
    static func matching(age: Int) -> AgeGroup {
        switch age {
        case ..<18: .under18
        case 18..<40: .from18To39
        case 40..<60: .from40To59
        default: .over60
        }
    }
}

/// ملف طبي مسجّل لدى مستشفى أو مركز صحي: اسم الجهة ورقم الملف الذي يُطلب عند الحجز والمراجعة.
/// يرتبط به كل موعد طبي عبر `ReminderItem.hospitalRecordID`.
struct HospitalRecord: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    /// اسم المستشفى أو المركز الصحي كما يعرفه المريض.
    var hospitalName: String = ""
    /// رقم الملف الطبي (MRN) لدى هذه الجهة.
    var fileNumber: String = ""
    /// ملاحظة اختيارية مثل العيادة المعتادة أو الطبيب المتابع.
    var notes: String = ""

    /// اسم مختصر للعرض: المستشفى، وإن غاب فرقم الملف.
    var displayTitle: String {
        let name = hospitalName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? fileNumber : name
    }

    /// سطر جاهز للمشاركة أو القراءة في الاستقبال: «المستشفى • رقم الملف».
    var summaryLine: String {
        let name = hospitalName.trimmingCharacters(in: .whitespaces)
        let number = fileNumber.trimmingCharacters(in: .whitespaces)
        switch (name.isEmpty, number.isEmpty) {
        case (false, false): return "\(name) • رقم الملف \(number)"
        case (false, true): return name
        case (true, false): return "رقم الملف \(number)"
        case (true, true): return ""
        }
    }

    var isValid: Bool {
        !hospitalName.trimmingCharacters(in: .whitespaces).isEmpty
            && !fileNumber.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

/// الهوية الصحية للمريض كما تُجمع في شاشة إعداد الملف الشخصي.
struct MedicalProfile: Codable, Equatable {
    var name: String = ""
    var ageGroup: AgeGroup = .from40To59
    var conditions: Set<ChronicCondition> = []
    var healthNotes: String = ""
    /// حساسية الأدوية والأطعمة المعروفة، تظهر للطبيب في تقرير الحالة.
    var allergies: String = ""
    /// وضع رعاية الزهايمر الميسّر: واجهة مبسطة وربط بمقدم رعاية.
    var isAlzheimerModeEnabled = false
    var caregiverPhone: String = ""
    /// الواجهة الفاتحة الدافئة المخصصة لكبار السن.
    var prefersLightInterface = false
    /// صورة الملف الشخصي مصغّرة.
    var photoData: Data?
    /// أوقات الاستيقاظ والوجبات والنوم، لربط جرعات الدواء بروتين المريض الفعلي.
    var routine: DailyRoutine = .standard
    /// معرّف التجمع الصحي الذي يتبعه المريض في وزارة الصحة (انظر `HealthClusterCatalog`).
    var healthClusterID: String?
    /// فصيلة الدم؛ تُدخل يدوياً أو تُستورد من «التفاصيل الصحية» في صحتي.
    var bloodType: BloodType?
    /// تاريخ الميلاد؛ يُشتق منه العمر والفئة العمرية، ويُستورد من صحتي عند توفره.
    var birthDate: Date?
    /// الملفات الطبية المسجّلة لدى المستشفيات (رقم الملف واسم الجهة)؛ يرتبط بها كل موعد.
    var hospitalRecords: [HospitalRecord] = []
    /// أرقام هامة يضيفها مقدم الرعاية (طبيب، صيدلية، قريب آخر...) تظهر قابلة للاتصال في «بطاقتي».
    var emergencyContacts: [EmergencyContact] = []
    /// ملف تجريبي أُنشئ لوضع الضيف؛ يُحذف تلقائياً عند تسجيل الدخول بحساب حقيقي.
    var isDemoData = false

    var healthCluster: HealthCluster? { HealthClusterCatalog.cluster(id: healthClusterID) }

    /// هل يحتاج هذا المريض الواجهة المبسّطة فعلياً، سواء فعّلها بنفسه أو كان من فئة تستفيد منها عادة
    /// (الزهايمر، السرطان، كبار السن)؟ دالة واحدة مركزية بدل تكرار نفس الشرط في كل شاشة تستخدمه.
    var needsSimplifiedMode: Bool {
        isAlzheimerModeEnabled || conditions.contains(.alzheimer) || conditions.contains(.cancer) || ageGroup == .over60
            || conditions.contains(.heart) || conditions.contains(.kidney)
            || (conditions.count >= 2 && ageGroup != .under18 && ageGroup != .from18To39)
    }


    /// يعيد الملف الطبي المرتبط بموعد ما إن كان ما يزال موجوداً.
    func hospitalRecord(id: UUID?) -> HospitalRecord? {
        guard let id else { return nil }
        return hospitalRecords.first { $0.id == id }
    }

    /// العمر بالسنوات إن عُرف تاريخ الميلاد.
    var ageYears: Int? {
        guard let birthDate else { return nil }
        return Calendar.current.dateComponents([.year], from: birthDate, to: .now).year
    }
}

/// فك ترميز متسامح: الملفات المحفوظة قبل إضافة حقل جديد تأخذ قيمته الافتراضية.
extension MedicalProfile {
    private enum CodingKeys: String, CodingKey {
        case name, ageGroup, conditions, healthNotes, allergies, isAlzheimerModeEnabled, caregiverPhone, prefersLightInterface, photoData, routine, healthClusterID, bloodType, birthDate, hospitalRecords, emergencyContacts, isDemoData
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        ageGroup = try container.decodeIfPresent(AgeGroup.self, forKey: .ageGroup) ?? .from40To59
        conditions = try container.decodeIfPresent(Set<ChronicCondition>.self, forKey: .conditions) ?? []
        healthNotes = try container.decodeIfPresent(String.self, forKey: .healthNotes) ?? ""
        allergies = try container.decodeIfPresent(String.self, forKey: .allergies) ?? ""
        isAlzheimerModeEnabled = try container.decodeIfPresent(Bool.self, forKey: .isAlzheimerModeEnabled) ?? false
        caregiverPhone = try container.decodeIfPresent(String.self, forKey: .caregiverPhone) ?? ""
        prefersLightInterface = try container.decodeIfPresent(Bool.self, forKey: .prefersLightInterface) ?? false
        photoData = try container.decodeIfPresent(Data.self, forKey: .photoData)
        routine = try container.decodeIfPresent(DailyRoutine.self, forKey: .routine) ?? .standard
        healthClusterID = try container.decodeIfPresent(String.self, forKey: .healthClusterID)
        bloodType = try container.decodeIfPresent(BloodType.self, forKey: .bloodType)
        birthDate = try container.decodeIfPresent(Date.self, forKey: .birthDate)
        hospitalRecords = try container.decodeIfPresent([HospitalRecord].self, forKey: .hospitalRecords) ?? []
        emergencyContacts = try container.decodeIfPresent([EmergencyContact].self, forKey: .emergencyContacts) ?? []
        isDemoData = try container.decodeIfPresent(Bool.self, forKey: .isDemoData) ?? false
    }
}

extension MedicalProfile {
    /// ملف تجريبي كامل لوضع الضيف: اسم، فئة عمرية، أمراض مزمنة، فصيلة دم، تجمع صحي، وملفات مستشفيات.
    static func demo(now: Date = .now) -> MedicalProfile {
        var profile = MedicalProfile(name: "ضيف جرعة")
        profile.ageGroup = .from40To59
        profile.conditions = [.diabetes, .hypertension]
        profile.healthNotes = "بيانات تجريبية للاطلاع على التطبيق، لا تخص مريضاً حقيقياً."
        profile.bloodType = .oPositive
        profile.birthDate = Calendar.current.date(byAdding: .year, value: -52, to: now)
        profile.healthClusterID = HealthClusterCatalog.clusters.first?.id
        profile.hospitalRecords = [
            HospitalRecord(hospitalName: "مستشفى الملك فهد", fileNumber: "1023456", notes: "عيادة القلب"),
            HospitalRecord(hospitalName: "مركز الرعاية الأولية – الحي", fileNumber: "88-1203"),
        ]
        profile.isDemoData = true
        return profile
    }
}

/// يحفظ الملف الطبي محلياً ويعرض حالته للواجهة.
@Observable
final class ProfileModel {
    private(set) var profile: MedicalProfile?

    var isComplete: Bool { profile != nil }

    private let storageKey = "jorah.medicalProfile"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(MedicalProfile.self, from: data) {
            profile = saved
        }
    }

    func save(_ newProfile: MedicalProfile) {
        profile = newProfile
        if let data = try? JSONEncoder().encode(newProfile) {
            defaults.set(data, forKey: storageKey)
        }
    }

    /// يعدّل جزءاً من الملف المحفوظ (مثل تفعيل وضع الزهايمر من الإعدادات).
    func update(_ change: (inout MedicalProfile) -> Void) {
        var updated = profile ?? MedicalProfile()
        change(&updated)
        save(updated)
    }

    func reset() {
        profile = nil
        defaults.removeObject(forKey: storageKey)
    }
}
