import Foundation

/// ما يتبادله تطبيق الآيفون وتطبيق الساعة وتعقيد وجه الساعة (Complication).
///
/// الملف مشترك بين الأهداف الثلاثة: الآيفون يرسل لقطة الجرعات القريبة عبر WatchConnectivity،
/// والساعة ترد بإجراء على جرعة (أخذتها، تأجيل، تخطٍّ) فيُطبَّق على `HomeModel` في الآيفون.
nonisolated enum WatchSync {
    /// حاوية App Group المشتركة بين تطبيق الساعة وتعقيدها، ليقرأ التعقيد آخر لقطة دون تشغيل التطبيق.
    static let appGroup = "group.com.abdullahalmuwallad.jorahApp"
    static let snapshotDefaultsKey = "watch.snapshot"
    /// مفاتيح القواميس المرسلة عبر `WCSession`.
    static let snapshotKey = "snapshot"
    static let actionKey = "doseAction"
    static let requestSnapshotKey = "requestSnapshot"

    /// معرّفات فئة إشعار الدواء وأزراره؛ مطابقة لـ `ReminderScheduler` في الآيفون حتى تعمل الأزرار على الساعة.
    static let medicationCategory = "MED_CATEGORY"
    static let takenAction = "TAKEN_ACTION"
    static let snoozeAction = "SNOOZE_ACTION"
    static let snoozeHourAction = "SNOOZE_HOUR_ACTION"
    static let skipAction = "SKIP_ACTION"

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    /// يستخرج معرّف الجرعة من معرّف إشعار التذكير (`reminder.<نوع>.<UUID>`).
    static func doseID(fromNotificationIdentifier identifier: String) -> UUID? {
        let parts = identifier.split(separator: ".")
        guard parts.count == 3, parts[0] == "reminder" else { return nil }
        return UUID(uuidString: String(parts[2]))
    }
}

/// جرعة دواء كما تظهر على الساعة.
nonisolated struct WatchDose: Codable, Hashable, Identifiable, Sendable {
    enum Status: String, Codable, Sendable {
        case pending, taken, skipped
    }

    let id: UUID
    var title: String
    var detail: String
    var time: Date
    var status: Status
    var isCritical: Bool
}

/// لقطة الجرعات القريبة (اليوم والأربع والعشرون ساعة القادمة) مرتبة بالوقت.
nonisolated struct WatchSnapshot: Codable, Equatable, Sendable {
    var doses: [WatchDose]
    var generatedAt: Date

    /// الجرعة التي يجب الانتباه لها عند `date`: أقدم جرعة معلّقة لم يمضِ على موعدها أكثر من ساعتين،
    /// وإلا أول جرعة قادمة.
    func nextDue(at date: Date) -> WatchDose? {
        let pending = doses.filter { $0.status == .pending }.sorted { $0.time < $1.time }
        let graceStart = date.addingTimeInterval(-2 * 60 * 60)
        return pending.first { $0.time >= graceStart }
    }

    /// جرعات يوم `date` كلها (المأخوذة والمعلّقة والمتخطاة).
    func doses(onDayOf date: Date, calendar: Calendar = .current) -> [WatchDose] {
        doses.filter { calendar.isDate($0.time, inSameDayAs: date) }.sorted { $0.time < $1.time }
    }

    func encoded() -> Data? { try? WatchSync.encoder.encode(self) }

    static func decode(_ data: Data) -> WatchSnapshot? { try? WatchSync.decoder.decode(WatchSnapshot.self, from: data) }

    /// آخر لقطة محفوظة في حاوية App Group (تطبيق الساعة والتعقيد).
    static func loadShared() -> WatchSnapshot? {
        guard let data = UserDefaults(suiteName: WatchSync.appGroup)?.data(forKey: WatchSync.snapshotDefaultsKey) else { return nil }
        return decode(data)
    }

    func saveShared() {
        guard let data = encoded() else { return }
        UserDefaults(suiteName: WatchSync.appGroup)?.set(data, forKey: WatchSync.snapshotDefaultsKey)
    }
}

/// إجراء نفّذه المستخدم على الساعة ليُطبَّق على الجدول في الآيفون.
nonisolated struct WatchDoseAction: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case taken, snooze, skip
    }

    /// معرّف فريد للإجراء نفسه، يمنع تطبيقه مرتين إن وصل بالرسالة الفورية والنقل المؤجل معاً.
    var id = UUID()
    let doseID: UUID
    let kind: Kind
    /// مدة التأجيل بالدقائق (للتأجيل فقط).
    var minutes: Int = 15
    /// وقت الجرعة كما رأته الساعة: إن تغيّر في الآيفون (أُجِّلت هناك من الإشعار نفسه) لا تُؤجَّل مرة ثانية.
    let expectedTime: Date
    var date = Date()

    func encoded() -> Data? { try? WatchSync.encoder.encode(self) }

    static func decode(_ data: Data) -> WatchDoseAction? { try? WatchSync.decoder.decode(WatchDoseAction.self, from: data) }
}

// MARK: - التنسيق

nonisolated extension Date {
    /// وقت الجرعة بالأرقام العربية (١٢:٥٥ م) أياً كانت لغة الساعة.
    var watchTimeText: String {
        formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar")))
    }

    /// «بعد ٢٠ دقيقة» أو «منذ ساعتين»، بالدقائق لا بالثواني لأن الشاشة تتحدث كل دقيقة.
    func watchRelativeText(to now: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "ar")
        formatter.unitsStyle = .full
        let interval = timeIntervalSince(now)
        let rounded = (interval / 60).rounded() * 60
        return abs(rounded) < 60 ? "الآن" : formatter.localizedString(fromTimeInterval: rounded)
    }
}
