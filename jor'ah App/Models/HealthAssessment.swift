import Foundation
import Observation

// MARK: - بنية الاختبار

/// خيار إجابة بنقاطه كما في اختبارات وزارة الصحة («ذكر (1 نقطة)»).
struct AssessmentOption: Identifiable, Equatable {
    var id: String { title }
    let title: String
    let points: Int
}

/// فئة مؤشر كتلة الجسم ونقاطها، للأسئلة المحسوبة من الطول والوزن.
struct BodyMassBand: Equatable {
    /// أقل مؤشر كتلة يدخل في هذه الفئة.
    let minimumBMI: Double
    let title: String
    let points: Int
}

enum AssessmentQuestionKind: Equatable {
    /// اختيار واحد من خيارات محددة.
    case singleChoice([AssessmentOption])
    /// يُدخل المستخدم الطول والوزن فيُحسب مؤشر كتلة الجسم وتُمنح النقاط حسب فئته.
    case bodyMass([BodyMassBand])
}

/// شرط ظهور سؤال تابع: يُعرض فقط إن اختير خيار معيّن في سؤال سابق.
struct AssessmentDependency: Equatable {
    let questionID: String
    let optionTitle: String
}

struct AssessmentQuestion: Identifiable, Equatable {
    let id: String
    let text: String
    /// توضيح قصير تحت السؤال.
    var detail: String? = nil
    let kind: AssessmentQuestionKind
    var dependsOn: AssessmentDependency? = nil

    var maxPoints: Int {
        switch kind {
        case .singleChoice(let options): options.map(\.points).max() ?? 0
        case .bodyMass(let bands): bands.map(\.points).max() ?? 0
        }
    }

    /// هل يُعرض هذا السؤال بالنظر إلى الإجابات الحالية؟
    func applies(given answers: [String: AssessmentAnswer]) -> Bool {
        guard let dependsOn else { return true }
        if case .choice(let title, _) = answers[dependsOn.questionID] { return title == dependsOn.optionTitle }
        return false
    }
}

/// نطاق نتيجة وتفسيره والنصائح المرافقة.
struct AssessmentBand: Equatable {
    enum Level: String, Codable, Equatable { case low, elevated, high }

    let range: ClosedRange<Int>
    let level: Level
    let title: String
    let message: String
    let advice: [String]
}

/// اختبار معرفي كامل: أسئلة بنقاط، ونطاقات نتيجة، ومصدر رسمي.
struct HealthAssessment: Identifiable, Equatable {
    let id: String
    let title: String
    let summary: String
    let purpose: String
    let symbolName: String
    let sourceName: String
    let sourceURL: URL?
    let questions: [AssessmentQuestion]
    let bands: [AssessmentBand]
    let disclaimer: String
    /// مدة الإجابة التقريبية بالدقائق للعرض في القائمة.
    let estimatedMinutes: Int

    var maxScore: Int { questions.reduce(0) { $0 + $1.maxPoints } }

    func band(for score: Int) -> AssessmentBand? {
        bands.first { $0.range.contains(score) } ?? bands.last
    }

    /// الأسئلة المعروضة فعلاً وفق الإجابات الحالية (الأسئلة التابعة تُخفى عند عدم انطباقها).
    func visibleQuestions(given answers: [String: AssessmentAnswer]) -> [AssessmentQuestion] {
        questions.filter { $0.applies(given: answers) }
    }

    /// يبني النتيجة النهائية من الإجابات، مع تفصيل نقاط كل سؤال.
    func result(from answers: [String: AssessmentAnswer], date: Date = .now) -> AssessmentResult {
        var rows: [AssessmentResult.Row] = []
        for question in questions {
            guard question.applies(given: answers) else { continue }
            let answer = answers[question.id] ?? .notApplicable
            rows.append(.init(questionID: question.id, question: question.text, answer: answer.displayText, points: answer.points, maxPoints: question.maxPoints))
        }
        let score = rows.reduce(0) { $0 + $1.points }
        let band = band(for: score)
        return AssessmentResult(
            id: UUID(), assessmentID: id, date: date, score: score,
            maxScore: rows.reduce(0) { $0 + $1.maxPoints },
            level: band?.level ?? .low, bandTitle: band?.title ?? "", rows: rows
        )
    }
}

// MARK: - الإجابات والنتائج

enum AssessmentAnswer: Equatable, Codable {
    case choice(optionTitle: String, points: Int)
    case bodyMass(heightCM: Double, weightKG: Double, bmi: Double, bandTitle: String, points: Int)
    case notApplicable

    var points: Int {
        switch self {
        case .choice(_, let points), .bodyMass(_, _, _, _, let points): points
        case .notApplicable: 0
        }
    }

    var displayText: String {
        switch self {
        case .choice(let title, _): title
        case .bodyMass(_, _, let bmi, let bandTitle, _): "\(bandTitle) (مؤشر الكتلة \(bmi.formatted(.number.precision(.fractionLength(1)))))"
        case .notApplicable: "لا ينطبق"
        }
    }
}

/// نتيجة محفوظة لاختبار واحد مع تفصيل نقاط كل سؤال.
struct AssessmentResult: Identifiable, Codable, Equatable {
    struct Row: Codable, Equatable, Identifiable {
        var id: String { questionID }
        let questionID: String
        let question: String
        let answer: String
        let points: Int
        let maxPoints: Int
    }

    let id: UUID
    let assessmentID: String
    let date: Date
    let score: Int
    let maxScore: Int
    let level: AssessmentBand.Level
    let bandTitle: String
    let rows: [Row]
}

/// يحفظ نتائج الاختبارات محلياً ليتابع المستخدم تغيّرها مع الوقت.
@Observable
final class AssessmentStore {
    private(set) var results: [AssessmentResult] = [] {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let key = "jorah.assessmentResults"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode([AssessmentResult].self, from: data) {
            results = saved
        }
    }

    func save(_ result: AssessmentResult) {
        results.insert(result, at: 0)
        if results.count > 100 { results.removeLast(results.count - 100) }
    }

    func latest(for assessmentID: String) -> AssessmentResult? {
        results.first { $0.assessmentID == assessmentID }
    }

    func results(for assessmentID: String) -> [AssessmentResult] {
        results.filter { $0.assessmentID == assessmentID }
    }

    func delete(_ result: AssessmentResult) {
        results.removeAll { $0.id == result.id }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(results) {
            defaults.set(data, forKey: key)
        }
    }
}

// MARK: - مؤشر كتلة الجسم

enum BodyMassIndex {
    /// مؤشر كتلة الجسم من الطول بالسنتيمتر والوزن بالكيلوغرام.
    static func value(heightCM: Double, weightKG: Double) -> Double? {
        guard heightCM > 50, heightCM < 260, weightKG > 15, weightKG < 400 else { return nil }
        let meters = heightCM / 100
        return weightKG / (meters * meters)
    }

    /// الفئة المطابقة لمؤشر الكتلة من بين فئات السؤال (الأعلى عتبةً أولاً).
    static func band(for bmi: Double, in bands: [BodyMassBand]) -> BodyMassBand? {
        bands.sorted { $0.minimumBMI > $1.minimumBMI }.first { bmi >= $0.minimumBMI }
    }

    /// يحوّل نصاً قد يحوي أرقاماً عربية أو فاصلة عشرية عربية إلى رقم.
    static func parse(_ text: String) -> Double? {
        var normalized = ""
        for scalar in text.unicodeScalars {
            if let digit = Character(scalar).wholeNumberValue {
                normalized.append(String(digit))
            } else if scalar == "." || scalar == "٫" || scalar == "," {
                normalized.append(".")
            }
        }
        return Double(normalized)
    }
}

// MARK: - كتالوج الاختبارات

/// الاختبارات المعرفية المتاحة في التطبيق. إضافة اختبار جديد تعني إضافة بياناته هنا فقط.
enum AssessmentCatalog {
    static let all: [HealthAssessment] = [prediabetesRisk]

    static func assessment(id: String) -> HealthAssessment? {
        all.first { $0.id == id }
    }

    /// اختبار خطر الإصابة بمرحلة ما قبل السكري كما تنشره وزارة الصحة السعودية
    /// (أسئلة ونقاط مطابقة لصفحة أدوات الصحة، والسؤال السابع يُحسب من مؤشر كتلة الجسم).
    static let prediabetesRisk = HealthAssessment(
        id: "prediabetes-risk",
        title: "اختبار خطر الإصابة بمرحلة ما قبل السكري",
        summary: "٧ أسئلة قصيرة تقدّر احتمال إصابتك بمرحلة ما قبل السكري.",
        purpose: "هو اختبار يساعدك في معرفة ما إذا كنت مُصابًا أو مُعرَّضًا لخطر الإصابة بمرحلة ما قبل السكري، للتمكن من الوقاية المبكرة، والقدرة على التحكم، وتجنب المضاعفات.",
        symbolName: "drop.fill",
        sourceName: "وزارة الصحة السعودية – أدوات الصحة",
        sourceURL: URL(string: "https://www.moh.gov.sa/healthawareness/medicaltools/pages/prediabetes-risk-test.aspx"),
        questions: [
            AssessmentQuestion(id: "age", text: "كم عمرك؟", kind: .singleChoice([
                .init(title: "أصغر من ٤٠ سنة", points: 0),
                .init(title: "٤٠ – ٤٩ سنة", points: 1),
                .init(title: "٥٠ – ٥٩ سنة", points: 2),
                .init(title: "٦٠ سنة أو أكثر", points: 3)
            ])),
            AssessmentQuestion(id: "sex", text: "هل أنت ذكر أم أنثى؟", kind: .singleChoice([
                .init(title: "ذكر", points: 1),
                .init(title: "أنثى", points: 0)
            ])),
            AssessmentQuestion(
                id: "gestational",
                text: "هل تم تشخيصك بسكري الحمل من قبل؟",
                detail: "يُسأل للإناث فقط.",
                kind: .singleChoice([
                    .init(title: "نعم", points: 1),
                    .init(title: "لا", points: 0)
                ]),
                dependsOn: AssessmentDependency(questionID: "sex", optionTitle: "أنثى")
            ),
            AssessmentQuestion(id: "family", text: "هل لديك أب أو أم أو أخ أو أخت مصاب بالسكري؟", kind: .singleChoice([
                .init(title: "نعم", points: 1),
                .init(title: "لا", points: 0)
            ])),
            AssessmentQuestion(id: "highSugar", text: "هل تم تشخيصك بارتفاع مستوى السكر في الدم من قبل؟", kind: .singleChoice([
                .init(title: "نعم", points: 1),
                .init(title: "لا", points: 0)
            ])),
            AssessmentQuestion(id: "exercise", text: "هل تمارس الرياضة؟", kind: .singleChoice([
                .init(title: "نعم", points: 0),
                .init(title: "لا", points: 1)
            ])),
            AssessmentQuestion(
                id: "bodyMass",
                text: "ما هو تصنيف وزن جسمك؟",
                detail: "أدخل طولك ووزنك ليُحسب تصنيف الوزن تلقائياً وفق مؤشر كتلة الجسم.",
                kind: .bodyMass([
                    .init(minimumBMI: 0, title: "وزن طبيعي أو أقل", points: 0),
                    .init(minimumBMI: 25, title: "زيادة في الوزن", points: 1),
                    .init(minimumBMI: 30, title: "سمنة", points: 2),
                    .init(minimumBMI: 40, title: "سمنة مفرطة", points: 3)
                ])
            )
        ],
        bands: [
            AssessmentBand(
                range: 0...4,
                level: .low,
                title: "خطر منخفض",
                message: "نتيجتك تشير إلى عدم إصابتك بمرحلة ما قبل السكري. استمر بالالتزام بنظام حياة صحي والحفاظ على صحتك.",
                advice: [
                    "حافظ على نشاط بدني ١٥٠ دقيقة أسبوعياً على الأقل.",
                    "قلّل السكريات والمشروبات المحلّاة.",
                    "أعد الاختبار سنوياً أو عند تغيّر وزنك."
                ]
            ),
            AssessmentBand(
                range: 5...11,
                level: .high,
                title: "خطر مرتفع",
                message: "أنت أكثر عرضة للإصابة بمرحلة ما قبل السكري وبالتالي الإصابة بالسكري من النوع الثاني. تذكّر أن النتيجة غير دقيقة ولا بد من زيارة الطبيب لعمل الفحوصات التشخيصية اللازمة.",
                advice: [
                    "احجز موعداً مع طبيب الأسرة لفحص السكر الصائم أو التراكمي (HbA1c).",
                    "خسارة ٥ إلى ٧٪ من الوزن تقلل خطر السكري بوضوح.",
                    "امشِ ٣٠ دقيقة يومياً ٥ أيام في الأسبوع.",
                    "شارك النتيجة مع مقدم الرعاية ليتابع معك."
                ]
            )
        ],
        disclaimer: "هذا الاختبار للتوعية والتقدير المبدئي فقط ولا يغني عن التشخيص الطبي. الأسئلة والنقاط منقولة من أداة وزارة الصحة.",
        estimatedMinutes: 2
    )
}
