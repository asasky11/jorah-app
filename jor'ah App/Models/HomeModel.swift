import Foundation
import Observation

/// نموذج الشاشة الرئيسية: يحتفظ بالتذكيرات ويجهّز القيم المشتقة التي تقرأها الواجهة.
///
/// القيم المشتقة (أدوية اليوم، المواعيد، الجرعة التالية، نسبة الإنجاز) تُخزَّن كخصائص
/// منفصلة وتُعاد حسابتها عند التغيير، حتى لا تعتمد كل بطاقة على المصفوفة الكاملة.
@Observable
final class HomeModel {
    var userName: String

    var items: [ReminderItem] {
        didSet { recompute() }
    }

    /// اليوم المختار من شريط التقويم الأسبوعي.
    var selectedDate: Date {
        didSet { recompute() }
    }

    private(set) var dayMedications: [ReminderItem] = []
    private(set) var dayAppointments: [ReminderItem] = []
    /// أقرب جرعة لم تُحسم بعد في يومنا الحالي (وليس اليوم المختار).
    private(set) var nextDue: ReminderItem?
    private(set) var takenCount = 0
    private(set) var totalDoses = 0
    /// عدد الجرعات التي تجاوزت وقتها بأكثر من ربع ساعة دون تأكيد.
    private(set) var overdueCount = 0
    /// بدايات الأيام التي تحتوي على أحداث، لعرض النقطة في شريط التقويم.
    private(set) var eventDays: Set<Date> = []
    /// أنواع الأحداث في كل يوم، للنقاط الملونة في التقويم الشهري.
    private(set) var eventTypesByDay: [Date: Set<ReminderType>] = [:]
    /// البطاقات التعريفية للأدوية (الشكل، التعليمات، المخزون) مفهرسة بالاسم.
    private(set) var medications: [MedicationInfo] = []

    private let calendar: Calendar
    private let snoozeInterval: TimeInterval = 15 * 60
    private let overdueGrace: TimeInterval = 15 * 60

    init(
        userName: String = "عبدالله",
        items: [ReminderItem],
        selectedDate: Date = .now,
        calendar: Calendar = .current
    ) {
        self.userName = userName
        self.items = items
        self.selectedDate = selectedDate
        self.calendar = calendar
        seedMedicationInfos()
        recompute()
    }

    /// ينشئ بطاقة تعريفية لكل دواء في البيانات التجريبية.
    private func seedMedicationInfos() {
        var seen: Set<String> = []
        for item in items where item.type == .medication && !seen.contains(item.title) {
            seen.insert(item.title)
            medications.append(MedicationInfo.sample(for: item.title, isCritical: item.isCritical, dosage: item.detail))
        }
    }

    // MARK: - الإجراءات

    /// يستبدل كل البيانات بلقطة مستعادة من السحاب، مع الإبقاء على المرفقات المحلية للعناصر المطابقة.
    func replaceAll(items newItems: [ReminderItem], medications newMedications: [MedicationInfo]) {
        let localAttachments = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.attachments) })
        var merged = newItems
        for index in merged.indices {
            if let attachments = localAttachments[merged[index].id] {
                merged[index].attachments = attachments
            }
        }
        medications = newMedications
        items = merged
    }

    /// يضيف عناصر جديدة (جرعات دواء أو موعداً) وينتقل في التقويم إلى يوم أولها.
    func add(_ newItems: [ReminderItem]) {
        guard !newItems.isEmpty else { return }
        items.append(contentsOf: newItems)
        if let first = newItems.min(by: { $0.time < $1.time }) {
            selectedDate = first.time
        }
    }

    /// يسجّل تناول الجرعة ووقته الفعلي ويخصم حبة من مخزون الدواء إن كانت الجرعة معلّقة.
    func markTaken(_ id: ReminderItem.ID, now: Date = .now) {
        guard let item = item(withID: id), item.status != .taken else { return }
        update(id) {
            $0.status = .taken
            $0.completedAt = now
        }
        if let index = medications.firstIndex(where: { $0.name == item.title }) {
            medications[index].consumeOne()
        }
    }

    func skip(_ id: ReminderItem.ID, now: Date = .now) {
        update(id) {
            $0.status = .skipped
            $0.completedAt = now
        }
    }

    /// يؤجل الجرعة ربع ساعة من الآن مع إبقائها في الانتظار، ويحتسب التأجيل للتحليل السلوكي.
    func snooze(_ id: ReminderItem.ID, now: Date = .now) {
        update(id) {
            $0.time = now.addingTimeInterval(snoozeInterval)
            $0.snoozeCount += 1
        }
    }

    /// يزيح الجرعات المعلّقة القادمة لدواء معيّن بعدد دقائق (توصية المساعد الذكي).
    func shiftUpcomingDoses(of name: String, byMinutes minutes: Int, now: Date = .now) {
        for index in items.indices
        where items[index].type == .medication && items[index].title == name && items[index].status == .pending && items[index].time > now {
            items[index].time = items[index].time.addingTimeInterval(Double(minutes) * 60)
        }
    }

    /// يستبدل عنصراً موجوداً بنسخته المعدّلة (من شاشة التعديل).
    func replace(_ item: ReminderItem) {
        update(item.id) { $0 = item }
    }

    /// يحذف عنصراً نهائياً (إلغاء موعد).
    func remove(_ id: ReminderItem.ID) {
        items.removeAll { $0.id == id }
    }

    func setReminderLeadTime(_ leadTime: TimeInterval?, for id: ReminderItem.ID) {
        update(id) { $0.reminderLeadTime = leadTime }
    }

    func addAttachment(_ attachment: Attachment, to id: ReminderItem.ID) {
        update(id) { $0.attachments.append(attachment) }
    }

    func removeAttachment(_ attachmentID: Attachment.ID, from id: ReminderItem.ID) {
        update(id) { $0.attachments.removeAll { $0.id == attachmentID } }
    }

    /// العنصر الحالي بمعرّفه، لشاشات التفاصيل التي تحتاج أحدث نسخة منه.
    func item(withID id: ReminderItem.ID) -> ReminderItem? {
        items.first { $0.id == id }
    }

    func hasEvents(on date: Date) -> Bool {
        eventDays.contains(calendar.startOfDay(for: date))
    }

    // MARK: - الحساب

    private func update(_ id: ReminderItem.ID, _ change: (inout ReminderItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    private func recompute(now: Date = .now) {
        let sorted = items.sorted { $0.time < $1.time }

        let dayItems = sorted.filter { calendar.isDate($0.time, inSameDayAs: selectedDate) }
        dayMedications = dayItems.filter { $0.type == .medication }
        dayAppointments = dayItems.filter { $0.type == .appointment }

        let todayMedications = sorted.filter {
            $0.type == .medication && calendar.isDateInToday($0.time)
        }
        totalDoses = todayMedications.count
        takenCount = todayMedications.filter { $0.status == .taken }.count
        nextDue = todayMedications.first { $0.status == .pending }
        overdueCount = todayMedications.filter {
            $0.status == .pending && $0.time.addingTimeInterval(overdueGrace) < now
        }.count

        eventDays = Set(sorted.map { calendar.startOfDay(for: $0.time) })

        var typesByDay: [Date: Set<ReminderType>] = [:]
        for item in sorted {
            typesByDay[calendar.startOfDay(for: item.time), default: []].insert(item.type)
        }
        eventTypesByDay = typesByDay
    }
}

// MARK: - التنبيهات والإشعارات

/// محتوى شاشة التنبيهات مقسّماً حسب الأهمية.
struct AlertFeed: Equatable {
    /// جرعات تجاوزت وقتها بأكثر من ربع ساعة دون تأكيد.
    var overdue: [ReminderItem] = []
    /// جرعات حان وقتها الآن (ضمن ربع ساعة).
    var dueNow: [ReminderItem] = []
    /// أدوية اقترب نفاد علبتها.
    var lowStock: [MedicationInfo] = []
    /// جرعات ومواعيد اليوم التي لم يحن وقتها بعد.
    var laterToday: [ReminderItem] = []
    /// مواعيد الأسبوع القادم (بعد اليوم).
    var upcomingAppointments: [ReminderItem] = []

    var urgentCount: Int { overdue.count + lowStock.count }
    var isEmpty: Bool {
        overdue.isEmpty && dueNow.isEmpty && lowStock.isEmpty && laterToday.isEmpty && upcomingAppointments.isEmpty
    }
}

extension HomeModel {
    /// يجمع التنبيهات الحالية من الجرعات والمواعيد والمخزون.
    func alertFeed(now: Date = .now) -> AlertFeed {
        let grace: TimeInterval = 15 * 60
        var feed = AlertFeed()
        let sorted = items.sorted { $0.time < $1.time }

        for item in sorted where calendar.isDateInToday(item.time) {
            switch item.type {
            case .medication where item.status == .pending:
                if item.time.addingTimeInterval(grace) < now {
                    feed.overdue.append(item)
                } else if item.time <= now.addingTimeInterval(grace) {
                    feed.dueNow.append(item)
                } else {
                    feed.laterToday.append(item)
                }
            case .appointment where item.time > now:
                feed.laterToday.append(item)
            default:
                continue
            }
        }

        let weekAhead = calendar.date(byAdding: .day, value: 7, to: now) ?? now
        feed.upcomingAppointments = sorted.filter {
            $0.type == .appointment && !calendar.isDateInToday($0.time) && $0.time > now && $0.time <= weekAhead
        }
        feed.lowStock = medications.filter(\.isLowStock)
        feed.laterToday.sort { $0.time < $1.time }
        return feed
    }
}

// MARK: - الأدوية

extension HomeModel {
    func medicationInfo(named name: String) -> MedicationInfo? {
        medications.first { $0.name == name }
    }

    /// يضيف بطاقة دواء جديدة أو يحدّث بيانات الموجودة مع الحفاظ على مخزونها.
    func registerMedication(_ info: MedicationInfo) {
        if let index = medications.firstIndex(where: { $0.name == info.name }) {
            var merged = info
            merged.packageSize = medications[index].packageSize
            merged.remainingCount = medications[index].remainingCount
            medications[index] = merged
        } else {
            medications.append(info)
        }
    }

    /// يستبدل بطاقة الدواء كاملة ويطبّق الجرعة والأهمية على كل جرعاته المجدولة.
    func updateMedication(_ info: MedicationInfo) {
        guard let index = medications.firstIndex(where: { $0.name == info.name }) else { return }
        medications[index] = info
        for itemIndex in items.indices where items[itemIndex].title == info.name {
            items[itemIndex].detail = info.dosage
            items[itemIndex].isCritical = info.isCritical
        }
    }

    func refillMedication(named name: String) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        medications[index].refill()
    }

    /// يحذف الدواء وكل جرعاته.
    func removeMedication(named name: String) {
        medications.removeAll { $0.name == name }
        items.removeAll { $0.type == .medication && $0.title == name }
    }

    /// كل جرعات دواء معيّن مرتبة زمنياً.
    func doses(of name: String) -> [ReminderItem] {
        items.filter { $0.type == .medication && $0.title == name }.sorted { $0.time < $1.time }
    }

    /// ملخص لكل دواء نشط لقائمة الأدوية.
    func medicationOverviews(now: Date = .now) -> [MedicationOverview] {
        medications.map { info in
            let doses = doses(of: info.name)
            let nextDose = doses.first { $0.status == .pending && $0.time >= now.addingTimeInterval(-overdueGrace) }?.time
                ?? doses.first { $0.status == .pending }?.time
            var seenTimes: Set<String> = []
            let dailyTimes = doses.filter { dose in
                let components = calendar.dateComponents([.hour, .minute], from: dose.time)
                let key = "\(components.hour ?? 0):\(components.minute ?? 0)"
                return seenTimes.insert(key).inserted
            }.map(\.time).sorted {
                let first = calendar.dateComponents([.hour, .minute], from: $0)
                let second = calendar.dateComponents([.hour, .minute], from: $1)
                return (first.hour ?? 0, first.minute ?? 0) < (second.hour ?? 0, second.minute ?? 0)
            }
            let due = doses.filter { $0.time <= now }
            return MedicationOverview(
                info: info,
                nextDose: nextDose,
                dailyTimes: dailyTimes,
                repeatSummary: repeatSummary(for: doses),
                totalDoses: due.count,
                takenDoses: due.filter { $0.status == .taken }.count
            )
        }
        .sorted { ($0.nextDose ?? .distantFuture) < ($1.nextDose ?? .distantFuture) }
    }

    /// يصف نمط التكرار من توزيع الجرعات: يومياً، كل عدة ساعات، أيام محددة، أو مرة واحدة.
    private func repeatSummary(for doses: [ReminderItem]) -> String {
        let days = Set(doses.map { calendar.startOfDay(for: $0.time) }).sorted()
        guard let first = days.first, let last = days.last else { return "—" }
        if days.count == 1 { return doses.count > 1 ? "كل \(24 / max(doses.count, 1)) ساعات" : "مرة واحدة" }
        let span = (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
        let perDay = doses.count / days.count
        if days.count == span {
            return perDay > 1 ? "يومياً، \(perDay) مرات" : "يومياً"
        }
        return "أيام محددة"
    }

    /// حالة الجرعات في آخر عدد من الأيام لسجل الالتزام.
    func adherenceHistory(of name: String, days: Int = 7, now: Date = .now) -> [DayAdherence] {
        let doses = doses(of: name)
        return (0..<days).reversed().compactMap { offset -> DayAdherence? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: now)) else { return nil }
            let dayDoses = doses.filter { calendar.isDate($0.time, inSameDayAs: day) && $0.time <= now }
            return DayAdherence(
                day: day,
                taken: dayDoses.filter { $0.status == .taken }.count,
                skipped: dayDoses.filter { $0.status == .skipped }.count,
                missed: dayDoses.filter { $0.status == .pending }.count
            )
        }
    }
}

/// التزام يوم واحد بجرعات دواء معيّن.
struct DayAdherence: Identifiable, Equatable {
    var id: Date { day }
    let day: Date
    let taken: Int
    let skipped: Int
    let missed: Int

    var total: Int { taken + skipped + missed }
}

// MARK: - التقويم الشهري

extension HomeModel {
    /// تقويم ميلادي ثابت لحسابات الشهر، لأن تقويم النظام قد يكون هجرياً.
    private var gregorian: Calendar { Calendar(identifier: .gregorian) }

    /// جرعات الشهر التي حان وقتها حتى الآن، وكم منها تم تناوله.
    func monthlyAdherence(for month: Date, now: Date = .now) -> (taken: Int, due: Int) {
        let doses = items.filter {
            $0.type == .medication
                && gregorian.isDate($0.time, equalTo: month, toGranularity: .month)
                && $0.time <= now
        }
        return (doses.filter { $0.status == .taken }.count, doses.count)
    }

    func appointments(inMonthOf month: Date) -> [ReminderItem] {
        items
            .filter { $0.type == .appointment && gregorian.isDate($0.time, equalTo: month, toGranularity: .month) }
            .sorted { $0.time < $1.time }
    }

    /// أزواج المواعيد المتقاربة (ضمن ساعة افتراضياً) في الشهر نفسه، لتنبيه المستخدم بالتعارض.
    func appointmentConflicts(inMonthOf month: Date, within interval: TimeInterval = 60 * 60) -> [(first: ReminderItem, second: ReminderItem)] {
        let monthAppointments = appointments(inMonthOf: month)
        var conflicts: [(first: ReminderItem, second: ReminderItem)] = []
        for (index, first) in monthAppointments.enumerated() {
            for second in monthAppointments.dropFirst(index + 1) {
                guard second.time.timeIntervalSince(first.time) <= interval else { break }
                conflicts.append((first, second))
            }
        }
        return conflicts
    }
}
