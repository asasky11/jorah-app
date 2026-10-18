import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// دواء محدد المدة يقترب من نهايته أو انتهى منذ أيام قليلة، كما يراه شريك الرعاية.
struct EndingMedicationCourse: Codable, Equatable, Identifiable {
    var id: String { name }
    var name: String
    var endDate: Date
}

/// ما يراه شريك الرعاية من جدول المريض: جرعات اليوم، المواعيد القادمة، وهل وضع رعاية الزهايمر مفعّل.
/// لا يحتوي الملف الطبي الكامل ولا قائمة الشركاء ولا الإعدادات؛ تلك تبقى خاصة بالمريض.
struct SharedCareSummary: Codable, Equatable {
    var patientName: String
    var isAlzheimerModeEnabled: Bool
    /// جرعات اليوم (بكل حالاتها) والمواعيد المعلّقة خلال الأسبوعين القادمين.
    var items: [ReminderItem]
    /// آخر تأكيد جرعة على الإطلاق، حتى لو كان في يوم سابق.
    var lastConfirmation: Date?
    /// الأدوية محددة المدة التي تنتهي خلال الأسبوعين القادمين أو انتهت قبل ٣ أيام فأقل.
    var endingCourses: [EndingMedicationCourse] = []
    var updatedAt: Date
    /// آخر مزاج مسجّل من البطاقة اليومية (اختياري حتى تبقى اللقطات القديمة قابلة للقراءة).
    var lastMood: String?
    /// آخر مستوى ألم مسجّل (١–١٠) وموضعه.
    var lastPainLevel: Int?
    var lastPainZone: String?
    var lastCheckInAt: Date?
    /// أدوية اقترب نفادها (تنبيه إعادة الصرف الاستباقي).
    var refillAlerts: [String]?


    /// نافذة المواعيد والكورسات المنتهية التي تُشارك مع الشريك.
    static let appointmentsWindowDays = 14
    /// مهلة سماح بعد الانتهاء حتى لا يختفي تنبيه الكورس المنتهي فوراً من شاشة الشريك.
    private static let endedCourseGraceDays = 3

    /// يبني الملخص من جدول المريض الكامل.
    init(items allItems: [ReminderItem], medications: [MedicationInfo] = [], profile: MedicalProfile?, patientName: String, latestCheckIn: DailyCheckIn? = nil, now: Date = .now, calendar: Calendar = .current) {

        let horizon = calendar.date(byAdding: .day, value: Self.appointmentsWindowDays, to: now) ?? now
        var shared = allItems.filter { item in
            switch item.type {
            case .medication: calendar.isDate(item.time, inSameDayAs: now)
            case .appointment: item.status == .pending && item.time >= calendar.startOfDay(for: now) && item.time <= horizon
            }
        }
        // المرفقات (صور وتقارير) لا تُشارك ولا تُرمَّز أصلاً، لكن نفرغها احتياطاً.
        for index in shared.indices { shared[index].attachments = [] }
        self.items = shared.sorted { $0.time < $1.time }
        self.patientName = patientName
        self.isAlzheimerModeEnabled = profile?.isAlzheimerModeEnabled ?? false
        self.lastConfirmation = allItems.compactMap { $0.status == .taken ? $0.completedAt : nil }.max()
        let graceStart = calendar.date(byAdding: .day, value: -Self.endedCourseGraceDays, to: now) ?? now
        self.endingCourses = medications
            .compactMap { medication -> EndingMedicationCourse? in
                guard let endDate = medication.courseEndDate, endDate >= graceStart, endDate <= horizon else { return nil }
                return EndingMedicationCourse(name: medication.name, endDate: endDate)
            }
            .sorted { $0.endDate < $1.endDate }
        self.updatedAt = now
        if let latestCheckIn, calendar.isDate(latestCheckIn.date, inSameDayAs: now) {
            lastMood = latestCheckIn.mood.title
            lastPainLevel = latestCheckIn.painLevel
            lastPainZone = latestCheckIn.bodyZone == .none ? nil : latestCheckIn.bodyZone.title
            lastCheckInAt = latestCheckIn.date
        }
        let lowStock = medications.filter { $0.isLowStock && $0.dosageForm.tracksQuantity }.map(\.name)
        refillAlerts = lowStock.isEmpty ? nil : lowStock
    }

    /// مخطط المزامنة الصامت (ملف التعليمات ٣.٠) كما يُبنى على هاتف الشريك من الملخص والموقع وسجل العائلة.
    func syncSnapshotJSON(location: SharedLocation?, feedToday: [CareFeedEvent], now: Date = .now) -> String {
        let status = PatientDailyStatus(summary: self, now: now)
        let locationState: String = switch location?.state {
        case "emergency": "OUTSIDE_SAFE_ZONE_ALONE"
        case "caution": "NEAR_SAFE_ZONE_EDGE"
        case "accompanied": "OUTSIDE_WITH_COMPANION"
        case nil: "UNKNOWN"
        default: "SAFE_INSIDE_HOME"
        }
        let motion: String = switch location?.motion {
        case "walking": "WALKING"
        case "automotive": "IN_VEHICLE"
        case "stationary": "STATIONARY"
        default: "UNKNOWN"
        }
        var patientStatus: [String: Any] = ["location_state": locationState, "motion_activity": motion, "last_pain_level": lastPainLevel ?? 0]
        if let location {
            patientStatus["coordinates"] = ["latitude": location.point.latitude, "longitude": location.point.longitude]
            if let battery = location.batteryLevel { patientStatus["battery_percentage"] = Int(battery * 100) }
        }
        if let lastMood { patientStatus["last_mood"] = lastMood }

        var adherence: [String: Any] = [
            "total_scheduled_today": status.totalDoses,
            "completed_today": status.takenDoses,
            "pending_count": status.totalDoses - status.takenDoses,
            "refill_alerts_active": !(refillAlerts ?? []).isEmpty
        ]
        if let first = refillAlerts?.first { adherence["refill_drug_name"] = first }

        let isEmergency = location?.state == "emergency"
        let hasMessage = feedToday.contains { $0.kind == .voiceDrop || $0.kind == .textCard }
        let hasHelp = feedToday.contains { $0.kind == .helpRequest }
        let actions: [String: Any] = [
            "sound_message_queued": hasMessage,
            "live_tracking_active": isEmergency,
            "emergency_broadcast_triggered": hasHelp || isEmergency
        ]

        let payload: [String: Any] = [
            "sync_timestamp": ISO8601DateFormatter().string(from: updatedAt),
            "patient_status": patientStatus,
            "medication_adherence_summary": adherence,
            "care_circle_actions": actions
        ]

        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .withoutEscapingSlashes]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }


    init(patientName: String, isAlzheimerModeEnabled: Bool, items: [ReminderItem], lastConfirmation: Date?, endingCourses: [EndingMedicationCourse] = [], updatedAt: Date) {
        self.patientName = patientName
        self.isAlzheimerModeEnabled = isAlzheimerModeEnabled
        self.items = items
        self.lastConfirmation = lastConfirmation
        self.endingCourses = endingCourses
        self.updatedAt = updatedAt
    }

    /// يُعدّ الملخص قديماً إذا لم يزامنه هاتف المريض منذ ٦ ساعات.
    var isStale: Bool { Date.now.timeIntervalSince(updatedAt) > 6 * 3600 }
}

/// مشاركة جدول المريض (الجرعات والمواعيد) مع شركاء الرعاية المرتبطين عبر Firestore.
///
/// المسار: `users/{uid}/care/summary`. يكتبه المريض بعد كل تغيير في جدوله (مع مهلة دمج قصيرة)
/// ويقرؤه الشريك المرتبط لحظياً. يُستخدم بدل اللقطة الخاصة `data/snapshot` التي لا يحق لغير المالك قراءتها.
@Observable
final class CareShareService {
    enum Status: Equatable {
        case unavailable
        case idle
        case shared(Date)
        case failed(String)
    }

    private(set) var status: Status = FirebaseBootstrap.isConfigured ? .idle : .unavailable
    private var pendingPublish: Task<Void, Never>?
    private var lastPublished: SharedCareSummary?

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    // MARK: - جهة المريض

    /// ينشر الملخص بعد مهلة قصيرة لدمج التغييرات المتتابعة؛ يتجاهل الملخصات المطابقة لآخر ما نُشر.
    func schedulePublish(_ summary: SharedCareSummary, uid: String, delay: Duration = .seconds(2)) {
        guard isAvailable else { return }
        if let lastPublished, Self.isEquivalent(lastPublished, summary) { return }
        pendingPublish?.cancel()
        pendingPublish = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.publish(summary, uid: uid)
        }
    }

    func publish(_ summary: SharedCareSummary, uid: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(summary)
            try await Firestore.firestore()
                .document("users/\(uid)/care/summary")
                .setData([
                    "json": String(decoding: data, as: UTF8.self),
                    "patientName": summary.patientName,
                    "updatedAt": FieldValue.serverTimestamp()
                ])
            lastPublished = summary
            status = .shared(.now)
        } catch {
            status = .failed(error.localizedDescription)
        }
        #endif
    }

    /// يحذف الملخص المنشور (عند تسجيل الخروج مثلاً).
    func clearPublished(uid: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("users/\(uid)/care/summary").delete()
        #endif
        lastPublished = nil
        status = .idle
    }

    /// تطابق المحتوى بصرف النظر عن وقت البناء.
    private static func isEquivalent(_ lhs: SharedCareSummary, _ rhs: SharedCareSummary) -> Bool {
        lhs.patientName == rhs.patientName
            && lhs.isAlzheimerModeEnabled == rhs.isAlzheimerModeEnabled
            && lhs.items == rhs.items
            && lhs.lastConfirmation == rhs.lastConfirmation
            && lhs.endingCourses == rhs.endingCourses
    }

    // MARK: - جهة الشريك

    /// تدفق لحظي لملخص جدول المريض؛ لا شيء إن لم ينشر المريض بعد أو لم يُمنح هذا الحساب حق القراءة.
    func summaryUpdates(patientUID: String) -> AsyncStream<SharedCareSummary?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .document("users/\(patientUID)/care/summary")
                .addSnapshotListener { document, _ in
                    continuation.yield(Self.summary(from: document?.data()))
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    /// قراءة واحدة للملخص (للفحوص والتحديث اليدوي).
    func fetchSummary(patientUID: String) async -> SharedCareSummary? {
        guard isAvailable else { return nil }
        #if canImport(FirebaseFirestore)
        let document = try? await Firestore.firestore().document("users/\(patientUID)/care/summary").getDocument()
        return Self.summary(from: document?.data())
        #else
        return nil
        #endif
    }

    #if canImport(FirebaseFirestore)
    private static func summary(from data: [String: Any]?) -> SharedCareSummary? {
        guard let data, let json = data["json"] as? String else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var summary = try? decoder.decode(SharedCareSummary.self, from: Data(json.utf8)) else { return nil }
        // ختم الخادم أدق من وقت الجهاز في تقدير «آخر مزامنة».
        if let serverDate = (data["updatedAt"] as? Timestamp)?.dateValue() { summary.updatedAt = serverDate }
        return summary
    }
    #endif
}
