import Foundation
import EventKit
import Observation

/// مزامنة المواعيد الطبية مع تقويم iPhone عبر EventKit.
///
/// الهدف «Apple» يكتب في تقويم باسم «جرعة» داخل iCloud أو التقويم المحلي، والهدف «Google» يكتب في
/// حساب Google المضاف إلى تقويم iPhone (إن وُجد). تُزامَن المواعيد فقط لا جرعات الدواء، وتُحذف أحداث
/// المواعيد المحذوفة وأحداث أي هدف يُعطَّل.
@Observable
final class CalendarSyncService {
    enum Target: String, CaseIterable {
        case apple, google

        var title: String {
            switch self {
            case .apple: "تقويم Apple"
            case .google: "تقويم Google"
            }
        }
    }

    enum TargetStatus: Equatable {
        case off
        case accessDenied
        /// لا يوجد حساب Google في تقويم iPhone.
        case missingAccount
        case synced(count: Int, calendar: String)
        case failed(String)

        var text: String? {
            switch self {
            case .off: nil
            case .accessDenied: "الوصول إلى التقويم مرفوض. فعّله من إعدادات النظام ← جرعة ← التقويم."
            case .missingAccount: "لا يوجد حساب Google مفعّل التقويم في iPhone. تحقق من إعدادات النظام ← التطبيقات ← التقويم ← الحسابات، وتأكد أن مفتاح «التقويم» لحساب Google مفعّل، ثم أعد التفعيل هنا."
            case .synced(let count, let calendar): count == 0 ? "متصل بتقويم «\(calendar)». لا مواعيد للمزامنة بعد." : "متصل بتقويم «\(calendar)»: \(count) مواعيد مُزامنة."
            case .failed(let message): "تعذّرت المزامنة: \(message)"
            }
        }

        var isProblem: Bool {
            switch self {
            case .accessDenied, .missingAccount, .failed: true
            case .off, .synced: false
            }
        }
    }

    private(set) var statuses: [Target: TargetStatus] = [.apple: .off, .google: .off]
    private(set) var isSyncing = false

    private var store = EKEventStore()
    private let defaults: UserDefaults
    private static let calendarTitle = "جرعة"
    /// تُزامَن المواعيد من آخر ٣٠ يوماً فما بعد، فالقديمة لا قيمة لها في التقويم.
    private static let pastWindow: TimeInterval = 30 * 24 * 3600

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func status(for target: Target) -> TargetStatus { statuses[target] ?? .off }

    var authorizationStatus: EKAuthorizationStatus { EKEventStore.authorizationStatus(for: .event) }

    // MARK: - الوصول

    /// الوصول الكامل لازم لتحديث وحذف الأحداث التي أنشأها التطبيق، لا لإضافتها فقط.
    func requestAccess() async -> Bool {
        let before = authorizationStatus
        let granted: Bool
        if #available(iOS 17, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .event)) ?? false
        }
        // بعد منح الإذن لأول مرة يجب إعادة تهيئة المخزن ليرى التقويمات.
        if granted && before != .fullAccess { store = EKEventStore() }
        return granted
    }

    // MARK: - المزامنة

    /// يزامن المواعيد مع الأهداف المفعّلة ويحذف أحداث الأهداف المعطّلة.
    func sync(items: [ReminderItem], apple: Bool, google: Bool) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        let enabled: [Target: Bool] = [.apple: apple, .google: google]
        let anyEnabled = enabled.values.contains(true)
        var hasAccess = authorizationStatus == .fullAccess
        if anyEnabled && !hasAccess {
            hasAccess = await requestAccess()
        }

        let appointments = items.filter {
            $0.type == .appointment && $0.time > Date.now.addingTimeInterval(-Self.pastWindow)
        }

        for target in Target.allCases {
            if enabled[target] == true {
                guard hasAccess else {
                    statuses[target] = .accessDenied
                    continue
                }
                syncTarget(target, appointments: appointments)
            } else if hasAccess {
                removeAll(for: target)
                statuses[target] = .off
            } else {
                statuses[target] = .off
            }
        }
    }

    private func syncTarget(_ target: Target, appointments: [ReminderItem]) {
        guard let calendar = calendar(for: target) else {
            statuses[target] = target == .google ? .missingAccount : .failed("لا يوجد تقويم قابل للكتابة على هذا الجهاز.")
            return
        }
        var mapping = loadMapping(for: target)
        var synced = 0
        var lastError: String?

        for item in appointments {
            let event: EKEvent
            if let identifier = mapping[item.id.uuidString], let existing = store.event(withIdentifier: identifier) {
                event = existing
            } else {
                event = EKEvent(eventStore: store)
                event.calendar = calendar
            }
            event.title = item.title
            event.startDate = item.time
            event.endDate = item.time.addingTimeInterval(3600)
            event.location = item.location
            var notes = [item.detail, item.notes ?? ""].filter { !$0.isEmpty }
            notes.append("أُضيف من تطبيق جرعة")
            event.notes = notes.joined(separator: "\n")
            event.alarms = item.reminderLeadTime.map { [EKAlarm(relativeOffset: -$0)] } ?? []
            do {
                try store.save(event, span: .thisEvent, commit: true)
                if let identifier = event.eventIdentifier { mapping[item.id.uuidString] = identifier }
                synced += 1
            } catch {
                lastError = error.localizedDescription
            }
        }

        // المواعيد التي حُذفت من التطبيق تُحذف من التقويم أيضاً.
        let wantedIDs = Set(appointments.map { $0.id.uuidString })
        for (itemID, eventIdentifier) in mapping where !wantedIDs.contains(itemID) {
            if let event = store.event(withIdentifier: eventIdentifier) {
                try? store.remove(event, span: .thisEvent, commit: true)
            }
            mapping[itemID] = nil
        }
        saveMapping(mapping, for: target)

        if let lastError, synced == 0 {
            AppHealthService.shared.report(.sync, "مزامنة التقويم (\(target)): \(lastError)", context: "calendarSync")
            statuses[target] = .failed(lastError)
        } else {
            statuses[target] = .synced(count: synced, calendar: calendar.title)
        }
    }

    /// يحذف كل الأحداث التي أنشأها التطبيق لهذا الهدف (عند إيقاف الخيار).
    private func removeAll(for target: Target) {
        let mapping = loadMapping(for: target)
        guard !mapping.isEmpty else { return }
        for eventIdentifier in mapping.values {
            if let event = store.event(withIdentifier: eventIdentifier) {
                try? store.remove(event, span: .thisEvent, commit: true)
            }
        }
        saveMapping([:], for: target)
    }

    // MARK: - اختيار التقويم

    private static func isGoogleSource(_ source: EKSource) -> Bool {
        let title = source.title.lowercased()
        return title.contains("google") || title.contains("gmail")
    }

    /// تقويم الهدف: تقويم «جرعة» داخل المصدر المناسب، ويُنشأ عند أول مزامنة إن سمح المصدر.
    private func calendar(for target: Target) -> EKCalendar? {
        // لا نُصفّي حسب allowsContentModifications هنا: حساب Google قد يكون موجوداً فعلاً لكن
        // كل تقويماته المفعّلة للمزامنة في إعدادات iOS للحساب غير قابلة للكتابة (مثل تقويم مشترك
        // بصلاحية عرض فقط)، فلو صفّينا أولاً لن نميّز هذه الحالة عن "لا يوجد حساب Google إطلاقاً".
        let allCalendars = store.calendars(for: .event)
        switch target {
        case .apple:
            let appleCalendars = allCalendars.filter { !Self.isGoogleSource($0.source) && $0.allowsContentModifications }
            if let existing = appleCalendars.first(where: { $0.title == Self.calendarTitle }) { return existing }
            let defaultSource = store.defaultCalendarForNewEvents?.source
            let preferredSource = [defaultSource].compactMap { $0 }.first { !Self.isGoogleSource($0) }
                ?? store.sources.first { $0.sourceType == .calDAV && !Self.isGoogleSource($0) }
                ?? store.sources.first { $0.sourceType == .local }
            if let source = preferredSource, let created = createCalendar(in: source) { return created }
            return appleCalendars.first { $0 == store.defaultCalendarForNewEvents } ?? appleCalendars.first
        case .google:
            let googleCalendars = allCalendars.filter { Self.isGoogleSource($0.source) }
            guard !googleCalendars.isEmpty else { return nil }
            let writableGoogleCalendars = googleCalendars.filter(\.allowsContentModifications)
            if let existing = writableGoogleCalendars.first(where: { $0.title == Self.calendarTitle }) { return existing }
            if let source = writableGoogleCalendars.first?.source, let created = createCalendar(in: source) { return created }
            // بعض حسابات Google لا تسمح بإنشاء تقويم من الجهاز؛ يُستخدم التقويم الرئيسي إن كان قابلاً للكتابة،
            // وإلا يُعاد تقويم القراءة فقط لتظهر رسالة فشل الحفظ الحقيقية بدل رسالة "لا يوجد حساب" المضلّلة.
            return writableGoogleCalendars.first ?? googleCalendars.first
        }
    }

    private func createCalendar(in source: EKSource) -> EKCalendar? {
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = Self.calendarTitle
        calendar.source = source
        calendar.cgColor = CGColor(red: 0x2D / 255, green: 0x8A / 255, blue: 0x6B / 255, alpha: 1)
        do {
            try store.saveCalendar(calendar, commit: true)
            return calendar
        } catch {
            return nil
        }
    }

    // MARK: - ربط المواعيد بالأحداث

    private func mappingKey(for target: Target) -> String { "jorah.calendar.mapping.\(target.rawValue)" }

    private func loadMapping(for target: Target) -> [String: String] {
        defaults.dictionary(forKey: mappingKey(for: target)) as? [String: String] ?? [:]
    }

    private func saveMapping(_ mapping: [String: String], for target: Target) {
        defaults.set(mapping, forKey: mappingKey(for: target))
    }
}
