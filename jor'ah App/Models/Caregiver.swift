import Foundation
import Observation

/// صلة القرابة بين المريض وشريك الرعاية.
enum CaregiverRelation: String, Codable, CaseIterable, Identifiable, Equatable {
    case parent, son, daughter, spouse, brother, sister, professional, relative

    var id: Self { self }

    var title: String {
        switch self {
        case .parent: "أب / أم"
        case .son: "ابن"
        case .daughter: "ابنة"
        case .spouse: "زوج / زوجة"
        case .brother: "أخ"
        case .sister: "أخت"
        case .relative: "أخرى"
        case .professional: "مقدم رعاية طبي"
        }
    }

    var symbolName: String {
        switch self {
        case .parent: "figure.and.child.holdinghands"
        case .son, .daughter: "figure.child"
        case .spouse: "heart.fill"
        case .brother, .sister: "person.2"
        case .professional: "stethoscope"
        case .relative: "person"
        }
    }
}

/// جهة اتصال مقترحة للدعوة (عرض أولي إلى حين ربط جهات الاتصال والحسابات).
struct SuggestedContact: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let relation: CaregiverRelation
    let contact: String

    static let samples: [SuggestedContact] = [
        SuggestedContact(name: "أحمد محمد", relation: .brother, contact: "0551112233"),
        SuggestedContact(name: "سارة علي", relation: .sister, contact: "0554445566"),
        SuggestedContact(name: "محمد عبدالله", relation: .parent, contact: "0507778899"),
        SuggestedContact(name: "د. ريم الشمري", relation: .professional, contact: "reem@clinic.sa")
    ]
}

/// صلاحية الشريك: متابعة فقط، أو تعديل الأدوية والمواعيد عن بُعد.
enum CaregiverRole: String, Codable, CaseIterable, Identifiable, Equatable {
    case viewOnly
    case editor

    var id: Self { self }

    var title: String {
        switch self {
        case .viewOnly: "متابعة فقط"
        case .editor: "تعديل الأدوية والمواعيد"
        }
    }

    var shortTitle: String {
        switch self {
        case .viewOnly: "متابعة"
        case .editor: "تعديل"
        }
    }

    var symbolName: String {
        switch self {
        case .viewOnly: "eye"
        case .editor: "pencil.and.list.clipboard"
        }
    }
}

/// حالة الربط: بانتظار قبول الدعوة أو نشط ومتزامن.
enum CaregiverStatus: String, Codable, Equatable {
    case pending
    case active
}

/// التنبيهات التي تصل إلى هذا الشريك.
struct CaregiverNotifications: Codable, Equatable {
    /// إشعار فور تأكيد المريض تناول الجرعة.
    var doseTaken = false
    /// تنبيه عاجل إذا مرّت ٣٠ دقيقة دون تأكيد الجرعة.
    var doseLate = true
    /// تنبيه بالمواعيد الطبية القادمة.
    var appointments = true
    /// تنبيه طوارئ عند خروج المريض من النطاق الآمن (وضع الزهايمر).
    var safeZoneExit = true
}

/// شريك رعاية واحد مرتبط بحساب المريض.
struct Caregiver: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var relation: CaregiverRelation
    var phone: String
    var role: CaregiverRole
    var notifications: CaregiverNotifications
    var status: CaregiverStatus
    var addedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        relation: CaregiverRelation,
        phone: String = "",
        role: CaregiverRole = .viewOnly,
        notifications: CaregiverNotifications = CaregiverNotifications(),
        status: CaregiverStatus = .pending,
        addedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.relation = relation
        self.phone = phone
        self.role = role
        self.notifications = notifications
        self.status = status
        self.addedAt = addedAt
    }

    /// الحرف الأول من الاسم للصورة الرمزية.
    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)) }
}

extension CaregiverModel {
    /// هل سبقت دعوة هذا الشخص (بالاسم أو بجهة الاتصال)؟
    func isInvited(_ suggestion: SuggestedContact) -> Bool {
        caregivers.contains { $0.name == suggestion.name || (!suggestion.contact.isEmpty && $0.phone == suggestion.contact) }
    }
}

/// رمز ربط مؤقت يشاركه المريض مع قريبه عبر QR أو رابط.
struct InviteCode: Equatable {
    let code: String
    let createdAt: Date
    let validity: TimeInterval = 24 * 60 * 60

    var expiresAt: Date { createdAt.addingTimeInterval(validity) }
    var isExpired: Bool { expiresAt < .now }

    /// النص المشفّر في رمز QR ورابط الدعوة.
    var link: String { "https://jorah.app/invite/\(code)" }

    static func generate(now: Date = .now) -> InviteCode {
        // نستبعد الأحرف المتشابهة (0/O، 1/I) لتسهيل قراءة الرمز بصوت عالٍ.
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let code = String((0..<6).map { _ in alphabet.randomElement() ?? "A" })
        return InviteCode(code: code, createdAt: now)
    }
}

/// يدير شركاء الرعاية ورمز الدعوة الحالي، ويحفظ الشركاء محلياً.
@Observable
final class CaregiverModel {
    private(set) var caregivers: [Caregiver]
    private(set) var currentInvite: InviteCode?

    var activeCount: Int { caregivers.filter { $0.status == .active }.count }

    private let storageKey = "jorah.caregivers"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, seedSamples: Bool = true) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([Caregiver].self, from: data) {
            caregivers = saved
        } else {
            // بيانات عرض أولية إلى حين ربط الحسابات عبر Firebase.
            caregivers = seedSamples ? Caregiver.samples : []
        }
    }

    func add(_ caregiver: Caregiver) {
        caregivers.append(caregiver)
        persist()
    }

    func update(_ caregiver: Caregiver) {
        guard let index = caregivers.firstIndex(where: { $0.id == caregiver.id }) else { return }
        caregivers[index] = caregiver
        persist()
    }

    func remove(_ id: Caregiver.ID) {
        caregivers.removeAll { $0.id == id }
        persist()
    }

    /// يستبدل القائمة كاملة بلقطة مستعادة من السحاب.
    func replaceAll(_ newCaregivers: [Caregiver]) {
        caregivers = newCaregivers
        persist()
    }

    /// ينشئ رمز ربط جديداً أو يعيد الحالي إن كان صالحاً.
    @discardableResult
    func createInvite() -> InviteCode {
        if let currentInvite, !currentInvite.isExpired { return currentInvite }
        let invite = InviteCode.generate()
        currentInvite = invite
        return invite
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(caregivers) {
            defaults.set(data, forKey: storageKey)
        }
    }
}

extension Caregiver {
    static let samples: [Caregiver] = [
        Caregiver(
            name: "خالد",
            relation: .son,
            phone: "0551234567",
            role: .editor,
            notifications: CaregiverNotifications(doseTaken: true, doseLate: true, appointments: true, safeZoneExit: true),
            status: .active
        ),
        Caregiver(
            name: "نورة",
            relation: .daughter,
            phone: "0559876543",
            role: .viewOnly,
            status: .pending
        )
    ]
}
