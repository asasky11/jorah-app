import Foundation
import Observation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// وكيل الرعاية الذكي: وسيط خفي بين المريض وعائلته. يفهم كلام المريض العفوي ونبرته، يفصل الشكوى الطبية عن
/// الطلب العاطفي، يربطها بالأدوية التي أُخذت مؤخراً، يجيب على أسئلته المتكررة بصبر من جدول اليوم وخطط العائلة،
/// ويُعدّ ملخصاً مرتباً للعائلة ونشرة مسائية ونصوصاً للطبيب. يعمل بالكامل على الجهاز.
enum CareAgent {
    // MARK: - النتائج

    /// نبرة المريض كما تُستنتج من الكلمات وإيقاع الكلام وشدة الصوت.
    enum Tone: String, Codable, Equatable {
        case calm, anxious, pain, confused

        var title: String {
            switch self {
            case .calm: "هادئة"
            case .anxious: "قلقة قليلاً"
            case .pain: "متألمة"
            case .confused: "متشوّشة"
            }
        }
    }

    /// عرض طبي مستخرج من الكلام.
    struct SymptomFinding: Equatable, Identifiable {
        var id: String { title }
        let title: String
        let isUrgent: Bool
        /// الدواء الذي قد يفسّر العرض كأثر جانبي، مع وقت تناوله.
        var medicationHint: String?
    }

    /// سؤال أو طلب عاطفي فهمه الوكيل.
    enum Question: Equatable {
        case tookMedication
        case ate
        case nextAppointment
        case whenComing(person: String)
        case whereAmI
        case whatDay
        case callSomeone(person: String)
    }

    /// سمات صوتية بسيطة من التسجيل، تساعد على تقدير النبرة.
    nonisolated struct AudioFeatures: Equatable {
        var duration: TimeInterval = 0
        /// متوسط شدة الصوت بالديسيبل (قيم سالبة؛ الأعلى أعلى صوتاً).
        var averagePower: Float = -40
        var peakPower: Float = -20

        /// مكتوبة يدوياً: الاشتقاق التلقائي لتوافق Equatable لا يرث nonisolated من النوع
        /// عندما يكون العزل الافتراضي للمشروع MainActor، فيبقى معزولاً خطأً ويفشل عند استخدامه
        /// من سياق غير معزول (كمقارنة ObservationTracked في SpeechTranscriber).
        nonisolated static func == (lhs: AudioFeatures, rhs: AudioFeatures) -> Bool {
            lhs.duration == rhs.duration && lhs.averagePower == rhs.averagePower && lhs.peakPower == rhs.peakPower
        }
    }

    /// ما يحتاجه الوكيل من سياق اليوم ليجيب ويحلل.
    struct Context {
        var patientName: String
        var caregivers: [Caregiver]
        var lastTakenToday: ReminderItem?
        var nextDose: ReminderItem?
        var todayDoses: [ReminderItem]
        var nextAppointment: ReminderItem?
        var medications: [MedicationInfo]
        /// خطط العائلة لليوم («سأمرّ بعد العصر»)، الأحدث أولاً.
        var familyPlans: [CareFeedEvent]
        var homeLabel: String
        var now: Date = .now
    }

    /// نتيجة تحليل كلام المريض.
    struct Analysis: Equatable {
        let transcript: String
        let tone: Tone
        let symptoms: [SymptomFinding]
        let questions: [Question]
        let mentionedPeople: [String]
        /// جملة الوكيل للمريض (تُقرأ بصوت دافئ).
        let reply: String
        /// الملخص المرتب للعائلة.
        let familySummary: String
        let isUrgent: Bool
    }

    // MARK: - المعاجم

    private struct SymptomPattern {
        let title: String
        let keywords: [String]
        let isUrgent: Bool
    }

    private static let symptomPatterns: [SymptomPattern] = [
        SymptomPattern(title: "ضيق في التنفس", keywords: ["ضيق نفس", "ضيق تنفس", "ما اقدر اتنفس", "ما أقدر أتنفس", "اختناق", "نفسي ضايق"], isUrgent: true),
        SymptomPattern(title: "ألم في الصدر", keywords: ["صدري", "ألم بالصدر", "الم بالصدر", "قلبي يعورني", "قلبي يوجعني"], isUrgent: true),
        SymptomPattern(title: "سقوط", keywords: ["طحت", "سقطت", "وقعت", "انزلقت"], isUrgent: true),
        SymptomPattern(title: "دوخة", keywords: ["دوخة", "دايخ", "دوخان", "دايخه", "الدنيا تلف", "دوخه"], isUrgent: false),
        SymptomPattern(title: "صداع", keywords: ["صداع", "راسي يعورني", "راسي يوجعني", "رأسي"], isUrgent: false),
        SymptomPattern(title: "انزعاج في المعدة", keywords: ["معدتي", "بطني", "غثيان", "استفراغ", "مغص", "حرقان", "ترجيع"], isUrgent: false),
        SymptomPattern(title: "تعب عام", keywords: ["تعبان", "تعبانه", "مرهق", "خمول", "ما عندي طاقة", "تعب"], isUrgent: false),
        SymptomPattern(title: "خفقان", keywords: ["خفقان", "قلبي يدق", "دقات قلبي"], isUrgent: false),
        SymptomPattern(title: "ألم", keywords: ["يعورني", "يوجعني", "وجع", "ألم", "الم"], isUrgent: false),
        SymptomPattern(title: "أرق", keywords: ["ما نمت", "ما قدرت انام", "أرق", "ارق", "سهران"], isUrgent: false),
        SymptomPattern(title: "فقدان شهية", keywords: ["ما لي نفس", "ما ابي اكل", "ما أبي آكل", "ما لي خلق"], isUrgent: false)
    ]

    private static let anxietyKeywords = ["خايف", "خايفه", "قلقان", "قلقانه", "ضايق", "متضايق", "ضايقه", "وحيد", "لحالي", "خوف", "متوتر"]
    private static let confusionKeywords = ["ما ادري وين", "ما أدري وين", "ضايع", "تايه", "وين انا", "وين أنا", "نسيت", "ما اعرف", "ما أعرف", "ما ادري"]

    private static let tookMedicationKeywords = ["اخذت الدوا", "أخذت الدوا", "شربت الدوا", "اخذت الحبة", "أخذت الحبة", "اخذت دوا", "الدوا", "الدواء", "الحبوب", "حبة"]
    private static let ateKeywords = ["اكلت", "أكلت", "الغدا", "الغداء", "الفطور", "العشا", "العشاء", "جوعان"]
    private static let appointmentKeywords = ["موعد", "المستشفى", "الدكتور", "الطبيب", "العيادة", "متى نروح"]
    private static let whereKeywords = ["وين انا", "وين أنا", "هذا وين", "وين احنا", "وين إحنا", "البيت وين"]
    private static let dayKeywords = ["اي يوم", "أي يوم", "كم الساعة", "الساعة كم", "الحين الصبح", "الحين الليل", "وش اليوم", "ايش اليوم"]
    private static let comingKeywords = ["متى يجي", "متى تجي", "متى بيجي", "متى بتجي", "متى يوصل", "متى توصل", "وين راح", "وين راحت", "ما جا", "ما جاء", "متى يمر", "متى تمر"]
    private static let callKeywords = ["ابي اكلم", "أبي أكلم", "اتصل", "كلّم", "ابغى اكلم", "أبغى أكلم"]

    // MARK: - التحليل

    static func analyze(transcript rawTranscript: String, audio: AudioFeatures, context: Context) -> Analysis {
        let transcript = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = normalize(transcript)

        // الأعراض
        var symptoms: [SymptomFinding] = []
        for pattern in symptomPatterns where pattern.keywords.contains(where: { text.contains(normalize($0)) }) {
            // «ألم» العام لا يُضاف إن وُجد عرض أدق يحتوي ألماً (صدر، صداع).
            if pattern.title == "ألم", symptoms.contains(where: { ["ألم في الصدر", "صداع"].contains($0.title) }) { continue }
            var finding = SymptomFinding(title: pattern.title, isUrgent: pattern.isUrgent)
            finding.medicationHint = medicationHint(for: pattern.title, context: context)
            symptoms.append(finding)
        }

        // الأشخاص المذكورون
        let people = context.caregivers.filter { caregiver in
            let name = normalize(caregiver.name)
            let first = name.split(separator: " ").first.map(String.init) ?? name
            return !first.isEmpty && first.count >= 2 && text.contains(first)
        }

        // الأسئلة والطلبات
        var questions: [Question] = []
        let isQuestion = text.contains("؟") || text.contains("هل") || text.contains("متى") || text.contains("وين") || text.contains("كم")
        if comingKeywords.contains(where: { text.contains(normalize($0)) }) || (isQuestion && !people.isEmpty) {
            for person in people { questions.append(.whenComing(person: person.name)) }
            if people.isEmpty { questions.append(.whenComing(person: context.caregivers.first?.name ?? "عائلتك")) }
        }
        if callKeywords.contains(where: { text.contains(normalize($0)) }), let person = people.first {
            questions.append(.callSomeone(person: person.name))
        }
        if (isQuestion || text.contains("اخذت") || text.contains("أخذت") || text.contains("شربت")), tookMedicationKeywords.contains(where: { text.contains(normalize($0)) }) {
            questions.append(.tookMedication)
        }
        if isQuestion, ateKeywords.contains(where: { text.contains(normalize($0)) }) { questions.append(.ate) }
        if appointmentKeywords.contains(where: { text.contains(normalize($0)) }) { questions.append(.nextAppointment) }
        if whereKeywords.contains(where: { text.contains(normalize($0)) }) { questions.append(.whereAmI) }
        if dayKeywords.contains(where: { text.contains(normalize($0)) }) { questions.append(.whatDay) }

        // النبرة
        let hasAnxietyWords = anxietyKeywords.contains { text.contains(normalize($0)) }
        let hasConfusionWords = confusionKeywords.contains { text.contains(normalize($0)) } || questions.contains(.whereAmI)
        let wordCount = max(1, transcript.split(whereSeparator: { $0 == " " || $0 == "\n" }).count)
        let wordsPerSecond = audio.duration > 0.5 ? Double(wordCount) / audio.duration : 2
        // حساسية النبرة من سياسة المشرف: ١ هادئ (يحتاج صوتاً أعلى)، ٣ حساس.
        let sensitivity = AgentSupervisor.shared.policy.careAgentToneSensitivity
        let loudThreshold: Float = sensitivity >= 3 ? -24 : (sensitivity == 2 ? -18 : -12)
        let isLoud = audio.averagePower > loudThreshold || audio.peakPower > loudThreshold + 14

        let tone: Tone
        if symptoms.contains(where: { $0.isUrgent }) || symptoms.contains(where: { $0.title == "ألم" || $0.title == "ألم في الصدر" || $0.title == "صداع" }) && (isLoud || hasAnxietyWords) {
            tone = .pain
        } else if hasConfusionWords {
            tone = .confused
        } else if hasAnxietyWords || wordsPerSecond > 3.2 || isLoud {
            tone = .anxious
        } else {
            tone = .calm
        }

        let isUrgent = symptoms.contains(where: \.isUrgent) || (tone == .confused && questions.contains(.whereAmI))

        let reply = composeReply(questions: questions, symptoms: symptoms, tone: tone, context: context)
        let summary = composeFamilySummary(transcript: transcript, tone: tone, symptoms: symptoms, questions: questions, context: context)

        return Analysis(
            transcript: transcript,
            tone: tone,
            symptoms: symptoms,
            questions: questions,
            mentionedPeople: people.map(\.name),
            reply: reply,
            familySummary: summary,
            isUrgent: isUrgent
        )
    }

    // MARK: - الربط الدوائي

    /// آثار جانبية شائعة لكل فئة دوائية، لربط شكوى المريض بدواء أُخذ مؤخراً (تلميح لا تشخيص).
    private static func commonSideEffects(of drugClass: DrugClass) -> [String] {
        switch drugClass {
        case .betaBlocker, .aceInhibitor, .arb, .diuretic, .potassiumSparingDiuretic, .alphaBlocker, .nitrate,
             .dihydropyridineCCB, .nonDihydropyridineCCB, .otherAntihypertensive, .pde5Inhibitor:
            ["دوخة", "تعب عام", "صداع"]
        case .insulin, .sulfonylurea, .glp1Agonist:
            ["دوخة", "تعب عام", "خفقان", "انزعاج في المعدة"]
        case .biguanide, .dpp4Inhibitor, .sglt2Inhibitor, .otherAntidiabetic:
            ["انزعاج في المعدة", "دوخة"]
        case .nsaid, .corticosteroid, .antigout, .bisphosphonate, .iron, .potassium:
            ["انزعاج في المعدة"]
        case .firstGenAntihistamine, .benzodiazepine, .zDrug, .opioid, .gabapentinoid, .tricyclic, .anticholinergic,
             .antipsychotic, .anticonvulsant, .dopamineAgonist:
            ["دوخة", "تعب عام", "انزعاج في المعدة"]
        case .cholinesteraseInhibitor, .nmdaAntagonist, .levodopa:
            ["انزعاج في المعدة", "دوخة", "صداع"]
        case .ssri, .snri, .otherAntidepressant:
            ["انزعاج في المعدة", "أرق", "دوخة"]
        case .statin, .fibrate, .otherLipid:
            ["ألم", "تعب عام"]
        case .bronchodilator, .decongestant, .thyroid:
            ["خفقان", "أرق"]
        case .macrolide, .fluoroquinolone, .penicillin, .cephalosporin, .tetracycline, .otherAntibiotic, .antifungal, .antiviral:
            ["انزعاج في المعدة"]
        case .triptan, .antiemetic, .h2Blocker, .antacid, .laxative, .otherGastro, .protonPumpInhibitor:
            ["صداع", "انزعاج في المعدة"]
        default:
            []
        }
    }

    /// «الوالد تناول دواء الضغط قبل ساعة وقد تكون الدوخة أثراً جانبياً له».
    private static func medicationHint(for symptom: String, context: Context) -> String? {
        let recent = context.todayDoses
            .filter { $0.status == .taken && ($0.completedAt ?? $0.time) > context.now.addingTimeInterval(-6 * 3600) }
            .sorted { ($0.completedAt ?? $0.time) > ($1.completedAt ?? $1.time) }
        for dose in recent {
            guard let entry = DrugCatalog.entry(for: dose.title) else { continue }
            guard commonSideEffects(of: entry.drugClass).contains(symptom) else { continue }
            let minutes = Int(context.now.timeIntervalSince(dose.completedAt ?? dose.time) / 60)
            let ago = minutes < 60 ? "قبل \(minutes) دقيقة" : (minutes < 120 ? "قبل ساعة" : "قبل \(minutes / 60) ساعات")
            return "تناول \(dose.title) (\(entry.drugClass.title)) \(ago)، وقد يكون «\(symptom)» أثراً جانبياً معروفاً له."
        }
        return nil
    }

    // MARK: - الردود

    private static func composeReply(questions: [Question], symptoms: [SymptomFinding], tone: Tone, context: Context) -> String {
        var parts: [String] = []
        let arabic = Locale(identifier: "ar")
        let time: (Date) -> String = { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)) }
        let name = context.patientName.isEmpty ? "" : " يا \(context.patientName)"

        parts.append(tone == .calm && symptoms.isEmpty ? "أنت بخير\(name)." : "أنت بخير\(name)، أنا معك.")

        for question in questions {
            switch question {
            case .tookMedication:
                if let last = context.lastTakenToday {
                    parts.append("نعم، أخذت دواء \(last.period.title) الساعة \(time(last.completedAt ?? last.time)). لا تأخذ حبة أخرى الآن.")
                } else if let next = context.nextDose {
                    parts.append("لم يحن وقت الدواء بعد. دواؤك القادم \(next.period.adverb) الساعة \(time(next.time))، وسأذكّرك به.")
                } else {
                    parts.append("لا يوجد دواء الآن.")
                }
            case .ate:
                parts.append("إن كنت جائعاً فتناول وجبة خفيفة واشرب ماءً.")
            case .nextAppointment:
                if let appointment = context.nextAppointment {
                    let day = Calendar.current.isDateInToday(appointment.time) ? "اليوم" : (Calendar.current.isDateInTomorrow(appointment.time) ? "غداً" : appointment.time.formatted(Date.FormatStyle().weekday(.wide).locale(arabic)))
                    parts.append("موعدك \(day) \(appointment.period.adverb) الساعة \(time(appointment.time)): \(appointment.title). عائلتك على علم به.")
                } else {
                    parts.append("لا يوجد موعد قريب في المستشفى.")
                }
            case .whenComing(let person):
                if let plan = context.familyPlans.first(where: { normalize($0.authorName).contains(normalize(person).split(separator: " ").first.map(String.init) ?? "") }) ?? context.familyPlans.first {
                    parts.append("\(plan.authorName) قال: \(plan.text ?? "سيمرّ عليك اليوم").")
                } else {
                    parts.append("\(person) بخير، وسأخبره أنك تسأل عنه ليتصل بك قريباً.")
                }
            case .callSomeone(let person):
                parts.append("يمكنك الاتصال بـ\(person) بلمسة على صورته في الشاشة.")
            case .whereAmI:
                parts.append("أنت في \(context.homeLabel). كل شيء بخير.")
            case .whatDay:
                let period = DayPeriod(date: context.now)
                parts.append("الآن \(period.title) \(context.now.formatted(Date.FormatStyle().weekday(.wide).locale(arabic))) الساعة \(time(context.now)).")
            }
        }

        if let urgent = symptoms.first(where: \.isUrgent) {
            parts.append("ذكرت \(urgent.title). اجلس في مكانك الآن، وسأبلغ عائلتك فوراً ليتصلوا بك.")
        } else if let symptom = symptoms.first {
            switch symptom.title {
            case "دوخة": parts.append("بما أنك تشعر بدوخة، اجلس أو استلقِ قليلاً ولا تقف فجأة.")
            case "انزعاج في المعدة": parts.append("اشرب كوب ماء وتجنّب الاستلقاء مباشرة بعد الأكل.")
            case "تعب عام", "أرق": parts.append("خذ قسطاً من الراحة.")
            default: parts.append("سأخبر عائلتك بما تشعر به.")
            }
            if symptoms.count > 0 { parts.append("أبلغت عائلتك وسيطمئنون عليك.") }
        } else if questions.isEmpty {
            parts.append("سمعتك، وأبلغت عائلتك برسالتك.")
        }

        return parts.joined(separator: " ")
    }

    private static func composeFamilySummary(transcript: String, tone: Tone, symptoms: [SymptomFinding], questions: [Question], context: Context) -> String {
        var parts: [String] = ["نبرة صوته تبدو \(tone.title)."]
        if !symptoms.isEmpty {
            parts.append("يشتكي من (\(symptoms.map(\.title).joined(separator: "، "))).")
        }
        let asksAbout = questions.compactMap { question -> String? in
            if case .whenComing(let person) = question { return person }
            return nil
        }
        if !asksAbout.isEmpty { parts.append("يسأل عن موعد حضور \(asksAbout.joined(separator: " و")).") }
        if questions.contains(.tookMedication) { parts.append("سأل هل أخذ دواءه (أجبته من الجدول).") }
        if questions.contains(.nextAppointment) { parts.append("سأل عن موعد المستشفى.") }
        if questions.contains(.whereAmI) { parts.append("بدا متشوّشاً عن مكانه.") }
        if let hint = symptoms.compactMap(\.medicationHint).first { parts.append("ملاحظة طبية: \(hint)") }
        if symptoms.isEmpty && questions.isEmpty { parts.append("قال: «\(transcript.prefix(120))»") }
        return parts.joined(separator: " ")
    }

    /// تحسين الملخص بنموذج Apple Intelligence على الجهاز إن توفر؛ وإلا يبقى الملخص القاعدي.
    static func refineSummary(_ analysis: Analysis) async -> String {
        #if canImport(FoundationModels)
        guard #available(iOS 26, macOS 26, visionOS 26, *), SystemLanguageModel.default.isAvailable else { return analysis.familySummary }
        let session = LanguageModelSession(instructions: """
        أنت وكيل رعاية في تطبيق «جرعة». تصلك كلمات قالها مريض كبير في السن بعفوية، وتحليل أولي لها.
        اكتب للعائلة ملخصاً عربياً واحداً من جملتين إلى ثلاث، دافئاً ومرتباً، يذكر: النبرة، الشكوى الطبية إن وُجدت،
        الطلب العاطفي إن وُجد، والملاحظة الدوائية إن وُجدت. لا تضف معلومات طبية جديدة ولا تشخّص.
        """)
        do {
            let prompt = "كلام المريض: «\(analysis.transcript)»\nالتحليل الأولي: \(analysis.familySummary)"
            let response = try await session.respond(to: prompt)
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty || text.count > 400 ? analysis.familySummary : text
        } catch {
            return analysis.familySummary
        }
        #else
        return analysis.familySummary
        #endif
    }

    // MARK: - النشرة المسائية

    /// «ملخص يوم الوالد 🌿: أخذ جميع جرعاته ✅ | قضى يومه داخل النطاق الآمن 🏠 | نومه ٧ ساعات 😴».
    static func eveningDigest(patientName: String, status: PatientDailyStatus, wasOutsideToday: Bool, helpRequestsToday: Int, sleepHours: Double?, notesToday: Int) -> String {
        var parts: [String] = []
        if status.totalDoses == 0 {
            parts.append("لا جرعات مجدولة اليوم")
        } else if status.takenDoses == status.totalDoses {
            parts.append("أخذ جميع جرعاته (\(status.totalDoses)) ✅")
        } else {
            parts.append("أخذ \(status.takenDoses) من \(status.totalDoses) جرعات" + (status.overdue.isEmpty ? "" : "، و\(status.overdue.count) لم تُؤكَّد ⚠️"))
        }
        parts.append(wasOutsideToday ? "خرج من النطاق الآمن اليوم 🚶" : "قضى يومه داخل النطاق الآمن 🏠")
        if let sleepHours {
            let quality = sleepHours >= 7 ? "ممتازة" : (sleepHours >= 6 ? "جيدة" : "قليلة")
            parts.append("نومه الليلة الماضية \(quality) (\(sleepHours.formatted(.number.precision(.fractionLength(1)))) ساعة) 😴")
        }
        if helpRequestsToday > 0 { parts.append("طلب التحدث مع العائلة \(helpRequestsToday) مرة 🤝") }
        if notesToday > 0 { parts.append("\(notesToday) ملاحظة سلوكية سُجّلت اليوم 📝") }
        return parts.joined(separator: " | ")
    }

    // MARK: - أدوات

    /// تطبيع بسيط للعربية العامية: إزالة التشكيل وتوحيد الألف والهاء والياء.
    static func normalize(_ text: String) -> String {
        var result = text.lowercased()
        let diacritics = CharacterSet(charactersIn: "\u{064B}\u{064C}\u{064D}\u{064E}\u{064F}\u{0650}\u{0651}\u{0652}\u{0670}")
        result = String(result.unicodeScalars.filter { !diacritics.contains($0) })
        for (from, to) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ة", "ه"), ("ى", "ي"), ("ؤ", "و"), ("ئ", "ي")] {
            result = result.replacingOccurrences(of: from, with: to)
        }
        return result
    }
}

// MARK: - رصد تكرار السؤال

/// يعدّ كم مرة سأل المريض عن الشخص نفسه خلال الساعة الأخيرة؛ عند ٥ مرات يُنبَّه ذلك القريب بلطف مرة واحدة في الساعة.
@Observable
final class RepeatQuestionTracker {
    struct Entry: Codable, Equatable { let person: String; let date: Date }

    private(set) var entries: [Entry] = [] {

        didSet { persist() }
    }
    private var alertedAt: [String: Date] = [:]
    private let defaults: UserDefaults
    private let key = "jorah.agent.repeatQuestions"

    static let threshold = 5
    static let window: TimeInterval = 3600

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode([Entry].self, from: data) {
            entries = saved
        }
    }

    /// يسجّل سؤالاً عن شخص ويعيد اسمه إن تجاوز العدد الحد ولم يُنبَّه عنه خلال الساعة.
    @discardableResult
    func record(person: String, now: Date = .now) -> String? {
        let cutoff = now.addingTimeInterval(-Self.window)
        entries = entries.filter { $0.date > cutoff } + [Entry(person: person, date: now)]
        let count = entries.filter { $0.person == person }.count
        guard count >= AgentSupervisor.shared.policy.repeatQuestionThreshold else { return nil }

        if let last = alertedAt[person], now.timeIntervalSince(last) < Self.window { return nil }
        alertedAt[person] = now
        return person
    }

    func count(for person: String, now: Date = .now) -> Int {
        entries.filter { $0.person == person && $0.date > now.addingTimeInterval(-Self.window) }.count
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: key) }
    }
}
