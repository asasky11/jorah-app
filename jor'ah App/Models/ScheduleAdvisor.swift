import Foundation

// MARK: - روتين اليوم

/// أوقات استيقاظ المريض ووجباته ونومه بالدقائق من منتصف الليل، يستخدمها محرك التوقيت الحيوي.
struct DailyRoutine: Codable, Equatable {
    var wakeMinutes = 7 * 60
    var breakfastMinutes = 8 * 60
    var lunchMinutes = 13 * 60 + 30
    var dinnerMinutes = 19 * 60 + 30
    var bedtimeMinutes = 22 * 60 + 30

    static let standard = DailyRoutine()

    /// وقت اليوم المقابل للدقائق، على تاريخ معيّن.
    func time(_ minutes: Int, on day: Date = .now, calendar: Calendar = .current) -> Date {
        let clamped = min(max(minutes, 0), 23 * 60 + 59)
        return calendar.date(bySettingHour: clamped / 60, minute: clamped % 60, second: 0, of: day) ?? day
    }

    static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}

// MARK: - نتيجة التحليل

/// وقت مقترح لجرعة مع سبب مفهوم لمقدم الرعاية.
struct SuggestedDoseTime: Equatable, Identifiable {
    var id: Int { minutes }
    let minutes: Int
    let reason: String

    func date(on day: Date = .now) -> Date { DailyRoutine.standard.time(minutes, on: day) }
}

/// قرار الخوارزمية بعد فحص التعارضات والسلامة.
enum ScheduleVerdict: Equatable {
    /// لا تعارضات: متابعة آمنة.
    case safe
    /// تعارض خفيف أو متوسط: تُعدَّل المواعيد آلياً مع فاصل زمني.
    case adjusted
    /// تعارض حرج: تُجمَّد الجدولة ويُبلَّغ شريك الرعاية.
    case frozen
}

/// الملف السريري الصامت لدواء جديد: ما يُعرض للمريض مبسطاً، وما يُعرض لشريك الرعاية مفصلاً.
struct ScheduleAnalysis: Equatable {
    let drug: NormalizedDrug
    let suggestedTimes: [SuggestedDoseTime]
    let interactions: [DrugInteraction]
    let contextWarnings: [DrugInteraction]
    let verdict: ScheduleVerdict
    let patientTip: String
    /// تطابق مع دواء نشط آخر بنفس المادة الفعالة أو الفئة العلاجية؛ مستقل عن `verdict` وله بطاقة وقرار خاصان به.
    let duplicate: DuplicateMatch?

    var maxSeverity: InteractionSeverity? {
        (interactions + contextWarnings).map(\.severity).max()
    }

    var criticalIssues: [DrugInteraction] {
        (interactions + contextWarnings).filter { $0.severity == .critical }
    }

    var isKnownDrug: Bool { drug.entry != nil }
}

// MARK: - المحرك

/// محرك الجدولة الذكية وفق خوارزمية جرعة: تطبيع الاسم، سحب سياق المريض، التوقيت الحيوي وربط الوجبات،
/// ثم فحص التعارضات واتخاذ القرار (آمن، تعديل آلي، تجميد).
enum ScheduleAdvisor {
    /// الفاصل الزمني الافتراضي الذي يُضاف عند التعارض المتوسط إن لم تحدد القاعدة غيره.
    static let defaultGapHours = 2

    /// دواء حالي بأوقاته اليومية، لحساب الفواصل الزمنية.
    struct ExistingMedication: Equatable {
        let name: String
        let dailyMinutes: [Int]
    }

    static func analyze(
        name: String,
        instruction: IntakeInstruction,
        dosesPerDay: Int,
        profile: MedicalProfile?,
        existing: [ExistingMedication]
    ) -> ScheduleAnalysis {
        let drug = DrugCatalog.normalize(name)
        let routine = profile?.routine ?? .standard
        let effectiveInstruction = instruction != .none ? instruction : (drug.entry?.defaultInstruction ?? .none)
        let interactions = DrugCatalog.interactions(of: name, with: existing.map(\.name))
        let warnings = DrugCatalog.contextWarnings(for: name, profile: profile)

        let timing = drug.entry?.timing ?? .anyTime
        var times: [SuggestedDoseTime]
        if isAntibiotic(name) {
            // المضادات الحيوية: تباعد متساوٍ تماماً على مدار ٢٤ ساعة (٨ صباحاً و٨ مساءً لمرتين).
            times = evenlySpacedTimes(count: max(1, dosesPerDay), firstMinutes: routine.breakfastMinutes, reasonPrefix: "تباعد متساوٍ للمضاد الحيوي")
        } else {
            times = baseTimes(count: max(1, dosesPerDay), timing: timing, instruction: effectiveInstruction, routine: routine)
            times = avoidEveningIfNeeded(times, timing: timing, routine: routine)
        }
        times = applyGaps(to: times, interactions: interactions, existing: existing, routine: routine)


        let verdict: ScheduleVerdict
        switch (interactions + warnings).map(\.severity).max() {
        case .critical: verdict = .frozen
        case .moderate, .mild: verdict = .adjusted
        case nil: verdict = .safe
        }

        return ScheduleAnalysis(
            drug: drug,
            suggestedTimes: times,
            interactions: interactions,
            contextWarnings: warnings,
            verdict: verdict,
            patientTip: DrugCatalog.patientTip(for: name, instruction: effectiveInstruction),
            duplicate: DrugCatalog.duplicateMatch(for: name, in: existing.map(\.name))
        )
    }

    // MARK: قواعد الشكل والتباعد (ملف التعليمات ٢.٠)

    /// هل الدواء مضاد حيوي (يحتاج تباعداً متساوياً وإكمال المدة)؟
    static func isAntibiotic(_ name: String) -> Bool {
        guard let entry = DrugCatalog.entry(for: name) else { return false }
        return [.penicillin, .macrolide, .cephalosporin, .tetracycline, .fluoroquinolone, .otherAntibiotic].contains(entry.drugClass)
    }

    /// هل الدواء مهيّج للمعدة فيُربط تلقائياً بـ«بعد الأكل»؟
    static func irritatesStomach(_ name: String) -> Bool {
        guard let entry = DrugCatalog.entry(for: name) else { return false }
        return [.nsaid, .corticosteroid, .antigout, .iron, .potassium, .bisphosphonate].contains(entry.drugClass) || isAntibiotic(name)
    }

    /// طريقة التناول الموصى بها من فئة الدواء إن لم يحددها المستخدم: المهيّجات بعد الأكل، مثبطات الحموضة قبل الإفطار.
    static func recommendedInstruction(for name: String) -> IntakeInstruction? {
        guard let entry = DrugCatalog.entry(for: name) else { return nil }
        if entry.drugClass == .protonPumpInhibitor { return .beforeFood }
        if irritatesStomach(name) { return .afterFood }
        return entry.defaultInstruction == .none ? nil : entry.defaultInstruction
    }

    /// الفاصل بالساعات بين الجرعات (٢٤ ÷ عدد المرات).
    static func intervalHours(dosesPerDay: Int) -> Int { max(1, 24 / max(1, dosesPerDay)) }

    /// أوقات متباعدة بالتساوي من وقت أول جرعة: مرتان = كل ١٢ ساعة، ثلاث = كل ٨، أربع = كل ٦.
    static func evenlySpacedTimes(count: Int, firstMinutes: Int, reasonPrefix: String = "بفاصل متساوٍ") -> [SuggestedDoseTime] {
        let interval = (24 * 60) / max(1, count)
        return (0..<max(1, count)).map { index in
            let minutes = (firstMinutes + index * interval) % (24 * 60)
            let hours = interval / 60
            return SuggestedDoseTime(minutes: minutes, reason: index == 0 ? "أول جرعة في اليوم" : "\(reasonPrefix): كل \(hours) ساعات")
        }
    }

    /// يبني بقية أوقات اليوم من وقت أول جرعة: تباعد متساوٍ للمضادات الحيوية، وربط بالوجبات لغيرها
    /// (مع إبقاء أول جرعة كما اختارها المستخدم).
    static func timesFromFirstDose(name: String, firstMinutes: Int, count: Int, instruction: IntakeInstruction, routine: DailyRoutine, profile: MedicalProfile?, existing: [ExistingMedication]) -> [SuggestedDoseTime] {
        if isAntibiotic(name) || count >= 4 {
            return evenlySpacedTimes(count: count, firstMinutes: firstMinutes)
        }
        let analysis = analyze(name: name, instruction: instruction, dosesPerDay: count, profile: profile, existing: existing)
        var times = analysis.suggestedTimes.sorted { $0.minutes < $1.minutes }
        guard !times.isEmpty else { return evenlySpacedTimes(count: count, firstMinutes: firstMinutes) }
        times[0] = SuggestedDoseTime(minutes: firstMinutes, reason: "أول جرعة كما اخترتها")
        // إن اقتربت جرعة تالية من الأولى أكثر من ساعتين تُزاح للحفاظ على فاصل معقول.
        for index in 1..<times.count where times[index].minutes - times[index - 1].minutes < 120 {
            times[index] = SuggestedDoseTime(minutes: min(23 * 60 + 30, times[index - 1].minutes + 120), reason: "أُزيحت لترك فاصل ساعتين على الأقل")
        }
        return times
    }

    /// يفحص أوقاتاً اختارها المستخدم: المضاد الحيوي بأوقات متقاربة يُرفض ويُقترح التباعد الصحيح.
    static func spacingIssue(name: String, minutes: [Int]) -> (message: String, suggested: [SuggestedDoseTime])? {
        guard isAntibiotic(name), minutes.count >= 2 else { return nil }
        let sorted = minutes.sorted()
        let ideal = (24 * 60) / sorted.count
        var gaps: [Int] = []
        for index in 1..<sorted.count { gaps.append(sorted[index] - sorted[index - 1]) }
        gaps.append(24 * 60 - sorted[sorted.count - 1] + sorted[0])
        guard gaps.contains(where: { abs($0 - ideal) > 90 }) else { return nil }
        let suggested = evenlySpacedTimes(count: sorted.count, firstMinutes: sorted[0], reasonPrefix: "تباعد متساوٍ للمضاد الحيوي")
        return ("أوقات المضاد الحيوي متقاربة؛ يجب أن تتباعد بالتساوي (كل \(ideal / 60) ساعات) حتى يبقى مستواه ثابتاً في الدم ولا تنشط البكتيريا.", suggested)
    }

    /// تنبيه ثابت للمضادات الحيوية.
    static let antibioticReminder = "يجب إكمال مدة المضاد الحيوي كاملة حتى لو اختفت الأعراض وشعرت بالتحسن."

    /// تحذير حي عند اختيار وقت مساءً أو ليلاً يدوياً لدواء يُفضَّل تناوله صباحاً (كمدرّات البول)،

    /// حتى لو لم يأتِ هذا الوقت من الاقتراح التلقائي بل كتبه المستخدم بنفسه.
    static func eveningRisk(for name: String, at minutes: Int, routine: DailyRoutine) -> String? {
        guard let entry = DrugCatalog.entry(for: name), entry.timing == .morning else { return nil }
        guard minutes >= routine.dinnerMinutes || minutes < routine.wakeMinutes else { return nil }
        return "هذا الدواء يُفضَّل تناوله صباحاً لا مساءً، لتقليل الاستيقاظ المتكرر ليلاً."
    }

    // MARK: التوقيت الحيوي وربط الوجبات

    /// يختار مراسي اليوم (وجبات أو نوم) بحسب عدد الجرعات والتوقيت المفضل، ثم يطبّق إزاحة طريقة التناول.
    private static func baseTimes(count: Int, timing: PreferredTiming, instruction: IntakeInstruction, routine: DailyRoutine) -> [SuggestedDoseTime] {
        struct Anchor { let minutes: Int; let mealName: String; let isBedtime: Bool }
        let breakfast = Anchor(minutes: routine.breakfastMinutes, mealName: "الإفطار", isBedtime: false)
        let lunch = Anchor(minutes: routine.lunchMinutes, mealName: "الغداء", isBedtime: false)
        let dinner = Anchor(minutes: routine.dinnerMinutes, mealName: "العشاء", isBedtime: false)
        let bedtime = Anchor(minutes: routine.bedtimeMinutes, mealName: "النوم", isBedtime: true)

        let anchors: [Anchor]
        switch count {
        case 1:
            switch (instruction, timing) {
            case (.beforeSleep, _), (_, .bedtime): anchors = [bedtime]
            case (_, .evening): anchors = [dinner]
            default: anchors = [breakfast]
            }
        case 2: anchors = instruction == .beforeSleep ? [breakfast, bedtime] : [breakfast, dinner]
        case 3: anchors = [breakfast, lunch, dinner]
        default: anchors = [breakfast, lunch, dinner, bedtime]
        }

        var result: [SuggestedDoseTime] = []
        for (index, anchor) in anchors.enumerated() {
            let isLast = index == anchors.count - 1
            let minutes: Int
            let reason: String
            if anchor.isBedtime {
                minutes = anchor.minutes - 30
                reason = "قبل النوم بنصف ساعة"
            } else {
                switch instruction {
                case .withFood:
                    minutes = anchor.minutes
                    reason = "مع \(anchor.mealName) لأن الدواء يُؤخذ مع الأكل"
                case .afterFood:
                    minutes = anchor.minutes + 20
                    reason = "بعد \(anchor.mealName) بعشرين دقيقة لحماية المعدة"

                case .beforeFood:
                    minutes = anchor.minutes - 30
                    reason = "قبل \(anchor.mealName) بنصف ساعة لأن الدواء يُؤخذ قبل الأكل"
                case .emptyStomach:
                    if index == 0 {
                        minutes = max(routine.wakeMinutes, anchor.minutes - 60)
                        reason = "على الريق عند الاستيقاظ، قبل الإفطار بساعة"
                    } else {
                        minutes = anchor.minutes - 60
                        reason = "قبل \(anchor.mealName) بساعة على معدة فارغة"
                    }
                case .beforeSleep where isLast:
                    minutes = routine.bedtimeMinutes - 30
                    reason = "قبل النوم بنصف ساعة"
                default:
                    switch timing {
                    case .morning where index == 0:
                        minutes = anchor.minutes
                        reason = "صباحاً مع الإفطار، وهو التوقيت الأنسب لهذا الدواء"
                    case .evening where isLast:
                        minutes = anchor.minutes
                        reason = "مساءً مع العشاء، وهو التوقيت الأنسب لهذا الدواء"
                    default:
                        minutes = anchor.minutes
                        reason = "مع \(anchor.mealName) ليسهل تذكّرها"
                    }
                }
            }
            result.append(SuggestedDoseTime(minutes: minutes, reason: reason))
        }
        return result
    }

    /// يزيح أي جرعة لدواء يُفضَّل تناوله صباحاً (كمدرّات البول) عن المساء والليل بغضّ النظر عن عدد الجرعات؛
    /// فمدرّ بول مرتين يومياً كان يصل اليوم على العشاء ١٩:٣٠ رغم أن توقيته المفضَّل صباحي بالكامل.
    private static func avoidEveningIfNeeded(_ times: [SuggestedDoseTime], timing: PreferredTiming, routine: DailyRoutine) -> [SuggestedDoseTime] {
        guard timing == .morning else { return times }
        return times.map { time in
            guard time.minutes >= routine.dinnerMinutes else { return time }
            return SuggestedDoseTime(
                minutes: routine.lunchMinutes,
                reason: "أُزيحت من المساء إلى الظهر لأن هذا الدواء يُفضَّل تناوله نهاراً، فيقلّ الاستيقاظ المتكرر ليلاً"
            )
        }
    }

    // MARK: الفواصل الزمنية

    /// للتعارضات التي حلّها الفصل الزمني: يُزاح الوقت المقترح بعيداً عن جرعات الدواء الآخر بالفاصل المطلوب.
    private static func applyGaps(
        to times: [SuggestedDoseTime],
        interactions: [DrugInteraction],
        existing: [ExistingMedication],
        routine: DailyRoutine
    ) -> [SuggestedDoseTime] {
        let gapped = interactions.filter { $0.severity < .critical && $0.gapHours != nil }
        guard !gapped.isEmpty else { return times }

        var adjusted = times
        for interaction in gapped {
            guard let other = existing.first(where: { $0.name == interaction.otherName }) else { continue }
            let gap = (interaction.gapHours ?? defaultGapHours) * 60
            for index in adjusted.indices {
                guard let clash = other.dailyMinutes.first(where: { abs($0 - adjusted[index].minutes) < gap }) else { continue }
                var shifted = clash + gap
                if shifted > routine.bedtimeMinutes { shifted = max(routine.wakeMinutes, clash - gap) }
                let hours = gap / 60
                let gapText = hours == 1 ? "ساعة" : (hours == 2 ? "ساعتين" : "\(hours) ساعات")
                adjusted[index] = SuggestedDoseTime(minutes: shifted, reason: "أُزيحت لترك فاصل \(gapText) عن \(other.name)")
            }
        }
        return adjusted.sorted { $0.minutes < $1.minutes }
    }

    // MARK: - بطاقة المزاج والأعراض اليومية

    /// توصية بإزاحة الجرعة القادمة لدواء معيّن اليوم فقط، استناداً إلى بطاقة المزاج والأعراض.
    struct RescheduleSuggestion: Identifiable, Equatable {
        let id = UUID()
        let medicationName: String
        let minutesShift: Int
        let reason: String
    }

    /// يقترح إزاحة الجرعة القادمة الوحيدة غير الحرجة اليوم عند أعراض معدة أو دوخة/إرهاق، ولا يقترح شيئاً غير ذلك
    /// (الألم الشديد والحالة النفسية القلقة تُعالَجان بتنبيه شريك الرعاية فقط، لا بتعديل جدول الدواء تلقائياً).
    static func rescheduleSuggestion(for checkIn: DailyCheckIn, upcoming: [ReminderItem], now: Date = .now) -> RescheduleSuggestion? {
        var minutesShift = 0
        var reason = ""
        let level = checkIn.painLevel ?? 0
        if checkIn.symptoms.contains(.stomach) || checkIn.bodyZone == .stomach {
            minutesShift = 30
            reason = "بسبب انزعاج في المعدة، تأجّلت جرعتك القادمة اليوم لتكون بعد الوجبة مباشرة لا على معدة فارغة."
        }
        if (checkIn.symptoms.contains(.dizziness) || checkIn.symptoms.contains(.drowsiness) || checkIn.mood == .tired), minutesShift < 60 {
            minutesShift = 60
            reason = "بسبب الدوخة أو الخمول، أُجّلت جرعتك القادمة اليوم ضمن نافذة الأمان حتى يستقر شعورك."
        }
        // ألم متوسط (٤–٦): تعديل توقيت الدواء المسبب للتهيج.
        if (4...6).contains(level), minutesShift < 45, checkIn.bodyZone != .none {
            minutesShift = max(minutesShift, 45)
            reason = "بسبب الألم المتوسط، أُجّلت الجرعة القادمة اليوم قليلاً وأُبلغ شريك الرعاية."
        }
        guard minutesShift > 0,
              let next = upcoming
                .filter({ $0.type == .medication && $0.status == .pending && !$0.isCritical && $0.time > now })
                .min(by: { $0.time < $1.time })
        else { return nil }
        return RescheduleSuggestion(medicationName: next.title, minutesShift: minutesShift, reason: reason)
    }

    /// قرار الألم الشديد (٧–١٠) في المعدة: الدواء المهيّج غير الحرج يُوقف لبقية اليوم ويُعاد الطبيب للقرار.
    /// يعيد أسماء الأدوية التي ستُتخطّى جرعاتها المتبقية اليوم.
    static func irritantsToPause(for checkIn: DailyCheckIn, medications: [MedicationInfo]) -> [String] {
        guard checkIn.isSeverePain, checkIn.bodyZone == .stomach || checkIn.symptoms.contains(.stomach) else { return [] }
        return medications.filter { !$0.isCritical && irritatesStomach($0.name) }.map(\.name)
    }

    /// هل يدل تسجيل اليوم على حاجة لتخفيف الإشعارات (قلق أو ضيق)؟
    static func prefersCalmNotifications(_ checkIn: DailyCheckIn) -> Bool {
        checkIn.mood == .anxious || checkIn.mood == .upset
    }

}
