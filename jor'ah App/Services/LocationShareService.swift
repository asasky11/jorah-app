import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// بيانات إضافية تصف حالة النطاق الآمن لحظة النشر: الحالة وسببها، والحركة، والبطارية، والمرافق.
/// تُستخدم فقط لإثراء ما يُنشر؛ لا تُخزَّن في سجل الأحداث المحلي `ZoneEvent`.
nonisolated struct LocationContext: Equatable {
    /// "home" / "accompanied" / "caution" / "emergency".
    var state = "home"
    var reason: String?
    /// "walking" / "automotive" / "stationary" / "unknown".
    var motion: String?
    var speed: Double?
    var batteryLevel: Double?
    var companionName: String?
    /// أقرب شريك رعاية إلى المريض الآن، ليُظهر النظام له «أنت الأقرب».
    var nearestFollowerUID: String?
}

/// آخر موقع نشره المريض في السحاب ليراه شركاء الرعاية المرتبطون.
struct SharedLocation: Equatable {
    var point: GeoPoint
    var accuracy: Double
    var updatedAt: Date
    var isOutsideSafeZone: Bool
    var patientName: String
    var state: String?
    var reason: String?
    var motion: String?
    var speed: Double?
    var batteryLevel: Double?
    var companionName: String?
    var nearestFollowerUID: String?

    /// كم مضى على آخر تحديث بصيغة مقروءة.
    var ageText: String {
        let minutes = Int(Date.now.timeIntervalSince(updatedAt) / 60)
        if minutes < 1 { return "الآن" }
        if minutes < 60 { return "قبل \(minutes) دقيقة" }
        let hours = minutes / 60
        if hours < 24 { return "قبل \(hours) ساعة" }
        return "قبل \(hours / 24) يوم"
    }

    /// يُعدّ الموقع قديماً إذا مضى عليه أكثر من ١٥ دقيقة.
    var isStale: Bool { Date.now.timeIntervalSince(updatedAt) > 15 * 60 }
}

/// تنبيه خروج أو عودة نُشر في السحاب مع موقعه.
struct LocationAlert: Identifiable, Equatable {
    let id: String
    let date: Date
    let kind: ZoneEvent.Kind
    let point: GeoPoint
    let patientName: String
    var reason: String?
    var motion: String?
    var speed: Double?
    var batteryLevel: Double?
    var companionName: String?
    var nearestFollowerUID: String?
}

/// موقع شريك رعاية نشره هو نفسه (بموافقته) ليتحقق النطاق الآمن من مرافقته للمريض.
struct CompanionLocation: Identifiable, Equatable {
    let followerUID: String
    var name: String
    var point: GeoPoint
    var accuracy: Double
    var updatedAt: Date

    var id: String { followerUID }
    /// قراءة أقدم من دقيقتين لا تكفي لإثبات مرافقة حالية.
    var isStale: Bool { Date.now.timeIntervalSince(updatedAt) > 120 }
}

/// النطاق الآمن للمريض كما يراه شريك الرعاية: المركز وأنصاف أقطار الأطواق الثلاثة.
struct SharedZone: Equatable {
    var center: GeoPoint
    var greenRadius: Double
    var redRadius: Double
}

/// شريك رعاية ربط حسابه برمز المريض، كما هو مسجّل في السحاب.
struct FollowerRecord: Identifiable, Equatable {
    let uid: String
    let name: String
    let joinedAt: Date
    var role: CaregiverRole = .viewOnly
    /// بريد حساب الشريك إن عُرف، لمطابقته مع جهة الاتصال التي أدخلها المريض عند الدعوة.
    var email: String? = nil

    var id: String { uid }
}

/// دعوة موجّهة إلى قريب ببريده الإلكتروني؛ تظهر له داخل التطبيق عند دخوله بذلك البريد.
struct PartnerInvite: Identifiable, Equatable {
    let contactKey: String
    let patientUID: String
    let patientName: String
    let code: String
    let relation: String
    var role: CaregiverRole = .viewOnly
    let expiresAt: Date

    var id: String { contactKey }
}

/// رمز ربط تحقّقنا منه من السحاب قبل تسجيل أي ربط؛ تُبنى عليه شاشة المشاركة والتفويض.
struct ResolvedInvite: Identifiable, Equatable {
    let code: String
    let patientUID: String
    let patientName: String
    let role: CaregiverRole
    let expiresAt: Date?

    var id: String { code }
}

/// يربط حسابات المريض وشريك الرعاية، ثم يوزع ملخصات الرعاية والموقع عبر مستمعي Firestore اللحظيين.
///
/// جهة المريض: ينشر الموقع بشكل مخفف (كل دقيقة أو عند التحرك ٥٠ متراً) وفوراً عند الخروج من النطاق،
/// ويسجّل رمز دعوة أحادي الاستخدام. جهة الشريك: تتحقق من الرمز وتستهلكه ذرياً عند إنشاء العلاقة.
///
/// المسارات: `users/{uid}/location/current`، `users/{uid}/locationAlerts/{id}`،
/// `users/{uid}/followers/{followerUID}`، و`invites/{code}`.
@Observable
final class LocationShareService {
    enum Status: Equatable {
        case unavailable
        case idle
        case shared(Date)
        case failed(String)
    }

    private(set) var status: Status = FirebaseBootstrap.isConfigured ? .idle : .unavailable
    private(set) var lastPublishedPoint: GeoPoint?
    private(set) var lastPublishedAt: Date?
    private var lastPublishedOutside: Bool?
    private var isPublishing = false

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    var statusText: String {
        switch status {
        case .unavailable: "المشاركة السحابية غير مفعّلة"
        case .idle: "بانتظار أول تحديد للموقع"
        case .shared(let date): "آخر إرسال \(date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "ar"))))"
        case .failed(let message): "تعذّر الإرسال: \(message)"
        }
    }

    // MARK: - جهة المريض

    /// ينشر الموقع إن مرّ وقت كافٍ أو تحرك المريض مسافة كافية أو تغيّرت حالة النطاق.
    /// `minInterval`/`minDistance` أصغر أثناء الطوارئ (يُستدعى بقيم أقل من المستدعي) لمتابعة أدق.
    func publishIfNeeded(
        _ point: GeoPoint,
        accuracy: Double,
        isOutside: Bool,
        uid: String,
        patientName: String,
        context: LocationContext = LocationContext(),
        force: Bool = false,
        minInterval: TimeInterval = 60,
        minDistance: Double = 50
    ) async {
        guard isAvailable else { return }
        if !force, let lastPublishedAt, let lastPublishedPoint, lastPublishedOutside == isOutside {
            let elapsed = Date.now.timeIntervalSince(lastPublishedAt)
            let moved = point.location.distance(from: lastPublishedPoint.location)
            if elapsed < minInterval && moved < minDistance { return }
        }
        guard !isPublishing else { return }
        isPublishing = true
        defer { isPublishing = false }

        #if canImport(FirebaseFirestore)
        do {
            var data: [String: Any] = [
                "latitude": point.latitude,
                "longitude": point.longitude,
                "accuracy": accuracy,
                "isOutsideSafeZone": isOutside,
                "patientName": patientName,
                "updatedAt": FieldValue.serverTimestamp(),
                "state": context.state
            ]
            // مسح الحقول السابقة عند عدم انطباقها الآن، وإلا بقيت قيمة قديمة (مثل اسم مرافق سابق) ظاهرة للأبد.
            data["reason"] = context.reason ?? FieldValue.delete()
            data["motion"] = context.motion ?? FieldValue.delete()
            data["speed"] = context.speed ?? FieldValue.delete()
            data["batteryLevel"] = context.batteryLevel ?? FieldValue.delete()
            data["companionName"] = context.companionName ?? FieldValue.delete()
            data["nearestFollowerUID"] = context.nearestFollowerUID ?? FieldValue.delete()
            try await Firestore.firestore()
                .document("users/\(uid)/location/current")
                .setData(data, merge: true)
            lastPublishedPoint = point
            lastPublishedAt = .now
            lastPublishedOutside = isOutside
            status = .shared(.now)
        } catch {
            status = .failed(error.localizedDescription)
        }
        #endif
    }

    /// ينشر حدث خروج أو عودة أو تغيّر حالة ليصل فوراً إلى شركاء الرعاية.
    func publishAlert(_ event: ZoneEvent, uid: String, patientName: String, context: LocationContext = LocationContext()) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        do {
            var data: [String: Any] = [
                "kind": event.kind.rawValue,
                "latitude": event.point.latitude,
                "longitude": event.point.longitude,
                "patientName": patientName,
                "date": event.date
            ]
            if let reason = context.reason { data["reason"] = reason }
            if let motion = context.motion { data["motion"] = motion }
            if let speed = context.speed { data["speed"] = speed }
            if let batteryLevel = context.batteryLevel { data["batteryLevel"] = batteryLevel }
            if let companionName = context.companionName { data["companionName"] = companionName }
            if let nearestFollowerUID = context.nearestFollowerUID { data["nearestFollowerUID"] = nearestFollowerUID }
            try await Firestore.firestore()
                .document("users/\(uid)/locationAlerts/\(event.id.uuidString)")
                .setData(data)
        } catch {
            status = .failed(error.localizedDescription)
        }
        #endif
        await publishIfNeeded(
            event.point, accuracy: 0, isOutside: event.kind.isOutside, uid: uid, patientName: patientName,
            context: context, force: true
        )
    }

    // MARK: - النطاق والمرافقون

    /// ينشر مركز النطاق الآمن وأنصاف أقطاره ليرسمها شريك الرعاية على خريطته.
    func publishZone(_ zone: SafeZone, uid: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore()
            .document("users/\(uid)/location/zone")
            .setData([
                "latitude": zone.center.latitude,
                "longitude": zone.center.longitude,
                "greenRadius": zone.radius,
                "redRadius": zone.redRadius
            ])
        #endif
    }

    func zoneUpdates(patientUID: String) -> AsyncStream<SharedZone?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .document("users/\(patientUID)/location/zone")
                .addSnapshotListener { snapshot, _ in
                    continuation.yield(Self.sharedZone(from: snapshot?.data()))
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    /// ينشر شريك الرعاية موقعه الخاص (بموافقته) ليتحقق النطاق الآمن من مرافقته للمريض.
    func publishCompanion(_ point: GeoPoint, accuracy: Double, patientUID: String, followerUID: String, followerName: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore()
            .document("users/\(patientUID)/companions/\(followerUID)")
            .setData([
                "latitude": point.latitude,
                "longitude": point.longitude,
                "accuracy": accuracy,
                "name": followerName,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        #endif
    }

    func deleteCompanion(patientUID: String, followerUID: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("users/\(patientUID)/companions/\(followerUID)").delete()
        #endif
    }

    /// تدفق لحظي بمواقع كل شركاء الرعاية الذين فعّلوا مشاركة موقعهم للتحقق من المرافقة.
    func companionUpdates(patientUID: String) -> AsyncStream<[CompanionLocation]> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .collection("users/\(patientUID)/companions")
                .addSnapshotListener { snapshot, _ in
                    let records = snapshot?.documents.compactMap { Self.companionLocation(id: $0.documentID, from: $0.data()) } ?? []
                    continuation.yield(records)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    /// الرموز التي سُجّلت سحابياً في هذه الجلسة؛ إعادة فتح نافذة المشاركة بالرمز نفسه لا تعيد الكتابة.
    @ObservationIgnored private var registeredInviteCodes: Set<String> = []

    /// يسجّل رمز الدعوة في السحاب ليتمكن الشريك من ربط حسابه بالمريض.
    ///
    /// `CaregiverModel.createInvite` يعيد الرمز نفسه عشر دقائق، والقواعد تسمح للمريض بإعادة تسجيله
    /// ما دام صالحاً وغير مستخدم؛ لكن تجنّب الكتابة المكررة أسرع ولا يعتمد على ذلك.
    /// الاسم الفارغ يُستبدل بـ«المريض» لأن القواعد تشترط اسماً من ١ إلى ٨٠ حرفاً.
    func registerInvite(_ invite: InviteCode, patientUID: String, patientName: String) async throws {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        let key = "\(patientUID)|\(invite.code)"
        if registeredInviteCodes.contains(key) { return }
        let trimmedName = String(patientName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        try await Firestore.firestore()
            .document("invites/\(invite.code)")
            .setData([
                "patientUID": patientUID,
                "patientName": trimmedName.isEmpty ? "المريض" : trimmedName,
                "expiresAt": invite.expiresAt,
                "createdAt": invite.createdAt,
                "role": invite.role.rawValue
            ])
        registeredInviteCodes.insert(key)
        #endif
    }

    // MARK: - الربط العكسي: الشريك يعرض الرمز والمريض يمسحه

    /// نتيجة قبول المريض لرمز الشريك.
    struct AcceptedCaregiver: Equatable {
        let caregiverUID: String
        let caregiverName: String
    }

    /// يسجّل رمز الشريك في `caregiverInvites/{code}` ليعرضه كـ QR يمسحه المريض.
    func registerCaregiverInvite(_ invite: InviteCode, caregiverUID: String, caregiverName: String) async throws {
        guard isAvailable else { throw LinkError.unavailable }
        #if canImport(FirebaseFirestore)
        let trimmedName = String(caregiverName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        try await Firestore.firestore()
            .document("caregiverInvites/\(invite.code)")
            .setData([
                "caregiverUID": caregiverUID,
                "caregiverName": trimmedName.isEmpty ? "شريك رعاية" : trimmedName,
                "expiresAt": invite.expiresAt,
                "createdAt": invite.createdAt
            ])
        #endif
    }

    /// تدفق لحظي على رمز الشريك: يعيد المريض الذي مسحه فور قبوله (معرّفه واسمه).
    func caregiverInviteRedemptionUpdates(code: String) -> AsyncStream<(patientUID: String, patientName: String)?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore().document("caregiverInvites/\(code)").addSnapshotListener { snapshot, _ in
                guard let data = snapshot?.data(), let patientUID = data["redeemedBy"] as? String else {
                    continuation.yield(nil)
                    return
                }
                continuation.yield((patientUID, data["patientName"] as? String ?? "المريض"))
            }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    /// المريض يمسح رمز الشريك: يُنشئ مستند المتابع تحت حسابه ويعلّم الرمز مستخدماً في معاملة واحدة.
    func acceptCaregiverInvite(code rawCode: String, patientUID: String?, patientName: String) async throws -> AcceptedCaregiver {
        guard isAvailable else { throw LinkError.unavailable }
        guard let patientUID else { throw LinkError.notSignedIn }
        guard let code = InviteCode.code(fromScanned: rawCode) else { throw LinkError.notFound }
        #if canImport(FirebaseFirestore)
        let db = Firestore.firestore()
        let inviteRef = db.document("caregiverInvites/\(code)")
        let trimmedPatient = String(patientName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let safePatientName = trimmedPatient.isEmpty ? "المريض" : trimmedPatient
        var accepted: AcceptedCaregiver?
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            db.runTransaction({ transaction, errorPointer -> Any? in
                do {
                    let snapshot = try transaction.getDocument(inviteRef)
                    guard let data = snapshot.data(), let caregiverUID = data["caregiverUID"] as? String else {
                        errorPointer?.pointee = LinkError.notFound as NSError
                        return nil
                    }
                    guard caregiverUID != patientUID else {
                        errorPointer?.pointee = LinkError.ownCode as NSError
                        return nil
                    }
                    guard let expiresAt = (data["expiresAt"] as? Timestamp)?.dateValue(), expiresAt > .now else {
                        errorPointer?.pointee = LinkError.expired as NSError
                        return nil
                    }
                    if let redeemedBy = data["redeemedBy"] as? String, redeemedBy != patientUID {
                        errorPointer?.pointee = LinkError.alreadyUsed as NSError
                        return nil
                    }
                    let caregiverName = data["caregiverName"] as? String ?? "شريك رعاية"
                    let followerRef = db.document("users/\(patientUID)/followers/\(caregiverUID)")
                    transaction.setData([
                        "code": code,
                        "name": caregiverName,
                        "role": CaregiverRole.viewOnly.rawValue,
                        "joinedAt": FieldValue.serverTimestamp()
                    ], forDocument: followerRef)
                    transaction.updateData(["redeemedBy": patientUID, "patientName": safePatientName], forDocument: inviteRef)
                    accepted = AcceptedCaregiver(caregiverUID: caregiverUID, caregiverName: caregiverName)
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }, completion: { _, error in
                if let error {
                    let nsError = error as NSError
                    if nsError.domain == FirestoreErrorDomain, nsError.code == FirestoreErrorCode.permissionDenied.rawValue {
                        continuation.resume(throwing: LinkError.denied)
                    } else {
                        continuation.resume(throwing: error)
                    }
                } else {
                    continuation.resume()
                }
            })
        }
        guard let accepted else { throw LinkError.notFound }
        return accepted
        #else
        throw LinkError.unavailable
        #endif
    }

    // MARK: - الدعوات الموجّهة بالبريد


    /// مفتاح الدعوة الموجّهة: البريد بحروف صغيرة. أرقام الجوال لا تصلح لأن حساب الشريك لا يعرف رقم صاحبه.
    static func partnerInviteKey(for contact: String) -> String? {
        let trimmed = contact.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let parts = trimmed.split(separator: "@")
        guard parts.count == 2, parts[1].contains("."), trimmed.count <= 254 else { return nil }
        return trimmed
    }

    /// يسجّل دعوة باسم القريب (ببريده) ليراها عند تسجيل دخوله بذلك البريد ويقبلها بلمسة.
    func registerPartnerInvite(contact: String, patientUID: String, patientName: String, relation: String, invite: InviteCode) async throws {
        guard isAvailable, let key = Self.partnerInviteKey(for: contact) else { return }
        #if canImport(FirebaseFirestore)
        try await Firestore.firestore()
            .document("partnerInvites/\(key)")
            .setData([
                "patientUID": patientUID,
                "patientName": patientName,
                "code": invite.code,
                "relation": relation,
                "createdAt": invite.createdAt,
                "expiresAt": invite.expiresAt,
                "role": invite.role.rawValue
            ])
        #endif
    }

    /// الدعوة الموجّهة إلى بريد المستخدم الحالي إن وُجدت ولم تنتهِ.
    func fetchPartnerInvite(forEmail email: String) async -> PartnerInvite? {
        guard isAvailable, let key = Self.partnerInviteKey(for: email) else { return nil }
        #if canImport(FirebaseFirestore)
        guard let document = try? await Firestore.firestore().document("partnerInvites/\(key)").getDocument(),
              let data = document.data(),
              let patientUID = data["patientUID"] as? String,
              let code = data["code"] as? String,
              let expiresAt = (data["expiresAt"] as? Timestamp)?.dateValue(),
              expiresAt > .now else { return nil }
        return PartnerInvite(
            contactKey: key,
            patientUID: patientUID,
            patientName: data["patientName"] as? String ?? "المريض",
            code: code,
            relation: data["relation"] as? String ?? "",
            role: CaregiverRole(rawValue: data["role"] as? String ?? "") ?? .viewOnly,
            expiresAt: expiresAt
        )
        #else
        return nil
        #endif
    }

    func deletePartnerInvite(contactKey: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("partnerInvites/\(contactKey)").delete()
        #endif
    }

    /// يعلن حالة المشاركة (تعمل أو متوقفة) ليعرف الشريك أن المريض أوقفها بدل انتظار موقع لن يصل.
    func setSharingStatus(_ isSharing: Bool, uid: String, patientName: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore()
            .document("users/\(uid)/location/status")
            .setData([
                "isSharing": isSharing,
                "patientName": patientName,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        #endif
    }

    /// يحذف آخر موقع منشور عند إيقاف المشاركة.
    func clearPublishedLocation(uid: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("users/\(uid)/location/current").delete()
        #endif
        lastPublishedPoint = nil
        lastPublishedAt = nil
        lastPublishedOutside = nil
        status = .idle
    }

    /// تدفق لحظي بالشركاء الذين ربطوا حسابهم بالمريض، ليُعلَم المريض فور قبول أي دعوة.
    func followerUpdates(patientUID: String) -> AsyncStream<[FollowerRecord]> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .collection("users/\(patientUID)/followers")
                .addSnapshotListener { snapshot, _ in
                    let records = snapshot?.documents.map { document in
                        FollowerRecord(
                            uid: document.documentID,
                            name: document.data()["name"] as? String ?? "شريك رعاية",
                            // قبل وصول ختم الخادم تكون القيمة فارغة؛ تُهمل حتى يصل التحديث المؤكد.
                            joinedAt: (document.data()["joinedAt"] as? Timestamp)?.dateValue() ?? .distantPast,
                            role: CaregiverRole(rawValue: document.data()["role"] as? String ?? "") ?? .viewOnly,
                            email: document.data()["email"] as? String
                        )
                    } ?? []
                    continuation.yield(records)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    /// يحذف شريكاً مرتبطاً فعلياً من السحاب؛ يقطع وصوله إلى الموقع والجدول والمؤشرات فوراً.
    func removeFollower(patientUID: String, followerUID: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("users/\(patientUID)/followers/\(followerUID)").delete()
        #endif
    }

    /// يحدّث تفضيلات التنبيه لهذا الشريك تحديداً (حقل إضافي فقط على مستنده العام الموجود أصلاً)،
    /// ليقرأها جهازه قبل إرسال أي تنبيه محلي بدل إرسالها للجميع بلا تمييز.
    func updateFollowerNotifications(patientUID: String, followerUID: String, notifications: CaregiverNotifications) async {
        guard isAvailable, !followerUID.isEmpty else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore()
            .document("users/\(patientUID)/followers/\(followerUID)")
            .setData([
                "notifications": [
                    "doseTaken": notifications.doseTaken,
                    "doseLate": notifications.doseLate,
                    "appointments": notifications.appointments,
                    "safeZoneExit": notifications.safeZoneExit,
                    "courseEnding": notifications.courseEnding
                ]
            ], merge: true)
        #endif
    }

    /// يقرأ تفضيلات التنبيه التي ضبطها المريض لهذا الشريك تحديداً من مستنده الخاص؛ القيم الافتراضية
    /// (كلها مفعّلة عدا تأكيد الجرعة) إن لم يضبطها المريض بعد.
    func followerNotifications(patientUID: String, followerUID: String) async -> CaregiverNotifications {
        guard isAvailable, !followerUID.isEmpty else { return CaregiverNotifications() }
        #if canImport(FirebaseFirestore)
        guard let document = try? await Firestore.firestore().document("users/\(patientUID)/followers/\(followerUID)").getDocument(),
              let dict = document.data()?["notifications"] as? [String: Bool] else { return CaregiverNotifications() }
        return CaregiverNotifications(
            doseTaken: dict["doseTaken"] ?? false,
            doseLate: dict["doseLate"] ?? true,
            appointments: dict["appointments"] ?? true,
            safeZoneExit: dict["safeZoneExit"] ?? true,
            courseEnding: dict["courseEnding"] ?? true
        )
        #else
        return CaregiverNotifications()
        #endif
    }

    // MARK: - جهة الشريك

    enum LinkError: LocalizedError {
        case unavailable
        case notFound
        case expired
        case notSignedIn
        case ownCode
        case denied
        case alreadyUsed
        case changed

        var errorDescription: String? {
            switch self {
            case .unavailable: "المزامنة السحابية غير مفعّلة على هذا الجهاز."
            case .notFound: "الرمز غير معروف. تأكد أن المريض مسجّل الدخول بحسابه عند إنشاء الرمز، وأنك كتبته كما يظهر على هاتفه."
            case .expired: "انتهت صلاحية هذا الرمز. اطلب من المريض إنشاء رمز جديد."
            case .notSignedIn: "سجّل الدخول بحساب Google أو Apple أو البريد لربط حسابك بالمريض."
            case .ownCode: "هذا رمزك أنت. يُمسح من هاتف القريب الذي سيتابع رعايتك، لا من هاتفك."
            case .denied: "تعذّر الربط بهذا الرمز. اطلب من المريض إنشاء رمز جديد من «شركاء الرعاية ← رمز الربط» ثم أعد المحاولة."
            case .alreadyUsed: "استُخدم رابط الدعوة من قبل. اطلب من المريض إنشاء رابط جديد."
            case .changed: "تغيّرت صلاحية الدعوة. اطلب من المريض إنشاء رابط جديد."
            }
        }
    }

    /// يحل رمز الدعوة إلى بيانات المريض دون تسجيل أي ربط، لتُعرض شاشة المشاركة والتفويض أولاً.
    func resolveInvite(code: String, followerUID: String?) async throws -> ResolvedInvite {
        guard isAvailable else { throw LinkError.unavailable }
        guard let followerUID else { throw LinkError.notSignedIn }
        guard let normalized = InviteCode.code(fromScanned: code) else { throw LinkError.notFound }
        #if canImport(FirebaseFirestore)
        let document = try await Firestore.firestore().document("invites/\(normalized)").getDocument()
        guard let data = document.data(),
              let patientUID = data["patientUID"] as? String else { throw LinkError.notFound }
        let expiresAt = (data["expiresAt"] as? Timestamp)?.dateValue()
        if let expiresAt, expiresAt < .now { throw LinkError.expired }
        if patientUID == followerUID { throw LinkError.ownCode }
        if let redeemedBy = data["redeemedBy"] as? String, redeemedBy != followerUID {
            throw LinkError.alreadyUsed
        }
        return ResolvedInvite(
            code: normalized,
            patientUID: patientUID,
            patientName: data["patientName"] as? String ?? "المريض",
            role: CaregiverRole(rawValue: data["role"] as? String ?? "") ?? .viewOnly,
            expiresAt: expiresAt
        )
        #else
        throw LinkError.unavailable
        #endif
    }

    /// يسجّل هذا الحساب متابعاً للمريض بعد موافقة الشريك في شاشة المشاركة والتفويض.
    /// `followerName` هو الاسم الذي اختار الشريك إظهاره، و`followerEmail` لا يُرسل إلا إن فوّض بإظهاره.
    func link(_ invite: ResolvedInvite, followerUID: String?, followerName: String, followerEmail: String? = nil) async throws -> LinkedPatient {
        guard isAvailable else { throw LinkError.unavailable }
        guard let followerUID else { throw LinkError.notSignedIn }
        #if canImport(FirebaseFirestore)
        // القواعد تشترط اسماً من ١ إلى ٨٠ حرفاً.
        let name = String(followerName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let db = Firestore.firestore()
        let inviteRef = db.document("invites/\(invite.code)")
        let followerRef = db.document("users/\(invite.patientUID)/followers/\(followerUID)")
        var fields: [String: Any] = [
            "code": invite.code,
            "name": name.isEmpty ? "شريك رعاية" : name,
            "role": invite.role.rawValue,
            "joinedAt": FieldValue.serverTimestamp()
        ]
        if let email = Self.partnerInviteKey(for: followerEmail ?? "") { fields["email"] = email }
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                db.runTransaction({ transaction, errorPointer -> Any? in
                    do {
                        let snapshot = try transaction.getDocument(inviteRef)
                        guard let data = snapshot.data(),
                              data["patientUID"] as? String == invite.patientUID else {
                            errorPointer?.pointee = LinkError.notFound as NSError
                            return nil
                        }
                        guard let expiresAt = (data["expiresAt"] as? Timestamp)?.dateValue(),
                              expiresAt > .now else {
                            errorPointer?.pointee = LinkError.expired as NSError
                            return nil
                        }
                        let currentRole = CaregiverRole(rawValue: data["role"] as? String ?? "") ?? .viewOnly
                        guard currentRole == invite.role else {
                            errorPointer?.pointee = LinkError.changed as NSError
                            return nil
                        }
                        if let redeemedBy = data["redeemedBy"] as? String {
                            guard redeemedBy == followerUID else {
                                errorPointer?.pointee = LinkError.alreadyUsed as NSError
                                return nil
                            }
                        } else {
                            transaction.updateData(["redeemedBy": followerUID], forDocument: inviteRef)
                        }
                        transaction.setData(fields, forDocument: followerRef, merge: true)
                        return nil
                    } catch {
                        errorPointer?.pointee = error as NSError
                        return nil
                    }
                }, completion: { _, error in
                    if let error {
                        let nsError = error as NSError
                        if nsError.domain == FirestoreErrorDomain,
                           nsError.code == FirestoreErrorCode.permissionDenied.rawValue {
                            continuation.resume(throwing: LinkError.denied)
                        } else {
                            continuation.resume(throwing: error)
                        }
                    } else {
                        continuation.resume()
                    }
                })
            }
        } catch {
            // رفض القواعد (رمز لم يعد صالحاً أو لا يخص هذا المريض) يُعرض برسالة مفهومة بدل نص النظام.
            throw error
        }
        return LinkedPatient(uid: invite.patientUID, name: invite.patientName, code: invite.code, linkedAt: .now)
        #else
        throw LinkError.unavailable
        #endif
    }

    /// يحل رمز الدعوة ويسجّل الربط في خطوة واحدة (للدعوات الواردة بالبريد التي قُبلت صراحة).
    func link(code: String, followerUID: String?, followerName: String, followerEmail: String? = nil) async throws -> LinkedPatient {
        let invite = try await resolveInvite(code: code, followerUID: followerUID)
        return try await link(invite, followerUID: followerUID, followerName: followerName, followerEmail: followerEmail)
    }

    /// تدفق لحظي لآخر موقع للمريض؛ ينتهي عند إلغاء المهمة.
    func locationUpdates(patientUID: String) -> AsyncStream<SharedLocation?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .document("users/\(patientUID)/location/current")
                .addSnapshotListener { snapshot, _ in
                    continuation.yield(Self.sharedLocation(from: snapshot?.data()))
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    /// تدفق لحظي لحالة المشاركة لدى المريض: `false` إن أوقفها، و`nil` إن لم يُعلن حالة بعد.
    func sharingStatusUpdates(patientUID: String) -> AsyncStream<Bool?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .document("users/\(patientUID)/location/status")
                .addSnapshotListener { snapshot, _ in
                    continuation.yield(snapshot?.data()?["isSharing"] as? Bool)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    /// تدفق لحظي لآخر تنبيهات الخروج والعودة (الأحدث أولاً).
    func alertUpdates(patientUID: String) -> AsyncStream<[LocationAlert]> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .collection("users/\(patientUID)/locationAlerts")
                .order(by: "date", descending: true)
                .limit(to: 20)
                .addSnapshotListener { snapshot, _ in
                    let alerts = snapshot?.documents.compactMap { Self.locationAlert(id: $0.documentID, from: $0.data()) } ?? []
                    continuation.yield(alerts)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    // MARK: - فك الترميز

    #if canImport(FirebaseFirestore)
    private static func sharedLocation(from data: [String: Any]?) -> SharedLocation? {
        guard let data,
              let latitude = data["latitude"] as? Double,
              let longitude = data["longitude"] as? Double else { return nil }
        return SharedLocation(
            point: GeoPoint(latitude: latitude, longitude: longitude),
            accuracy: data["accuracy"] as? Double ?? 0,
            updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue() ?? .now,
            isOutsideSafeZone: data["isOutsideSafeZone"] as? Bool ?? false,
            patientName: data["patientName"] as? String ?? "المريض",
            state: data["state"] as? String,
            reason: data["reason"] as? String,
            motion: data["motion"] as? String,
            speed: data["speed"] as? Double,
            batteryLevel: data["batteryLevel"] as? Double,
            companionName: data["companionName"] as? String,
            nearestFollowerUID: data["nearestFollowerUID"] as? String
        )
    }

    private static func locationAlert(id: String, from data: [String: Any]) -> LocationAlert? {
        guard let latitude = data["latitude"] as? Double,
              let longitude = data["longitude"] as? Double,
              let kindRaw = data["kind"] as? String,
              let kind = ZoneEvent.Kind(rawValue: kindRaw) else { return nil }
        return LocationAlert(
            id: id,
            date: (data["date"] as? Timestamp)?.dateValue() ?? .now,
            kind: kind,
            point: GeoPoint(latitude: latitude, longitude: longitude),
            patientName: data["patientName"] as? String ?? "المريض",
            reason: data["reason"] as? String,
            motion: data["motion"] as? String,
            speed: data["speed"] as? Double,
            batteryLevel: data["batteryLevel"] as? Double,
            companionName: data["companionName"] as? String,
            nearestFollowerUID: data["nearestFollowerUID"] as? String
        )
    }

    private static func sharedZone(from data: [String: Any]?) -> SharedZone? {
        guard let data,
              let latitude = data["latitude"] as? Double,
              let longitude = data["longitude"] as? Double,
              let green = data["greenRadius"] as? Double,
              let red = data["redRadius"] as? Double else { return nil }
        return SharedZone(center: GeoPoint(latitude: latitude, longitude: longitude), greenRadius: green, redRadius: red)
    }

    private static func companionLocation(id: String, from data: [String: Any]) -> CompanionLocation? {
        guard let latitude = data["latitude"] as? Double,
              let longitude = data["longitude"] as? Double else { return nil }
        return CompanionLocation(
            followerUID: id,
            name: data["name"] as? String ?? "شريك رعاية",
            point: GeoPoint(latitude: latitude, longitude: longitude),
            accuracy: data["accuracy"] as? Double ?? 0,
            updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue() ?? .now
        )
    }
    #endif
}
