import Foundation
import Observation
import HealthKit

// MARK: - نماذج القراءات

/// قراءة واحدة بقيمة ووقت (نبض، أكسجين، حرارة…).
struct HealthReading: Equatable, Codable {
    let value: Double
    let date: Date
}

/// مدى إحصائي ليوم كامل (الأدنى والأعلى والمتوسط).
struct HealthRange: Equatable, Codable {
    let minimum: Double
    let maximum: Double
    let average: Double
}

/// قراءة ضغط الدم: انقباضي وانبساطي بوحدة ملم زئبق.
struct BloodPressureReading: Equatable, Codable {
    let systolic: Double
    let diastolic: Double
    let date: Date
}

/// ملخص نوم آخر ليلة بمراحله بالثواني.
struct SleepSummary: Equatable, Codable {
    let start: Date
    let end: Date
    let asleepSeconds: TimeInterval
    let deepSeconds: TimeInterval
    let remSeconds: TimeInterval
    let coreSeconds: TimeInterval
    let awakeSeconds: TimeInterval

    /// هل تتوفر مراحل النوم (تأتي من Apple Watch فقط)؟
    var hasStages: Bool { deepSeconds + remSeconds + coreSeconds > 0 }
}

/// ملخص تتبع الدورة: بداية آخر دورة وشدة آخر تدفق مسجّل.
struct CycleSummary: Equatable, Codable {
    let lastPeriodStart: Date?
    let latestFlow: String?
    let latestFlowDate: Date?

    /// عدد الأيام منذ بداية آخر دورة.
    var daysSinceStart: Int? {
        guard let lastPeriodStart else { return nil }
        return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: lastPeriodStart), to: Calendar.current.startOfDay(for: .now)).day
    }
}

/// ملخص آخر تخطيط قلب من Apple Watch.
struct ECGSummary: Equatable, Codable {
    enum Verdict: String, Codable, Equatable { case normal, atrialFibrillation, inconclusive, unknown }

    let date: Date
    let verdict: Verdict
    let classificationText: String
    let averageHeartRate: Double?
    let hadSymptoms: Bool?
}

/// سجل يوم واحد من المؤشرات، لمتابعة الاتجاه عبر الأيام.
struct HealthDailyRecord: Codable, Equatable, Identifiable {
    var id: Date { day }
    let day: Date
    var restingHeartRate: Double?
    var averageHeartRate: Double?
    /// كنسبة مئوية.
    var minimumBloodOxygen: Double?
    var sleepHours: Double?
    var mindfulMinutes: Double?

    init(day: Date) {
        self.day = day
    }
}

/// لقطة كاملة لبيانات صحتي المعروضة في لوحة الصحة.
struct HealthSnapshot: Equatable, Codable {
    var heartRate: HealthReading?
    var heartRateToday: HealthRange?
    var restingHeartRate: HealthReading?
    var heartRateVariability: HealthReading?
    /// نسبة الأكسجين كقيمة مئوية (٩٥ تعني ٩٥٪).
    var bloodOxygen: HealthReading?
    var bloodOxygenToday: HealthRange?
    var respiratoryRate: HealthReading?
    /// درجة الحرارة بالمئوية.
    var bodyTemperature: HealthReading?
    var wristTemperature: HealthReading?
    var bloodPressure: BloodPressureReading?
    /// سكر الدم من جهاز قياس متصل بصحتي (ملغ/دل).
    var glucose: HealthReading?
    /// الوزن من ميزان متصل بصحتي (كغ).
    var weight: HealthReading?
    var sleep: SleepSummary?

    var mindfulMinutesToday: Double = 0
    var mindfulSessionsToday: Int = 0
    var cycle: CycleSummary?
    var ecg: ECGSummary?

    /// هل وصلت أي قراءة على الإطلاق؟
    var isEmpty: Bool {
        heartRate == nil && bloodOxygen == nil && respiratoryRate == nil && bodyTemperature == nil
            && wristTemperature == nil && bloodPressure == nil && sleep == nil && mindfulSessionsToday == 0
            && cycle == nil && ecg == nil && glucose == nil && weight == nil

    }
}

// MARK: - الخدمة

/// يقرأ بيانات Apple Watch من تطبيق صحتي: نبض القلب، أكسجين الدم، تخطيط القلب، العلامات الحيوية،
/// النوم، الانتباه الذهني، وتتبع الدورة، ويجمعها في لقطة واحدة للعرض.
///
/// القراءة فقط؛ لا يكتب التطبيق أي بيانات إلى صحتي. بعد منح الإذن تُسجَّل مراقبة خلفية
/// (`enableBackgroundDelivery`) فتصل قراءات الساعة الجديدة تلقائياً دون فتح التطبيق.
@Observable
final class HealthKitService {
    enum AuthorizationState: Equatable {
        /// الجهاز لا يدعم صحتي (iPad بلا صحتي، Mac).
        case unavailable
        /// لم يُطلب الإذن بعد.
        case notRequested
        /// عُرضت نافذة الإذن (صحتي لا يكشف ما سُمح به فعلاً، فالقراءات الفارغة قد تعني رفضاً).
        case requested
    }

    private(set) var authorizationState: AuthorizationState
    /// آخر لقطة، تُحفظ على الجهاز لتظهر فوراً عند الفتح التالي وحتى دون اتصال بالساعة.
    private(set) var snapshot = HealthSnapshot()
    /// ملخص يومي لآخر ٩٠ يوماً لمتابعة الاتجاه (نبض الراحة، الأكسجين، النوم).
    private(set) var history: [HealthDailyRecord] = []
    private(set) var isSyncing = false
    private(set) var lastSyncDate: Date?
    private(set) var errorMessage: String?

    /// يُستدعى بعد كل مزامنة ناجحة بلقطتها الجديدة، لرفع ملخصها إلى شركاء الرعاية مثلاً.
    @ObservationIgnored var onSnapshotUpdated: ((HealthSnapshot) -> Void)?

    private let store: HKHealthStore?
    private let defaults: UserDefaults
    private let lastSyncKey = "jorah.health.lastSync"
    private let snapshotKey = "jorah.health.snapshot"
    private let historyKey = "jorah.health.history"
    private static let historyDays = 90
    /// استعلامات المراقبة النشطة؛ تُبقى حيّة طوال عمر الخدمة لتستمر الخلفية بإيقاظ التطبيق.
    private var observerQueries: [HKObserverQuery] = []
    private(set) var isObservingBackgroundUpdates = false

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        store = Self.isAvailable ? HKHealthStore() : nil
        authorizationState = Self.isAvailable ? .notRequested : .unavailable
        lastSyncDate = defaults.object(forKey: lastSyncKey) as? Date
        if let data = defaults.data(forKey: snapshotKey), let saved = try? JSONDecoder().decode(HealthSnapshot.self, from: data) {
            snapshot = saved
        }
        if let data = defaults.data(forKey: historyKey), let saved = try? JSONDecoder().decode([HealthDailyRecord].self, from: data) {
            history = saved
        }
    }

    // MARK: الحفظ المحلي

    private func persistSnapshot() {
        if let data = try? JSONEncoder().encode(snapshot) { defaults.set(data, forKey: snapshotKey) }
    }

    /// يحدّث سجل اليوم من اللقطة (أو ينشئه) ويحتفظ بآخر ٩٠ يوماً.
    private func recordHistory(from snapshot: HealthSnapshot, on date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        var record = history.first { $0.day == day } ?? HealthDailyRecord(day: day)
        if let resting = snapshot.restingHeartRate { record.restingHeartRate = resting.value }
        if let range = snapshot.heartRateToday { record.averageHeartRate = range.average }
        if let range = snapshot.bloodOxygenToday { record.minimumBloodOxygen = range.minimum }
        if let sleep = snapshot.sleep { record.sleepHours = sleep.asleepSeconds / 3600 }
        if snapshot.mindfulSessionsToday > 0 { record.mindfulMinutes = snapshot.mindfulMinutesToday }
        history.removeAll { $0.day == day }
        history.append(record)
        history.sort { $0.day > $1.day }
        if history.count > Self.historyDays { history.removeLast(history.count - Self.historyDays) }
        if let data = try? JSONEncoder().encode(history) { defaults.set(data, forKey: historyKey) }
    }

    // MARK: الأنواع المقروءة

    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    /// كل الأنواع التي يطلب التطبيق قراءتها من صحتي.
    private var readTypes: Set<HKObjectType> {
        [
            HKQuantityType(.heartRate),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.oxygenSaturation),
            HKQuantityType(.respiratoryRate),
            HKQuantityType(.bodyTemperature),
            HKQuantityType(.appleSleepingWristTemperature),
            HKQuantityType(.bloodPressureSystolic),
            HKQuantityType(.bloodPressureDiastolic),
            HKQuantityType(.bloodGlucose),
            HKQuantityType(.bodyMass),
            HKCategoryType(.sleepAnalysis),

            HKCategoryType(.mindfulSession),
            HKCategoryType(.menstrualFlow),
            HKObjectType.electrocardiogramType(),
            HKCharacteristicType(.dateOfBirth),
            HKCharacteristicType(.bloodType)
        ]
    }

    // MARK: التفاصيل الصحية (الهوية الطبية)

    /// فصيلة الدم وتاريخ الميلاد كما يسجّلهما المستخدم في «التفاصيل الصحية» بتطبيق صحتي،
    /// وهي البيانات نفسها التي تغذّي الهوية الطبية. Apple لا تسمح للتطبيقات بالكتابة فيها، فنقرأها فقط.
    struct HealthDetails: Equatable {
        var birthDate: Date?
        var bloodType: BloodType?

        var isEmpty: Bool { birthDate == nil && bloodType == nil }
    }

    /// يطلب إذن قراءة الخاصيتين ثم يقرأهما. القيم غير المسجّلة في صحتي أو المرفوض الوصول إليها تعود فارغة.
    func fetchHealthDetails() async -> HealthDetails {
        guard let store else { return HealthDetails() }
        let types: Set<HKObjectType> = [HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.bloodType)]
        try? await store.requestAuthorization(toShare: [], read: types)

        var details = HealthDetails()
        if let components = try? store.dateOfBirthComponents(), let date = Calendar.current.date(from: components) {
            details.birthDate = date
        }
        if let object = try? store.bloodType() {
            details.bloodType = Self.bloodType(from: object.bloodType)
        }
        return details
    }

    private static func bloodType(from value: HKBloodType) -> BloodType? {
        switch value {
        case .aPositive: .aPositive
        case .aNegative: .aNegative
        case .bPositive: .bPositive
        case .bNegative: .bNegative
        case .abPositive: .abPositive
        case .abNegative: .abNegative
        case .oPositive: .oPositive
        case .oNegative: .oNegative
        default: nil
        }
    }

    // MARK: الصلاحيات

    /// يتحقق إن كانت نافذة الإذن قد عُرضت سابقاً، دون إظهارها.
    func refreshAuthorizationState() async {
        guard let store else { authorizationState = .unavailable; return }
        let status = try? await store.statusForAuthorizationRequest(toShare: [], read: readTypes)
        authorizationState = status == .unnecessary ? .requested : .notRequested
        if authorizationState == .requested { enableBackgroundDelivery() }
    }

    /// يعرض نافذة إذن صحتي ثم يزامن فوراً.
    func requestAuthorization() async {
        guard let store else { authorizationState = .unavailable; return }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            authorizationState = .requested
            errorMessage = nil
            enableBackgroundDelivery()
            await sync()
        } catch {
            errorMessage = "تعذّر طلب إذن صحتي: \(error.localizedDescription)"
        }
    }

    // MARK: - المزامنة في الخلفية

    /// يراقب كل نوع تقرأه الخدمة فيزامن تلقائياً حين تسجّل الساعة قراءة جديدة، دون انتظار فتح التطبيق.
    /// يُستدعى مرة واحدة بعد التأكد من منح الإذن؛ تُستثنى الخصائص الثابتة (تاريخ الميلاد وفصيلة الدم)
    /// لأنها ليست HKSampleType ولا تدعم المراقبة أو المزامنة في الخلفية.
    func enableBackgroundDelivery() {
        guard let store, !isObservingBackgroundUpdates else { return }
        isObservingBackgroundUpdates = true

        for sampleType in readTypes.compactMap({ $0 as? HKSampleType }) {
            let query = HKObserverQuery(sampleType: sampleType, predicate: nil) { [weak self] _, completionHandler, error in
                Task { @MainActor in
                    // خطأ المراقبة لا يستحق محاولة مزامنة، لكن يجب استدعاء completionHandler دوماً
                    // وإلا تُهمَّش الخدمة لاحقاً في جدولة صحتي لتحديثات الخلفية.
                    if error == nil { await self?.sync() }
                    completionHandler()
                }
            }
            store.execute(query)
            observerQueries.append(query)
            Task { try? await store.enableBackgroundDelivery(for: sampleType, frequency: .immediate) }
        }
    }

    // MARK: المزامنة

    /// يجلب أحدث القراءات من صحتي ويحدّث اللقطة.
    func sync() async {
        guard let store, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        errorMessage = nil

        let now = Date.now
        let startOfDay = Calendar.current.startOfDay(for: now)
        let todayPredicate = HKQuery.predicateForSamples(withStart: startOfDay, end: now)

        // الاستعلامات مستقلة، فتُطلق معاً وتُنتظر دفعة واحدة.
        async let heartRate = latestQuantity(.heartRate, unit: Self.bpm, store: store)
        async let heartRateToday = statistics(.heartRate, unit: Self.bpm, predicate: todayPredicate, store: store)
        async let restingHeartRate = latestQuantity(.restingHeartRate, unit: Self.bpm, store: store)
        async let hrv = latestQuantity(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli), store: store)
        async let bloodOxygen = latestQuantity(.oxygenSaturation, unit: .percent(), store: store)
        async let bloodOxygenToday = statistics(.oxygenSaturation, unit: .percent(), predicate: todayPredicate, store: store)
        async let respiratoryRate = latestQuantity(.respiratoryRate, unit: Self.bpm, store: store)
        async let bodyTemperature = latestQuantity(.bodyTemperature, unit: .degreeCelsius(), store: store)
        async let wristTemperature = latestQuantity(.appleSleepingWristTemperature, unit: .degreeCelsius(), store: store)
        async let systolic = latestQuantity(.bloodPressureSystolic, unit: .millimeterOfMercury(), store: store)
        async let diastolic = latestQuantity(.bloodPressureDiastolic, unit: .millimeterOfMercury(), store: store)
        async let glucose = latestQuantity(.bloodGlucose, unit: HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci)), store: store)
        async let weight = latestQuantity(.bodyMass, unit: .gramUnit(with: .kilo), store: store)
        async let sleep = lastNightSleep(now: now, store: store)

        async let mindful = mindfulnessToday(predicate: todayPredicate, store: store)
        async let cycle = cycleSummary(now: now, store: store)
        async let ecg = latestECG(store: store)

        var next = HealthSnapshot()
        next.heartRate = await heartRate
        next.heartRateToday = await heartRateToday
        next.restingHeartRate = await restingHeartRate
        next.heartRateVariability = await hrv
        // صحتي يخزّن الأكسجين كنسبة من ١، ونعرضه كنسبة مئوية.
        next.bloodOxygen = (await bloodOxygen).map { HealthReading(value: $0.value * 100, date: $0.date) }
        next.bloodOxygenToday = (await bloodOxygenToday).map { HealthRange(minimum: $0.minimum * 100, maximum: $0.maximum * 100, average: $0.average * 100) }
        next.respiratoryRate = await respiratoryRate
        next.bodyTemperature = await bodyTemperature
        next.wristTemperature = await wristTemperature
        if let systolic = await systolic, let diastolic = await diastolic {
            next.bloodPressure = BloodPressureReading(systolic: systolic.value, diastolic: diastolic.value, date: max(systolic.date, diastolic.date))
        }
        next.glucose = await glucose
        next.weight = await weight
        next.sleep = await sleep
        let mindfulResult = await mindful

        next.mindfulMinutesToday = mindfulResult.minutes
        next.mindfulSessionsToday = mindfulResult.sessions
        next.cycle = await cycle
        next.ecg = await ecg

        snapshot = next
        lastSyncDate = now
        defaults.set(now, forKey: lastSyncKey)
        persistSnapshot()
        recordHistory(from: next, on: now)
        onSnapshotUpdated?(next)
    }

    // MARK: الاستعلامات

    /// أحدث عينة كمية من نوع محدد.
    private func latestQuantity(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, store: HKHealthStore) async -> HealthReading? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(identifier))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        guard let sample = try? await descriptor.result(for: store).first else { return nil }
        return HealthReading(value: sample.quantity.doubleValue(for: unit), date: sample.endDate)
    }

    /// الأدنى والأعلى والمتوسط لنوع كمي ضمن فترة.
    private func statistics(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, predicate: NSPredicate, store: HKHealthStore) async -> HealthRange? {
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(identifier), predicate: predicate),
            options: [.discreteMin, .discreteMax, .discreteAverage]
        )
        guard let stats = try? await descriptor.result(for: store),
              let minimum = stats.minimumQuantity()?.doubleValue(for: unit),
              let maximum = stats.maximumQuantity()?.doubleValue(for: unit),
              let average = stats.averageQuantity()?.doubleValue(for: unit) else { return nil }
        return HealthRange(minimum: minimum, maximum: maximum, average: average)
    }

    /// نوم آخر ٢٤ ساعة. إن توفرت مراحل النوم من Apple Watch تُعتمد وحدها لتجنب ازدواج iPhone.
    private func lastNightSleep(now: Date, store: HKHealthStore) async -> SleepSummary? {
        let window = HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-24 * 3600), end: now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }

        let staged = samples.filter {
            [HKCategoryValueSleepAnalysis.asleepCore, .asleepDeep, .asleepREM].map(\.rawValue).contains($0.value)
        }
        let hasStages = !staged.isEmpty
        var asleep: TimeInterval = 0, deep: TimeInterval = 0, rem: TimeInterval = 0, core: TimeInterval = 0, awake: TimeInterval = 0
        var start: Date?
        var end: Date?

        for sample in samples {
            let duration = sample.endDate.timeIntervalSince(sample.startDate)
            guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { continue }
            switch value {
            case .asleepDeep where hasStages: deep += duration; asleep += duration
            case .asleepREM where hasStages: rem += duration; asleep += duration
            case .asleepCore where hasStages: core += duration; asleep += duration
            case .asleepUnspecified where !hasStages: asleep += duration
            case .awake: awake += duration
            default: continue
            }
            start = min(start ?? sample.startDate, sample.startDate)
            end = max(end ?? sample.endDate, sample.endDate)
        }
        guard asleep > 0, let start, let end else { return nil }
        return SleepSummary(start: start, end: end, asleepSeconds: asleep, deepSeconds: deep, remSeconds: rem, coreSeconds: core, awakeSeconds: awake)
    }

    /// مجموع دقائق جلسات الانتباه الذهني اليوم وعددها.
    private func mindfulnessToday(predicate: NSPredicate, store: HKHealthStore) async -> (minutes: Double, sessions: Int) {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: predicate)],
            sortDescriptors: []
        )
        guard let samples = try? await descriptor.result(for: store) else { return (0, 0) }
        let seconds = samples.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
        return (seconds / 60, samples.count)
    }

    /// بداية آخر دورة (العينة الموسومة ببداية الدورة) وشدة آخر تدفق خلال ١٢٠ يوماً.
    private func cycleSummary(now: Date, store: HKHealthStore) async -> CycleSummary? {
        let window = HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-120 * 24 * 3600), end: now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.menstrualFlow), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]
        )
        guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
        let cycleStart = samples.first { ($0.metadata?[HKMetadataKeyMenstrualCycleStart] as? Bool) == true }
        let latestFlow = samples.first { Self.flowDescription(rawValue: $0.value) != nil }
        return CycleSummary(
            lastPeriodStart: cycleStart?.startDate,
            latestFlow: latestFlow.flatMap { Self.flowDescription(rawValue: $0.value) },
            latestFlowDate: latestFlow?.startDate
        )
    }

    /// وصف شدة التدفق بالعربية. القيم الخام ثابتة في صحتي: ١ غير محدد، ٢ خفيف، ٣ متوسط، ٤ غزير، ٥ لا يوجد.
    private static func flowDescription(rawValue: Int) -> String? {
        switch rawValue {
        case 1: "غير محدد"
        case 2: "خفيف"
        case 3: "متوسط"
        case 4: "غزير"
        default: nil
        }
    }

    /// آخر تخطيط قلب مسجّل من Apple Watch مع تصنيفه ومتوسط النبض أثناءه.
    private func latestECG(store: HKHealthStore) async -> ECGSummary? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.electrocardiogram()],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        guard let ecg = try? await descriptor.result(for: store).first else { return nil }

        let verdict: ECGSummary.Verdict
        let text: String
        switch ecg.classification {
        case .sinusRhythm:
            verdict = .normal; text = "نظم جيبي طبيعي"
        case .atrialFibrillation:
            verdict = .atrialFibrillation; text = "رجفان أذيني، راجع طبيبك"
        case .inconclusiveLowHeartRate:
            verdict = .inconclusive; text = "غير حاسم: نبض منخفض"
        case .inconclusiveHighHeartRate:
            verdict = .inconclusive; text = "غير حاسم: نبض مرتفع"
        case .inconclusivePoorReading:
            verdict = .inconclusive; text = "غير حاسم: قراءة ضعيفة"
        case .inconclusiveOther:
            verdict = .inconclusive; text = "غير حاسم"
        default:
            verdict = .unknown; text = "تصنيف غير معروف"
        }

        let symptoms: Bool? = switch ecg.symptomsStatus {
        case .present: true
        case .none: false
        default: nil
        }

        return ECGSummary(
            date: ecg.endDate,
            verdict: verdict,
            classificationText: text,
            averageHeartRate: ecg.averageHeartRate?.doubleValue(for: Self.bpm),
            hadSymptoms: symptoms
        )
    }
}
