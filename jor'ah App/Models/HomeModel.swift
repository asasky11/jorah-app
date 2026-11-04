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
        didSet {
            recompute()
            persist()
        }
    }

    /// اليوم المختار من شريط التقويم الأسبوعي.
    var selectedDate: Date {
        didSet { recompute() }
    }

    private(set) var dayMedications: [ReminderItem] = []
    private(set) var dayAppointments: [ReminderItem] = []
    /// أقرب جرعة لم تُحسم بعد في يومنا الحالي (وليس اليوم المختار).
    private(set) var nextDue: ReminderItem?
    /// الجرعات المعلّقة الأخرى اليوم التي يقع وقتها ضمن نصف ساعة من الجرعة التالية، لتأكيدها معاً بلمسة واحدة.
    private(set) var nextDueCompanions: [ReminderItem] = []

    private(set) var takenCount = 0
    private(set) var totalDoses = 0
    /// عدد الجرعات التي تجاوزت وقتها بأكثر من ربع ساعة دون تأكيد.
    private(set) var overdueCount = 0
    /// بدايات الأيام التي تحتوي على أحداث، لعرض النقطة في شريط التقويم.
    private(set) var eventDays: Set<Date> = []
    /// أنواع الأحداث في كل يوم، للنقاط الملونة في التقويم الشهري.
    private(set) var eventTypesByDay: [Date: Set<ReminderType>] = [:]
    /// البطاقات التعريفية للأدوية (الشكل، التعليمات، المخزون) مفهرسة بالاسم.
    /// بلا قيمة افتراضية عمداً: الإسناد في المهيّئ يمرّ عبر مهيّئ التخزين لا المُعدِّل، فلا يفعّل الحفظ.
    private(set) var medications: [MedicationInfo] {
        didSet { persist() }
    }

    private let calendar: Calendar
    private let snoozeInterval: TimeInterval = 15 * 60
    /// مهلة التأخر من سياسة المشرف (الافتراضي ربع ساعة).
    private var overdueGrace: TimeInterval { Double(AgentSupervisor.shared.policy.overdueGraceMinutes) * 60 }

    /// علامات التخزين (مثل تنظيف البيانات التجريبية)؛ لا شيء في المعاينات والاختبارات.
    private var storage: UserDefaults?
    /// المخزن الملفّي للعناصر والأدوية والمرفقات؛ لا شيء في المعاينات فلا يُكتب على القرص.
    private var store: ReminderStore?
    private var pendingSave: Task<Void, Never>?
    private let saveDelay: Duration = .milliseconds(600)
    /// مفتاح الحفظ القديم في UserDefaults (قبل المخزن الملفّي)، يُقرأ مرة واحدة للترحيل.
    private static let legacyStorageKey = "jorah.reminders"

    /// صيغة الحفظ القديمة في UserDefaults (كانت تحذف المرفقات)، تُفك للترحيل فقط.
    private struct LegacyStoredData: Codable {
        var items: [ReminderItem]
        var medications: [MedicationInfo]
    }

    /// ينشئ النموذج من آخر بيانات محفوظة على الجهاز (أو فارغاً عند أول تشغيل)،
    /// ثم يحفظ كل تغيير لاحق تلقائياً حتى تبقى معرّفات الجرعات ثابتة لإشعاراتها.
    ///
    /// إن لم يوجد ملف المخزن بعد تُرحَّل البيانات المحفوظة بالصيغة القديمة في UserDefaults
    /// (المواعيد والجرعات المضافة سابقاً) ثم تُكتب فوراً في المخزن الملفّي.
    static func restored(defaults: UserDefaults = .standard, store: ReminderStore = .default) -> HomeModel {
        let model: HomeModel
        if let saved = store.load() {
            model = HomeModel(items: saved.items, medications: saved.medications)
        } else if let data = defaults.data(forKey: legacyStorageKey),
                  let legacy = try? JSONDecoder().decode(LegacyStoredData.self, from: data) {
            model = HomeModel(items: legacy.items, medications: legacy.medications)
        } else {
            model = HomeModel(items: [], medications: [])
        }
        model.storage = defaults
        model.store = store
        // الإصدارات السابقة كانت تزرع بيانات تجريبية؛ تُحذف مرة واحدة ويبقى ما أضافه المستخدم.
        model.purgeSampleDataIfNeeded(flagKey: "jorah.reminders.samplesPurged.local")
        // كتابة فورية حتى يكتمل الترحيل (أو يُنشأ الملف الأول) قبل أي تغيير لاحق.
        model.saveNow()
        return model
    }

    // MARK: - الحفظ المحلي

    /// يكتب الحالة الحالية على القرص فوراً وينتظر اكتمالها (عند الانتقال إلى الخلفية أو بعد الترحيل).
    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        store?.saveAndWait(.init(items: items, medications: medications, updatedAt: .now))
    }

    /// يؤجل الكتابة أجزاءً من الثانية لدمج التغييرات المتتابعة (مثل إضافة عدة جرعات) في كتابة واحدة.
    private func persist() {
        guard let store else { return }
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: self?.saveDelay ?? .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            store.save(.init(items: self.items, medications: self.medications, updatedAt: .now))
        }
    }

    /// يحذف البيانات التجريبية القديمة مرة واحدة فقط (يُحدَّد ذلك بعلامة في التخزين).
    func purgeSampleDataIfNeeded(flagKey: String) {
        guard let storage, !storage.bool(forKey: flagKey) else { return }
        storage.set(true, forKey: flagKey)
        removeSampleData()
    }

    /// يزرع البيانات التجريبية لوضع الضيف (جرعات اليوم وسجل الأيام الماضية ومواعيد قادمة) إن لم تكن موجودة.
    func seedDemoData() {
        guard !items.contains(where: \.isSampleData) else { return }
        let samples = ReminderItem.sampleItems()
        for title in Set(samples.filter { $0.type == .medication }.map(\.title)) where !medications.contains(where: { $0.name == title }) {
            if let item = samples.first(where: { $0.title == title }) {
                medications.append(MedicationInfo.sample(for: title, isCritical: item.isCritical, dosage: item.detail))
            }
        }
        items.append(contentsOf: samples)
    }

    /// يحذف جرعات ومواعيد البيانات التجريبية وبطاقات أدويتها التي لم يعد لها جرعات.
    func removeSampleData() {
        let cleaned = items.filter { !$0.isSampleData }
        guard cleaned.count != items.count else { return }
        items = cleaned
        let remainingNames = Set(items.filter { $0.type == .medication }.map(\.title))
        medications.removeAll { MedicationInfo.sampleNames.contains($0.name) && !remainingNames.contains($0.name) }
    }

    /// - Parameter medications: بطاقات الأدوية المحفوظة؛ عند غيابها تُشتق بطاقات افتراضية من العناصر (المعاينات).
    init(
        userName: String = "",
        items: [ReminderItem],
        medications: [MedicationInfo]? = nil,
        selectedDate: Date = .now,
        calendar: Calendar = .current
    ) {
        self.userName = userName
        self.items = items
        self.selectedDate = selectedDate
        self.calendar = calendar
        // تُسند مرة واحدة هنا فلا يمرّ الإسناد عبر مراقب التغيير أثناء التهيئة.
        self.medications = medications ?? Self.seedMedicationInfos(for: items)
        recompute()
    }

    /// ينشئ بطاقة تعريفية افتراضية لكل دواء في العناصر الأولية (المعاينات وبيانات الاختبار).
    private static func seedMedicationInfos(for items: [ReminderItem]) -> [MedicationInfo] {
        var seen: Set<String> = []
        var infos: [MedicationInfo] = []
        for item in items where item.type == .medication && !seen.contains(item.title) {
            seen.insert(item.title)
            infos.append(MedicationInfo.sample(for: item.title, isCritical: item.isCritical, dosage: item.detail))
        }
        return infos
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

    /// يُستدعى بعد تسجيل أي جرعة دواء كـ«مأخوذة»، ليبدأ من يربطه متابعة ما بعد الجرعة (سؤال الساعتين).
    @ObservationIgnored var onDoseTaken: ((ReminderItem) -> Void)?

    /// آخر إجراء على جرعة (تناول، تأجيل، تخطي) مع نسخة ما قبله، لعرض شريط «تراجع» لثوانٍ.
    private(set) var lastDoseAction: DoseAction?

    /// يسجّل تناول الجرعة ووقته الفعلي ويخصم حبة من مخزون الدواء إن كانت الجرعة معلّقة.
    func markTaken(_ id: ReminderItem.ID, now: Date = .now) {
        guard let item = item(withID: id), item.status != .taken else { return }
        remember(.taken, for: item, at: now)
        update(id) {
            $0.status = .taken
            $0.completedAt = now
        }
        if let index = medications.firstIndex(where: { $0.name == item.title }) {
            medications[index].consumeOne()
        }
        if item.type == .medication, let updated = self.item(withID: id) {
            onDoseTaken?(updated)
        }
    }

    /// يسجّل تناول عدة جرعات دفعة واحدة (الجرعات المتزامنة في بطاقة الجرعة التالية)؛ التراجع يعيدها كلها.
    func markTakenAll(_ ids: [ReminderItem.ID], now: Date = .now) {
        let pending = ids.compactMap { item(withID: $0) }.filter { $0.status != .taken }
        guard !pending.isEmpty else { return }
        for item in pending {
            update(item.id) {
                $0.status = .taken
                $0.completedAt = now
            }
            if let index = medications.firstIndex(where: { $0.name == item.title }) {
                medications[index].consumeOne()
            }
        }
        lastDoseAction = DoseAction(kind: .taken, previous: pending, date: now)
        for item in pending where item.type == .medication {
            if let updated = self.item(withID: item.id) { onDoseTaken?(updated) }
        }
    }

    /// يتخطّى الجرعة مع سبب اختياري يُحفظ في `skipReason`.
    func skip(_ id: ReminderItem.ID, reason: SkipReason? = nil, now: Date = .now) {
        guard let item = item(withID: id), item.status == .pending else { return }
        remember(.skipped, for: item, at: now)
        update(id) {
            $0.status = .skipped
            $0.completedAt = now
            $0.skipReason = reason
        }
    }

    /// «نفد المخزون»: تُسجَّل الجرعة متخطاة بهذا السبب ويُصفَّر مخزون الدواء ليظهر تنبيه إعادة الصرف؛
    /// الجرعات القادمة تبقى في الجدول.
    func reportOutOfStock(_ id: ReminderItem.ID, now: Date = .now) {
        guard let item = item(withID: id), item.status == .pending else { return }
        let previousMedication = medicationInfo(named: item.title)
        lastDoseAction = DoseAction(kind: .outOfStock, previous: [item], date: now, previousMedication: previousMedication)
        update(id) {
            $0.status = .skipped
            $0.completedAt = now
            $0.skipReason = .outOfStock
        }
        if let index = medications.firstIndex(where: { $0.name == item.title }) {
            medications[index].remainingCount = 0
        }
    }

    /// «أوقفت الدواء بأمر الطبيب»: يُنهي العلاج بسبب `stoppedByDoctor` مع ملاحظة اختيارية، يسجّل الجرعة الحالية
    /// متخطاة بهذا السبب، ويحذف بقية الجرعات المعلّقة فلا تُطلب ولا تُجدول من جديد؛ يبقى الدواء وسجله.
    /// التراجع من شريط التأكيد يعيد كل شيء.
    func stopMedication(named name: String, doseID: ReminderItem.ID? = nil, note: String? = nil, now: Date = .now) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        let previousMedication = medications[index]
        let currentDose = doseID.flatMap { item(withID: $0) }.flatMap { $0.title == name ? $0 : nil }
        let removed = items.filter { $0.type == .medication && $0.title == name && $0.status == .pending && $0.id != currentDose?.id }
        medications[index].finishCourse(at: now, reason: .stoppedByDoctor, note: note)
        items.removeAll { candidate in removed.contains { $0.id == candidate.id } }
        if let currentDose {
            update(currentDose.id) {
                if $0.status == .pending {
                    $0.status = .skipped
                    $0.completedAt = now
                    $0.skipReason = .stoppedByDoctor
                }
            }
        }
        lastDoseAction = DoseAction(
            kind: .stopped(medication: name),
            previous: currentDose.map { [$0] } ?? [],
            date: now,
            removed: removed,
            previousMedication: previousMedication
        )
    }

    /// يؤجل الجرعة ربع ساعة مع إبقائها في الانتظار، ويحتسب التأجيل للتحليل السلوكي.
    @discardableResult
    func snooze(_ id: ReminderItem.ID, now: Date = .now) -> Date? {
        snooze(id, minutes: Int(snoozeInterval / 60), now: now)
    }

    /// يؤجل الجرعة بعدد دقائق يختاره المستخدم (١٠ دقائق إلى ساعتين) ويعيد الوقت الجديد.
    ///
    /// الجرعة المستحقة أو الفائتة تُؤجَّل من الآن، أما الجرعة التي لم يحن وقتها بعد فتُؤجَّل
    /// عن موعدها الأصلي، حتى لا يسحبها التأجيل إلى وقت أبكر.
    @discardableResult
    func snooze(_ id: ReminderItem.ID, minutes: Int, now: Date = .now) -> Date? {
        guard let item = item(withID: id), item.status == .pending else { return nil }
        let newTime = max(item.time, now).addingTimeInterval(Double(max(1, minutes)) * 60)
        remember(.snoozed(until: newTime), for: item, at: now)
        update(id) {
            $0.time = newTime
            $0.snoozeCount += 1
        }
        return newTime
    }

    /// تأكيد جرعة عن بُعد من مرافق وثّقها بالصورة أو أكّدها من هاتفه؛ لا يُحتسب للتراجع ولا يُعاد نشره.
    func confirmRemotely(_ id: ReminderItem.ID, by name: String, at date: Date = .now) {
        guard let item = item(withID: id), item.status == .pending else { return }
        update(id) {
            $0.status = .taken
            $0.completedAt = date
            $0.confirmedBy = name
        }
        if let index = medications.firstIndex(where: { $0.name == item.title }) {
            medications[index].consumeOne()
        }
        if let updated = self.item(withID: id) { onDoseTaken?(updated) }
    }

    /// آخر جرعة أُخذت اليوم، لبطاقة الطمأنة «أنت بخير، تناولت دواء الصباح».
    func lastTakenToday(now: Date = .now) -> ReminderItem? {
        items.filter { $0.type == .medication && $0.status == .taken && calendar.isDateInToday($0.time) }
            .max { ($0.completedAt ?? $0.time) < ($1.completedAt ?? $1.time) }
    }

    /// يعيد جرعة مأخوذة أو متخطاة إلى الانتظار (تصحيح خطأ)، ويعيد الحبة المخصومة إن كانت مأخوذة.

    func markPending(_ id: ReminderItem.ID) {
        guard let item = item(withID: id), item.status != .pending else { return }
        if item.status == .taken, let index = medications.firstIndex(where: { $0.name == item.title }) {
            medications[index].restoreOne()
        }
        update(id) {
            $0.status = .pending
            $0.completedAt = nil
        }
    }

    /// يغيّر وقت جرعة معلّقة واحدة فقط (من سجل الجرعات) دون المساس ببقية الجدول.

    func updateDoseTime(_ id: ReminderItem.ID, to time: Date) {
        guard let item = item(withID: id), item.status == .pending else { return }
        update(id) { $0.time = time }
    }

    /// يتراجع عن آخر إجراء (تناول، تأجيل، تخطي، نفاد، إيقاف) ويعيد المخزون المخصوم والجرعات المحذوفة.
    func undoLastDoseAction() {
        guard let action = lastDoseAction else { return }
        lastDoseAction = nil
        for previous in action.previous {
            guard let current = item(withID: previous.id) else { continue }
            if action.previousMedication == nil, current.status == .taken, previous.status != .taken,
               let index = medications.firstIndex(where: { $0.name == previous.title }) {
                medications[index].restoreOne()
            }
            update(previous.id) { $0 = previous }
        }
        if let previousMedication = action.previousMedication,
           let index = medications.firstIndex(where: { $0.name == previousMedication.name }) {
            medications[index] = previousMedication
        }
        let existing = Set(items.map(\.id))
        let restored = action.removed.filter { !existing.contains($0.id) }
        if !restored.isEmpty { items.append(contentsOf: restored) }
    }

    /// يُخفي شريط التراجع (بعد انقضاء مهلته أو عند تجاهله).
    func clearLastDoseAction() {
        lastDoseAction = nil
    }

    private func remember(_ kind: DoseAction.Kind, for item: ReminderItem, at date: Date) {
        guard item.type == .medication else { return }
        lastDoseAction = DoseAction(kind: kind, previous: [item], date: date)
    }


    /// يزيح الجرعات المعلّقة القادمة لدواء معيّن بعدد دقائق (توصية المساعد الذكي).
    func shiftUpcomingDoses(of name: String, byMinutes minutes: Int, now: Date = .now) {
        for index in items.indices
        where items[index].type == .medication && items[index].title == name && items[index].status == .pending && items[index].time > now {
            items[index].time = items[index].time.addingTimeInterval(Double(minutes) * 60)
        }
    }

    /// يوقف مؤقتاً الجرعات المتبقية اليوم لدواء (ألم شديد من دواء مهيّج): تُعلَّم متخطاة بسبب مسجَّل.
    func pauseRemainingDosesToday(of name: String, reason: String, now: Date = .now) {
        for index in items.indices
        where items[index].type == .medication && items[index].title == name && items[index].status == .pending
            && items[index].time > now && calendar.isDate(items[index].time, inSameDayAs: now) {
            items[index].status = .skipped
            items[index].completedAt = now
            items[index].notes = reason
        }
    }

    /// يزيح جرعات دواء معيّن المعلّقة اليوم فقط بعدد دقائق (بطاقة المزاج والأعراض اليومية)؛

    /// لا يمسّ أيام أخرى حتى يبقى التعديل مؤقتاً تبعاً للشعور اللحظي لا تغييراً دائماً في الجدول.
    func shiftUpcomingDosesToday(of name: String, byMinutes minutes: Int, now: Date = .now) {
        for index in items.indices
        where items[index].type == .medication && items[index].title == name && items[index].status == .pending
            && items[index].time > now && calendar.isDate(items[index].time, inSameDayAs: now) {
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

    /// يحفظ إحداثيات وجهة الموعد بعد تحويل عنوانه.
    func setDestination(latitude: Double, longitude: Double, for id: ReminderItem.ID) {
        update(id) {
            $0.destinationLatitude = latitude
            $0.destinationLongitude = longitude
        }
    }

    /// يؤكد وصول المريض إلى موقع الموعد.
    func markArrived(_ id: ReminderItem.ID, at date: Date = .now) {
        update(id) { $0.arrivedAt = date }
    }

    /// المواعيد التي يُراقَب الوصول إليها: معلّقة، بوجهة معروفة، وضمن نافذة من ٣ ساعات قبلها إلى ٣ ساعات بعدها.
    func appointmentsToMonitorArrival(now: Date = .now) -> [ReminderItem] {
        items.filter {
            $0.type == .appointment && $0.status == .pending && $0.hasDestination && $0.arrivedAt == nil
                && $0.time > now.addingTimeInterval(-3 * 3600) && $0.time < now.addingTimeInterval(3 * 3600)
        }
    }

    /// المواعيد القادمة بعنوان نصي بلا إحداثيات بعد، لتحويلها.
    func appointmentsNeedingGeocoding(now: Date = .now) -> [ReminderItem] {
        items.filter { $0.type == .appointment && $0.status == .pending && $0.time > now && !$0.hasDestination && ($0.location?.isEmpty == false) }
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

    /// أقرب موعد طبي اليوم أو غداً لم ينتهِ بعد (يبقى معروضاً حتى ساعة بعد وقته)، لبطاقة الموعد في وضع الزهايمر.
    func upcomingAppointment(now: Date = .now) -> ReminderItem? {
        let dayAfterTomorrow = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)) ?? now
        let stillRelevant = now.addingTimeInterval(-60 * 60)
        return items
            .filter { $0.type == .appointment && $0.status == .pending && $0.time > stillRelevant && $0.time < dayAfterTomorrow }
            .min { $0.time < $1.time }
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
        if let next = nextDue {
            nextDueCompanions = todayMedications.filter {
                $0.id != next.id && $0.status == .pending && abs($0.time.timeIntervalSince(next.time)) <= 30 * 60
            }
        } else {
            nextDueCompanions = []
        }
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
        let hadLessStock = medications[index].remainingCount < info.remainingCount
        let resumed = medications[index].isCourseFinished && !info.isCourseFinished
        medications[index] = info
        for itemIndex in items.indices where items[itemIndex].title == info.name {
            items[itemIndex].detail = info.dosage
            items[itemIndex].isCritical = info.isCritical
        }
        // زيادة المخزون (إعادة تعبئة) أو استئناف علاج منتهٍ يمدّد الجدول فوراً لتغطية الجرعات الجديدة.
        if hadLessStock || resumed { extendSchedulesIfNeeded() }

    }

    /// إعادة الصرف (تعبئة كاملة): تستأنف العلاج إن كان منتهياً وتمدّد الجدول ليغطي الجرعات الجديدة.
    func refillMedication(named name: String) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        medications[index].refill()
        extendSchedulesIfNeeded()
    }

    /// «انتهى العلاج»: الخيار الثاني أمام إعادة الصرف عند نفاد العلبة أو قربه.
    /// يُعلّم الدواء منتهياً، يحذف جرعاته المعلّقة (القادمة والفائتة بلا تأكيد) فلا تُطلب ولا تُجدول من جديد،
    /// ويبقي الدواء وبطاقته وسجل الجرعات المأخوذة والمتخطاة كما هي.
    func finishCourse(named name: String, now: Date = .now) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        medications[index].finishCourse(at: now, reason: .finished)
        items.removeAll { $0.type == .medication && $0.title == name && $0.status == .pending }
    }

    /// استئناف دواء أُعلن انتهاؤه أو أوقفه الطبيب (دون تغيير مخزونه): يعود للجدولة والتنبيهات.
    func resumeCourse(named name: String) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        medications[index].resumeCourse()
        extendSchedulesIfNeeded()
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
            let schedule = info.schedule ?? MedicationSchedule.inferred(from: doses, calendar: calendar)
            let dailyTimes = schedule?.displayTimes(calendar: calendar, now: now) ?? []
            let due = doses.filter { $0.time <= now }
            return MedicationOverview(
                info: info,
                nextDose: nextDose,
                dailyTimes: dailyTimes,
                repeatSummary: schedule?.summary ?? repeatSummary(for: doses),

                totalDoses: due.count,
                takenDoses: due.filter { $0.status == .taken }.count
            )
        }
        .sorted {
            if $0.info.isCourseFinished != $1.info.isCourseFinished { return !$0.info.isCourseFinished }
            return ($0.nextDose ?? .distantFuture) < ($1.nextDose ?? .distantFuture)
        }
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

    /// عدد الأيام المتتالية التي أُخذت فيها كل جرعات الأدوية المستحقة دون تخطٍّ أو تفويت، للرسائل التحفيزية.
    /// اليوم الجاري لا يكسر السلسلة إن كانت فيه جرعة لم يحن وقتها بعد أو لم تُحسم، بل يُستثنى والعدّ يبدأ من الأمس.
    func currentStreakDays(now: Date = .now) -> Int {
        func isDayClean(_ day: Date) -> Bool {
            let dayDoses = items.filter { $0.type == .medication && calendar.isDate($0.time, inSameDayAs: day) && $0.time <= now }
            guard !dayDoses.isEmpty else { return true }
            return dayDoses.allSatisfy { $0.status == .taken }
        }
        var day = calendar.startOfDay(for: now)
        if !isDayClean(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while isDayClean(day), streak < 400 {
            let dayDoses = items.filter { $0.type == .medication && calendar.isDate($0.time, inSameDayAs: day) && $0.time <= now }
            // يوم بلا أي جرعة مسجّلة (قبل إضافة أول دواء مثلاً) يوقف العدّ بدل التوغّل إلى ما لا نهاية.
            guard !dayDoses.isEmpty else { break }
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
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

// MARK: - آخر إجراء على جرعة (للتراجع)

/// إجراء واحد على جرعة أو أكثر مع نسخة العناصر قبله.
struct DoseAction: Equatable, Identifiable {
    enum Kind: Equatable {
        case taken
        case skipped
        case snoozed(until: Date)
        /// سُجّل نفاد مخزون الدواء من الجرعة.
        case outOfStock
        /// أُوقف الدواء بأمر الطبيب وحُذفت جرعاته القادمة.
        case stopped(medication: String)
    }

    let id = UUID()
    let kind: Kind
    /// العناصر كما كانت قبل الإجراء (تُستبدل عند التراجع).
    let previous: [ReminderItem]
    let date: Date
    /// العناصر التي حُذفت بالإجراء (تُعاد عند التراجع): الجرعات المعلّقة لدواء أوقفه الطبيب.
    var removed: [ReminderItem] = []
    /// بطاقة الدواء كما كانت قبل الإجراء (تُعاد عند التراجع عن النفاد أو الإيقاف).
    var previousMedication: MedicationInfo? = nil

    var title: String {
        let name = previous.first?.title ?? "الجرعة"
        switch kind {
        case .taken: return previous.count > 1 ? "تم تسجيل \(previous.count) جرعات" : "تم تسجيل تناول \(name)"
        case .skipped: return "تم تخطي \(name)"
        case .snoozed(let until):
            let time = until.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar")))
            return "سنذكّرك بـ\(name) الساعة \(time)"
        case .outOfStock: return "سُجّل نفاد \(name)؛ أعد صرفه عندما يتوفر"
        case .stopped(let medication): return "أُوقف \(medication) بأمر الطبيب؛ لن نذكّرك به بعد الآن"
        }
    }

    var symbolName: String {
        switch kind {
        case .taken: "checkmark.circle.fill"
        case .skipped: "xmark.circle.fill"
        case .snoozed: "clock.arrow.circlepath"
        case .outOfStock: "shippingbox.fill"
        case .stopped: "hand.raised.fill"
        }
    }
}

// MARK: - الجدول المحفوظ وتمديده

extension HomeModel {
    /// عدد الجرعات التي يغطيها المخزون الحالي (`nil` لما لا يُخصم بالكمية كالمراهم).
    func stockCoverage(of info: MedicationInfo) -> Int? {
        guard info.dosageForm.tracksQuantity else { return nil }
        return Int((Double(info.remainingCount) / max(0.25, info.doseAmount)).rounded(.down))
    }

    /// كم جرعة إضافية يمكن جدولتها لدواء دون أن تتجاوز الجرعات المعلّقة القادمة مخزونه.
    /// لا تُجدول جرعات بلا دواء يغطيها؛ عند إعادة التعبئة يُمدَّد الجدول تلقائياً.
    func schedulingBudget(for info: MedicationInfo, now: Date = .now) -> Int? {
        guard let coverage = stockCoverage(of: info) else { return nil }
        let pendingUpcoming = items.filter { $0.type == .medication && $0.title == info.name && $0.status == .pending && $0.time > now }.count
        return max(0, coverage - pendingUpcoming)
    }

    /// يقصّ قائمة جرعات مولَّدة على ما يغطيه المخزون (الأقرب زمناً أولاً).
    func capToStock(_ occurrences: [ReminderItem], for info: MedicationInfo, now: Date = .now) -> [ReminderItem] {
        guard let budget = schedulingBudget(for: info, now: now) else { return occurrences }
        return Array(occurrences.sorted { $0.time < $1.time }.prefix(budget))
    }

    /// الجدول الفعّال لدواء: المحفوظ مع بطاقته، أو المستنتج من جرعاته للأدوية القديمة.
    func schedule(of name: String) -> MedicationSchedule? {

        if let saved = medicationInfo(named: name)?.schedule { return saved }
        return MedicationSchedule.inferred(from: doses(of: name), calendar: calendar)
    }

    /// يمدّد جداول الأدوية المتكررة حتى تغطي الأسبوعين القادمين دائماً، فلا تتوقف التذكيرات بانقضاء الجرعات المولَّدة.
    ///
    /// يُستدعى عند كل عودة للمقدمة. الأدوية القديمة بلا جدول محفوظ يُستنتج جدولها من جرعاتها ويُحفظ.
    /// يحترم تاريخ نهاية الكورس القصير، ولا يولّد جرعات ليوم سبق توليده.
    func extendSchedulesIfNeeded(now: Date = .now) {
        let today = calendar.startOfDay(for: now)
        guard let horizonEnd = calendar.date(byAdding: .day, value: MedicationSchedule.horizonDays - 1, to: today) else { return }
        var added: [ReminderItem] = []
        var updatedMedications = medications
        var medicationsChanged = false

        for index in updatedMedications.indices {
            let info = updatedMedications[index]
            // الدواء المنتهي علاجه لا تُولَّد له جرعات حتى يعيد المستخدم صرفه أو يستأنفه.
            guard !info.isCourseFinished else { continue }
            let existing = doses(of: info.name)
            var schedule = info.schedule
            if schedule == nil, let inferred = MedicationSchedule.inferred(from: existing, calendar: calendar) {
                schedule = inferred
                updatedMedications[index].schedule = inferred
                medicationsChanged = true
            }
            guard let schedule, schedule.repeatRule.isRecurring else { continue }

            var end = horizonEnd
            if let courseEnd = info.courseEndDate {
                let courseEndDay = calendar.startOfDay(for: courseEnd)
                guard courseEndDay >= today else { continue }
                end = min(end, courseEndDay)
            }
            // يُستأنف من آخر جرعة مولَّدة (قد يكون اليوم نفسه إن قُصّت الجرعات على المخزون سابقاً).
            let lastGeneratedTime = existing.map(\.time).max()
            let start = lastGeneratedTime.map { max(today, calendar.startOfDay(for: $0)) } ?? today
            guard start <= end else { continue }
            let template = existing.last ?? ReminderItem(title: info.name, detail: info.dosage, time: now, type: .medication, isCritical: info.isCritical)
            // الجرعات تُمدَّد فقط بقدر ما يغطيه المخزون؛ ما بعده يُجدول بعد إعادة التعبئة.
            let generated = schedule.occurrences(
                title: info.name, detail: template.detail, isCritical: template.isCritical,
                from: start, through: end, now: now, calendar: calendar
            ).filter { candidate in lastGeneratedTime.map { candidate.time > $0 } ?? true }
            added.append(contentsOf: capToStock(generated, for: info, now: now))

        }


        if medicationsChanged { medications = updatedMedications }
        if !added.isEmpty { items.append(contentsOf: added) }
    }

    /// يعيد جدولة دواء: يحفظ الجدول الجديد، يحذف جرعاته المعلّقة القادمة، ويولّدها من جديد للأسبوعين القادمين.
    /// الجرعات المأخوذة أو المتخطاة أو الفائتة (التي مضى وقتها) تبقى كما هي حفاظاً على السجل.
    func reschedule(medicationNamed name: String, to schedule: MedicationSchedule, now: Date = .now) {
        guard let index = medications.firstIndex(where: { $0.name == name }) else { return }
        medications[index].schedule = schedule
        // جدولة جديدة بيد المستخدم تعني استئناف علاج كان قد أُعلن انتهاؤه.
        medications[index].resumeCourse()
        let info = medications[index]
        let template = doses(of: name).last
        items.removeAll { $0.type == .medication && $0.title == name && $0.status == .pending && $0.time > now }

        let today = calendar.startOfDay(for: now)
        var end: Date
        switch schedule.repeatRule {
        case .once(let day):
            end = calendar.startOfDay(for: day)
        default:
            end = calendar.date(byAdding: .day, value: MedicationSchedule.horizonDays - 1, to: today) ?? today
        }
        if let courseEnd = info.courseEndDate { end = min(end, calendar.startOfDay(for: courseEnd)) }
        let start: Date
        if case .once(let day) = schedule.repeatRule { start = max(today, calendar.startOfDay(for: day)) } else { start = today }
        guard start <= end else { return }
        var generated = capToStock(schedule.occurrences(
            title: name, detail: template?.detail ?? info.dosage, isCritical: info.isCritical,
            from: start, through: end, now: now, calendar: calendar
        ), for: info, now: now)

        // «مرة واحدة» اليوم بأوقات مضت كلها: تُجدول للغد بدل أن تضيع.
        if generated.isEmpty, case .once = schedule.repeatRule, let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) {
            medications[index].schedule?.repeatRule = .once(tomorrow)
            generated = schedule.occurrences(
                title: name, detail: template?.detail ?? info.dosage, isCritical: info.isCritical,
                from: tomorrow, through: tomorrow, now: now, calendar: calendar
            )
        }
        items.append(contentsOf: generated)
    }


    /// يزيح كل الجرعات القادمة لدواء بعدد دقائق ويحفظ الإزاحة في جدوله (تأخير دائم لا مؤقت).
    func shiftSchedule(of name: String, byMinutes minutes: Int, now: Date = .now) {
        guard let current = schedule(of: name) else { return }
        let shifted = MedicationSchedule(minutes: current.minutes.map { $0 + minutes }, repeatRule: current.repeatRule)
        reschedule(medicationNamed: name, to: shifted, now: now)
    }

    /// جرعات اليوم المختار مجمّعة بفترة اليوم ومرتبة زمنياً، لجدول اليوم.
    /// جرعات اليوم المختار مقسّمة: الآن / لاحقاً (مطوية حتى موعدها) / المنجزة.
    func dayDoseGroups(now: Date = .now) -> DoseGroups {
        DoseGroups(doses: dayMedications, now: now)
    }

    func dayMedicationsByPeriod() -> [(period: DayPeriod, items: [ReminderItem])] {
        let order: [DayPeriod] = [.morning, .afternoon, .evening, .night]
        var groups: [DayPeriod: [ReminderItem]] = [:]
        for item in dayMedications { groups[item.period, default: []].append(item) }
        return order.compactMap { period in
            guard let items = groups[period], !items.isEmpty else { return nil }
            return (period, items.sorted { $0.time < $1.time })
        }
    }
}
