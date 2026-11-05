import Foundation

/// تقرير الطبيب: ملخص حالة المريض خلال فترة (٣٠ يوماً افتراضياً) من بيانات التطبيق كلها،
/// يُعرض للطبيب أو الاستشاري في الموعد ويُصدَّر كملف PDF.
///
/// كل الأرقام تُحسب من البيانات المحفوظة محلياً: الجرعات والالتزام، شعور ما بعد الجرعة، البطاقة اليومية،
/// القياسات اليدوية، بيانات صحتي، التقييمات، والمواعيد. لا يُرسل شيء إلى أي خادم.
struct DoctorReport: Equatable {
    /// معلومات المريض الأساسية.
    struct Patient: Equatable {
        var name: String
        var ageText: String
        var bloodType: String?
        var conditions: [String]
        var healthNotes: String
        var allergies: String
        var hospitalRecords: [HospitalRecord]
        var caregiverName: String?

        /// أسماء الجهات الصحية المسجّل لديها المريض، بلا أرقام ملفات (رقم الملف بيانات خاصة لا تُطبع في التقرير).
        var hospitals: [String] {
            var seen = Set<String>()
            return hospitalRecords.compactMap { record in
                let name = record.hospitalName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty, seen.insert(name).inserted else { return nil }
                return name
            }
        }

        /// سطر الحساسية بعد التشذيب، أو nil إن لم تُسجَّل.
        var allergiesText: String? {
            let text = allergies.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
    }

    /// دواء واحد مع التزامه في الفترة.
    struct MedicationRow: Equatable, Identifiable {
        var id: String { name }
        let name: String
        let ingredient: String?
        let dosage: String
        let instruction: String
        let scheduleSummary: String
        let dailyTimes: [Date]
        let isCritical: Bool
        /// الجرعات التي حان وقتها في الفترة.
        let due: Int
        let taken: Int
        let skipped: Int
        let missed: Int
        /// متوسط التأخر بالدقائق للجرعات المأخوذة.
        let averageDelayMinutes: Int
        /// جرعات أُخذت متأخرة أكثر من ٦٠ دقيقة.
        let late: Int
        let snoozes: Int
        /// شعور سلبي بعد الجرعة (دوخة، معدة، تعب) مجمّعاً.
        let negativeFeelings: [(feeling: CheckInFeeling, count: Int)]
        let courseEndDate: Date?
        /// أول استخدام مسجّل للدواء (بداية الكورس أو أقدم جرعة في التطبيق).
        let startDate: Date?

        var adherencePercent: Int { due == 0 ? 0 : Int((Double(taken) / Double(due) * 100).rounded()) }

        static func == (lhs: MedicationRow, rhs: MedicationRow) -> Bool {
            lhs.name == rhs.name && lhs.due == rhs.due && lhs.taken == rhs.taken && lhs.skipped == rhs.skipped && lhs.missed == rhs.missed
                && lhs.averageDelayMinutes == rhs.averageDelayMinutes && lhs.late == rhs.late && lhs.snoozes == rhs.snoozes && lhs.scheduleSummary == rhs.scheduleSummary
        }
    }

    /// دواء استُخدم خلال الفترة ولم يعد في القائمة النشطة (أُوقف أو انتهى كورسه).
    struct PastMedication: Equatable, Identifiable {
        var id: String { name }
        let name: String
        let ingredient: String?
        let due: Int
        let taken: Int
        let firstDate: Date
        let lastDate: Date
    }

    /// حدث عَرَضي واحد في السجل الزمني: عرض أو ألم من البطاقة اليومية، أو شعور بعد جرعة، أو ملاحظة من العائلة.
    struct SymptomEvent: Equatable, Identifiable {
        enum Source: Equatable { case checkIn, postDose, familyNote, reported, allergy }
        let id: String
        let date: Date
        let source: Source
        let title: String
        let detail: String?
    }

    /// قراءة حيوية واحدة في السجل الموحّد، سواءً أدخلها المريض أو وصلت من صحتي والأجهزة المتصلة.
    struct VitalLogEntry: Equatable, Identifiable {
        let id: String
        let date: Date
        let title: String
        let value: String
        let isAbnormal: Bool
        let isFromDevice: Bool
        let note: String?
    }

    /// ازدواجية دوائية قائمة بين دواءين نشطين.
    struct DuplicatePair: Equatable, Identifiable {
        var id: String { "\(first)|\(second)" }
        let first: String
        let second: String
        let message: String
    }

    /// يوم واحد في خريطة الالتزام اليومية.
    struct DayCell: Equatable, Identifiable {
        var id: Date { date }
        let date: Date
        let due: Int
        let missed: Int
    }

    /// الدواء الأكثر تفويتاً في الفترة.
    struct MissedMedication: Equatable {
        let name: String
        let count: Int
    }

    /// نقطة تحتاج انتباه الطبيب، بأولوية.
    struct AttentionItem: Equatable, Identifiable {
        enum Priority: Equatable { case high, followUp }
        var id: String { title }
        let priority: Priority
        let title: String
        let detail: String
    }

    /// ملخص الالتزام الكلي.
    struct Adherence: Equatable {
        let due: Int
        let taken: Int
        let skipped: Int
        let missed: Int
        /// جرعات أُخذت متأخرة أكثر من ٦٠ دقيقة.
        let late: Int
        let streakDays: Int
        /// الدواء الذي فاتت جرعاته أكثر من غيره.
        let mostMissed: MissedMedication?
        /// جرعات كل يوم في الفترة (الأقدم أولاً) مع عدد الفائت فيه.
        let dailyCells: [DayCell]
        /// نمط ملحوظ للفوات (أيام الأسبوع أو تواريخ بعينها)، إن وُجد.
        let missedPattern: String?
        /// أسوأ فترة يوم (الأكثر تفويتاً) إن وُجدت.
        let weakestPeriod: DayPeriod?
        /// الالتزام أسبوعاً بأسبوع (الأقدم أولاً) كنسبة مئوية؛ `nil` لأسبوع بلا جرعات.
        let weeklyPercents: [Int?]

        var percent: Int { due == 0 ? 0 : Int((Double(taken) / Double(due) * 100).rounded()) }
    }

    /// ملخص البطاقة اليومية (المزاج والأعراض).
    struct Wellbeing: Equatable {
        let days: Int
        let moods: [(mood: Mood, count: Int)]
        let symptoms: [(symptom: Symptom, count: Int)]
        let painDays: Int
        let severePainDays: Int
        let commonPainZone: BodyZone?

        static func == (lhs: Wellbeing, rhs: Wellbeing) -> Bool {
            lhs.days == rhs.days && lhs.painDays == rhs.painDays && lhs.severePainDays == rhs.severePainDays
                && lhs.moods.map(\.count) == rhs.moods.map(\.count) && lhs.symptoms.map(\.count) == rhs.symptoms.map(\.count)
        }
    }

    /// إحصاء قياس واحد في الفترة.
    struct VitalStat: Equatable, Identifiable {
        var id: VitalKind { kind }
        let kind: VitalKind
        let count: Int
        let latest: VitalEntry
        let minimum: Double
        let maximum: Double
        let average: Double
        /// للضغط: متوسط الانبساطي.
        let averageSecondary: Double?
        let abnormalCount: Int
    }

    /// ملخص بيانات صحتي (الساعة).
    struct WatchSummary: Equatable {
        let restingHeartRate: Double?
        let averageHeartRate: Double?
        let bloodOxygen: Double?
        let bloodPressure: BloodPressureReading?
        let averageSleepHours: Double?
        let ecg: String?
        let weight: Double?
        let glucose: Double?
        let lastSync: Date?

        var isEmpty: Bool {
            restingHeartRate == nil && averageHeartRate == nil && bloodOxygen == nil && bloodPressure == nil
                && averageSleepHours == nil && ecg == nil && weight == nil && glucose == nil
        }
    }

    struct AssessmentRow: Equatable, Identifiable {
        var id: UUID { result.id }
        let title: String
        let result: AssessmentResult
    }

    let generatedAt: Date
    let periodDays: Int
    /// بداية الفترة (بداية اليوم قبل `periodDays` يوماً).
    let periodStart: Date
    /// رقم مرجعي للتقرير مشتق من تاريخ الإنشاء.
    let reportNumber: String
    let patient: Patient
    let medications: [MedicationRow]
    let pastMedications: [PastMedication]
    /// السجل الزمني للأعراض والشعور بعد الجرعات وملاحظات العائلة، الأحدث أولاً.
    let symptomLog: [SymptomEvent]
    /// القياسات الحيوية المدخلة يدوياً والواردة من صحتي في سجل واحد، الأحدث أولاً.
    let vitalLog: [VitalLogEntry]
    let duplicates: [DuplicatePair]
    let adherence: Adherence
    let wellbeing: Wellbeing?
    let vitals: [VitalStat]
    let watch: WatchSummary?
    let assessments: [AssessmentRow]
    let upcomingAppointments: [ReminderItem]
    let recentAppointments: [ReminderItem]
    /// عدد الأعراض المُبلّغ عنها في الفترة (سجل الأعراض والشعور بعد الجرعة، دون ملاحظات العائلة).
    let symptomCount: Int
    /// العرض الأكثر تكراراً، إن وُجد.
    let topSymptom: String?
    /// الملاحظات السلوكية التي سجّلتها العائلة (أرق، نسيان، شهية…) في الفترة، الأحدث أولاً.
    let behaviorNotes: [CareFeedEvent]
    /// السياق الخفي لكل ملاحظة (بمعرّفها): ما أُخذ أو فُوّت من دواء ذلك اليوم ونوم الليلة السابقة.
    let noteContexts: [String: String]

    /// نقاط تستحق انتباه الطبيب، مستخلصة آلياً من الأرقام أعلاه.
    let highlights: [String]
    /// النقاط نفسها مرتبة بأولوية لعرضها في قسم «يحتاج انتباهك».
    let attention: [AttentionItem]
    /// نقاط مقترحة للمراجعة مع الطبيب، مولّدة آلياً.
    let reviewPoints: [String]


    // MARK: - البناء

    static func build(
        profile: MedicalProfile?,
        fallbackName: String,
        home: HomeModel,
        doseCheckIns: [DoseCheckIn],
        symptomEntries: [SymptomLogEntry] = [],
        dailyCheckIns: [DailyCheckIn],
        vitals: [VitalEntry],
        healthSnapshot: HealthSnapshot?,
        healthHistory: [HealthDailyRecord],
        lastHealthSync: Date?,
        assessments: [AssessmentResult],
        caregiverName: String?,
        behaviorNotes: [CareFeedEvent] = [],
        periodDays: Int = 30,

        now: Date = .now,
        calendar: Calendar = .current
    ) -> DoctorReport {
        let start = calendar.date(byAdding: .day, value: -periodDays, to: calendar.startOfDay(for: now)) ?? now

        // المريض
        let name = (profile?.name.isEmpty == false ? profile?.name : nil) ?? fallbackName
        let ageText: String
        if let birthDate = profile?.birthDate, let years = calendar.dateComponents([.year], from: birthDate, to: now).year {
            ageText = "\(years) سنة"
        } else {
            ageText = profile?.ageGroup.title ?? "—"
        }
        let patient = Patient(
            name: name.isEmpty ? "المريض" : name,
            ageText: ageText,
            bloodType: profile?.bloodType?.rawValue,
            conditions: (profile?.conditions ?? []).map(\.title).sorted(),
            healthNotes: profile?.healthNotes ?? "",
            allergies: profile?.allergies ?? "",
            hospitalRecords: profile?.hospitalRecords ?? [],
            caregiverName: caregiverName
        )

        // الأدوية
        let periodDoses = home.items.filter { $0.type == .medication && $0.time >= start && $0.time <= now }
        let feelingsByDrug = Dictionary(grouping: doseCheckIns.filter { $0.date >= start && $0.feeling.isNegative }, by: \.doseTitle)
        // الأدوية النشطة، مع أي دواء له جرعات في الفترة ثم أُزيل من القائمة.
        struct Source {
            let name: String
            let dosage: String
            let instruction: String
            let isCritical: Bool
            let courseEndDate: Date?
            let courseStartDate: Date?
        }
        let activeNames = Set(home.medications.map(\.name))
        let activeSources: [Source] = home.medications.map { info in
            Source(name: info.name, dosage: info.dosage, instruction: info.instruction.title, isCritical: info.isCritical, courseEndDate: info.courseEndDate, courseStartDate: info.courseStartDate)
        }
        let pastNames: [String] = Array(Set(periodDoses.map(\.title)).subtracting(activeNames)).sorted()
        let pastSources: [Source] = pastNames.map { name in
            let detail: String = periodDoses.first { $0.title == name }?.detail ?? ""
            return Source(name: name, dosage: detail, instruction: "", isCritical: false, courseEndDate: nil, courseStartDate: nil)
        }
        let sources: [Source] = activeSources + pastSources
        let medications: [MedicationRow] = sources.map { (info: Source) -> MedicationRow in
            let doses: [ReminderItem] = periodDoses.filter { $0.title == info.name }
            let taken: [ReminderItem] = doses.filter { $0.status == .taken }
            let delays: [Double] = taken.compactMap(\.delayMinutes).map { max(0, $0) }
            let grouped: [CheckInFeeling: [DoseCheckIn]] = Dictionary(grouping: feelingsByDrug[info.name] ?? [], by: \.feeling)
            let feelings: [(feeling: CheckInFeeling, count: Int)] = grouped
                .map { (feeling: $0.key, count: $0.value.count) }
                .sorted { $0.count > $1.count }
            let schedule = home.schedule(of: info.name)
            let averageDelay: Int = delays.isEmpty ? 0 : Int((delays.reduce(0, +) / Double(delays.count)).rounded())
            let lateCount: Int = delays.filter { $0 >= 60 }.count
            let snoozeTotal: Int = doses.reduce(0) { $0 + $1.snoozeCount }
            let firstDoseDate: Date? = home.items.filter { $0.type == .medication && $0.title == info.name }.map(\.time).min()
            let startDate: Date? = info.courseStartDate ?? firstDoseDate
            return MedicationRow(
                name: info.name,
                ingredient: DrugCatalog.normalize(info.name).displayIngredient,
                dosage: info.dosage,
                instruction: info.instruction,
                scheduleSummary: schedule?.summary ?? "—",
                dailyTimes: schedule?.displayTimes(calendar: calendar, now: now) ?? [],
                isCritical: info.isCritical,
                due: doses.count,
                taken: taken.count,
                skipped: doses.filter { $0.status == .skipped }.count,
                missed: doses.filter { $0.status == .pending }.count,
                averageDelayMinutes: averageDelay,
                late: lateCount,
                snoozes: snoozeTotal,
                negativeFeelings: feelings,
                courseEndDate: info.courseEndDate,
                startDate: startDate
            )
        }
        .sorted { ($0.isCritical ? 0 : 1, $0.name) < ($1.isCritical ? 0 : 1, $1.name) }

        // الازدواجية بين الأدوية النشطة
        var duplicates: [DuplicatePair] = []
        let names = home.medications.map(\.name)
        for (index, first) in names.enumerated() {
            let others = Array(names.dropFirst(index + 1))
            if let match = DrugCatalog.duplicateMatch(for: first, in: others) {
                duplicates.append(DuplicatePair(first: first, second: match.existingName, message: match.message))
            }
        }

        // الالتزام الكلي
        let takenAll = periodDoses.filter { $0.status == .taken }.count
        let missedByPeriod = Dictionary(grouping: periodDoses.filter { $0.status != .taken }, by: \.period)
        let weakest = missedByPeriod.max { $0.value.count < $1.value.count }.flatMap { $0.value.count >= 2 ? $0.key : nil }
        var weekly: [Int?] = []
        var weekStart = start
        while weekStart < now {
            let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? now
            let weekDoses = periodDoses.filter { $0.time >= weekStart && $0.time < weekEnd }
            weekly.append(weekDoses.isEmpty ? nil : Int((Double(weekDoses.filter { $0.status == .taken }.count) / Double(weekDoses.count) * 100).rounded()))
            weekStart = weekEnd
        }
        let missedDoses = periodDoses.filter { $0.status != .taken }
        let mostMissed = Dictionary(grouping: missedDoses, by: \.title)
            .max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }
            .flatMap { $0.value.count > 0 ? MissedMedication(name: $0.key, count: $0.value.count) : nil }
        var dailyCells: [DayCell] = []
        var day = start
        while day < now {
            let next = calendar.date(byAdding: .day, value: 1, to: day) ?? now
            let dayDoses = periodDoses.filter { $0.time >= day && $0.time < next }
            dailyCells.append(DayCell(date: day, due: dayDoses.count, missed: dayDoses.filter { $0.status != .taken }.count))
            day = next
        }
        let missedPattern: String? = {
            guard missedDoses.count >= 3 else { return nil }
            let arabic = Locale(identifier: "ar")
            let byWeekday = Dictionary(grouping: missedDoses) { calendar.component(.weekday, from: $0.time) }
                .sorted { $0.value.count > $1.value.count }
            let topTwo = byWeekday.prefix(2)
            let topCount = topTwo.reduce(0) { $0 + $1.value.count }
            let worstDays = dailyCells.filter { $0.missed >= 2 }.sorted { $0.missed > $1.missed }.prefix(2)
                .map { $0.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic).day().month(.wide)) }
            var text: String
            if Double(topCount) >= Double(missedDoses.count) * 0.6 {
                var arabicCalendar = calendar
                arabicCalendar.locale = arabic
                let names = topTwo.map { arabicCalendar.standaloneWeekdaySymbols[$0.key - 1] }
                text = topCount == missedDoses.count
                    ? "جميع الجرعات الفائتة (\(missedDoses.count)) وقعت يوم \(names.joined(separator: " و"))"
                    : "\(topCount) من \(missedDoses.count) جرعة فائتة وقعت يوم \(names.joined(separator: " و"))"
            } else {
                text = "الجرعات الفائتة (\(missedDoses.count)) موزّعة على أيام الأسبوع دون نمط واضح"
            }
            if !worstDays.isEmpty { text += "، وأشدّها في \(worstDays.joined(separator: " و"))" }
            return text + "."
        }()
        let adherence = Adherence(
            due: periodDoses.count,
            taken: takenAll,
            skipped: periodDoses.filter { $0.status == .skipped }.count,
            missed: periodDoses.filter { $0.status == .pending }.count,
            late: medications.reduce(0) { $0 + $1.late },
            streakDays: home.currentStreakDays(now: now),
            mostMissed: mostMissed,
            dailyCells: dailyCells,
            missedPattern: missedPattern,
            weakestPeriod: weakest,
            weeklyPercents: weekly
        )

        // البطاقة اليومية
        let periodCheckIns = dailyCheckIns.filter { $0.date >= start }
        let wellbeing: Wellbeing? = periodCheckIns.isEmpty ? nil : {
            let moods = Dictionary(grouping: periodCheckIns, by: \.mood).map { (mood: $0.key, count: $0.value.count) }.sorted { $0.count > $1.count }
            var symptomCounts: [Symptom: Int] = [:]
            for checkIn in periodCheckIns { for symptom in checkIn.symptoms { symptomCounts[symptom, default: 0] += 1 } }
            let symptoms = symptomCounts.map { (symptom: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
            let painful = periodCheckIns.filter { $0.bodyZone != .none }
            let zone = Dictionary(grouping: painful, by: \.bodyZone).max { $0.value.count < $1.value.count }?.key
            return Wellbeing(
                days: periodCheckIns.count,
                moods: moods,
                symptoms: symptoms,
                painDays: painful.count,
                severePainDays: periodCheckIns.filter(\.isSeverePain).count,
                commonPainZone: zone
            )
        }()

        // القياسات اليدوية
        let vitalStats: [VitalStat] = VitalKind.allCases.compactMap { kind in
            let entries = vitals.filter { $0.kind == kind && $0.date >= start }.sorted { $0.date > $1.date }
            guard let latest = entries.first else { return nil }
            let values = entries.map(\.value)
            let secondaries = entries.compactMap(\.secondary)
            return VitalStat(
                kind: kind,
                count: entries.count,
                latest: latest,
                minimum: values.min() ?? 0,
                maximum: values.max() ?? 0,
                average: values.reduce(0, +) / Double(values.count),
                averageSecondary: secondaries.isEmpty ? nil : secondaries.reduce(0, +) / Double(secondaries.count),
                abnormalCount: entries.filter { $0.level != .normal }.count
            )
        }

        // صحتي
        let watch: WatchSummary? = healthSnapshot.map { snapshot in
            let recent = healthHistory.filter { $0.day >= start }
            let resting = recent.compactMap(\.restingHeartRate)
            let average = recent.compactMap(\.averageHeartRate)
            let sleep = recent.compactMap(\.sleepHours)
            return WatchSummary(
                restingHeartRate: resting.isEmpty ? snapshot.restingHeartRate?.value : resting.reduce(0, +) / Double(resting.count),
                averageHeartRate: average.isEmpty ? snapshot.heartRateToday?.average : average.reduce(0, +) / Double(average.count),
                bloodOxygen: snapshot.bloodOxygen?.value,
                bloodPressure: snapshot.bloodPressure,
                averageSleepHours: sleep.isEmpty ? snapshot.sleep.map { $0.asleepSeconds / 3600 } : sleep.reduce(0, +) / Double(sleep.count),
                ecg: snapshot.ecg?.classificationText,
                weight: snapshot.weight?.value,
                glucose: snapshot.glucose?.value,
                lastSync: lastHealthSync
            )
        }
        let watchSummary = (watch?.isEmpty ?? true) ? nil : watch

        // التقييمات: آخر نتيجة لكل اختبار
        var seenAssessments: Set<String> = []
        let assessmentRows: [AssessmentRow] = assessments.sorted { $0.date > $1.date }.compactMap { result -> AssessmentRow? in

            guard seenAssessments.insert(result.assessmentID).inserted else { return nil }
            return AssessmentRow(title: AssessmentCatalog.assessment(id: result.assessmentID)?.title ?? result.assessmentID, result: result)
        }

        // المواعيد
        let appointments = home.items.filter { $0.type == .appointment }.sorted { $0.time < $1.time }
        let upcoming = appointments.filter { $0.time > now }.prefix(5)
        let recent = appointments.filter { $0.time <= now && $0.time >= start }.suffix(5)


        // أدوية استُخدمت في الفترة ولم تعد نشطة
        let pastMedications: [PastMedication] = Dictionary(grouping: periodDoses.filter { !activeNames.contains($0.title) }, by: \.title)
            .compactMap { name, doses -> PastMedication? in
                let times = doses.map(\.time)
                guard let first = times.min(), let last = times.max() else { return nil }
                return PastMedication(
                    name: name,
                    ingredient: DrugCatalog.normalize(name).displayIngredient,
                    due: doses.count,
                    taken: doses.filter { $0.status == .taken }.count,
                    firstDate: first,
                    lastDate: last
                )
            }
            .sorted { $0.lastDate > $1.lastDate }

        // السجل الزمني للأعراض
        var symptomEvents: [SymptomEvent] = []
        for checkIn in periodCheckIns {
            var titleParts = checkIn.symptoms.map(\.title).sorted()
            if checkIn.bodyZone != .none { titleParts.append("ألم: \(checkIn.bodyZone.title)") }
            var detailParts: [String] = []
            if let pain = checkIn.painLevel, checkIn.bodyZone != .none || !checkIn.symptoms.isEmpty { detailParts.append("شدة الألم \(pain)/١٠") }
            if checkIn.mood != .comfortable { detailParts.append("المزاج: \(checkIn.mood.title)") }
            guard !titleParts.isEmpty || checkIn.mood != .comfortable else { continue }
            symptomEvents.append(SymptomEvent(
                id: "checkin-\(checkIn.id)", date: checkIn.date, source: .checkIn,
                title: titleParts.isEmpty ? "المزاج: \(checkIn.mood.title)" : titleParts.joined(separator: "، "),
                detail: titleParts.isEmpty ? nil : (detailParts.isEmpty ? nil : detailParts.joined(separator: " · "))
            ))
        }
        for entry in doseCheckIns where entry.date >= start && entry.feeling.isNegative {
            symptomEvents.append(SymptomEvent(
                id: "dose-\(entry.id)", date: entry.date, source: .postDose,
                title: "\(entry.feeling.title) بعد \(entry.doseTitle)", detail: "سُجّل بعد ساعتين من الجرعة"
            ))
        }
        for entry in symptomEntries where entry.date >= start {
            var detailParts = ["الشدة: \(entry.severity.title)", entry.category.title]
            if let medication = entry.medication { detailParts.append("الدواء المشتبه به: \(medication)") }
            if let note = entry.note { detailParts.append(note) }
            symptomEvents.append(SymptomEvent(
                id: "log-\(entry.id)", date: entry.date, source: entry.category == .allergy ? .allergy : .reported,
                title: entry.title, detail: detailParts.joined(separator: " · ")
            ))
        }
        let symptomLog = Array((symptomEvents).sorted { $0.date > $1.date }.prefix(80))

        // السجل الموحّد للقياسات الحيوية
        var vitalEntries: [VitalLogEntry] = vitals.filter { $0.date >= start }.map { entry in
            VitalLogEntry(
                id: "manual-\(entry.id)", date: entry.date, title: entry.kind.title,
                value: "\(entry.formattedValue) \(entry.kind.unit)", isAbnormal: entry.level != .normal,
                isFromDevice: false, note: entry.note
            )
        }
        func deviceEntry(_ id: String, _ date: Date, _ title: String, _ value: String, abnormal: Bool = false) {
            guard date >= start else { return }
            vitalEntries.append(VitalLogEntry(id: "device-\(id)", date: date, title: title, value: value, isAbnormal: abnormal, isFromDevice: true, note: nil))
        }
        if let snapshot = healthSnapshot {
            if let bp = snapshot.bloodPressure {
                deviceEntry("bp", bp.date, "ضغط الدم", "\(Int(bp.systolic.rounded()))/\(Int(bp.diastolic.rounded())) ملم زئبق",
                            abnormal: VitalEntry(kind: .bloodPressure, date: bp.date, value: bp.systolic, secondary: bp.diastolic).level != .normal)
            }
            if let glucose = snapshot.glucose {
                deviceEntry("glucose", glucose.date, "سكر الدم", "\(Int(glucose.value.rounded())) ملغ/دل",
                            abnormal: VitalEntry(kind: .glucose, date: glucose.date, value: glucose.value).level != .normal)
            }
            if let weight = snapshot.weight { deviceEntry("weight", weight.date, "الوزن", "\(weight.value.formatted(.number.precision(.fractionLength(1)))) كغ") }
            if let oxygen = snapshot.bloodOxygen { deviceEntry("spo2", oxygen.date, "أكسجين الدم", "\(Int(oxygen.value.rounded()))٪", abnormal: oxygen.value < 92) }
            if let temperature = snapshot.bodyTemperature {
                deviceEntry("temp", temperature.date, "حرارة الجسم", "\(temperature.value.formatted(.number.precision(.fractionLength(1)))) °م", abnormal: temperature.value >= 38)
            }
            if let heart = snapshot.heartRate { deviceEntry("hr", heart.date, "النبض", "\(Int(heart.value.rounded())) نبضة/د") }
            if let ecg = snapshot.ecg { deviceEntry("ecg", ecg.date, "تخطيط القلب", ecg.classificationText, abnormal: ecg.verdict == .atrialFibrillation) }
        }
        for record in healthHistory.filter({ $0.day >= start }).sorted(by: { $0.day > $1.day }).prefix(14) {
            var parts: [String] = []
            if let resting = record.restingHeartRate { parts.append("نبض الراحة \(Int(resting.rounded()))") }
            if let oxygen = record.minimumBloodOxygen { parts.append("أدنى أكسجين \(Int(oxygen.rounded()))٪") }
            if let sleep = record.sleepHours { parts.append("نوم \(sleep.formatted(.number.precision(.fractionLength(1)))) س") }
            guard !parts.isEmpty else { continue }
            vitalEntries.append(VitalLogEntry(
                id: "daily-\(record.day.timeIntervalSince1970)", date: record.day, title: "ملخص يوم",
                value: parts.joined(separator: " · "), isAbnormal: (record.minimumBloodOxygen ?? 100) < 92, isFromDevice: true, note: nil
            ))
        }
        let vitalLog = Array(vitalEntries.sorted { $0.date > $1.date }.prefix(80))

        // النقاط البارزة
        var highlights: [String] = []
        if !patient.allergies.isEmpty { highlights.append("حساسية مسجّلة: \(patient.allergies).") }
        if adherence.due > 0 {
            if adherence.percent < 70 {
                highlights.append("الالتزام بالدواء منخفض (\(adherence.percent)٪ من \(adherence.due) جرعة خلال \(periodDays) يوماً).")
            } else if adherence.percent >= 90 {
                highlights.append("التزام جيد بالدواء (\(adherence.percent)٪ خلال \(periodDays) يوماً).")
            }
        }
        if let weakest { highlights.append("أكثر الجرعات تفويتاً في فترة \(weakest.title).") }
        for medication in medications where medication.due >= 5 && medication.adherencePercent < 60 {
            highlights.append("\(medication.name): أُخذت \(medication.taken) من \(medication.due) جرعة فقط.")
        }
        for medication in medications where medication.averageDelayMinutes >= 45 {
            highlights.append("\(medication.name): متوسط التأخر عن الموعد \(medication.averageDelayMinutes) دقيقة.")
        }
        for medication in medications {
            for feeling in medication.negativeFeelings where feeling.count >= 2 {
                highlights.append("\(medication.name): سُجّل «\(feeling.feeling.title)» \(feeling.count) مرات بعد الجرعة.")
            }
        }
        for entry in symptomEntries where entry.date >= start && entry.category == .allergy {
            highlights.append("تفاعل تحسسي مُسجَّل: \(entry.title)\(entry.medication.map { " (بعد \($0))" } ?? "") — شدة \(entry.severity.title).")
        }
        let reportedByMedication = Dictionary(grouping: symptomEntries.filter { $0.date >= start && $0.category == .sideEffect }, by: { $0.medication ?? "" })
        for (medication, entries) in reportedByMedication where !medication.isEmpty {
            highlights.append("\(medication): أبلغ المريض عن \(Set(entries.map(\.title)).sorted().joined(separator: "، ")).")
        }
        let unlinkedReported = symptomEntries.filter { $0.date >= start && $0.category != .allergy && $0.medication == nil }
        if !unlinkedReported.isEmpty {
            highlights.append("أعراض أبلغ عنها المريض دون ربطها بدواء: \(Set(unlinkedReported.map(\.title)).sorted().joined(separator: "، ")).")
        }
        for duplicate in duplicates { highlights.append("ازدواجية محتملة: \(duplicate.first) و\(duplicate.second).") }
        for stat in vitalStats where stat.abnormalCount > 0 {
            highlights.append("\(stat.kind.title): \(stat.abnormalCount) قراءة خارج النطاق من \(stat.count).")
        }
        if let wellbeing {
            if wellbeing.severePainDays > 0 { highlights.append("ألم شديد (٧ فأكثر) في \(wellbeing.severePainDays) من \(wellbeing.days) يوماً مسجّلاً.") }
            for symptom in wellbeing.symptoms where symptom.count >= 3 {
                highlights.append("عرض متكرر: \(symptom.symptom.title) (\(symptom.count) مرات).")
            }
        }
        for row in assessmentRows where row.result.level != .low {
            highlights.append("\(row.title): \(row.result.bandTitle).")
        }
        let periodNotes = behaviorNotes.filter { $0.date >= start }.sorted { $0.date > $1.date }
        // الربط السياقي: ملاحظة «عصبي قبل المغرب» تُقرأ مع جرعات ذلك اليوم ونوم ليلته السابقة.
        var noteContexts: [String: String] = [:]
        for note in periodNotes {
            var parts: [String] = []
            let dayDoses = home.items.filter { $0.type == .medication && calendar.isDate($0.time, inSameDayAs: note.date) && $0.time <= note.date }
            let missed = dayDoses.filter { $0.status != .taken }.map(\.title)
            if !dayDoses.isEmpty {
                parts.append(missed.isEmpty ? "أخذ كل جرعات ذلك اليوم (\(dayDoses.count))" : "لم يُؤكَّد: \(missed.joined(separator: "، "))")
            }
            if let record = healthHistory.first(where: { calendar.isDate($0.day, inSameDayAs: note.date) }), let sleep = record.sleepHours {
                parts.append("نوم الليلة السابقة \(sleep.formatted(.number.precision(.fractionLength(1)))) س")
            }
            if !parts.isEmpty { noteContexts[note.id] = parts.joined(separator: " · ") }
        }

        let notesInLog: [SymptomEvent] = periodNotes.map { note in
            SymptomEvent(
                id: "note-\(note.id)", date: note.date, source: .familyNote,
                title: "\(note.tag?.title ?? "ملاحظة") (من \(note.authorName))",
                detail: [note.text, noteContexts[note.id].map { "السياق: \($0)" }].compactMap { $0 }.joined(separator: " · ")
            )
        }
        let fullSymptomLog = Array((symptomLog + notesInLog).sorted { $0.date > $1.date }.prefix(100))

        let tagCounts = Dictionary(grouping: periodNotes.compactMap(\.tag), by: { $0 }).mapValues(\.count)
        for (tag, count) in tagCounts.sorted(by: { $0.value > $1.value }) where count >= 3 && tag != .improvement {
            highlights.append("ملاحظة متكررة من العائلة: \(tag.title) (\(count) مرات).")
        }


        // «يحتاج انتباهك»: النقاط نفسها بأولوية وعنوان وتفصيل
        var attention: [AttentionItem] = []
        for medication in medications where medication.due >= 5 && medication.adherencePercent < 70 {
            let missedCount = medication.due - medication.taken
            var detail = "\(missedCount) من \(medication.due) جرعة فائتة"
            if let weakest { detail += "، أغلبها في فترة \(weakest.title)" }
            attention.append(AttentionItem(priority: .high, title: "فوات متكرر لجرعة \(medication.name)", detail: detail + "."))
        }
        for duplicate in duplicates {
            attention.append(AttentionItem(priority: .high, title: "ازدواجية محتملة: \(duplicate.first) و\(duplicate.second)", detail: duplicate.message))
        }
        for stat in vitalStats where stat.abnormalCount > 0 {
            let unit = stat.kind.unit
            let peak = stat.kind == .bloodPressure
                ? "\(Int(stat.maximum.rounded()))"
                : (stat.kind == .weight ? stat.maximum.formatted(.number.precision(.fractionLength(1))) : "\(Int(stat.maximum.rounded()))")
            attention.append(AttentionItem(
                priority: .followUp,
                title: "قراءات \(stat.kind.title) خارج النطاق",
                detail: "\(stat.abnormalCount) من \(stat.count) قراءة خارج النطاق خلال الفترة، الأعلى \(peak) \(unit)."
            ))
        }
        for medication in medications {
            for feeling in medication.negativeFeelings where feeling.count >= 2 {
                attention.append(AttentionItem(
                    priority: .followUp,
                    title: "عرض جانبي مُبلّغ عنه: \(feeling.feeling.title)",
                    detail: "سجّله المريض \(feeling.count) مرات خلال ساعة من جرعة \(medication.name)."
                ))
            }
        }
        for medication in medications where medication.averageDelayMinutes >= 45 && medication.adherencePercent >= 70 {
            attention.append(AttentionItem(priority: .followUp, title: "تأخر منتظم في جرعة \(medication.name)", detail: "متوسط التأخر عن الموعد \(medication.averageDelayMinutes) دقيقة."))
        }
        if let wellbeing {
            if wellbeing.severePainDays > 0 {
                attention.append(AttentionItem(priority: .followUp, title: "ألم شديد متكرر", detail: "ألم بدرجة ٧ فأكثر في \(wellbeing.severePainDays) من \(wellbeing.days) يوماً مسجّلاً" + (wellbeing.commonPainZone.map { "، غالباً في \($0.title)" } ?? "") + "."))
            }
            for symptom in wellbeing.symptoms where symptom.count >= 3 {
                attention.append(AttentionItem(priority: .followUp, title: "عرض متكرر: \(symptom.symptom.title)", detail: "سُجّل \(symptom.count) مرات في البطاقة اليومية خلال الفترة."))
            }
        }
        for row in assessmentRows where row.result.level != .low {
            attention.append(AttentionItem(priority: row.result.level == .elevated ? .followUp : .high, title: row.title, detail: "النتيجة: \(row.result.bandTitle) (\(row.result.score) من \(row.result.maxScore))."))
        }
        for (tag, count) in tagCounts.sorted(by: { $0.value > $1.value }) where count >= 3 && tag != .improvement {
            attention.append(AttentionItem(priority: .followUp, title: "ملاحظة متكررة من العائلة: \(tag.title)", detail: "سجّلتها العائلة \(count) مرات خلال الفترة."))
        }
        let attentionItems = Array(attention.sorted { ($0.priority == .high ? 0 : 1) < ($1.priority == .high ? 0 : 1) }.prefix(6))

        // نقاط مقترحة للمراجعة
        var reviewPoints: [String] = []
        for medication in medications where medication.due >= 5 && medication.adherencePercent < 70 {
            reviewPoints.append("مراجعة توقيت جرعة \(medication.name)" + (weakest.map { " في فترة \($0.title)" } ?? "") + " بما يناسب روتين المريض.")
        }
        for medication in medications {
            for feeling in medication.negativeFeelings where feeling.count >= 2 {
                let related = vitalStats.first { $0.abnormalCount > 0 }.map { " وقراءات \($0.kind.title)" } ?? ""
                reviewPoints.append("تقييم \(feeling.feeling.title) وعلاقته بجرعة \(medication.name)\(related).")
            }
        }
        for duplicate in duplicates { reviewPoints.append("التأكد من الحاجة إلى \(duplicate.first) و\(duplicate.second) معاً.") }
        if caregiverName != nil && adherence.missed + adherence.skipped > 0 {
            reviewPoints.append("تفعيل تنبيه إضافي للمرافق عند فوات الجرعة.")
        }
        for stat in vitalStats where stat.abnormalCount > 0 && medications.allSatisfy({ $0.negativeFeelings.isEmpty }) {
            reviewPoints.append("مراجعة قراءات \(stat.kind.title) المرتفعة وضبط العلاج إن لزم.")
        }
        var seenPoints: Set<String> = []
        let reviewList = Array(reviewPoints.filter { seenPoints.insert($0).inserted }.prefix(5))

        // الأعراض المُبلّغ عنها (دون ملاحظات العائلة) والعرض الأكثر تكراراً، لبطاقة المؤشرات.
        let reportedSymptoms: [SymptomEvent] = fullSymptomLog.filter { $0.source != .familyNote }
        let symptomTitleCounts: [String: Int] = Dictionary(grouping: reportedSymptoms, by: \.title).mapValues(\.count)
        let topSymptom: String? = symptomTitleCounts.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key

        let stampFormatter = DateFormatter()
        stampFormatter.locale = Locale(identifier: "en_US_POSIX")
        stampFormatter.calendar = Calendar(identifier: .gregorian)
        stampFormatter.dateFormat = "yyyy-MMdd"
        let reportNumber = "JR-" + stampFormatter.string(from: now)

        return DoctorReport(
            generatedAt: now,
            periodDays: periodDays,
            periodStart: start,
            reportNumber: reportNumber,
            patient: patient,
            medications: medications,
            pastMedications: pastMedications,
            symptomLog: fullSymptomLog,
            vitalLog: vitalLog,
            duplicates: duplicates,
            adherence: adherence,
            wellbeing: wellbeing,
            vitals: vitalStats,
            watch: watchSummary,
            assessments: assessmentRows,
            upcomingAppointments: Array(upcoming),
            recentAppointments: Array(recent),
            symptomCount: reportedSymptoms.count,
            topSymptom: topSymptom,
            behaviorNotes: periodNotes,
            noteContexts: noteContexts,
            highlights: highlights,
            attention: attentionItems,
            reviewPoints: reviewList
        )


    }
}

extension HomeModel {
    /// أزواج الأدوية النشطة المتشابهة في المادة الفعالة أو الفئة، لتنبيه المستخدم في قائمة الأدوية.
    func duplicateMedicationPairs() -> [DoctorReport.DuplicatePair] {
        var pairs: [DoctorReport.DuplicatePair] = []
        let names = medications.map(\.name)
        for (index, first) in names.enumerated() {
            if let match = DrugCatalog.duplicateMatch(for: first, in: Array(names.dropFirst(index + 1))) {
                pairs.append(DoctorReport.DuplicatePair(first: first, second: match.existingName, message: match.message))
            }
        }
        return pairs
    }
}
