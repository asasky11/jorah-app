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
}

/// صلاحية الشريك: متابعة فقط، أو تعديل الأدوية والمواعيد عن بُعد.
enum CaregiverRole: String, Codable, CaseIterable, Identifiable, Equatable {
    case viewOnly
    case editor

    var id: Self { self }

    var title: String {
        switch self {
        case .viewOnly: "متابعة فقط"
        case .editor: "مشاركة موسعة (قيد التطوير)"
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
///
/// تُزامَن إلى `users/{uid}/followers/{followerUID}` ليقرأها جهاز الشريك نفسه (حقل تفضيل إضافي
/// فقط، لا بنية إشعارات push)، ويستخدمها لبوابة تنبيهاته المحلية بدل إرسالها للجميع بلا تمييز.
struct CaregiverNotifications: Codable, Equatable {
    /// إشعار فور تأكيد المريض تناول الجرعة.
    var doseTaken = false
    /// تنبيه عاجل إذا مرّت ٣٠ دقيقة دون تأكيد الجرعة.
    var doseLate = true
    /// تنبيه بالمواعيد الطبية القادمة.
    var appointments = true
    /// تنبيه طوارئ عند خروج المريض من النطاق الآمن (وضع الزهايمر).
    var safeZoneExit = true
    /// تنبيه بقرب انتهاء دواء محدد المدة (كورس قصير) أو حاجته لإعادة الصرف.
    var courseEnding = true

    init(doseTaken: Bool = false, doseLate: Bool = true, appointments: Bool = true, safeZoneExit: Bool = true, courseEnding: Bool = true) {
        self.doseTaken = doseTaken
        self.doseLate = doseLate
        self.appointments = appointments
        self.safeZoneExit = safeZoneExit
        self.courseEnding = courseEnding
    }

    private enum CodingKeys: String, CodingKey { case doseTaken, doseLate, appointments, safeZoneExit, courseEnding }

    /// فك ترميز متسامح: البطاقات المحفوظة قبل إضافة courseEnding تأخذ قيمته الافتراضية.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        doseTaken = try container.decodeIfPresent(Bool.self, forKey: .doseTaken) ?? false
        doseLate = try container.decodeIfPresent(Bool.self, forKey: .doseLate) ?? true
        appointments = try container.decodeIfPresent(Bool.self, forKey: .appointments) ?? true
        safeZoneExit = try container.decodeIfPresent(Bool.self, forKey: .safeZoneExit) ?? true
        courseEnding = try container.decodeIfPresent(Bool.self, forKey: .courseEnding) ?? true
    }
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
    /// معرّف حساب الشريك السحابي بعد قبوله الدعوة (مفتاح مستند `users/{uid}/followers/{followerUID}`)،
    /// لازم لإبطال وصوله فعلياً عند إزالته. فارغ ما دام بانتظار القبول.
    var followerUID: String? = nil
    /// صورة وجه الشريك مصغّرة، تُعرض في لوحة الاتصال بالوجوه على شاشة المريض.
    var photoData: Data? = nil

    init(

        id: UUID = UUID(),
        name: String,
        relation: CaregiverRelation,
        phone: String = "",
        role: CaregiverRole = .viewOnly,
        notifications: CaregiverNotifications = CaregiverNotifications(),
        status: CaregiverStatus = .pending,
        addedAt: Date = .now,
        followerUID: String? = nil,
        photoData: Data? = nil
    ) {

        self.id = id
        self.name = name
        self.relation = relation
        self.phone = phone
        self.role = role
        self.notifications = notifications
        self.status = status
        self.addedAt = addedAt
        self.followerUID = followerUID
        self.photoData = photoData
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
    let validity: TimeInterval = 10 * 60
    let role: CaregiverRole

    var expiresAt: Date { createdAt.addingTimeInterval(validity) }
    var isExpired: Bool { expiresAt < .now }

    /// رابط الدعوة بمخطط التطبيق: يفتح جرعة مباشرة عند مسح رمز QR بكاميرا iPhone أو من داخل التطبيق.
    var link: String { "jorah://invite/\(code)" }

    init(code: String, createdAt: Date, role: CaregiverRole = .viewOnly) {
        self.code = code
        self.createdAt = createdAt
        self.role = role
    }

    /// يستخرج رمز الربط من رابط التطبيق، أو رابط ويب قديم، أو الرمز نفسه.
    static func code(fromScanned text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), ["jorah", "https", "http"].contains(scheme) {
            if let last = url.pathComponents.last, isValidCode(last) { return normalized(last) }
            if scheme == "jorah", let host = url.host, isValidCode(host) { return normalized(host) }
        }
        return isValidCode(trimmed) ? normalized(trimmed) : nil
    }

    static func isValidCode(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        let legacyCode = scalars.count == 6 && scalars.allSatisfy {
            (50...57).contains($0.value) || (65...90).contains($0.value)
        }
        let secureToken = scalars.count == 43 && scalars.allSatisfy {
            (48...57).contains($0.value)
                || (65...90).contains($0.value)
                || (97...122).contains($0.value)
                || $0.value == 45
                || $0.value == 95
        }
        return legacyCode || secureToken
    }

    private static func normalized(_ value: String) -> String {
        value.count == 6 ? value.uppercased() : value
    }

    static func generate(now: Date = .now, role: CaregiverRole = .viewOnly) -> InviteCode {
        var generator = SystemRandomNumberGenerator()
        let bytes = Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
        let token = bytes.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return InviteCode(code: token, createdAt: now, role: role)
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([Caregiver].self, from: data) {
            caregivers = saved
        } else {
            caregivers = []
        }
        purgeSampleDataIfNeeded(flagKey: "jorah.caregivers.samplesPurged.local")
    }

    /// يزرع شركاء تجريبيين لوضع الضيف إن لم يكونوا موجودين.
    func seedDemoData() {
        guard !caregivers.contains(where: \.isSampleData) else { return }
        caregivers.append(contentsOf: Caregiver.samples)
        persist()
    }

    /// يحذف الشركاء التجريبيين ويبقي من أضافهم المستخدم.
    func removeSampleData() {
        let cleaned = caregivers.filter { !$0.isSampleData }
        guard cleaned.count != caregivers.count else { return }
        caregivers = cleaned
        persist()
    }

    /// يحذف شركاء العرض التجريبيين القدامى مرة واحدة فقط، مع الإبقاء على من أضافهم المستخدم.
    func purgeSampleDataIfNeeded(flagKey: String) {
        guard !defaults.bool(forKey: flagKey) else { return }
        defaults.set(true, forKey: flagKey)
        let cleaned = caregivers.filter { !$0.isSampleData }
        guard cleaned.count != caregivers.count else { return }
        caregivers = cleaned
        persist()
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

    /// عند قبول الدعوة يُفعَّل الشريك المطابق: أولاً بالبريد الذي دُعي به، ثم بالاسم،
    /// وإلا فأول شريك ما زال بانتظار القبول، وإلا يُضاف شريكاً نشطاً جديداً بالاسم الوارد.
    func activate(follower: FollowerRecord) {
        let name = follower.name.trimmingCharacters(in: .whitespaces)
        let email = follower.email?.trimmingCharacters(in: .whitespaces).lowercased()
        let byEmail = caregivers.firstIndex { caregiver in
            guard let email, !email.isEmpty else { return false }
            return caregiver.phone.trimmingCharacters(in: .whitespaces).lowercased() == email
        }
        let byName = caregivers.firstIndex { $0.name.trimmingCharacters(in: .whitespaces).localizedCaseInsensitiveCompare(name) == .orderedSame }
        let pendingOnly = caregivers.indices.filter { caregivers[$0].status == .pending }
        if let index = byEmail ?? byName ?? (pendingOnly.count == 1 ? pendingOnly.first : nil) {
            caregivers[index].status = .active
            caregivers[index].role = follower.role
            caregivers[index].followerUID = follower.uid
            // الاسم الحقيقي من حساب الشريك أدق مما كتبه المريض إن اختلفا جوهرياً.
            if byEmail != nil, byName == nil, !name.isEmpty, caregivers[index].name.isEmpty { caregivers[index].name = name }
        } else {
            caregivers.append(Caregiver(name: name.isEmpty ? "شريك رعاية" : name, relation: .relative, phone: email ?? "", role: follower.role, status: .active, followerUID: follower.uid))
        }
        // الرمز الحالي استُهلك فعلاً بانضمام هذا الشريك؛ إبطاله محلياً حتى لا يُعرَض على شخص آخر
        // خلال مهلة الـ١٠ دقائق فيفشل بـ«هذا الرمز استُخدم من قبل» عند دعوة شخص ثانٍ بسرعة.
        currentInvite = nil
        persist()
    }

    /// توافق مع الاستدعاءات القديمة بالاسم فقط.
    func activate(followerNamed name: String) {
        activate(follower: FollowerRecord(uid: "", name: name, joinedAt: .now))
    }

    /// ينشئ رمز ربط جديداً أو يعيد الحالي إن كان صالحاً.
    @discardableResult
    func createInvite(role: CaregiverRole = .viewOnly) -> InviteCode {
        if let currentInvite, !currentInvite.isExpired, currentInvite.role == role { return currentInvite }
        let invite = InviteCode.generate(role: role)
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
    /// هل هذا الشريك من بيانات العرض التجريبية القديمة (نفس الاسم ورقم الجوال)؟
    var isSampleData: Bool {
        Self.samples.contains { $0.name == name && $0.phone == phone && $0.relation == relation }
    }

    /// بيانات عرض للمعاينات فقط؛ لم تعد تُزرع في بيانات المستخدم.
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
