import Foundation
import Observation

/// ملف الأعراض الجانبية لمادة فعالة، مستخرج من نشرة الدواء الرسمية لإدارة الغذاء والدواء الأمريكية (openFDA / DailyMed).
/// لا تأليف: كل عرض مذكور وُجد نصه فعلاً في النشرة، ويُحفظ رابط النشرة مع الملف ليراجعه المستخدم أو الطبيب.
nonisolated struct DrugSideEffectProfile: Codable, Equatable {
    var ingredient: String
    /// هل وُجدت نشرة رسمية لهذه المادة؟ (يُحفظ الغياب أيضاً حتى لا يُعاد الطلب كل مرة).
    var found: Bool
    /// الأعراض الشائعة بمفاتيح `SideEffectLexicon`، الأسبق ذكراً في النشرة أولاً.
    var common: [String]
    /// علامات تستدعي مراجعة الطبيب أو الطوارئ فوراً.
    var serious: [String]
    var sourceURL: URL?
    var labelDate: String?
    var fetchedAt: Date

    var commonEffects: [SideEffectLexicon.Effect] { common.compactMap { SideEffectLexicon.effect(for: $0) } }
    var seriousEffects: [SideEffectLexicon.Warning] { serious.compactMap { SideEffectLexicon.warning(for: $0) } }

    /// هل تذكر النشرة عرضاً يفسّر هذا الشعور؟
    func lists(_ feeling: CheckInFeeling) -> Bool {
        commonEffects.contains { $0.feeling == feeling }
    }

    /// الأعراض الشائعة التي تفسّر شعوراً معيناً، لعرضها في الرسالة.
    func effects(explaining feeling: CheckInFeeling) -> [SideEffectLexicon.Effect] {
        commonEffects.filter { $0.feeling == feeling }
    }
}

/// معجم الأعراض: كلمات النشرة الإنجليزية ← اسم عربي مفهوم ← الشعور المقابل في متابعة ما بعد الجرعة.
nonisolated enum SideEffectLexicon {
    struct Effect: Equatable {
        let key: String
        let titleAr: String
        /// الشعور الذي يفسّره هذا العرض في أزرار المتابعة؛ `nil` لأعراض لا زر لها (صداع، سعال…).
        let feeling: CheckInFeeling?
        let keywords: [String]
    }

    struct Warning: Equatable {
        let key: String
        let titleAr: String
        let keywords: [String]
    }

    static let effects: [Effect] = [
        Effect(key: "dizziness", titleAr: "دوخة", feeling: .dizzy, keywords: ["dizz", "vertigo", "lightheaded"]),
        Effect(key: "hypotension", titleAr: "هبوط الضغط", feeling: .dizzy, keywords: ["hypotension", "low blood pressure"]),
        Effect(key: "hypoglycemia", titleAr: "هبوط السكر", feeling: .dizzy, keywords: ["hypoglyc"]),
        Effect(key: "drowsiness", titleAr: "نعاس", feeling: .tired, keywords: ["somnolence", "drowsi", "sedation"]),
        Effect(key: "fatigue", titleAr: "إرهاق وتعب", feeling: .tired, keywords: ["fatigue", "asthenia", "lethargy", "tiredness"]),
        Effect(key: "nausea", titleAr: "غثيان أو قيء", feeling: .stomach, keywords: ["nausea", "vomit"]),
        Effect(key: "abdominalPain", titleAr: "ألم أو انزعاج في البطن", feeling: .stomach, keywords: ["abdominal pain", "dyspepsia", "stomach", "indigestion", "heartburn", "epigastric"]),
        Effect(key: "diarrhea", titleAr: "إسهال", feeling: .stomach, keywords: ["diarrhea", "diarrhoea"]),
        Effect(key: "constipation", titleAr: "إمساك", feeling: .stomach, keywords: ["constipation"]),
        Effect(key: "headache", titleAr: "صداع", feeling: nil, keywords: ["headache"]),
        Effect(key: "edema", titleAr: "تورّم في القدمين", feeling: nil, keywords: ["edema", "oedema"]),
        Effect(key: "cough", titleAr: "سعال جاف", feeling: nil, keywords: ["cough"]),
        Effect(key: "rash", titleAr: "طفح أو حكة جلدية", feeling: nil, keywords: ["rash", "pruritus", "itching", "urticaria"]),
        Effect(key: "dryMouth", titleAr: "جفاف الفم", feeling: nil, keywords: ["dry mouth", "xerostomia"]),
        Effect(key: "palpitations", titleAr: "خفقان", feeling: nil, keywords: ["palpitation", "tachycardia"]),
        Effect(key: "insomnia", titleAr: "أرق", feeling: nil, keywords: ["insomnia"]),
        Effect(key: "musclePain", titleAr: "ألم أو تشنج عضلي", feeling: nil, keywords: ["myalgia", "muscle pain", "muscle cramp"]),
        Effect(key: "flushing", titleAr: "احمرار الوجه", feeling: nil, keywords: ["flushing"]),
        Effect(key: "blurredVision", titleAr: "تشوش الرؤية", feeling: nil, keywords: ["blurred vision", "blurring of vision"]),
        Effect(key: "weightGain", titleAr: "زيادة الوزن", feeling: nil, keywords: ["weight gain"])
    ]

    /// بالترتيب من الأخطر؛ يُعرض أول أربعة منها وُجدت في النشرة.
    static let warnings: [Warning] = [
        Warning(key: "angioedema", titleAr: "تورّم الوجه أو اللسان أو الحلق، أو صعوبة التنفس", keywords: ["angioedema", "anaphyla"]),
        Warning(key: "chestPain", titleAr: "ألم في الصدر", keywords: ["chest pain", "myocardial infarction"]),
        Warning(key: "syncope", titleAr: "إغماء", keywords: ["syncope"]),
        Warning(key: "bleeding", titleAr: "نزيف غير معتاد أو براز أسود", keywords: ["serious bleeding", "hemorrhage", "gastrointestinal bleeding"]),
        Warning(key: "liver", titleAr: "اصفرار الجلد أو العينين", keywords: ["jaundice", "hepatotoxicity", "liver injury", "liver damage", "hepatic failure"]),
        Warning(key: "severeSkin", titleAr: "طفح جلدي شديد مع تقشّر أو تقرّحات", keywords: ["stevens-johnson", "toxic epidermal"]),
        Warning(key: "seizure", titleAr: "تشنجات", keywords: ["seizure"]),
        Warning(key: "suicidal", titleAr: "أفكار بإيذاء النفس", keywords: ["suicid"]),
        Warning(key: "rhabdo", titleAr: "ألم عضلي شديد مع بول داكن", keywords: ["rhabdomyolysis"])
    ]

    static func effect(for key: String) -> Effect? { effects.first { $0.key == key } }
    static func warning(for key: String) -> Warning? { warnings.first { $0.key == key } }

    /// يستخرج الأعراض الشائعة والتحذيرات الشديدة من نص النشرة. نشرات الوصفات تبدأ مقطع الأعراض بأشيعها، فنأخذ
    /// الأسبق ذكراً في أول ٢٥٠٠ حرف؛ وإن لم يظهر فيه إلا القليل (نشرات تسبقها مقدمات) نوسّع البحث ونرتّب بعدد التكرار.
    static func extract(adverse: String, warningsText: String) -> (common: [String], serious: [String]) {
        let adverseLower = adverse.lowercased()
        let head = String(adverseLower.prefix(2500))
        var positions: [(key: String, offset: Int)] = []
        for effect in effects {
            let offsets = effect.keywords.compactMap { head.range(of: $0)?.lowerBound.utf16Offset(in: head) }
            if let first = offsets.min() { positions.append((effect.key, first)) }
        }
        var common = positions.sorted { $0.offset < $1.offset }.prefix(6).map(\.key)
        if common.count < 2 {
            let body = String(adverseLower.prefix(12_000))
            let counts = effects.map { effect in (key: effect.key, count: effect.keywords.reduce(0) { $0 + body.components(separatedBy: $1).count - 1 }) }
            common = Array(counts.filter { $0.count > 0 }.sorted { $0.count > $1.count }.prefix(6).map(\.key))
        }

        let corpus = (warningsText + " " + adverse).lowercased()
        let serious = warnings.filter { warning in warning.keywords.contains { corpus.contains($0) } }.prefix(4).map(\.key)
        return (Array(common), Array(serious))
    }
}

/// يجلب ملف الأعراض الجانبية من openFDA لكل مادة فعالة بين أدوية المستخدم المجدولة ويخزّنه محلياً
/// (يتجدد بعد ٣٠ يوماً، ويُعاد البحث عن المفقود بعد سبعة أيام)، ويتيحه للمقيّم الدوائي ولبطاقات التفاصيل والإشعارات.
@Observable
final class DrugSideEffectStore {
    static let shared = DrugSideEffectStore()

    private(set) var profiles: [String: DrugSideEffectProfile] = [:]
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var inFlight: Set<String> = []
    private static let cacheKey = "jorah.sideEffects.cache.v1"
    private static let freshDays = 30
    private static let missingRetryDays = 7

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.cacheKey),
           let saved = try? JSONDecoder().decode([String: DrugSideEffectProfile].self, from: data) {
            profiles = saved
        }
    }

    // MARK: - الوصول

    /// المادة اللاتينية التي يُبحث بها في النشرة: من الكتالوج، وإلا الاسم نفسه إن كان لاتينياً.
    static func queryIngredient(forMedication name: String) -> String? {
        if let latin = DrugCatalog.entry(for: name)?.latinIngredient, !latin.isEmpty {
            // مركبات «amoxicillin/clavulanate» تُبحث بأول مكوّن.
            let first = latin.split(whereSeparator: { "/+،,".contains($0) }).first.map(String.init) ?? latin
            return usName(first.trimmingCharacters(in: .whitespaces))
        }
        let brand = DrugCatalog.brandName(from: name)
        let isLatin = brand.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
        return isLatin ? usName(brand) : nil
    }

    /// قاعدة FDA تفهرس بالاسم العام الأمريكي؛ نحوّل الأسماء البريطانية/الدولية الشائعة إليه.
    private static let usNames: [String: String] = [
        "paracetamol": "acetaminophen", "salbutamol": "albuterol", "adrenaline": "epinephrine", "noradrenaline": "norepinephrine",
        "glibenclamide": "glyburide", "amoxycillin": "amoxicillin", "lignocaine": "lidocaine", "pethidine": "meperidine",
        "rifampicin": "rifampin", "glyceryl trinitrate": "nitroglycerin", "frusemide": "furosemide", "benzhexol": "trihexyphenidyl"
    ]

    private static func usName(_ name: String) -> String { usNames[name.lowercased()] ?? name }

    private static func key(_ ingredient: String) -> String { ingredient.lowercased() }

    /// الملف المخزَّن لدواء مجدول، إن وُجدت له نشرة رسمية.
    func profile(forMedication name: String) -> DrugSideEffectProfile? {
        guard let ingredient = Self.queryIngredient(forMedication: name),
              let profile = profiles[Self.key(ingredient)], profile.found else { return nil }
        return profile
    }

    /// جملة تشرح للمريض أن الشعور المسجَّل مذكور في النشرة الرسمية، أو `nil` إن لم يُذكر.
    func explanation(for feeling: CheckInFeeling, medication name: String) -> String? {
        guard let profile = profile(forMedication: name) else { return nil }
        let titles = profile.effects(explaining: feeling).map(\.titleAr)
        guard !titles.isEmpty else { return nil }
        return "نشرة \(profile.ingredient) الرسمية (FDA) تذكر من آثاره الشائعة: \(titles.joined(separator: "، "))."
    }

    // MARK: - الجلب

    /// يحدّث ملفات أدوية المستخدم المجدولة التي لا ملف حديث لها؛ يُستدعى عند عودة التطبيق للمقدمة وعند فتح التفاصيل.
    func refresh(medications names: [String]) async {
        var seen: Set<String> = []
        for name in names {
            guard let ingredient = Self.queryIngredient(forMedication: name), seen.insert(Self.key(ingredient)).inserted else { continue }
            await refresh(ingredient: ingredient)
        }
    }

    func refresh(ingredient: String) async {
        let key = Self.key(ingredient)
        guard !inFlight.contains(key), isStale(profiles[key]) else { return }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        do {
            let profile = try await Self.fetch(ingredient: ingredient)
            profiles[key] = profile
            persist()
        } catch is CancellationError {
            return
        } catch {
            // لا اتصال: نُبقي ما لدينا ونعيد المحاولة في المرة القادمة دون تخزين غياب مزيّف.
        }
    }

    private func isStale(_ profile: DrugSideEffectProfile?) -> Bool {
        guard let profile else { return true }
        let days = profile.found ? Self.freshDays : Self.missingRetryDays
        return Date.now.timeIntervalSince(profile.fetchedAt) > Double(days) * 86_400
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(profiles) { defaults.set(data, forKey: Self.cacheKey) }
    }

    // MARK: - openFDA

    private nonisolated struct LabelResponse: Decodable {
        struct Label: Decodable {
            let adverseReactions: [String]?
            let warnings: [String]?
            let warningsAndCautions: [String]?
            let stopUse: [String]?
            let askDoctor: [String]?
            let whenUsing: [String]?
            let setId: String?
            let effectiveTime: String?
        }
        let results: [Label]?
    }

    /// يبحث بالمادة الفعالة (الاسم العام) ويأخذ أول نشرة فيها مقطع أعراض (وصفة) أو تحذيرات استخدام (دواء بلا وصفة).
    private nonisolated static func fetch(ingredient: String) async throws -> DrugSideEffectProfile {
        var components = URLComponents(string: "https://api.fda.gov/drug/label.json")
        components?.queryItems = [
            URLQueryItem(name: "search", value: "openfda.generic_name:\"\(ingredient)\""),
            URLQueryItem(name: "limit", value: "5")
        ]
        guard let url = components?.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        // 404 في openFDA تعني «لا نتائج»، وهي إجابة صحيحة لا خطأ شبكة.
        if status == 404 { return missing(ingredient) }
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse) }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let labels = try decoder.decode(LabelResponse.self, from: data).results ?? []
        guard let label = labels.first(where: { !($0.adverseReactions ?? []).isEmpty }) ?? labels.first(where: { !($0.warnings ?? []).isEmpty }) else {
            return missing(ingredient)
        }
        let adverse = (label.adverseReactions ?? []).joined(separator: " ")
        // نشرات الأدوية بلا وصفة تضع الأعراض تحت «توقف عن الاستخدام» و«عند الاستخدام».
        let otc = ((label.whenUsing ?? []) + (label.stopUse ?? []) + (label.askDoctor ?? [])).joined(separator: " ")
        let warningsText = ((label.warningsAndCautions ?? []) + (label.warnings ?? [])).joined(separator: " ") + " " + otc
        let extracted = SideEffectLexicon.extract(adverse: adverse.isEmpty ? otc : adverse, warningsText: warningsText)
        let source = label.setId.flatMap { URL(string: "https://dailymed.nlm.nih.gov/dailymed/lookup.cfm?setid=\($0)") }
        return DrugSideEffectProfile(
            ingredient: ingredient, found: true, common: extracted.common, serious: extracted.serious,
            sourceURL: source ?? URL(string: "https://open.fda.gov/apis/drug/label/"), labelDate: label.effectiveTime, fetchedAt: .now
        )
    }

    private nonisolated static func missing(_ ingredient: String) -> DrugSideEffectProfile {
        DrugSideEffectProfile(ingredient: ingredient, found: false, common: [], serious: [], sourceURL: nil, labelDate: nil, fetchedAt: .now)
    }
}
