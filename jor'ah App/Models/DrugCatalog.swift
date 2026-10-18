import Foundation

// MARK: - التصنيفات

/// الفئة الدوائية؛ قواعد التداخل تُكتب على مستوى الفئة حتى تشمل كل أدويتها.
enum DrugClass: String, Codable, Equatable, CaseIterable {
    case betaBlocker, nonDihydropyridineCCB, dihydropyridineCCB, aceInhibitor, arb, diuretic
    case anticoagulant, antiplatelet, nsaid, analgesic, statin
    case biguanide, sulfonylurea, insulin
    case protonPumpInhibitor, thyroid, calcium, iron, vitaminD, omega3
    case cholinesteraseInhibitor, nmdaAntagonist, benzodiazepine, firstGenAntihistamine, anticholinergic, ssri
    case fluoroquinolone, levodopa
    case penicillin, macrolide, cephalosporin, tetracycline, otherAntibiotic, antifungal, antiviral
    case dpp4Inhibitor, sglt2Inhibitor, glp1Agonist, otherAntidiabetic
    case potassiumSparingDiuretic, otherAntihypertensive, alphaBlocker, fiveAlphaReductase
    case cardiacGlycoside, antiarrhythmic, nitrate, pde5Inhibitor, otherCardiac, fibrate, otherLipid
    case corticosteroid, opioid, tricyclic, snri, otherAntidepressant, antipsychotic, anticonvulsant, gabapentinoid, zDrug, triptan
    case antiemetic, h2Blocker, antacid, laxative, otherGastro
    case bronchodilator, inhaledCorticosteroid, leukotriene, secondGenAntihistamine, decongestant
    case antithyroid, antigout, bisphosphonate, dopamineAgonist, immunosuppressant
    case supplement, mineral, potassium, otherMedication

    var title: String {
        switch self {
        case .penicillin: "مضادات حيوية (بنسلين)"
        case .macrolide: "مضادات حيوية (ماكروليد)"
        case .cephalosporin: "مضادات حيوية (سيفالوسبورين)"
        case .tetracycline: "مضادات حيوية (تتراسيكلين)"
        case .otherAntibiotic: "مضادات حيوية"
        case .antifungal: "مضادات الفطريات"
        case .antiviral: "مضادات الفيروسات"
        case .dpp4Inhibitor: "خافضات السكر (DPP-4)"
        case .sglt2Inhibitor: "خافضات السكر (SGLT2)"
        case .glp1Agonist: "خافضات السكر (GLP-1)"
        case .otherAntidiabetic: "خافضات السكر (أخرى)"
        case .potassiumSparingDiuretic: "مدرّات موفّرة للبوتاسيوم"
        case .otherAntihypertensive: "أدوية الضغط (أخرى)"
        case .alphaBlocker: "حاصرات ألفا (البروستاتا والضغط)"
        case .fiveAlphaReductase: "أدوية تضخم البروستاتا"
        case .cardiacGlycoside: "ديجوكسين"
        case .antiarrhythmic: "منظّمات ضربات القلب"
        case .nitrate: "موسّعات الشرايين (نيترات)"
        case .pde5Inhibitor: "أدوية الضعف الجنسي (PDE5)"
        case .otherCardiac: "أدوية القلب (أخرى)"
        case .fibrate: "خافضات الدهون الثلاثية (فايبرات)"
        case .otherLipid: "خافضات الكوليسترول (أخرى)"
        case .corticosteroid: "كورتيزون"
        case .opioid: "مسكّنات أفيونية"
        case .tricyclic: "مضادات الاكتئاب ثلاثية الحلقات"
        case .snri: "مضادات الاكتئاب (SNRI)"
        case .otherAntidepressant: "مضادات الاكتئاب (أخرى)"
        case .antipsychotic: "مضادات الذهان"
        case .anticonvulsant: "أدوية الصرع"
        case .gabapentinoid: "أدوية آلام الأعصاب"
        case .zDrug: "منوّمات"
        case .triptan: "أدوية الشقيقة"
        case .antiemetic: "مضادات الغثيان"
        case .h2Blocker: "مضادات الحموضة (H2)"
        case .antacid: "مضادات الحموضة"
        case .laxative: "ملينات"
        case .otherGastro: "أدوية الجهاز الهضمي"
        case .bronchodilator: "موسّعات الشعب الهوائية"
        case .inhaledCorticosteroid: "بخاخات الكورتيزون"
        case .leukotriene: "أدوية الربو (مونتيلوكاست)"
        case .secondGenAntihistamine: "مضادات الهيستامين الحديثة"
        case .decongestant: "مزيلات الاحتقان"
        case .antithyroid: "أدوية فرط الغدة الدرقية"
        case .antigout: "أدوية النقرس"
        case .bisphosphonate: "أدوية هشاشة العظام"
        case .dopamineAgonist: "أدوية باركنسون"
        case .immunosuppressant: "مثبطات المناعة"
        case .supplement: "مكملات غذائية وفيتامينات"
        case .mineral: "معادن ومتعدد الفيتامينات"
        case .potassium: "بوتاسيوم"
        case .otherMedication: "أدوية أخرى"
        case .betaBlocker: "حاصرات بيتا"
        case .nonDihydropyridineCCB: "حاصرات قنوات الكالسيوم (قلبية)"
        case .dihydropyridineCCB: "حاصرات قنوات الكالسيوم"
        case .aceInhibitor: "مثبطات الإنزيم المحوّل"
        case .arb: "حاصرات مستقبلات الأنجيوتنسين"
        case .diuretic: "مدرّات البول"
        case .anticoagulant: "مضادات التخثر"
        case .antiplatelet: "مضادات الصفائح"
        case .nsaid: "مضادات الالتهاب غير الستيرويدية"
        case .analgesic: "مسكّنات"
        case .statin: "خافضات الكوليسترول (ستاتين)"
        case .biguanide: "خافضات السكر (بيغوانيد)"
        case .sulfonylurea: "خافضات السكر (سلفونيل يوريا)"
        case .insulin: "أنسولين"
        case .protonPumpInhibitor: "مثبطات مضخة البروتون"
        case .thyroid: "هرمون الغدة الدرقية"
        case .calcium: "كالسيوم"
        case .iron: "حديد"
        case .vitaminD: "فيتامين د"
        case .omega3: "أوميغا ٣"
        case .cholinesteraseInhibitor: "أدوية الزهايمر (مثبطات الكولينستريز)"
        case .nmdaAntagonist: "أدوية الزهايمر (ميمانتين)"
        case .benzodiazepine: "مهدئات (بنزوديازيبين)"
        case .firstGenAntihistamine: "مضادات الهيستامين القديمة"
        case .anticholinergic: "مضادات الكولين"
        case .ssri: "مضادات الاكتئاب (SSRI)"
        case .fluoroquinolone: "مضادات حيوية (فلوروكينولون)"
        case .levodopa: "ليفودوبا"
        }
    }
}

/// فترة اليوم المفضلة للدواء وفق التوقيت الحيوي.
enum PreferredTiming: String, Codable, Equatable {
    case morning
    case evening
    case bedtime
    case anyTime
    /// يوزَّع على اليوم مع الوجبات.
    case withMeals

    var title: String {
        switch self {
        case .morning: "صباحاً"
        case .evening: "مساءً"
        case .bedtime: "قبل النوم"
        case .anyTime: "أي وقت ثابت"
        case .withMeals: "مع الوجبات"
        }
    }
}

/// شدة التعارض وفق خوارزمية جرعة: حرج يجمّد الجدولة، متوسط يعدّل المواعيد آلياً، خفيف يُكتفى بفاصل زمني.
enum InteractionSeverity: Int, Comparable, Equatable {
    case mild = 1
    case moderate = 2
    case critical = 3

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .mild: "خفيف"
        case .moderate: "متوسط"
        case .critical: "حرج"
        }
    }
}

// MARK: - الدواء المعياري

/// بطاقة دواء في الكتالوج: الاسم العلمي، الأسماء التجارية الشائعة، الفئة، التوقيت، وتعليمات التناول الافتراضية.
struct DrugEntry: Identifiable, Equatable, Codable {
    var id: String { latinIngredient }
    let ingredient: String
    let latinIngredient: String
    /// أسماء تجارية وعلمية بالعربية والإنجليزية (تُطابَق بعد التطبيع).
    var brands: [String]
    let drugClass: DrugClass
    let timing: PreferredTiming
    let defaultInstruction: IntakeInstruction
    /// نصيحة دافئة وقصيرة تُعرض للمريض: «قبل النوم مباشرة مع كوب ماء».
    let patientTip: String
    /// ملاحظة سريرية مختصرة لشريك الرعاية.
    let caregiverNote: String
    /// بطاقة أضافها المستخدم بعد التعرف الذكي (لا من الكتالوج المدمج)، فتُعرض مع تنبيه بالتحقق.
    var isLearned: Bool = false
}

/// نتيجة تطبيع اسم تجاري: البطاقة المطابقة إن وُجدت، والتركيز المستخرج من النص.
struct NormalizedDrug: Equatable {
    let inputName: String
    let entry: DrugEntry?
    let strength: String?

    var displayIngredient: String? {
        guard let entry else { return nil }
        return strength.map { "\(entry.ingredient) \($0)" } ?? entry.ingredient
    }
}

/// مرشّح مطابقة أثناء الكتابة: البطاقة، الاسم التجاري الذي طابق النص، ودرجة الثقة من ٠ إلى ١٠٠.
struct DrugMatch: Identifiable, Equatable {
    var id: String { entry.id }
    let entry: DrugEntry
    let matchedBrand: String
    let score: Int

    /// مطابقة مؤكدة (اسم كامل أو اختلاف إملائي طفيف) يمكن الاعتماد عليها دون سؤال المستخدم.
    var isConfident: Bool { score >= DrugCatalog.confidentScore }
}

/// تعارض بين دواءين: الطرف الآخر، الشدة، الشرح، والفاصل الزمني المطلوب إن كان الحل هو الفصل.
struct DrugInteraction: Equatable {
    let otherName: String
    let severity: InteractionSeverity
    let note: String
    let gapHours: Int?
}

/// تطابق بين دواء جديد ودواء نشط موجود: نفس المادة الفعالة (مثل Panadol وFevadol) أو نفس الفئة
/// العلاجية فتؤدي غالباً نفس الغرض (مثل Nexium وOmeprazole)، فيُعتمد نوع واحد فقط لمنع مضاعفة الجرعة.
struct DuplicateMatch: Equatable {
    enum Reason: Equatable {
        case sameIngredient
        case sameClass(DrugClass)
    }
    let existingName: String
    let reason: Reason

    var message: String {
        switch reason {
        case .sameIngredient:
            return "يحتوي هذا الدواء على نفس المادة الفعالة الموجودة في (\(existingName)) ضمن جدولك، فأخذهما معاً يعني مضاعفة الجرعة. راجع الطبيب أو الاستشاري قبل الاستمرار على الاثنين."
        case .sameClass(let drugClass):
            return "هذا الدواء من نفس فئة (\(drugClass.title)) الموجودة في (\(existingName)) ويؤدي غالباً الغرض نفسه. راجع الطبيب أو الصيدلي للتأكد من أن الاثنين مقصودان معاً."
        }
    }

    /// عنوان قصير للشارة في قائمة الأدوية.
    var shortTitle: String {
        switch reason {
        case .sameIngredient: "نفس المادة الفعالة"
        case .sameClass: "نفس الفئة العلاجية"
        }
    }

}

// MARK: - الكتالوج

/// كتالوج محلي يعمل دون اتصال: تطبيع الأسماء التجارية إلى المادة الفعالة، والتوقيت الحيوي،
/// ومصفوفة تداخلات الأدوية الشائعة لكبار السن ومرضى الزهايمر.
enum DrugCatalog {
    // MARK: التطبيع

    /// الحد الأدنى لاعتبار المطابقة مؤكدة، وما دونه يُعرض كاقتراح «هل تقصد؟».
    static let confidentScore = 85
    /// أقل درجة يُعرض عندها المرشّح أصلاً.
    static let minimumScore = 60

    /// يحوّل الاسم كما كُتب على العبوة إلى بطاقة معيارية؛ الأسماء غير المعروفة تبقى كما هي دون بطاقة.
    ///
    /// يُقبل التعرف التلقائي عند مطابقة مؤكدة فقط؛ المرشّحون الأضعف يُعرضون للمستخدم عبر `matches(for:)`.
    static func normalize(_ name: String) -> NormalizedDrug {
        let entry = matches(for: name, limit: 1).first { $0.isConfident }?.entry
        return NormalizedDrug(inputName: name, entry: entry, strength: extractStrength(from: name))
    }

    static func entry(for name: String) -> DrugEntry? { normalize(name).entry }

    /// المرشّحون الأقرب للنص المكتوب مرتبين بالثقة، للتعرف أثناء الكتابة وللإكمال التلقائي.
    ///
    /// يتحمّل الكتابة الجزئية («كونك»)، والاختلافات الإملائية الشائعة في تعريب الأسماء
    /// (جلوكوفاج/غلوكوفاج، كلوبيدوجريل/كلوبيدوغريل)، والأخطاء المطبعية الطفيفة.
    static func matches(for name: String, limit: Int = 4) -> [DrugMatch] {
        let inputKey = normalizedKey(name).trimmingCharacters(in: .whitespaces)
        let tokens = searchTokens(in: inputKey)
        guard !tokens.isEmpty else { return [] }

        // قد تتكرر المادة نفسها بين الكتالوج المدمج والبطاقات المتعلَّمة؛ تُحفظ أفضل مطابقة لكل مادة.
        var bestByIngredient: [String: DrugMatch] = [:]
        for entry in allEntries {
            var best: (brand: String, score: Int, length: Int)?
            for brand in entry.brands {
                let brandKey = normalizedKey(brand)
                guard !brandKey.isEmpty else { continue }
                let score = matchScore(inputKey: inputKey, tokens: tokens, brandKey: brandKey)
                // عند التعادل يُفضَّل الاسم الأطول لأنه الأكثر تحديداً («بنادول نايت» قبل «بنادول»).
                if score > (best?.score ?? 0) || (score == best?.score && brandKey.count > (best?.length ?? 0)) {
                    best = (brand, score, brandKey.count)
                }
            }
            if let best, best.score >= minimumScore {
                if let existing = bestByIngredient[entry.id], existing.score >= best.score { continue }
                bestByIngredient[entry.id] = DrugMatch(entry: entry, matchedBrand: best.brand, score: best.score)
            }
        }
        var results = Array(bestByIngredient.values)
        results.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return normalizedKey(lhs.matchedBrand).count > normalizedKey(rhs.matchedBrand).count
        }
        return Array(results.prefix(limit))
    }

    /// درجة تطابق اسم تجاري واحد مع النص المكتوب.
    private static func matchScore(inputKey: String, tokens: [String], brandKey: String) -> Int {
        let brandIsPhrase = brandKey.contains(" ")

        // الاسم التجاري كاملاً داخل النص: مطابقة تامة.
        if brandKey.count >= 3 || brandIsPhrase {
            if containsWholeWord(brandKey, in: inputKey) { return 100 }
        } else if tokens.contains(brandKey) {
            // الأسماء القصيرة جداً («hct»، «d3») تُطابَق ككلمة مستقلة فقط.
            return 100
        }

        // الأسماء المركبة («زيت السمك») تُقارَن بالنص كاملاً فقط حتى لا تطابق كلمتها الأولى وحدها.
        if brandIsPhrase {
            let foldedBrand = phoneticFold(brandKey)
            let foldedInput = phoneticFold(inputKey)
            if foldedInput == foldedBrand { return 90 }
            if foldedInput.count >= 4, foldedBrand.hasPrefix(foldedInput) { return 75 }
            return 0
        }

        var best = 0
        let foldedBrand = phoneticFold(brandKey)
        for token in tokens {
            // كتابة جزئية: «كونك» بداية «كونكور»، أو «concor5» يبدأ بالاسم.
            if token.count >= 3, brandKey.hasPrefix(token) { best = max(best, 80) }
            if brandKey.count >= 5, token.hasPrefix(brandKey) { best = max(best, 85) }

            let foldedToken = phoneticFold(token)
            if foldedToken == foldedBrand { best = max(best, 90); continue }
            if foldedToken.count >= 4, foldedBrand.hasPrefix(foldedToken) { best = max(best, 75) }

            // حذف حروف المد الشائع في الكتابة العربية («بروفن» بدل «بروفين»، «كنكور» بدل «كونكور»):
            // يُقبل الحذف فقط لا الاستبدال، حتى لا يختلط «مارفان» بـ«مورفين».
            if token.count >= 4, isVowelReduction(foldedToken, of: foldedBrand) || isVowelReduction(foldedBrand, of: foldedToken) {
                // حذف حرف واحد مطابقة مؤكدة؛ أكثر من ذلك يبقى اقتراحاً («بنادل» تعني بنادول لا بيناديل).
                best = max(best, abs(foldedToken.count - foldedBrand.count) == 1 ? 85 : 80)
                continue
            }

            // خطأ مطبعي طفيف: حرف واحد للأسماء المتوسطة، حرفان للطويلة.
            let allowed = foldedToken.count <= 4 ? 0 : (foldedToken.count <= 7 ? 1 : 2)
            guard allowed > 0, abs(foldedToken.count - foldedBrand.count) <= allowed else { continue }
            let distance = editDistance(foldedToken, foldedBrand, limit: allowed)
            guard distance <= allowed else { continue }
            best = max(best, distance == 1 ? 70 : 60)
        }
        return best
    }

    /// هل تنتج الكلمة القصيرة من الطويلة بحذف حروف مد أو علة فقط، دون أي استبدال أو حذف لحرف صامت.
    private static func isVowelReduction(_ short: String, of long: String) -> Bool {
        guard short.count < long.count else { return false }
        let vowels: Set<Character> = ["ا", "و", "ي", "a", "e", "i", "o", "u"]
        var shortIndex = short.startIndex
        for character in long {
            if shortIndex < short.endIndex, short[shortIndex] == character {
                shortIndex = short.index(after: shortIndex)
            } else if !vowels.contains(character) {
                return false
            }
        }
        return shortIndex == short.endIndex
    }

    /// وحدات التركيز والصيغ الصيدلانية التي تُستبعد من المطابقة ومن الاسم التجاري المحفوظ.
    private static let unitTokens: Set<String> = [
        "ملغ", "مجم", "ملجم", "mg", "مكغ", "mcg", "ميكروغرام", "وحده", "iu", "مل", "ml",
        "حبه", "حبوب", "قرص", "اقراص", "كبسوله", "كبسولات", "شراب", "بخاخ", "امبول", "حقن", "نقط",
        "tab", "tabs", "tablet", "tablets", "cap", "caps", "capsule", "capsules", "syrup", "spray", "inj", "drops"
    ]

    /// كلمات البحث من النص المطبّع: تُستبعد الأرقام والوحدات والكلمات الأقصر من حرفين.
    private static func searchTokens(in key: String) -> [String] {
        key
            .split(whereSeparator: { $0 == " " || $0 == "،" || $0 == "," || $0 == "/" || $0 == "(" || $0 == ")" })
            .map(String.init)
            .filter { token in
                token.count >= 2 && !unitTokens.contains(token) && !token.allSatisfy { $0.isNumber || $0 == "." }
            }
    }

    /// الاسم التجاري وحده كما كتبه المستخدم، دون التركيز والصيغة («بنادول ٥٠٠ ملغ أقراص» ← «بنادول»).
    static func brandName(from name: String) -> String {
        // الشرطة المائلة تفصل تراكيز المركبات («97/103») فتُعامل كفاصل؛ أما الشرطة فجزء من أسماء مثل «Co-Diovan».
        let tokens = name
            .split(whereSeparator: { $0.isWhitespace || $0 == "،" || $0 == "," || $0 == "(" || $0 == ")" || $0 == "/" })
            .map(String.init)
        let kept = tokens.filter { token in
            let key = normalizedKey(token)
            // «500mg» تُقرأ وحدةً بعد حذف أرقامها.
            let withoutDigits = key.filter { !$0.isNumber && $0 != "." && $0 != "," }
            guard !key.isEmpty, !unitTokens.contains(key), !unitTokens.contains(withoutDigits) else { return false }
            return !key.allSatisfy { $0.isNumber || $0 == "." || $0 == "," }
        }
        return kept.joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    // MARK: الأدوية المتعلَّمة

    private static let learnedKey = "jorah.learnedDrugs"

    /// بطاقات أضافها المستخدم بعد التعرف الذكي؛ تُحفظ محلياً وتُعامل كبطاقات الكتالوج في المطابقة والتعارضات.
    private(set) static var learnedEntries: [DrugEntry] = loadLearnedEntries() {
        didSet { persistLearnedEntries() }
    }

    /// الكتالوج المدمج مع ما تعلّمه التطبيق من المستخدم.
    static var allEntries: [DrugEntry] { entries + learnedEntries }

    /// يحفظ بطاقة متعلَّمة. إن كانت المادة متعلَّمة من قبل تُضاف الأسماء التجارية الجديدة إليها فقط.
    static func learn(_ entry: DrugEntry) {
        var learned = entry
        learned.isLearned = true
        if let index = learnedEntries.firstIndex(where: { $0.latinIngredient == entry.latinIngredient }) {
            var merged = learnedEntries[index]
            let existingKeys = Set(merged.brands.map { normalizedKey($0) })
            merged.brands += entry.brands.filter { !existingKeys.contains(normalizedKey($0)) }
            learnedEntries[index] = merged
        } else {
            learnedEntries.append(learned)
        }
    }

    /// يحذف بطاقة متعلَّمة إن تبيّن أنها خاطئة.
    static func forget(latinIngredient: String) {
        learnedEntries.removeAll { $0.latinIngredient == latinIngredient }
    }

    private static func loadLearnedEntries() -> [DrugEntry] {
        guard let data = UserDefaults.standard.data(forKey: learnedKey),
              let saved = try? JSONDecoder().decode([DrugEntry].self, from: data) else { return [] }
        return saved
    }

    private static func persistLearnedEntries() {
        if let data = try? JSONEncoder().encode(learnedEntries) {
            UserDefaults.standard.set(data, forKey: learnedKey)
        }
    }

    /// هل يظهر الاسم ككلمة (أو عبارة) مستقلة داخل النص، لا كجزء من كلمة أطول.
    private static func containsWholeWord(_ needle: String, in haystack: String) -> Bool {
        var searchRange = haystack.startIndex..<haystack.endIndex
        while let range = haystack.range(of: needle, range: searchRange) {
            let before = range.lowerBound == haystack.startIndex ? nil : haystack[haystack.index(before: range.lowerBound)]
            let after = range.upperBound == haystack.endIndex ? nil : haystack[range.upperBound]
            let startsWord = before.map { !$0.isLetter } ?? true
            // الأحرف الدالة على التركيز أو الصيغة بعد الاسم مباشرة لا تمنع المطابقة («بنادول٥٠٠»).
            let endsWord = after.map { !$0.isLetter || needle.count >= 5 } ?? true
            if startsWord && endsWord { return true }
            searchRange = range.upperBound..<haystack.endIndex
        }
        return false
    }

    /// توحيد صوتي للمقارنة المتسامحة: الحروف التي تتبادل في تعريب الأسماء الأجنبية، والمقابلات اللاتينية.
    private static func phoneticFold(_ key: String) -> String {
        var result = ""
        var previous: Character?
        var scalars = key.unicodeScalars.makeIterator()
        var lookahead = scalars.next()
        while let scalar = lookahead {
            lookahead = scalars.next()
            var mapped: String
            switch scalar {
            case "غ", "ق", "گ": mapped = "ج"
            case "ذ", "ظ", "ز", "ث", "ص": mapped = "س"
            case "ض": mapped = "د"
            case "ط": mapped = "ت"
            case "ؤ": mapped = "و"
            case "ئ", "ى": mapped = "ي"
            case "ء": mapped = ""
            case "ڤ": mapped = "ف"
            case "پ": mapped = "ب"
            case "ه" where lookahead == nil: mapped = ""
            case "c", "q": mapped = "k"
            case "y": mapped = "i"
            case "x": mapped = "ks"
            case "p" where lookahead == "h": mapped = "f"; lookahead = scalars.next()
            case "-", "'", "’": mapped = ""
            default: mapped = String(scalar)
            }
            // الحروف المضاعفة تُختصر إلى حرف واحد.
            for character in mapped where character != previous {
                result.append(character)
                previous = character
            }
        }
        return result
    }

    /// مسافة ليفنشتاين بين كلمتين قصيرتين مع إيقاف مبكر عند تجاوز الحد.
    private static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            var rowMinimum = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
                rowMinimum = min(rowMinimum, current[j])
            }
            if rowMinimum > limit { return limit + 1 }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    /// النصيحة المبسطة للمريض: من الكتالوج إن عُرف الدواء، وإلا من طريقة التناول المختارة.
    static func patientTip(for name: String, instruction: IntakeInstruction) -> String {
        if let entry = entry(for: name) { return entry.patientTip }
        switch instruction {
        case .none: return "خذها مع كوب ماء كامل."
        case .withFood: return "خذها مع الأكل مباشرة."
        case .afterFood: return "خذها بعد الأكل بربع ساعة إلى نصف ساعة لحماية المعدة."

        case .beforeFood: return "خذها قبل الأكل بنصف ساعة."
        case .emptyStomach: return "خذها على معدة فارغة قبل الإفطار."
        case .beforeSleep: return "خذها قبل النوم مباشرة مع كوب ماء."
        }
    }

    // MARK: التداخلات

    /// كل التعارضات بين دواء جديد وقائمة الأدوية الحالية، مرتبة من الأشد.
    static func interactions(of name: String, with others: [String]) -> [DrugInteraction] {
        guard let entry = entry(for: name) else { return [] }
        var found: [DrugInteraction] = []
        for other in others where normalizedKey(other) != normalizedKey(name) {
            guard let otherEntry = self.entry(for: other) else { continue }
            if let rule = rules.first(where: { $0.matches(entry, otherEntry) }) {
                found.append(DrugInteraction(otherName: other, severity: rule.severity, note: rule.note, gapHours: rule.gapHours))
            }
        }
        return found.sorted { $0.severity > $1.severity }
    }

    /// فئات عامة جداً لا تُستخدم لرصد الازدواجية بالتشابه في الفئة وحده (مثل مكمّلين مختلفين)، منعاً لإنذار كاذب.
    /// التطابق في المادة الفعالة نفسها يبقى يُحتسب حتى لو كانت الفئة من هذه القائمة.
    private static let genericDuplicateExemptClasses: Set<DrugClass> = [
        .otherMedication, .otherAntihypertensive, .otherCardiac, .otherGastro, .otherLipid,
        .otherAntidiabetic, .otherAntidepressant, .supplement, .mineral, .vitaminD, .omega3, .iron, .calcium, .potassium
    ]

    /// هل يطابق هذا الدواء دواءً نشطاً آخر في نفس المادة الفعالة أو نفس الفئة العلاجية؟
    static func duplicateMatch(for name: String, in existing: [String]) -> DuplicateMatch? {
        guard let entry = entry(for: name) else { return nil }
        let ingredients = Set(entry.latinIngredient.lowercased().split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) })
        for other in existing where normalizedKey(other) != normalizedKey(name) {
            guard let otherEntry = self.entry(for: other) else { continue }
            let otherIngredients = Set(otherEntry.latinIngredient.lowercased().split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) })
            if !ingredients.isDisjoint(with: otherIngredients) {
                return DuplicateMatch(existingName: other, reason: .sameIngredient)
            }
            if entry.drugClass == otherEntry.drugClass, !genericDuplicateExemptClasses.contains(entry.drugClass) {
                return DuplicateMatch(existingName: other, reason: .sameClass(entry.drugClass))
            }
        }
        return nil
    }

    /// تحذيرات مرتبطة بحالة المريض نفسه (الزهايمر، الكلى، الربو) وليس بدواء آخر.
    static func contextWarnings(for name: String, profile: MedicalProfile?) -> [DrugInteraction] {
        guard let entry = entry(for: name), let profile else { return [] }
        var warnings: [DrugInteraction] = []
        let isAlzheimer = profile.isAlzheimerModeEnabled || profile.conditions.contains(.alzheimer)
        if isAlzheimer {
            switch entry.drugClass {
            case .anticholinergic:
                warnings.append(.init(otherName: "الزهايمر", severity: .critical, note: "مضادات الكولين تزيد التشوش وفقدان الذاكرة وتُضعف أدوية الزهايمر. راجع الطبيب قبل الجدولة.", gapHours: nil))
            case .tricyclic:
                warnings.append(.init(otherName: "الزهايمر", severity: .critical, note: "مضادات الاكتئاب ثلاثية الحلقات شديدة التأثير المضاد للكولين وتزيد التشوش. يُفضَّل بديل أحدث بعد مراجعة الطبيب.", gapHours: nil))
            case .benzodiazepine, .firstGenAntihistamine, .zDrug:
                warnings.append(.init(otherName: "الزهايمر", severity: .moderate, note: "قد يزيد النعاس والتشوش وخطر السقوط لدى مرضى الزهايمر. يُفضَّل البديل الأحدث أو أقل جرعة.", gapHours: nil))
            case .antipsychotic:
                warnings.append(.init(otherName: "الزهايمر", severity: .moderate, note: "مضادات الذهان لدى مرضى الخرف ترفع خطر الجلطة والوفاة؛ تُستخدم بأقل جرعة ولأقصر مدة بإشراف الطبيب.", gapHours: nil))
            case .opioid:
                warnings.append(.init(otherName: "الزهايمر", severity: .moderate, note: "المسكّنات الأفيونية تزيد التشوش والإمساك وخطر السقوط؛ تُراقَب عن قرب.", gapHours: nil))
            case .gabapentinoid:
                warnings.append(.init(otherName: "الزهايمر", severity: .mild, note: "قد يسبب دوخة ونعاساً؛ يُبدأ بجرعة صغيرة ويُراقَب السقوط.", gapHours: nil))
            default: break
            }
        }
        if profile.conditions.contains(.kidney) {
            switch entry.drugClass {
            case .nsaid:
                warnings.append(.init(otherName: "الكلى", severity: .moderate, note: "مسكّنات الالتهاب تُجهد الكلى؛ يُفضَّل الباراسيتامول بعد استشارة الطبيب.", gapHours: nil))
            case .biguanide:
                warnings.append(.init(otherName: "الكلى", severity: .moderate, note: "الميتفورمين يحتاج تعديل الجرعة أو الإيقاف مع ضعف الكلى؛ يُراجع الطبيب.", gapHours: nil))
            case .potassium, .potassiumSparingDiuretic:
                warnings.append(.init(otherName: "الكلى", severity: .moderate, note: "خطر ارتفاع البوتاسيوم أعلى مع ضعف الكلى؛ يُراقَب بالتحليل.", gapHours: nil))
            case .sglt2Inhibitor, .cardiacGlycoside, .nmdaAntagonist, .gabapentinoid:
                warnings.append(.init(otherName: "الكلى", severity: .mild, note: "تُعدَّل الجرعة حسب وظائف الكلى؛ تأكد أن الطبيب على علم بالحالة.", gapHours: nil))
            default: break
            }
        }
        if profile.conditions.contains(.asthma) {
            switch entry.drugClass {
            case .betaBlocker:
                warnings.append(.init(otherName: "الربو", severity: .moderate, note: "حاصرات بيتا قد تضيّق الشعب الهوائية لدى مرضى الربو.", gapHours: nil))
            case .nsaid:
                warnings.append(.init(otherName: "الربو", severity: .mild, note: "مسكّنات الالتهاب قد تثير نوبة ربو لدى بعض المرضى؛ راقب التنفس بعد الجرعة الأولى.", gapHours: nil))
            default: break
            }
        }
        if profile.conditions.contains(.hypertension) || profile.conditions.contains(.heart), entry.drugClass == .decongestant {
            warnings.append(.init(otherName: "الضغط والقلب", severity: .moderate, note: "مزيلات الاحتقان ترفع الضغط والنبض؛ يُفضَّل بديل دون سودوإيفيدرين.", gapHours: nil))
        }
        if profile.conditions.contains(.heart), entry.drugClass == .nsaid {
            warnings.append(.init(otherName: "القلب", severity: .moderate, note: "مسكّنات الالتهاب تحبس السوائل وترفع الضغط وتزيد خطر النوبات القلبية.", gapHours: nil))
        }
        if profile.conditions.contains(.diabetes), entry.drugClass == .corticosteroid {
            warnings.append(.init(otherName: "السكري", severity: .moderate, note: "الكورتيزون يرفع السكر بوضوح؛ يُراقَب السكر يومياً خلال العلاج.", gapHours: nil))
        }
        if profile.ageGroup == .over60 {
            switch entry.drugClass {
            case .sulfonylurea:
                warnings.append(.init(otherName: "كبار السن", severity: .mild, note: "خطر هبوط السكر أعلى بعد الستين؛ لا تؤخذ دون وجبة.", gapHours: nil))
            case .benzodiazepine, .zDrug, .firstGenAntihistamine, .tricyclic:
                if !isAlzheimer {
                    warnings.append(.init(otherName: "كبار السن", severity: .mild, note: "من الأدوية التي يُنصح بتجنبها بعد الستين لخطر السقوط والتشوش؛ راجع البديل مع الطبيب.", gapHours: nil))
                }
            case .nsaid:
                if !profile.conditions.contains(.kidney) && !profile.conditions.contains(.heart) {
                    warnings.append(.init(otherName: "كبار السن", severity: .mild, note: "يُستخدم لأقصر مدة وبأقل جرعة بعد الستين حمايةً للمعدة والكلى.", gapHours: nil))
                }
            default: break
            }
        }
        return warnings
    }

    // MARK: - أدوات داخلية

    /// يوحّد النص للمطابقة: حروف صغيرة، أرقام غربية، إزالة التشكيل والتطويل وتوحيد الألف والتاء المربوطة.
    nonisolated static func normalizedKey(_ text: String) -> String {
        var result = ""
        for scalar in text.lowercased().unicodeScalars {
            switch scalar {
            case "\u{064B}"..."\u{0652}", "\u{0640}": continue
            case "أ", "إ", "آ": result.append("ا")
            case "ة": result.append("ه")
            case "ى": result.append("ي")
            default:
                if let digit = Character(scalar).wholeNumberValue { result.append(String(digit)) } else { result.unicodeScalars.append(scalar) }
            }
        }
        return result.replacingOccurrences(of: "  ", with: " ")
    }

    /// يستخرج التركيز مثل «٥ ملغ» أو «500mg» ويعيده بصيغة موحدة.
    private static func extractStrength(from name: String) -> String? {
        let key = normalizedKey(name)
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(ملغ|مجم|ملجم|mg|مكغ|mcg|ميكروغرام|وحده|iu|مل|ml)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)),
              let valueRange = Range(match.range(at: 1), in: key),
              let unitRange = Range(match.range(at: 2), in: key) else { return nil }
        let unit: String
        switch key[unitRange] {
        case "mg", "مجم", "ملجم", "ملغ": unit = "ملغ"
        case "mcg", "مكغ", "ميكروغرام": unit = "مكغ"
        case "iu", "وحده": unit = "وحدة"
        default: unit = "مل"
        }
        return "\(key[valueRange]) \(unit)"
    }

    /// قاعدة تداخل بين فئتين أو مادتين؛ تُطابَق في الاتجاهين.
    private struct Rule {
        enum Side: Equatable {
            case drugClass(DrugClass)
            case ingredient(String)

            func matches(_ entry: DrugEntry) -> Bool {
                switch self {
                case .drugClass(let drugClass): entry.drugClass == drugClass
                case .ingredient(let latin): entry.latinIngredient == latin
                }
            }
        }

        let a: Side
        let b: Side
        let severity: InteractionSeverity
        let note: String
        var gapHours: Int? = nil

        func matches(_ x: DrugEntry, _ y: DrugEntry) -> Bool {
            (a.matches(x) && b.matches(y)) || (a.matches(y) && b.matches(x))
        }
    }

    private static let rules: [Rule] = [
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.antiplatelet), severity: .critical, note: "خطر نزيف مرتفع عند الجمع بين مضاد تخثر ومضاد صفائح."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.nsaid), severity: .critical, note: "مسكّنات الالتهاب مع مضاد التخثر ترفع خطر نزيف المعدة بشدة."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.nonDihydropyridineCCB), severity: .critical, note: "قد يبطئ القلب بشدة أو يسبب إحصاراً قلبياً."),
        Rule(a: .drugClass(.aceInhibitor), b: .drugClass(.arb), severity: .critical, note: "الجمع بينهما يرفع البوتاسيوم ويُجهد الكلى دون فائدة إضافية."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.anticholinergic), severity: .critical, note: "يُلغي كل منهما مفعول الآخر ويزيد التشوش لدى مريض الزهايمر."),
        Rule(a: .drugClass(.antiplatelet), b: .drugClass(.nsaid), severity: .moderate, note: "الإيبوبروفين يُضعف حماية الأسبرين للقلب ويزيد النزيف؛ يُفصل بينهما.", gapHours: 2),
        Rule(a: .ingredient("aspirin"), b: .ingredient("clopidogrel"), severity: .moderate, note: "مضادا صفائح معاً: مقبول بوصفة طبية لكنه يزيد خطر النزيف؛ راقب الكدمات."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.betaBlocker), severity: .moderate, note: "كلاهما يبطئ النبض؛ راقب الدوخة والإغماء."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.firstGenAntihistamine), severity: .moderate, note: "مضاد الهيستامين القديم يُضعف دواء الزهايمر ويزيد النعاس."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.benzodiazepine), severity: .moderate, note: "المهدئ يزيد التشوش ويقلل فائدة دواء الذاكرة."),
        Rule(a: .ingredient("clopidogrel"), b: .ingredient("omeprazole"), severity: .moderate, note: "الأوميبرازول يُضعف مفعول كلوبيدوغريل؛ البانتوبرازول بديل أأمن."),
        Rule(a: .ingredient("clopidogrel"), b: .ingredient("esomeprazole"), severity: .moderate, note: "الإيزوميبرازول يُضعف مفعول كلوبيدوغريل؛ البانتوبرازول بديل أأمن."),
        Rule(a: .drugClass(.aceInhibitor), b: .drugClass(.nsaid), severity: .moderate, note: "مسكّن الالتهاب يقلل فعالية دواء الضغط ويُجهد الكلى."),
        Rule(a: .drugClass(.arb), b: .drugClass(.nsaid), severity: .moderate, note: "مسكّن الالتهاب يقلل فعالية دواء الضغط ويُجهد الكلى."),
        Rule(a: .drugClass(.diuretic), b: .drugClass(.nsaid), severity: .moderate, note: "مسكّن الالتهاب يُضعف مدرّ البول وقد يضر الكلى."),
        Rule(a: .drugClass(.ssri), b: .drugClass(.nsaid), severity: .moderate, note: "يزيد خطر نزيف المعدة عند الجمع بينهما."),
        Rule(a: .drugClass(.ssri), b: .drugClass(.antiplatelet), severity: .moderate, note: "يزيد خطر النزيف عند الجمع بينهما."),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.calcium), severity: .moderate, note: "الكالسيوم يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.iron), severity: .moderate, note: "الحديد يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.anticoagulant), severity: .moderate, note: "المضاد الحيوي يرفع تأثير مضاد التخثر؛ قد يلزم فحص السيولة."),
        Rule(a: .drugClass(.levodopa), b: .drugClass(.iron), severity: .moderate, note: "الحديد يقلل امتصاص ليفودوبا؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.thyroid), b: .drugClass(.calcium), severity: .mild, note: "الكالسيوم يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.", gapHours: 4),
        Rule(a: .drugClass(.thyroid), b: .drugClass(.iron), severity: .mild, note: "الحديد يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.", gapHours: 4),
        Rule(a: .drugClass(.thyroid), b: .drugClass(.protonPumpInhibitor), severity: .mild, note: "قد يقل امتصاص هرمون الغدة؛ يُراقَب تحليل الغدة."),
        Rule(a: .drugClass(.calcium), b: .drugClass(.iron), severity: .mild, note: "يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.sulfonylurea), severity: .mild, note: "حاصر بيتا قد يخفي أعراض هبوط السكر."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.insulin), severity: .mild, note: "حاصر بيتا قد يخفي أعراض هبوط السكر."),

        // MARK: قواعد الفئات الموسّعة

        // حرجة: تجمّد الجدولة حتى مراجعة الطبيب.
        Rule(a: .drugClass(.nitrate), b: .drugClass(.pde5Inhibitor), severity: .critical, note: "الجمع بين النيترات وأدوية الضعف الجنسي يسبب هبوطاً حاداً في الضغط قد يهدد الحياة."),
        Rule(a: .drugClass(.opioid), b: .drugClass(.benzodiazepine), severity: .critical, note: "المسكّن الأفيوني مع المهدئ يثبّط التنفس بشدة لدى كبار السن."),
        Rule(a: .drugClass(.opioid), b: .drugClass(.zDrug), severity: .critical, note: "المسكّن الأفيوني مع المنوّم يثبّط التنفس ويزيد خطر السقوط."),
        Rule(a: .drugClass(.tricyclic), b: .drugClass(.cholinesteraseInhibitor), severity: .critical, note: "مضاد الاكتئاب ثلاثي الحلقات مضاد قوي للكولين؛ يُلغي مفعول دواء الزهايمر ويزيد التشوش."),
        Rule(a: .drugClass(.potassiumSparingDiuretic), b: .drugClass(.potassium), severity: .critical, note: "مدرّ موفّر للبوتاسيوم مع مكمّل بوتاسيوم: خطر ارتفاع البوتاسيوم واضطراب نظم القلب."),
        Rule(a: .ingredient("clarithromycin"), b: .ingredient("simvastatin"), severity: .critical, note: "كلاريثروميسين يرفع تركيز سيمفاستاتين بشدة ويسبب انحلال العضلات؛ يُوقف الستاتين خلال المضاد الحيوي."),
        Rule(a: .ingredient("clarithromycin"), b: .ingredient("colchicine"), severity: .critical, note: "كلاريثروميسين يرفع سمية الكولشيسين إلى مستوى خطير."),
        Rule(a: .ingredient("methotrexate"), b: .ingredient("co-trimoxazole"), severity: .critical, note: "سبترين مع ميثوتريكسات يثبّط نخاع العظم بشدة."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.anticoagulant), severity: .critical, note: "مضادا تخثر معاً يضاعفان خطر النزيف؛ لا يُجمعان إلا بخطة انتقال من الطبيب."),

        // متوسطة: تُعدَّل الأوقات أو تُراقَب عن قرب.
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.ssri), severity: .moderate, note: "مضاد الاكتئاب يزيد خطر النزيف مع مضاد التخثر؛ راقب الكدمات ونزيف اللثة."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.snri), severity: .moderate, note: "مضاد الاكتئاب يزيد خطر النزيف مع مضاد التخثر؛ راقب الكدمات ونزيف اللثة."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.macrolide), severity: .moderate, note: "المضاد الحيوي يرفع تأثير مضاد التخثر؛ قد يلزم فحص السيولة خلال العلاج."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.antifungal), severity: .moderate, note: "مضاد الفطريات يرفع تأثير مضاد التخثر؛ يُفحص INR خلال العلاج."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "أميودارون يرفع تأثير الوارفارين بوضوح؛ تُخفَّض الجرعة بإشراف الطبيب."),
        Rule(a: .drugClass(.anticoagulant), b: .ingredient("metronidazole"), severity: .moderate, note: "فلاجيل يرفع تأثير الوارفارين؛ يُفحص INR خلال العلاج."),
        Rule(a: .drugClass(.anticoagulant), b: .ingredient("co-trimoxazole"), severity: .moderate, note: "سبترين يرفع تأثير الوارفارين بشدة؛ يُفحص INR خلال العلاج."),
        Rule(a: .drugClass(.anticoagulant), b: .ingredient("carbamazepine"), severity: .moderate, note: "تغريتول يُضعف مفعول مضاد التخثر؛ تُراقَب السيولة عند البدء أو الإيقاف."),
        Rule(a: .drugClass(.antiplatelet), b: .drugClass(.snri), severity: .moderate, note: "يزيد خطر النزيف عند الجمع بينهما."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.nsaid), severity: .moderate, note: "مسكّنا التهاب معاً يضاعفان خطر النزيف وضرر الكلى دون فائدة إضافية."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.corticosteroid), severity: .moderate, note: "الكورتيزون مع مسكّن الالتهاب يرفع خطر قرحة المعدة ونزيفها؛ يُفضَّل حماية المعدة."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.snri), severity: .moderate, note: "يزيد خطر نزيف المعدة عند الجمع بينهما."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.potassiumSparingDiuretic), severity: .moderate, note: "مسكّن الالتهاب مع المدرّ يُجهد الكلى ويرفع البوتاسيوم."),
        Rule(a: .drugClass(.nsaid), b: .ingredient("methotrexate"), severity: .moderate, note: "مسكّن الالتهاب يرفع تركيز الميثوتريكسات؛ يُستخدم بحذر وبإشراف الطبيب."),
        Rule(a: .drugClass(.aceInhibitor), b: .drugClass(.potassiumSparingDiuretic), severity: .moderate, note: "خطر ارتفاع البوتاسيوم؛ يُراقَب بالتحليل الدوري."),
        Rule(a: .drugClass(.arb), b: .drugClass(.potassiumSparingDiuretic), severity: .moderate, note: "خطر ارتفاع البوتاسيوم؛ يُراقَب بالتحليل الدوري."),
        Rule(a: .drugClass(.aceInhibitor), b: .drugClass(.potassium), severity: .moderate, note: "دواء الضغط يحبس البوتاسيوم؛ لا يُضاف مكمّل بوتاسيوم دون تحليل."),
        Rule(a: .drugClass(.arb), b: .drugClass(.potassium), severity: .moderate, note: "دواء الضغط يحبس البوتاسيوم؛ لا يُضاف مكمّل بوتاسيوم دون تحليل."),
        Rule(a: .drugClass(.aceInhibitor), b: .ingredient("co-trimoxazole"), severity: .moderate, note: "سبترين مع دواء الضغط يرفع البوتاسيوم لدى كبار السن."),
        Rule(a: .drugClass(.arb), b: .ingredient("co-trimoxazole"), severity: .moderate, note: "سبترين مع دواء الضغط يرفع البوتاسيوم لدى كبار السن."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "كلاهما يبطئ القلب؛ يُراقَب النبض والدوخة."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.cardiacGlycoside), severity: .moderate, note: "كلاهما يبطئ القلب؛ يُراقَب النبض والدوخة."),
        Rule(a: .drugClass(.betaBlocker), b: .ingredient("clonidine"), severity: .moderate, note: "إيقاف الكلونيدين فجأة مع حاصر بيتا يرفع الضغط بشدة؛ لا يُوقف أيٌّ منهما دون الطبيب."),
        Rule(a: .drugClass(.nonDihydropyridineCCB), b: .drugClass(.cardiacGlycoside), severity: .moderate, note: "يرفع تركيز الديجوكسين ويبطئ القلب؛ يُراقَب النبض."),
        Rule(a: .drugClass(.nonDihydropyridineCCB), b: .ingredient("simvastatin"), severity: .moderate, note: "يرفع تركيز سيمفاستاتين؛ تُحدَّد الجرعة بـ١٠ ملغ."),
        Rule(a: .drugClass(.nonDihydropyridineCCB), b: .ingredient("atorvastatin"), severity: .moderate, note: "يرفع تركيز الستاتين؛ راقب ألم العضلات."),
        Rule(a: .drugClass(.diuretic), b: .drugClass(.cardiacGlycoside), severity: .moderate, note: "نقص البوتاسيوم من المدرّ يزيد سمية الديجوكسين؛ يُراقَب البوتاسيوم."),
        Rule(a: .drugClass(.statin), b: .drugClass(.macrolide), severity: .moderate, note: "المضاد الحيوي يرفع تركيز الستاتين؛ راقب ألم العضلات أو أوقف الستاتين مؤقتاً بإشراف الطبيب."),
        Rule(a: .drugClass(.statin), b: .drugClass(.antifungal), severity: .moderate, note: "مضاد الفطريات يرفع تركيز الستاتين؛ راقب ألم العضلات."),
        Rule(a: .drugClass(.statin), b: .drugClass(.fibrate), severity: .moderate, note: "الجمع يزيد خطر التهاب العضلات؛ يُراقَب الألم العضلي والبول الداكن."),
        Rule(a: .drugClass(.statin), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "أميودارون يرفع تركيز الستاتين؛ تُحدَّد جرعة سيمفاستاتين بـ٢٠ ملغ."),
        Rule(a: .drugClass(.statin), b: .ingredient("colchicine"), severity: .moderate, note: "الجمع يزيد خطر اعتلال العضلات."),
        Rule(a: .drugClass(.sulfonylurea), b: .drugClass(.antifungal), severity: .moderate, note: "مضاد الفطريات يرفع تأثير خافض السكر؛ راقب هبوط السكر."),
        Rule(a: .drugClass(.sulfonylurea), b: .ingredient("co-trimoxazole"), severity: .moderate, note: "سبترين يزيد خطر هبوط السكر مع خافض السكر."),
        Rule(a: .drugClass(.sulfonylurea), b: .drugClass(.fluoroquinolone), severity: .moderate, note: "المضاد الحيوي قد يسبب اضطراب السكر صعوداً وهبوطاً؛ يُقاس السكر أكثر خلال العلاج."),
        Rule(a: .drugClass(.insulin), b: .drugClass(.fluoroquinolone), severity: .moderate, note: "المضاد الحيوي قد يسبب اضطراب السكر صعوداً وهبوطاً؛ يُقاس السكر أكثر خلال العلاج."),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.corticosteroid), severity: .moderate, note: "الجمع يرفع خطر تمزق الأوتار لدى كبار السن."),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب."),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.mineral), severity: .moderate, note: "المعادن تمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.fluoroquinolone), b: .drugClass(.antacid), severity: .moderate, note: "مضاد الحموضة يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.macrolide), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب."),
        Rule(a: .drugClass(.macrolide), b: .drugClass(.cardiacGlycoside), severity: .moderate, note: "المضاد الحيوي يرفع تركيز الديجوكسين؛ راقب الغثيان وبطء النبض."),
        Rule(a: .drugClass(.macrolide), b: .ingredient("domperidone"), severity: .moderate, note: "كلاهما يطيل فترة QT؛ يُفضَّل بديل للغثيان خلال المضاد الحيوي."),
        Rule(a: .drugClass(.macrolide), b: .ingredient("carbamazepine"), severity: .moderate, note: "المضاد الحيوي يرفع تركيز تغريتول إلى حد السمية."),
        Rule(a: .drugClass(.antifungal), b: .drugClass(.benzodiazepine), severity: .moderate, note: "مضاد الفطريات يرفع تركيز المهدئ ويزيد النعاس."),
        Rule(a: .drugClass(.antifungal), b: .ingredient("domperidone"), severity: .moderate, note: "كلاهما يطيل فترة QT؛ يُفضَّل بديل للغثيان."),
        Rule(a: .drugClass(.antifungal), b: .ingredient("carbamazepine"), severity: .moderate, note: "مضاد الفطريات يرفع تركيز تغريتول."),
        Rule(a: .drugClass(.tetracycline), b: .drugClass(.calcium), severity: .moderate, note: "الكالسيوم يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.tetracycline), b: .drugClass(.iron), severity: .moderate, note: "الحديد يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.tetracycline), b: .drugClass(.mineral), severity: .moderate, note: "المعادن تمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.tetracycline), b: .drugClass(.antacid), severity: .moderate, note: "مضاد الحموضة يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.bisphosphonate), b: .drugClass(.calcium), severity: .moderate, note: "الكالسيوم يمنع امتصاص دواء العظام؛ يُؤخذ دواء العظام على الريق ويُفصل ساعتين على الأقل.", gapHours: 2),
        Rule(a: .drugClass(.bisphosphonate), b: .drugClass(.iron), severity: .moderate, note: "الحديد يمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.", gapHours: 2),
        Rule(a: .drugClass(.bisphosphonate), b: .drugClass(.mineral), severity: .moderate, note: "المعادن تمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.", gapHours: 2),
        Rule(a: .drugClass(.bisphosphonate), b: .drugClass(.antacid), severity: .moderate, note: "مضاد الحموضة يمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.", gapHours: 2),
        Rule(a: .drugClass(.opioid), b: .drugClass(.gabapentinoid), severity: .moderate, note: "الجمع يزيد النعاس وتثبيط التنفس؛ تُخفَّض الجرعات لدى كبار السن."),
        Rule(a: .drugClass(.opioid), b: .drugClass(.antipsychotic), severity: .moderate, note: "الجمع يزيد النعاس الشديد وخطر السقوط."),
        Rule(a: .drugClass(.opioid), b: .drugClass(.firstGenAntihistamine), severity: .moderate, note: "الجمع يزيد النعاس الشديد والإمساك والتشوش."),
        Rule(a: .ingredient("tramadol"), b: .drugClass(.ssri), severity: .moderate, note: "ترامادول مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين والتشنجات."),
        Rule(a: .ingredient("tramadol"), b: .drugClass(.snri), severity: .moderate, note: "ترامادول مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين والتشنجات."),
        Rule(a: .drugClass(.ssri), b: .drugClass(.triptan), severity: .moderate, note: "خطر متلازمة السيروتونين؛ راقب التعرّق والرجفة وتسارع النبض."),
        Rule(a: .drugClass(.snri), b: .drugClass(.triptan), severity: .moderate, note: "خطر متلازمة السيروتونين؛ راقب التعرّق والرجفة وتسارع النبض."),
        Rule(a: .drugClass(.ssri), b: .drugClass(.tricyclic), severity: .moderate, note: "مضادا اكتئاب معاً يرفعان خطر متلازمة السيروتونين؛ لا يُجمعان إلا بخطة من الطبيب."),
        Rule(a: .drugClass(.ssri), b: .drugClass(.snri), severity: .moderate, note: "مضادا اكتئاب معاً يرفعان خطر متلازمة السيروتونين؛ لا يُجمعان إلا بخطة من الطبيب."),
        Rule(a: .drugClass(.ssri), b: .ingredient("dextromethorphan"), severity: .moderate, note: "دواء الكحة مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين."),
        Rule(a: .drugClass(.nmdaAntagonist), b: .ingredient("dextromethorphan"), severity: .moderate, note: "دواء الكحة يعمل بآلية الميمانتين نفسها ويزيد الدوخة والتشوش؛ يُختار شراب كحة آخر."),
        Rule(a: .drugClass(.tricyclic), b: .drugClass(.benzodiazepine), severity: .moderate, note: "الجمع يزيد النعاس والتشوش وخطر السقوط."),
        Rule(a: .drugClass(.tricyclic), b: .drugClass(.firstGenAntihistamine), severity: .moderate, note: "كلاهما مضاد للكولين؛ جفاف الفم والإمساك واحتباس البول والتشوش."),
        Rule(a: .drugClass(.tricyclic), b: .drugClass(.anticholinergic), severity: .moderate, note: "كلاهما مضاد للكولين؛ جفاف الفم والإمساك واحتباس البول والتشوش."),
        Rule(a: .drugClass(.tricyclic), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب."),
        Rule(a: .drugClass(.antipsychotic), b: .drugClass(.levodopa), severity: .moderate, note: "مضاد الذهان يُضعف دواء باركنسون ويزيد التيبّس؛ يُراجع طبيب الأعصاب."),
        Rule(a: .drugClass(.antipsychotic), b: .drugClass(.dopamineAgonist), severity: .moderate, note: "مضاد الذهان يُضعف دواء باركنسون ويزيد التيبّس؛ يُراجع طبيب الأعصاب."),
        Rule(a: .drugClass(.antipsychotic), b: .drugClass(.benzodiazepine), severity: .moderate, note: "الجمع يزيد النعاس الشديد وخطر السقوط."),
        Rule(a: .drugClass(.antipsychotic), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب."),
        Rule(a: .drugClass(.antipsychotic), b: .ingredient("metoclopramide"), severity: .moderate, note: "كلاهما يسبب حركات لا إرادية وتيبّساً؛ يُفضَّل بديل للغثيان."),
        Rule(a: .drugClass(.levodopa), b: .ingredient("metoclopramide"), severity: .moderate, note: "بريمبران يُضعف دواء باركنسون؛ يُفضَّل دومبيريدون أو بديل آخر."),
        Rule(a: .drugClass(.anticholinergic), b: .drugClass(.firstGenAntihistamine), severity: .moderate, note: "كلاهما مضاد للكولين؛ يتضاعف الإمساك واحتباس البول والتشوش."),
        Rule(a: .drugClass(.zDrug), b: .drugClass(.benzodiazepine), severity: .moderate, note: "منوّم مع مهدئ: نعاس نهاري شديد وخطر السقوط."),
        Rule(a: .drugClass(.gabapentinoid), b: .drugClass(.benzodiazepine), severity: .moderate, note: "الجمع يزيد النعاس والدوخة وخطر السقوط."),
        Rule(a: .drugClass(.cardiacGlycoside), b: .drugClass(.antiarrhythmic), severity: .moderate, note: "أميودارون يرفع تركيز الديجوكسين؛ تُخفَّض جرعة الديجوكسين إلى النصف غالباً."),
        Rule(a: .drugClass(.alphaBlocker), b: .drugClass(.pde5Inhibitor), severity: .moderate, note: "هبوط الضغط عند الوقوف؛ يُفصل بينهما ٤ ساعات على الأقل.", gapHours: 4),
        Rule(a: .drugClass(.antigout), b: .drugClass(.anticoagulant), severity: .moderate, note: "ألوبيورينول يرفع تأثير الوارفارين؛ يُفحص INR عند البدء."),
        Rule(a: .drugClass(.glp1Agonist), b: .drugClass(.insulin), severity: .moderate, note: "الجمع يزيد خطر هبوط السكر؛ تُخفَّض جرعة الأنسولين غالباً عند البدء."),
        Rule(a: .drugClass(.glp1Agonist), b: .drugClass(.sulfonylurea), severity: .moderate, note: "الجمع يزيد خطر هبوط السكر؛ تُخفَّض جرعة السلفونيل يوريا غالباً."),
        Rule(a: .drugClass(.sglt2Inhibitor), b: .drugClass(.diuretic), severity: .moderate, note: "كلاهما يُفقد السوائل؛ خطر الجفاف وهبوط الضغط لدى كبار السن."),

        // خفيفة: يُكتفى بفاصل زمني أو مراقبة بسيطة.
        Rule(a: .drugClass(.thyroid), b: .drugClass(.mineral), severity: .mild, note: "المعادن تقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.", gapHours: 4),
        Rule(a: .drugClass(.thyroid), b: .drugClass(.antacid), severity: .mild, note: "مضاد الحموضة يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.", gapHours: 4),
        Rule(a: .drugClass(.thyroid), b: .drugClass(.h2Blocker), severity: .mild, note: "قد يقل امتصاص هرمون الغدة؛ يُراقَب تحليل الغدة."),
        Rule(a: .drugClass(.calcium), b: .drugClass(.mineral), severity: .mild, note: "يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.iron), b: .drugClass(.mineral), severity: .mild, note: "يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.iron), b: .drugClass(.antacid), severity: .mild, note: "مضاد الحموضة يقلل امتصاص الحديد؛ يُفصل بينهما ساعتين.", gapHours: 2),
        Rule(a: .drugClass(.iron), b: .drugClass(.protonPumpInhibitor), severity: .mild, note: "قلة حموضة المعدة تقلل امتصاص الحديد؛ يُراقَب تحليل الدم."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.omega3), severity: .mild, note: "زيت السمك يزيد النزيف قليلاً مع مضاد التخثر؛ راقب الكدمات."),
        Rule(a: .drugClass(.anticoagulant), b: .drugClass(.corticosteroid), severity: .mild, note: "الكورتيزون قد يرفع خطر نزيف المعدة مع مضاد التخثر."),
        Rule(a: .drugClass(.antiplatelet), b: .drugClass(.corticosteroid), severity: .mild, note: "الكورتيزون يزيد تهيج المعدة مع مضاد الصفائح؛ يُؤخذان مع الأكل."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.bronchodilator), severity: .mild, note: "حاصر بيتا قد يُضعف مفعول بخاخ الربو؛ يُفضَّل حاصر بيتا انتقائي."),
        Rule(a: .drugClass(.betaBlocker), b: .drugClass(.decongestant), severity: .mild, note: "مزيل الاحتقان يرفع الضغط ويعاكس دواء الضغط."),
        Rule(a: .drugClass(.dihydropyridineCCB), b: .ingredient("simvastatin"), severity: .mild, note: "أملوديبين يرفع تركيز سيمفاستاتين؛ تُحدَّد الجرعة بـ٢٠ ملغ."),
        Rule(a: .drugClass(.dihydropyridineCCB), b: .drugClass(.alphaBlocker), severity: .mild, note: "دوخة عند الوقوف في بداية العلاج؛ انهض ببطء."),
        Rule(a: .drugClass(.diuretic), b: .drugClass(.corticosteroid), severity: .mild, note: "كلاهما يخفض البوتاسيوم؛ يُراقَب بالتحليل."),
        Rule(a: .drugClass(.corticosteroid), b: .drugClass(.sulfonylurea), severity: .mild, note: "الكورتيزون يرفع السكر ويُضعف خافض السكر؛ يُقاس السكر أكثر."),
        Rule(a: .drugClass(.corticosteroid), b: .drugClass(.insulin), severity: .mild, note: "الكورتيزون يرفع السكر؛ قد تحتاج جرعة الأنسولين تعديلاً."),
        Rule(a: .drugClass(.corticosteroid), b: .drugClass(.biguanide), severity: .mild, note: "الكورتيزون يرفع السكر؛ يُقاس السكر أكثر خلال العلاج."),
        Rule(a: .drugClass(.dpp4Inhibitor), b: .drugClass(.sulfonylurea), severity: .mild, note: "الجمع يزيد خطر هبوط السكر قليلاً؛ لا تفوّت الوجبات."),
        Rule(a: .drugClass(.sglt2Inhibitor), b: .drugClass(.insulin), severity: .mild, note: "الجمع قد يزيد هبوط السكر؛ يُراقَب."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.sglt2Inhibitor), severity: .mild, note: "كلاهما يُجهد الكلى عند الجفاف؛ اشرب ماءً كافياً."),
        Rule(a: .drugClass(.nsaid), b: .drugClass(.bisphosphonate), severity: .mild, note: "كلاهما يهيّج المريء والمعدة؛ راقب حرقة الصدر."),
        Rule(a: .drugClass(.cardiacGlycoside), b: .drugClass(.potassiumSparingDiuretic), severity: .mild, note: "سبيرونولاكتون يرفع تركيز الديجوكسين قليلاً؛ يُراقَب."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.antipsychotic), severity: .mild, note: "قد يزيد الحركات اللاإرادية؛ يُراقَب."),
        Rule(a: .drugClass(.cholinesteraseInhibitor), b: .drugClass(.nsaid), severity: .mild, note: "كلاهما يهيّج المعدة؛ يُؤخذ المسكّن مع الأكل."),
        Rule(a: .drugClass(.anticonvulsant), b: .drugClass(.benzodiazepine), severity: .mild, note: "الجمع يزيد النعاس والدوخة."),
        Rule(a: .ingredient("methotrexate"), b: .drugClass(.penicillin), severity: .mild, note: "البنسلين يبطئ التخلص من الميثوتريكسات؛ يُراقَب."),
        Rule(a: .drugClass(.laxative), b: .drugClass(.diuretic), severity: .mild, note: "الإفراط في الملين مع المدرّ يخفض البوتاسيوم؛ لا تزد الجرعة دون الطبيب."),
    ]

    // MARK: - البطاقات

    static let entries: [DrugEntry] = [
        DrugEntry(ingredient: "بيسوبرولول", latinIngredient: "bisoprolol", brands: ["كونكور", "concor", "bisoprolol", "بيسوبرولول"], drugClass: .betaBlocker, timing: .morning, defaultInstruction: .none,
                  patientTip: "خذها صباحاً مع كوب ماء، في الوقت نفسه كل يوم.", caregiverNote: "حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض."),
        DrugEntry(ingredient: "باراسيتامول", latinIngredient: "paracetamol", brands: ["بنادول", "panadol", "فيفادول", "fevadol", "ادول", "adol", "باراسيتامول", "paracetamol", "تايلينول", "tylenol"], drugClass: .analgesic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كامل، واترك ٦ ساعات بين الجرعات.", caregiverNote: "الحد الأقصى ٣ غرام يومياً لكبار السن."),
        DrugEntry(ingredient: "إيبوبروفين", latinIngredient: "ibuprofen", brands: ["بروفين", "brufen", "ادفيل", "advil", "ايبوبروفين", "ibuprofen", "نوروفين", "nurofen"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مباشرة حتى لا تؤلمك معدتك.", caregiverNote: "يُتجنب مع أمراض الكلى والقلب ومضادات التخثر."),
        DrugEntry(ingredient: "أسبرين", latinIngredient: "aspirin", brands: ["اسبرين", "aspirin", "جوسبرين", "jusprin", "اسبوكيد", "aspocid"], drugClass: .antiplatelet, timing: .evening, defaultInstruction: .withFood,
                  patientTip: "بعد العشاء مع كوب ماء.", caregiverNote: "مضاد صفائح بجرعة وقائية؛ يُراقَب النزيف."),
        DrugEntry(ingredient: "كلوبيدوغريل", latinIngredient: "clopidogrel", brands: ["بلافيكس", "plavix", "كلوبيدوغريل", "clopidogrel"], drugClass: .antiplatelet, timing: .morning, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل صباح مع كوب ماء.", caregiverNote: "يُضعفه الأوميبرازول؛ لا يُوقف قبل أي عملية دون الطبيب."),
        DrugEntry(ingredient: "وارفارين", latinIngredient: "warfarin", brands: ["وارفارين", "warfarin", "كومادين", "coumadin", "مارفان", "marevan"], drugClass: .anticoagulant, timing: .evening, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل مساء، ولا تغيّر كمية الخضار الورقية فجأة.", caregiverNote: "يتطلب فحص INR دورياً؛ تداخلات كثيرة."),
        DrugEntry(ingredient: "أتورفاستاتين", latinIngredient: "atorvastatin", brands: ["ليبيتور", "lipitor", "اتورفاستاتين", "atorvastatin", "اتور", "ator"], drugClass: .statin, timing: .evening, defaultInstruction: .none,
                  patientTip: "بعد العشاء أو قبل النوم مع كوب ماء.", caregiverNote: "يُراقَب ألم العضلات ووظائف الكبد."),
        DrugEntry(ingredient: "سيمفاستاتين", latinIngredient: "simvastatin", brands: ["زوكور", "zocor", "سيمفاستاتين", "simvastatin"], drugClass: .statin, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم مباشرة مع كوب ماء.", caregiverNote: "أفضل مفعول ليلاً؛ يُتجنب عصير الجريب فروت."),
        DrugEntry(ingredient: "روسوفاستاتين", latinIngredient: "rosuvastatin", brands: ["كريستور", "crestor", "روسوفاستاتين", "rosuvastatin"], drugClass: .statin, timing: .evening, defaultInstruction: .none,
                  patientTip: "في المساء مع كوب ماء.", caregiverNote: "يُراقَب ألم العضلات."),
        DrugEntry(ingredient: "ميتفورمين", latinIngredient: "metformin", brands: ["جلوكوفاج", "glucophage", "ميتفورمين", "metformin", "سيدوفاج", "cidophage"], drugClass: .biguanide, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل حتى لا تؤلمك معدتك.", caregiverNote: "يُوقف مؤقتاً قبل الصبغة الإشعاعية؛ يُراقَب فيتامين ب١٢."),
        DrugEntry(ingredient: "غليكلازيد", latinIngredient: "gliclazide", brands: ["ديامكرون", "diamicron", "غليكلازيد", "جليكلازيد", "gliclazide"], drugClass: .sulfonylurea, timing: .morning, defaultInstruction: .beforeFood,
                  patientTip: "قبل الإفطار، ولا تتركها دون أكل بعدها.", caregiverNote: "خطر هبوط السكر إن فاتت الوجبة."),
        DrugEntry(ingredient: "غليبنكلاميد", latinIngredient: "glibenclamide", brands: ["داونيل", "daonil", "غليبنكلاميد", "glibenclamide"], drugClass: .sulfonylurea, timing: .morning, defaultInstruction: .beforeFood,
                  patientTip: "قبل الإفطار، ولا تتركها دون أكل بعدها.", caregiverNote: "غير مفضَّل لكبار السن لخطر هبوط السكر الطويل."),
        DrugEntry(ingredient: "أنسولين", latinIngredient: "insulin", brands: ["انسولين", "insulin", "لانتوس", "lantus", "نوفورابيد", "novorapid", "ميكستارد", "mixtard", "تريسيبا", "tresiba"], drugClass: .insulin, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بربع ساعة، وتأكد أن الوجبة جاهزة.", caregiverNote: "دواء حرج؛ يُراقَب السكر قبل كل جرعة."),
        DrugEntry(ingredient: "أوميبرازول", latinIngredient: "omeprazole", brands: ["لوسيك", "losec", "اوميبرازول", "omeprazole", "ريسك", "risek", "اوميز", "omez"], drugClass: .protonPumpInhibitor, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "قبل الإفطار بنصف ساعة على معدة فارغة.", caregiverNote: "الاستخدام الطويل يقلل المغنيسيوم وب١٢."),
        DrugEntry(ingredient: "إيزوميبرازول", latinIngredient: "esomeprazole", brands: ["نيكسيوم", "nexium", "ايزوميبرازول", "esomeprazole"], drugClass: .protonPumpInhibitor, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "قبل الإفطار بنصف ساعة على معدة فارغة.", caregiverNote: "الاستخدام الطويل يقلل المغنيسيوم وب١٢."),
        DrugEntry(ingredient: "بانتوبرازول", latinIngredient: "pantoprazole", brands: ["بانتوزول", "pantozol", "بانتوبرازول", "pantoprazole", "كونترولوك", "controloc"], drugClass: .protonPumpInhibitor, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "قبل الإفطار بنصف ساعة على معدة فارغة.", caregiverNote: "البديل الأأمن مع كلوبيدوغريل."),
        DrugEntry(ingredient: "دونيبيزيل", latinIngredient: "donepezil", brands: ["اريسبت", "aricept", "دونيبيزيل", "donepezil"], drugClass: .cholinesteraseInhibitor, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم مباشرة مع كوب ماء.", caregiverNote: "يُراقَب النبض البطيء والغثيان أول أسبوعين؛ إن سبب أحلاماً مزعجة يُنقل إلى الصباح."),
        DrugEntry(ingredient: "ريفاستيغمين", latinIngredient: "rivastigmine", brands: ["اكسيلون", "exelon", "ريفاستيغمين", "rivastigmine"], drugClass: .cholinesteraseInhibitor, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار ومع العشاء.", caregiverNote: "اللصقة تُبدَّل يومياً في مكان مختلف؛ الغثيان شائع مع الأقراص."),
        DrugEntry(ingredient: "ميمانتين", latinIngredient: "memantine", brands: ["ابيكسا", "ebixa", "ميمانتين", "memantine"], drugClass: .nmdaAntagonist, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم مع كوب ماء.", caregiverNote: "يُعدَّل مع ضعف الكلى؛ آمن مع دونيبيزيل."),
        DrugEntry(ingredient: "ليفوثيروكسين", latinIngredient: "levothyroxine", brands: ["يوثيروكس", "euthyrox", "التروكسين", "eltroxin", "ليفوثيروكسين", "levothyroxine", "ثيروكسين", "thyroxine"], drugClass: .thyroid, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "على الريق أول ما تصحو، وانتظر نصف ساعة قبل الإفطار.", caregiverNote: "يُفصل ٤ ساعات عن الكالسيوم والحديد."),
        DrugEntry(ingredient: "كالسيوم", latinIngredient: "calcium", brands: ["كالسيوم", "calcium", "كالترات", "caltrate", "اوستيوكير", "osteocare", "كالدي", "cal-d"], drugClass: .calcium, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، ويُفضَّل مع الغداء.", caregiverNote: "يُفصل عن هرمون الغدة والحديد والمضادات الحيوية."),
        DrugEntry(ingredient: "حديد", latinIngredient: "iron", brands: ["حديد", "iron", "فيروجلوبين", "feroglobin", "فيروز", "ferrous", "هيموتون", "haemoton"], drugClass: .iron, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "مع كوب عصير برتقال، بعيداً عن الشاي والحليب.", caregiverNote: "يسوّد البراز؛ قد يسبب إمساكاً."),
        DrugEntry(ingredient: "فيتامين د", latinIngredient: "vitamin d", brands: ["فيتامين د", "vitamin d", "d3", "د3", "كوليكالسيفيرول", "cholecalciferol"], drugClass: .vitaminD, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع وجبة فيها دهون حتى يُمتص جيداً.", caregiverNote: "يُراقَب مستوى الدم كل ٦ أشهر."),
        DrugEntry(ingredient: "أوميغا ٣", latinIngredient: "omega 3", brands: ["اوميغا", "omega", "زيت السمك", "fish oil"], drugClass: .omega3, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل حتى لا يسبب طعماً مزعجاً.", caregiverNote: "قد يزيد النزيف قليلاً مع مضادات التخثر."),
        DrugEntry(ingredient: "أملوديبين", latinIngredient: "amlodipine", brands: ["نورفاسك", "norvasc", "املوديبين", "amlodipine", "املور", "amlor"], drugClass: .dihydropyridineCCB, timing: .evening, defaultInstruction: .none,
                  patientTip: "في المساء مع كوب ماء، في الوقت نفسه كل يوم.", caregiverNote: "تورّم الكاحل شائع؛ يُراقَب الضغط."),
        DrugEntry(ingredient: "فيراباميل", latinIngredient: "verapamil", brands: ["ايزوبتين", "isoptin", "فيراباميل", "verapamil"], drugClass: .nonDihydropyridineCCB, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "يبطئ القلب؛ لا يُجمع مع حاصرات بيتا."),
        DrugEntry(ingredient: "ديلتيازيم", latinIngredient: "diltiazem", brands: ["ديلتيازيم", "diltiazem", "تيلديم", "tildiem"], drugClass: .nonDihydropyridineCCB, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يبطئ القلب؛ لا يُجمع مع حاصرات بيتا."),
        DrugEntry(ingredient: "ليسينوبريل", latinIngredient: "lisinopril", brands: ["زيستريل", "zestril", "ليسينوبريل", "lisinopril"], drugClass: .aceInhibitor, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "السعال الجاف أثر شائع؛ يُراقَب البوتاسيوم."),
        DrugEntry(ingredient: "بيريندوبريل", latinIngredient: "perindopril", brands: ["كوفرسيل", "coversyl", "بيريندوبريل", "perindopril"], drugClass: .aceInhibitor, timing: .morning, defaultInstruction: .beforeFood,
                  patientTip: "قبل الإفطار مع كوب ماء.", caregiverNote: "يُؤخذ قبل الأكل لامتصاص أفضل."),
        DrugEntry(ingredient: "راميبريل", latinIngredient: "ramipril", brands: ["تريتاس", "tritace", "راميبريل", "ramipril"], drugClass: .aceInhibitor, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "فالسارتان", latinIngredient: "valsartan", brands: ["ديوفان", "diovan", "فالسارتان", "valsartan", "اكسفورج", "exforge"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "لوسارتان", latinIngredient: "losartan", brands: ["كوزار", "cozaar", "لوسارتان", "losartan"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "كانديسارتان", latinIngredient: "candesartan", brands: ["اتاكاند", "atacand", "كانديسارتان", "candesartan"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "فوروسيميد", latinIngredient: "furosemide", brands: ["لازكس", "lasix", "فوروسيميد", "furosemide"], drugClass: .diuretic, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً حتى لا يقطع نومك للحمام.", caregiverNote: "يُراقَب البوتاسيوم والجفاف والدوخة عند الوقوف."),
        DrugEntry(ingredient: "هيدروكلوروثيازيد", latinIngredient: "hydrochlorothiazide", brands: ["هيدروكلوروثيازيد", "hydrochlorothiazide", "hct", "موديوريتيك", "moduretic"], drugClass: .diuretic, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً حتى لا يقطع نومك للحمام.", caregiverNote: "يُراقَب الصوديوم والبوتاسيوم."),
        DrugEntry(ingredient: "سيرترالين", latinIngredient: "sertraline", brands: ["زولوفت", "zoloft", "سيرترالين", "sertraline", "لوسترال", "lustral"], drugClass: .ssri, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "يحتاج ٤ أسابيع للمفعول؛ يُراقَب الصوديوم لدى كبار السن."),
        DrugEntry(ingredient: "إسيتالوبرام", latinIngredient: "escitalopram", brands: ["سيبرالكس", "cipralex", "اسيتالوبرام", "escitalopram"], drugClass: .ssri, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "الحد الأقصى ١٠ ملغ بعد الـ٦٥."),
        DrugEntry(ingredient: "لورازيبام", latinIngredient: "lorazepam", brands: ["اتيفان", "ativan", "لورازيبام", "lorazepam"], drugClass: .benzodiazepine, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم فقط، ولا تقم من السرير بسرعة بعدها.", caregiverNote: "خطر السقوط والتشوش لدى كبار السن؛ أقصر مدة ممكنة."),
        DrugEntry(ingredient: "ألبرازولام", latinIngredient: "alprazolam", brands: ["زاناكس", "xanax", "البرازولام", "alprazolam"], drugClass: .benzodiazepine, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم فقط.", caregiverNote: "خطر السقوط والتشوش لدى كبار السن؛ أقصر مدة ممكنة."),
        DrugEntry(ingredient: "ديازيبام", latinIngredient: "diazepam", brands: ["فاليوم", "valium", "ديازيبام", "diazepam"], drugClass: .benzodiazepine, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم فقط.", caregiverNote: "طويل المفعول؛ غير مناسب لكبار السن."),
        DrugEntry(ingredient: "كلورفينيرامين", latinIngredient: "chlorpheniramine", brands: ["بولارامين", "polaramine", "كلورفينيرامين", "chlorpheniramine", "اليرجيكس", "allergex"], drugClass: .firstGenAntihistamine, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "يسبب النعاس؛ الأفضل مساءً.", caregiverNote: "مضاد هيستامين قديم بتأثير مضاد للكولين؛ يُفضَّل لوراتادين."),
        DrugEntry(ingredient: "ديفينهيدرامين", latinIngredient: "diphenhydramine", brands: ["بيناديل", "benadryl", "ديفينهيدرامين", "diphenhydramine"], drugClass: .firstGenAntihistamine, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "يسبب النعاس؛ الأفضل مساءً.", caregiverNote: "يُتجنب لدى مرضى الزهايمر."),
        DrugEntry(ingredient: "أوكسيبوتينين", latinIngredient: "oxybutynin", brands: ["ديتروبان", "ditropan", "اوكسيبوتينين", "oxybutynin", "يوريبان", "uripan"], drugClass: .anticholinergic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء، وأخبر طبيبك إن زاد جفاف الفم.", caregiverNote: "مضاد كولين قوي؛ يُضعف أدوية الزهايمر ويزيد التشوش."),
        DrugEntry(ingredient: "تولتيرودين", latinIngredient: "tolterodine", brands: ["ديترول", "detrol", "تولتيرودين", "tolterodine", "ديتروسيتول", "detrusitol"], drugClass: .anticholinergic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء.", caregiverNote: "مضاد كولين؛ يُضعف أدوية الزهايمر."),
        DrugEntry(ingredient: "سيبروفلوكساسين", latinIngredient: "ciprofloxacin", brands: ["سيبرو", "cipro", "سيبروفلوكساسين", "ciprofloxacin", "سيبروباي", "ciprobay"], drugClass: .fluoroquinolone, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كبير، وبعيداً عن الحليب والكالسيوم بساعتين.", caregiverNote: "خطر التهاب الأوتار لدى كبار السن؛ يُفصل عن المعادن."),
        DrugEntry(ingredient: "ليفودوبا", latinIngredient: "levodopa", brands: ["سينيميت", "sinemet", "ليفودوبا", "levodopa", "مادوبار", "madopar"], drugClass: .levodopa, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بنصف ساعة، وبعيداً عن اللحوم الكثيرة.", caregiverNote: "البروتين والحديد يقللان الامتصاص."),

        // MARK: القلب والضغط (إضافات)
        DrugEntry(ingredient: "أتينولول", latinIngredient: "atenolol", brands: ["تينورمين", "tenormin", "اتينولول", "atenolol"], drugClass: .betaBlocker, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء، في الوقت نفسه كل يوم.", caregiverNote: "حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض."),
        DrugEntry(ingredient: "ميتوبرولول", latinIngredient: "metoprolol", brands: ["بيتالوك", "betaloc", "لوبريسور", "lopressor", "ميتوبرولول", "metoprolol"], drugClass: .betaBlocker, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار، في الوقت نفسه كل يوم.", caregiverNote: "حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض."),
        DrugEntry(ingredient: "كارفيديلول", latinIngredient: "carvedilol", brands: ["ديلاتريند", "dilatrend", "كارفيد", "carvid", "كارفيديلول", "carvedilol"], drugClass: .betaBlocker, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل حتى لا يسبب دوخة.", caregiverNote: "يُؤخذ مع الطعام لتقليل هبوط الضغط عند الوقوف."),
        DrugEntry(ingredient: "بروبرانولول", latinIngredient: "propranolol", brands: ["اندرال", "inderal", "بروبرانولول", "propranolol"], drugClass: .betaBlocker, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها كل يوم مع كوب ماء.", caregiverNote: "غير انتقائي؛ يُتجنب مع الربو. لا يُوقف فجأة."),
        DrugEntry(ingredient: "نيبيفولول", latinIngredient: "nebivolol", brands: ["نيبيليت", "nebilet", "نيبيفولول", "nebivolol"], drugClass: .betaBlocker, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "حاصر بيتا؛ يُراقَب النبض."),
        DrugEntry(ingredient: "نيفيديبين", latinIngredient: "nifedipine", brands: ["ادالات", "adalat", "نيفيديبين", "nifedipine", "ايبيلات", "epilat"], drugClass: .dihydropyridineCCB, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء، ولا تمضغ القرص الممتد.", caregiverNote: "يُتجنب عصير الجريب فروت؛ تورّم الكاحل شائع."),
        DrugEntry(ingredient: "فيلوديبين", latinIngredient: "felodipine", brands: ["بلينديل", "plendil", "فيلوديبين", "felodipine"], drugClass: .dihydropyridineCCB, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "صباحاً على الريق أو مع وجبة خفيفة.", caregiverNote: "يُتجنب عصير الجريب فروت."),
        DrugEntry(ingredient: "ليركانيديبين", latinIngredient: "lercanidipine", brands: ["زانيديب", "zanidip", "ليركانيديبين", "lercanidipine"], drugClass: .dihydropyridineCCB, timing: .morning, defaultInstruction: .beforeFood,
                  patientTip: "قبل الإفطار بربع ساعة.", caregiverNote: "يُؤخذ قبل الأكل؛ الدهون ترفع امتصاصه."),
        DrugEntry(ingredient: "كابتوبريل", latinIngredient: "captopril", brands: ["كابوتين", "capoten", "كابتوبريل", "captopril"], drugClass: .aceInhibitor, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بساعة مع كوب ماء.", caregiverNote: "قصير المفعول؛ السعال الجاف أثر شائع."),
        DrugEntry(ingredient: "إنالابريل", latinIngredient: "enalapril", brands: ["رينيتك", "renitec", "فازوتك", "vasotec", "انالابريل", "enalapril"], drugClass: .aceInhibitor, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "تيلميسارتان", latinIngredient: "telmisartan", brands: ["ميكارديس", "micardis", "تيلميسارتان", "telmisartan"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "أولميسارتان", latinIngredient: "olmesartan", brands: ["اولميتك", "olmetec", "بينيكار", "benicar", "اولميسارتان", "olmesartan"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى؛ إسهال مزمن نادر."),
        DrugEntry(ingredient: "إربيسارتان", latinIngredient: "irbesartan", brands: ["ابروفيل", "aprovel", "اربيسارتان", "irbesartan"], drugClass: .arb, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُراقَب البوتاسيوم ووظائف الكلى."),
        DrugEntry(ingredient: "ساكوبيتريل/فالسارتان", latinIngredient: "sacubitril-valsartan", brands: ["انتريستو", "entresto", "ساكوبيتريل", "sacubitril"], drugClass: .arb, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مرتين يومياً، صباحاً ومساءً.", caregiverNote: "لا يُجمع مع مثبطات الإنزيم المحوّل؛ فاصل ٣٦ ساعة عند التبديل."),
        DrugEntry(ingredient: "إنداباميد", latinIngredient: "indapamide", brands: ["ناتريلكس", "natrilix", "انداباميد", "indapamide"], drugClass: .diuretic, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً حتى لا يقطع نومك للحمام.", caregiverNote: "يُراقَب الصوديوم والبوتاسيوم."),
        DrugEntry(ingredient: "تورسيميد", latinIngredient: "torsemide", brands: ["تورسيميد", "torsemide", "torasemide", "ديوفر", "diuver"], drugClass: .diuretic, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً حتى لا يقطع نومك للحمام.", caregiverNote: "مدرّ قوي؛ يُراقَب الوزن والجفاف."),
        DrugEntry(ingredient: "سبيرونولاكتون", latinIngredient: "spironolactone", brands: ["الداكتون", "aldactone", "سبيرونولاكتون", "spironolactone"], drugClass: .potassiumSparingDiuretic, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "يرفع البوتاسيوم؛ يُراقَب بالتحليل خاصة مع أدوية الضغط."),
        DrugEntry(ingredient: "أميلورايد", latinIngredient: "amiloride", brands: ["اميلورايد", "amiloride", "ميدامور", "midamor"], drugClass: .potassiumSparingDiuretic, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "يرفع البوتاسيوم؛ يُراقَب بالتحليل."),
        DrugEntry(ingredient: "كلونيدين", latinIngredient: "clonidine", brands: ["كاتابريس", "catapres", "كلونيدين", "clonidine"], drugClass: .otherAntihypertensive, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها كل يوم، ولا تتوقف فجأة.", caregiverNote: "الإيقاف المفاجئ يرفع الضغط بشدة؛ يسبب النعاس وجفاف الفم."),
        DrugEntry(ingredient: "ميثيل دوبا", latinIngredient: "methyldopa", brands: ["الدوميت", "aldomet", "ميثيل دوبا", "methyldopa"], drugClass: .otherAntihypertensive, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها كل يوم.", caregiverNote: "يسبب النعاس؛ يُراقَب الكبد."),
        DrugEntry(ingredient: "هيدرالازين", latinIngredient: "hydralazine", brands: ["ابريزولين", "apresoline", "هيدرالازين", "hydralazine"], drugClass: .otherAntihypertensive, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل في الأوقات نفسها.", caregiverNote: "قد يسبب تسارع النبض والصداع."),
        DrugEntry(ingredient: "دوكسازوسين", latinIngredient: "doxazosin", brands: ["كاردورا", "cardura", "دوكسازوسين", "doxazosin"], drugClass: .alphaBlocker, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم، وانهض من السرير ببطء.", caregiverNote: "هبوط الضغط عند الوقوف خاصة أول جرعة."),
        DrugEntry(ingredient: "ديجوكسين", latinIngredient: "digoxin", brands: ["لانوكسين", "lanoxin", "ديجوكسين", "digoxin"], drugClass: .cardiacGlycoside, timing: .morning, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل صباح؛ أخبرنا إن شعرت بغثيان أو رأيت هالات.", caregiverNote: "هامش أمان ضيق؛ يُراقَب النبض (لا يُعطى إن كان أقل من ٦٠) والبوتاسيوم."),
        DrugEntry(ingredient: "أميودارون", latinIngredient: "amiodarone", brands: ["كوردارون", "cordarone", "اميودارون", "amiodarone"], drugClass: .antiarrhythmic, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار، وتجنّب الشمس المباشرة.", caregiverNote: "تداخلات كثيرة؛ تُراقَب الغدة الدرقية والكبد والرئة."),
        DrugEntry(ingredient: "إيزوسوربيد", latinIngredient: "isosorbide", brands: ["ايزورديل", "isordil", "ايزوسوربيد", "isosorbide", "ايمدور", "imdur", "مونوكيت", "monoket"], drugClass: .nitrate, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً، وقد يسبب صداعاً خفيفاً في البداية.", caregiverNote: "لا يُجمع أبداً مع أدوية الضعف الجنسي."),
        DrugEntry(ingredient: "نيتروغليسرين", latinIngredient: "nitroglycerin", brands: ["نيتروغليسرين", "نيتروجليسرين", "nitroglycerin", "نيتروليجوال", "nitrolingual", "انجيسيد", "angised"], drugClass: .nitrate, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "تحت اللسان عند ألم الصدر، واجلس قبل أخذها.", caregiverNote: "إن لم يزل الألم بعد جرعتين خلال ١٠ دقائق يُطلب الإسعاف."),
        DrugEntry(ingredient: "سيلدينافيل", latinIngredient: "sildenafil", brands: ["فياجرا", "viagra", "سيلدينافيل", "sildenafil"], drugClass: .pde5Inhibitor, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "قبل الحاجة بساعة، وليس مع النيترات أبداً.", caregiverNote: "ممنوع مع النيترات؛ حذر مع حاصرات ألفا."),
        DrugEntry(ingredient: "تادالافيل", latinIngredient: "tadalafil", brands: ["سياليس", "cialis", "تادالافيل", "tadalafil"], drugClass: .pde5Inhibitor, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم إن كان يومياً.", caregiverNote: "ممنوع مع النيترات؛ يُستخدم أيضاً للبروستاتا."),
        DrugEntry(ingredient: "إيفابرادين", latinIngredient: "ivabradine", brands: ["بروكورالان", "procoralan", "ايفابرادين", "ivabradine"], drugClass: .otherCardiac, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار ومع العشاء.", caregiverNote: "يبطئ النبض؛ قد يسبب ومضات ضوئية في الرؤية."),
        DrugEntry(ingredient: "تريميتازيدين", latinIngredient: "trimetazidine", brands: ["فاستاريل", "vastarel", "تريميتازيدين", "trimetazidine"], drugClass: .otherCardiac, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "قد يسبب أعراض باركنسون لدى كبار السن؛ يُراقَب الرجفان."),
        DrugEntry(ingredient: "تيكاغريلور", latinIngredient: "ticagrelor", brands: ["بريلينتا", "brilinta", "تيكاغريلور", "ticagrelor"], drugClass: .antiplatelet, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مرتين يومياً في الوقتين نفسيهما.", caregiverNote: "لا يُوقف دون طبيب القلب؛ ضيق النفس أثر شائع."),
        DrugEntry(ingredient: "أبيكسابان", latinIngredient: "apixaban", brands: ["اليكويس", "eliquis", "ابيكسابان", "apixaban"], drugClass: .anticoagulant, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مرتين يومياً، صباحاً ومساءً، ولا تفوّت جرعة.", caregiverNote: "مضاد تخثر حديث؛ لا يحتاج INR لكن يُراقَب النزيف ووظائف الكلى."),
        DrugEntry(ingredient: "ريفاروكسابان", latinIngredient: "rivaroxaban", brands: ["زاريلتو", "xarelto", "ريفاروكسابان", "rivaroxaban"], drugClass: .anticoagulant, timing: .evening, defaultInstruction: .withFood,
                  patientTip: "مع العشاء؛ الأكل ضروري لامتصاصه.", caregiverNote: "يجب أخذه مع الطعام؛ يُراقَب النزيف ووظائف الكلى."),
        DrugEntry(ingredient: "دابيغاتران", latinIngredient: "dabigatran", brands: ["براداكسا", "pradaxa", "دابيغاتران", "dabigatran"], drugClass: .anticoagulant, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مرتين يومياً، وابلع الكبسولة كاملة.", caregiverNote: "لا تُفتح الكبسولة؛ تُحفظ في عبوتها الأصلية."),
        DrugEntry(ingredient: "إينوكسابارين", latinIngredient: "enoxaparin", brands: ["كليكسان", "clexane", "اينوكسابارين", "enoxaparin"], drugClass: .anticoagulant, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "حقنة تحت الجلد في الوقت نفسه كل يوم.", caregiverNote: "يُراقَب النزيف ومكان الحقن؛ تُعدَّل مع ضعف الكلى."),

        // MARK: الدهون
        DrugEntry(ingredient: "برافاستاتين", latinIngredient: "pravastatin", brands: ["ليبوستات", "lipostat", "برافاستاتين", "pravastatin"], drugClass: .statin, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم مع كوب ماء.", caregiverNote: "أقل تداخلات بين الستاتينات."),
        DrugEntry(ingredient: "إيزيتيميب", latinIngredient: "ezetimibe", brands: ["ايزيترول", "ezetrol", "ايزيتيميب", "ezetimibe"], drugClass: .otherLipid, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "يُجمع غالباً مع ستاتين."),
        DrugEntry(ingredient: "فينوفايبرات", latinIngredient: "fenofibrate", brands: ["ليبانثيل", "lipanthyl", "فينوفايبرات", "fenofibrate"], drugClass: .fibrate, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع وجبة رئيسية.", caregiverNote: "خطر اعتلال العضلات مع الستاتين؛ تُراقَب الكلى."),
        DrugEntry(ingredient: "جيمفيبروزيل", latinIngredient: "gemfibrozil", brands: ["لوبيد", "lopid", "جيمفيبروزيل", "gemfibrozil"], drugClass: .fibrate, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الإفطار والعشاء بنصف ساعة.", caregiverNote: "لا يُجمع مع الستاتين إن أمكن."),

        // MARK: السكري (إضافات)
        DrugEntry(ingredient: "غليميبيرايد", latinIngredient: "glimepiride", brands: ["اماريل", "amaryl", "غليميبيرايد", "جليميبيرايد", "glimepiride"], drugClass: .sulfonylurea, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار، ولا تتركها دون أكل.", caregiverNote: "خطر هبوط السكر إن فاتت الوجبة."),
        DrugEntry(ingredient: "سيتاغليبتين", latinIngredient: "sitagliptin", brands: ["جانوفيا", "januvia", "سيتاغليبتين", "sitagliptin", "جانوميت", "janumet"], drugClass: .dpp4Inhibitor, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم مع أو بدون أكل.", caregiverNote: "آمن نسبياً لكبار السن؛ تُعدَّل مع ضعف الكلى."),
        DrugEntry(ingredient: "فيلداغليبتين", latinIngredient: "vildagliptin", brands: ["جالفس", "galvus", "فيلداغليبتين", "vildagliptin", "جالفوس ميت", "galvusmet"], drugClass: .dpp4Inhibitor, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "صباحاً ومساءً.", caregiverNote: "يُراقَب الكبد."),
        DrugEntry(ingredient: "ليناغليبتين", latinIngredient: "linagliptin", brands: ["تراجينتا", "trajenta", "ليناغليبتين", "linagliptin"], drugClass: .dpp4Inhibitor, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "لا يحتاج تعديلاً مع ضعف الكلى."),
        DrugEntry(ingredient: "إمباغليفلوزين", latinIngredient: "empagliflozin", brands: ["جارديانس", "jardiance", "امباغليفلوزين", "empagliflozin"], drugClass: .sglt2Inhibitor, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء، واشرب ماءً كافياً خلال اليوم.", caregiverNote: "التهابات بولية وجفاف؛ يُوقف عند المرض الحاد أو الصيام الطويل."),
        DrugEntry(ingredient: "داباغليفلوزين", latinIngredient: "dapagliflozin", brands: ["فورسيجا", "forxiga", "داباغليفلوزين", "dapagliflozin"], drugClass: .sglt2Inhibitor, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء، واشرب ماءً كافياً خلال اليوم.", caregiverNote: "التهابات بولية وجفاف؛ يُوقف عند المرض الحاد."),
        DrugEntry(ingredient: "سيماغلوتيد", latinIngredient: "semaglutide", brands: ["اوزمبك", "اوزيمبك", "ozempic", "ريبيلسس", "rybelsus", "سيماغلوتيد", "semaglutide"], drugClass: .glp1Agonist, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "حقنة أسبوعية في اليوم نفسه؛ تناول وجبات صغيرة.", caregiverNote: "غثيان شائع في البداية؛ يُراقَب الجفاف وهبوط السكر مع الأنسولين."),
        DrugEntry(ingredient: "ليراغلوتيد", latinIngredient: "liraglutide", brands: ["فيكتوزا", "victoza", "ساكسيندا", "saxenda", "ليراغلوتيد", "liraglutide"], drugClass: .glp1Agonist, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "حقنة يومية في الوقت نفسه.", caregiverNote: "غثيان شائع في البداية؛ يُراقَب هبوط السكر مع الأنسولين."),
        DrugEntry(ingredient: "دولاغلوتيد", latinIngredient: "dulaglutide", brands: ["تروليسيتي", "trulicity", "دولاغلوتيد", "dulaglutide"], drugClass: .glp1Agonist, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "حقنة أسبوعية في اليوم نفسه.", caregiverNote: "غثيان شائع في البداية."),
        DrugEntry(ingredient: "بيوغليتازون", latinIngredient: "pioglitazone", brands: ["اكتوس", "actos", "بيوغليتازون", "pioglitazone"], drugClass: .otherAntidiabetic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "يحبس السوائل؛ يُتجنب مع فشل القلب."),
        DrugEntry(ingredient: "أكاربوز", latinIngredient: "acarbose", brands: ["جلوكوباي", "glucobay", "اكاربوز", "acarbose"], drugClass: .otherAntidiabetic, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع أول لقمة من الوجبة.", caregiverNote: "انتفاخ وغازات شائعة؛ هبوط السكر يُعالج بالجلوكوز لا السكر العادي."),

        // MARK: المضادات الحيوية والفطريات والفيروسات
        DrugEntry(ingredient: "أموكسيسيلين", latinIngredient: "amoxicillin", brands: ["اموكسيل", "amoxil", "اموكسيسيلين", "amoxicillin", "هيكونسيل", "hiconcil"], drugClass: .penicillin, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها، وأكمل العلبة كاملة حتى لو تحسّنت.", caregiverNote: "يُسأل عن حساسية البنسلين؛ إسهال شائع."),
        DrugEntry(ingredient: "أموكسيسيلين/كلافولانيك", latinIngredient: "amoxicillin-clavulanate", brands: ["اوجمنتين", "اوغمنتين", "augmentin", "كلافوكس", "klavox", "كورام", "curam", "ميجاموكس", "megamox"], drugClass: .penicillin, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع بداية الوجبة لتخفيف اضطراب المعدة، وأكمل العلبة.", caregiverNote: "يُسأل عن حساسية البنسلين؛ إسهال شائع."),
        DrugEntry(ingredient: "أزيثروميسين", latinIngredient: "azithromycin", brands: ["زيثروماكس", "zithromax", "ازيثروميسين", "azithromycin", "زيروماكس", "azomycin"], drugClass: .macrolide, timing: .morning, defaultInstruction: .none,
                  patientTip: "مرة يومياً في الوقت نفسه لثلاثة أيام غالباً.", caregiverNote: "يطيل QT؛ حذر مع أدوية القلب."),
        DrugEntry(ingredient: "كلاريثروميسين", latinIngredient: "clarithromycin", brands: ["كلاسيد", "klacid", "كلاريثروميسين", "clarithromycin", "كلاريبيوتك", "klaribiotic"], drugClass: .macrolide, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل صباحاً ومساءً، وأكمل العلبة.", caregiverNote: "تداخلات كثيرة: الستاتين والكولشيسين والوارفارين."),
        DrugEntry(ingredient: "إريثروميسين", latinIngredient: "erythromycin", brands: ["اريثروميسين", "erythromycin", "اريثروسين", "erythrocin"], drugClass: .macrolide, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بساعة.", caregiverNote: "اضطراب المعدة شائع؛ تداخلات مع الستاتين والوارفارين."),
        DrugEntry(ingredient: "سيفالكسين", latinIngredient: "cephalexin", brands: ["كيفلكس", "keflex", "سيفالكسين", "cephalexin", "اوسبكسين", "ospexin"], drugClass: .cephalosporin, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها، وأكمل العلبة.", caregiverNote: "حذر مع حساسية البنسلين الشديدة."),
        DrugEntry(ingredient: "سيفوروكسيم", latinIngredient: "cefuroxime", brands: ["زينات", "zinnat", "سيفوروكسيم", "cefuroxime"], drugClass: .cephalosporin, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مباشرة لامتصاص أفضل.", caregiverNote: "يُؤخذ مع الطعام."),
        DrugEntry(ingredient: "سيفيكسيم", latinIngredient: "cefixime", brands: ["سوبراكس", "suprax", "سيفيكسيم", "cefixime"], drugClass: .cephalosporin, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مرة يومياً في الوقت نفسه.", caregiverNote: "إسهال شائع."),
        DrugEntry(ingredient: "ليفوفلوكساسين", latinIngredient: "levofloxacin", brands: ["تافانيك", "tavanic", "ليفوفلوكساسين", "levofloxacin", "ليفوكس", "levox"], drugClass: .fluoroquinolone, timing: .morning, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كبير، وبعيداً عن الحليب والكالسيوم بساعتين.", caregiverNote: "خطر التهاب الأوتار واضطراب السكر لدى كبار السن."),
        DrugEntry(ingredient: "موكسيفلوكساسين", latinIngredient: "moxifloxacin", brands: ["افيلوكس", "avelox", "موكسيفلوكساسين", "moxifloxacin"], drugClass: .fluoroquinolone, timing: .morning, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كبير، وبعيداً عن مضادات الحموضة.", caregiverNote: "يطيل QT؛ خطر الأوتار لدى كبار السن."),
        DrugEntry(ingredient: "دوكسيسيكلين", latinIngredient: "doxycycline", brands: ["فيبراميسين", "vibramycin", "دوكسيسيكلين", "doxycycline", "دوكسي", "doxy"], drugClass: .tetracycline, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل وكوب ماء كبير، وابقَ جالساً نصف ساعة بعدها.", caregiverNote: "يهيّج المريء؛ حساسية للشمس؛ يُفصل عن الكالسيوم والحديد."),
        DrugEntry(ingredient: "ميترونيدازول", latinIngredient: "metronidazole", brands: ["فلاجيل", "flagyl", "ميترونيدازول", "metronidazole", "اميزول", "amrizole"], drugClass: .otherAntibiotic, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، وطعم معدني في الفم طبيعي.", caregiverNote: "يرفع تأثير الوارفارين."),
        DrugEntry(ingredient: "نيتروفورانتوين", latinIngredient: "nitrofurantoin", brands: ["يوفامين", "uvamin", "ماكروبيد", "macrobid", "نيتروفورانتوين", "nitrofurantoin"], drugClass: .otherAntibiotic, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل؛ قد يلوّن البول بالبني.", caregiverNote: "يُتجنب مع ضعف الكلى الملحوظ."),
        DrugEntry(ingredient: "كوتريموكسازول", latinIngredient: "co-trimoxazole", brands: ["سبترين", "septrin", "باكتريم", "bactrim", "كوتريموكسازول", "co-trimoxazole", "cotrimoxazole", "sulfamethoxazole"], drugClass: .otherAntibiotic, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل وكوب ماء كبير.", caregiverNote: "يرفع البوتاسيوم والوارفارين وخطر هبوط السكر لدى كبار السن."),
        DrugEntry(ingredient: "كليندامايسين", latinIngredient: "clindamycin", brands: ["دالاسين", "dalacin", "كليندامايسين", "clindamycin"], drugClass: .otherAntibiotic, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كامل.", caregiverNote: "إسهال شديد أو مستمر يستدعي الطبيب فوراً."),
        DrugEntry(ingredient: "فلوكونازول", latinIngredient: "fluconazole", brands: ["ديفلوكان", "diflucan", "فلوكونازول", "fluconazole", "فلوزول", "flozol"], drugClass: .antifungal, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "تداخلات مع الوارفارين والستاتين وخافضات السكر."),
        DrugEntry(ingredient: "تيربينافين", latinIngredient: "terbinafine", brands: ["لاميزيل", "lamisil", "تيربينافين", "terbinafine"], drugClass: .antifungal, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "يُراقَب الكبد في العلاج الطويل."),
        DrugEntry(ingredient: "نيستاتين", latinIngredient: "nystatin", brands: ["نيستاتين", "nystatin", "ميكوستاتين", "mycostatin"], drugClass: .antifungal, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "بعد الأكل؛ أبقِه في الفم قبل البلع.", caregiverNote: "موضعي الفعل؛ تداخلات قليلة."),
        DrugEntry(ingredient: "أسيكلوفير", latinIngredient: "acyclovir", brands: ["زوفيراكس", "zovirax", "اسيكلوفير", "acyclovir", "aciclovir"], drugClass: .antiviral, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كبير، واشرب ماءً كافياً.", caregiverNote: "تُعدَّل الجرعة مع ضعف الكلى."),
        DrugEntry(ingredient: "فالاسيكلوفير", latinIngredient: "valacyclovir", brands: ["فالتركس", "valtrex", "فالاسيكلوفير", "valacyclovir"], drugClass: .antiviral, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء كبير.", caregiverNote: "تُعدَّل الجرعة مع ضعف الكلى؛ تشوش محتمل لدى كبار السن."),
        DrugEntry(ingredient: "أوسيلتاميفير", latinIngredient: "oseltamivir", brands: ["تاميفلو", "tamiflu", "اوسيلتاميفير", "oseltamivir"], drugClass: .antiviral, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل لتخفيف الغثيان، صباحاً ومساءً.", caregiverNote: "يُبدأ خلال ٤٨ ساعة من الأعراض."),

        // MARK: الألم والالتهاب (إضافات)
        DrugEntry(ingredient: "ديكلوفيناك", latinIngredient: "diclofenac", brands: ["فولتارين", "voltaren", "كتافلام", "cataflam", "ديكلوفيناك", "diclofenac", "اولفين", "olfen", "روماتيل", "rofenac"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مباشرة مع كوب ماء.", caregiverNote: "خطر قلبي وكلوي؛ أقصر مدة ممكنة لدى كبار السن."),
        DrugEntry(ingredient: "نابروكسين", latinIngredient: "naproxen", brands: ["نابروسين", "naprosyn", "نابروكسين", "naproxen", "بروكسين", "proxen", "اليف", "aleve"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مباشرة مع كوب ماء.", caregiverNote: "يُتجنب مع الكلى والقلب ومضادات التخثر."),
        DrugEntry(ingredient: "سيليكوكسيب", latinIngredient: "celecoxib", brands: ["سيليبريكس", "celebrex", "سيليكوكسيب", "celecoxib"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "ألطف على المعدة لكن الخطر القلبي والكلوي قائم."),
        DrugEntry(ingredient: "إيتوريكوكسيب", latinIngredient: "etoricoxib", brands: ["اركوكسيا", "arcoxia", "ايتوريكوكسيب", "etoricoxib"], drugClass: .nsaid, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مرة يومياً مع أو بدون أكل.", caregiverNote: "يرفع الضغط؛ يُراقَب لدى مرضى القلب."),
        DrugEntry(ingredient: "ميلوكسيكام", latinIngredient: "meloxicam", brands: ["موبيك", "mobic", "ميلوكسيكام", "meloxicam"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل مرة يومياً.", caregiverNote: "طويل المفعول؛ خطر معدي وكلوي لدى كبار السن."),
        DrugEntry(ingredient: "حمض الميفيناميك", latinIngredient: "mefenamic acid", brands: ["بونستان", "ponstan", "ميفيناميك", "mefenamic"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "لا يُستخدم أكثر من أسبوع."),
        DrugEntry(ingredient: "كيتوبروفين", latinIngredient: "ketoprofen", brands: ["بروفينيد", "profenid", "كيتوبروفين", "ketoprofen", "كيتوفان", "ketofan"], drugClass: .nsaid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "خطر معدي أعلى من غيره؛ أقصر مدة ممكنة."),
        DrugEntry(ingredient: "ترامادول", latinIngredient: "tramadol", brands: ["ترامال", "tramal", "ترامادول", "tramadol", "الترام", "ultram", "تراماكس", "tramax"], drugClass: .opioid, timing: .anyTime, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، ولا تقد السيارة بعدها.", caregiverNote: "تشوش وتشنجات لدى كبار السن؛ خطر مع مضادات الاكتئاب والمهدئات."),
        DrugEntry(ingredient: "كودايين", latinIngredient: "codeine", brands: ["كودايين", "codeine", "سولبادين", "solpadeine", "بنادول كودايين", "co-codamol"], drugClass: .opioid, timing: .anyTime, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، واشرب ماءً كافياً لتجنب الإمساك.", caregiverNote: "إمساك ونعاس؛ يُتجنب مع المهدئات."),
        DrugEntry(ingredient: "مورفين", latinIngredient: "morphine", brands: ["مورفين", "morphine", "ام اس تي", "mst"], drugClass: .opioid, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الأوقات المحددة بدقة، ولا تزد الجرعة بنفسك.", caregiverNote: "يُراقَب التنفس والنعاس والإمساك؛ ملين وقائي."),
        DrugEntry(ingredient: "باراسيتامول + ديفينهيدرامين", latinIngredient: "paracetamol-diphenhydramine", brands: ["بنادول نايت", "panadol night", "بنادول ليل"], drugClass: .firstGenAntihistamine, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم فقط، ولا تقم من السرير بسرعة.", caregiverNote: "يحتوي مضاد هيستامين مسبباً للتشوش؛ يُتجنب لدى مرضى الزهايمر."),
        DrugEntry(ingredient: "أورفينادرين", latinIngredient: "orphenadrine", brands: ["نورجيسيك", "norgesic", "اورفينادرين", "orphenadrine", "نورفلكس", "norflex"], drugClass: .anticholinergic, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل؛ قد يسبب جفاف الفم والنعاس.", caregiverNote: "مرخٍ عضلي مضاد للكولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر."),
        DrugEntry(ingredient: "باكلوفين", latinIngredient: "baclofen", brands: ["ليوريسال", "lioresal", "باكلوفين", "baclofen"], drugClass: .otherMedication, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، ولا تتوقف فجأة.", caregiverNote: "مرخٍ عضلي؛ الإيقاف المفاجئ يسبب تشنجات. تُعدَّل مع الكلى."),
        DrugEntry(ingredient: "تيزانيدين", latinIngredient: "tizanidine", brands: ["سيردالود", "sirdalud", "تيزانيدين", "tizanidine"], drugClass: .otherMedication, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قد يسبب نعاساً وهبوط ضغط؛ الأفضل مساءً.", caregiverNote: "مرخٍ عضلي؛ يخفض الضغط ويسبب النعاس."),

        // MARK: الأعصاب والنفسية (إضافات)
        DrugEntry(ingredient: "غالانتامين", latinIngredient: "galantamine", brands: ["ريمينيل", "reminyl", "غالانتامين", "galantamine"], drugClass: .cholinesteraseInhibitor, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار ومع العشاء.", caregiverNote: "غثيان وفقدان شهية أول أسابيع؛ يُراقَب الوزن والنبض."),
        DrugEntry(ingredient: "فلوكسيتين", latinIngredient: "fluoxetine", brands: ["بروزاك", "prozac", "فلوكسيتين", "fluoxetine", "فلوتين", "flutin"], drugClass: .ssri, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "طويل المفعول؛ تداخلات كثيرة."),
        DrugEntry(ingredient: "باروكسيتين", latinIngredient: "paroxetine", brands: ["سيروكسات", "seroxat", "باكسيل", "paxil", "باروكسيتين", "paroxetine"], drugClass: .ssri, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "الأكثر تأثيراً مضاداً للكولين بين SSRI؛ يُتجنب لدى مرضى الزهايمر."),
        DrugEntry(ingredient: "سيتالوبرام", latinIngredient: "citalopram", brands: ["سيبرام", "cipram", "سيتالوبرام", "citalopram"], drugClass: .ssri, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "الحد الأقصى ٢٠ ملغ بعد الـ٦٥ لأنه يطيل QT."),
        DrugEntry(ingredient: "فينلافاكسين", latinIngredient: "venlafaxine", brands: ["ايفكسور", "effexor", "فينلافاكسين", "venlafaxine"], drugClass: .snri, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "قد يرفع الضغط؛ لا يُوقف فجأة."),
        DrugEntry(ingredient: "دولوكسيتين", latinIngredient: "duloxetine", brands: ["سيمبالتا", "cymbalta", "دولوكسيتين", "duloxetine"], drugClass: .snri, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار، وابلع الكبسولة كاملة.", caregiverNote: "يُستخدم أيضاً لآلام الأعصاب؛ يُتجنب مع ضعف الكلى الشديد."),
        DrugEntry(ingredient: "ميرتازابين", latinIngredient: "mirtazapine", brands: ["ريميرون", "remeron", "ميرتازابين", "mirtazapine"], drugClass: .otherAntidepressant, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم مباشرة.", caregiverNote: "يزيد النعاس والشهية؛ مفيد للنوم وفقدان الوزن لدى كبار السن."),
        DrugEntry(ingredient: "ترازودون", latinIngredient: "trazodone", brands: ["تريتيكو", "trittico", "ترازودون", "trazodone"], drugClass: .otherAntidepressant, timing: .bedtime, defaultInstruction: .withFood,
                  patientTip: "بعد العشاء أو قبل النوم.", caregiverNote: "هبوط الضغط عند الوقوف؛ يُراقَب السقوط."),
        DrugEntry(ingredient: "أميتريبتيلين", latinIngredient: "amitriptyline", brands: ["تربتيزول", "tryptizol", "اميتريبتيلين", "amitriptyline", "الافيل", "elavil"], drugClass: .tricyclic, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم؛ قد يسبب جفاف الفم والإمساك.", caregiverNote: "مضاد قوي للكولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر."),
        DrugEntry(ingredient: "إيميبرامين", latinIngredient: "imipramine", brands: ["توفرانيل", "tofranil", "ايميبرامين", "imipramine"], drugClass: .tricyclic, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم.", caregiverNote: "مضاد قوي للكولين؛ يُتجنب لدى كبار السن."),
        DrugEntry(ingredient: "كويتيابين", latinIngredient: "quetiapine", brands: ["سيروكويل", "seroquel", "كويتيابين", "quetiapine", "كيتيابين"], drugClass: .antipsychotic, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قبل النوم؛ انهض ببطء من السرير.", caregiverNote: "نعاس وهبوط ضغط؛ لدى مرضى الخرف بأقل جرعة ولأقصر مدة."),
        DrugEntry(ingredient: "ريسبيريدون", latinIngredient: "risperidone", brands: ["ريسبيردال", "risperdal", "ريسبيريدون", "risperidone"], drugClass: .antipsychotic, timing: .evening, defaultInstruction: .none,
                  patientTip: "مساءً في الوقت نفسه.", caregiverNote: "تيبّس ورجفان محتمل؛ لدى مرضى الخرف بأقل جرعة."),
        DrugEntry(ingredient: "أولانزابين", latinIngredient: "olanzapine", brands: ["زيبريكسا", "zyprexa", "اولانزابين", "olanzapine"], drugClass: .antipsychotic, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قبل النوم.", caregiverNote: "يرفع الوزن والسكر؛ مضاد للكولين نسبياً."),
        DrugEntry(ingredient: "هالوبيريدول", latinIngredient: "haloperidol", brands: ["هالدول", "haldol", "هالوبيريدول", "haloperidol", "سافيناز", "safinace"], drugClass: .antipsychotic, timing: .evening, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "تيبّس ورجفان شائعان لدى كبار السن."),
        DrugEntry(ingredient: "أريبيبرازول", latinIngredient: "aripiprazole", brands: ["ابيليفاي", "abilify", "اريبيبرازول", "aripiprazole"], drugClass: .antipsychotic, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع أو بدون أكل.", caregiverNote: "أقل نعاساً؛ قد يسبب تململاً."),
        DrugEntry(ingredient: "ليفيتيراسيتام", latinIngredient: "levetiracetam", brands: ["كيبرا", "keppra", "ليفيتيراسيتام", "levetiracetam", "تيراتام", "tiratam"], drugClass: .anticonvulsant, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "صباحاً ومساءً في الوقتين نفسيهما.", caregiverNote: "تقلّب المزاج والعصبية أثر شائع؛ تُعدَّل مع الكلى."),
        DrugEntry(ingredient: "كاربامازيبين", latinIngredient: "carbamazepine", brands: ["تغريتول", "تجريتول", "tegretol", "كاربامازيبين", "carbamazepine"], drugClass: .anticonvulsant, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل في الأوقات نفسها.", caregiverNote: "يخفض الصوديوم ويُضعف أدوية كثيرة؛ يُراقَب بالتحليل."),
        DrugEntry(ingredient: "فالبروات", latinIngredient: "valproate", brands: ["ديباكين", "depakine", "ديباكوت", "depakote", "فالبروات", "valproate", "valproic"], drugClass: .anticonvulsant, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، ولا تمضغ القرص.", caregiverNote: "يُراقَب الكبد والصفائح والرجفان."),
        DrugEntry(ingredient: "لاموتريجين", latinIngredient: "lamotrigine", brands: ["لاميكتال", "lamictal", "لاموتريجين", "lamotrigine"], drugClass: .anticonvulsant, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "أي طفح جلدي يستدعي الطبيب فوراً."),
        DrugEntry(ingredient: "فينيتوين", latinIngredient: "phenytoin", brands: ["ايبانوتين", "epanutin", "فينيتوين", "phenytoin", "ديلانتين", "dilantin"], drugClass: .anticonvulsant, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل في الوقت نفسه؛ لا تغيّر الشركة المصنعة.", caregiverNote: "هامش أمان ضيق؛ تداخلات كثيرة."),
        DrugEntry(ingredient: "توبيراميت", latinIngredient: "topiramate", brands: ["توباماكس", "topamax", "توبيراميت", "topiramate"], drugClass: .anticonvulsant, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "صباحاً ومساءً، واشرب ماءً كافياً.", caregiverNote: "بطء التفكير والتنميل؛ حصى الكلى."),
        DrugEntry(ingredient: "غابابنتين", latinIngredient: "gabapentin", brands: ["نيورونتين", "neurontin", "غابابنتين", "جابابنتين", "gabapentin", "جابتين", "gaptin"], drugClass: .gabapentinoid, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "ابدأ بالجرعة المسائية؛ قد يسبب نعاساً ودوخة.", caregiverNote: "تُعدَّل مع الكلى؛ يُفصل عن مضادات الحموضة ساعتين."),
        DrugEntry(ingredient: "بريغابالين", latinIngredient: "pregabalin", brands: ["ليريكا", "lyrica", "بريغابالين", "بريجابالين", "pregabalin"], drugClass: .gabapentinoid, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "في الأوقات نفسها؛ قد يسبب نعاساً ودوخة.", caregiverNote: "تُعدَّل مع الكلى؛ تورّم الأطراف وزيادة الوزن."),
        DrugEntry(ingredient: "زولبيديم", latinIngredient: "zolpidem", brands: ["ستيلنوكس", "stilnox", "زولبيديم", "zolpidem", "امبيان", "ambien"], drugClass: .zDrug, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم مباشرة وأنت في السرير.", caregiverNote: "سلوكيات أثناء النوم وتشوش لدى كبار السن؛ أقصر مدة."),
        DrugEntry(ingredient: "كلونازيبام", latinIngredient: "clonazepam", brands: ["ريفوتريل", "rivotril", "كلونازيبام", "clonazepam"], drugClass: .benzodiazepine, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم فقط.", caregiverNote: "طويل المفعول؛ خطر السقوط والتشوش لدى كبار السن."),
        DrugEntry(ingredient: "برامبيكسول", latinIngredient: "pramipexole", brands: ["سيفرول", "sifrol", "برامبيكسول", "pramipexole", "ميرابيكس", "mirapex"], drugClass: .dopamineAgonist, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل لتخفيف الغثيان.", caregiverNote: "نعاس مفاجئ وهلوسة وسلوك اندفاعي محتمل."),
        DrugEntry(ingredient: "روبينيرول", latinIngredient: "ropinirole", brands: ["ريكويب", "requip", "روبينيرول", "ropinirole"], drugClass: .dopamineAgonist, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل لتخفيف الغثيان.", caregiverNote: "نعاس مفاجئ وهبوط ضغط."),
        DrugEntry(ingredient: "راساجيلين", latinIngredient: "rasagiline", brands: ["ازيلكت", "azilect", "راساجيلين", "rasagiline"], drugClass: .dopamineAgonist, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء.", caregiverNote: "يُتجنب مع مضادات الاكتئاب والترامادول."),
        DrugEntry(ingredient: "سوماتريبتان", latinIngredient: "sumatriptan", brands: ["ايميجران", "imigran", "سوماتريبتان", "sumatriptan"], drugClass: .triptan, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "عند بداية نوبة الشقيقة، لا للوقاية.", caregiverNote: "يُتجنب مع أمراض القلب والضغط غير المنضبط."),
        DrugEntry(ingredient: "بيتاهستين", latinIngredient: "betahistine", brands: ["بيتاسيرك", "betaserc", "بيتاهستين", "betahistine"], drugClass: .otherMedication, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "للدوار؛ حذر مع الربو وقرحة المعدة."),
        DrugEntry(ingredient: "سيناريزين", latinIngredient: "cinnarizine", brands: ["ستوجيرون", "stugeron", "سيناريزين", "cinnarizine"], drugClass: .firstGenAntihistamine, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل؛ يسبب النعاس.", caregiverNote: "قد يسبب أعراض باركنسون لدى كبار السن في الاستخدام الطويل."),

        // MARK: الجهاز الهضمي
        DrugEntry(ingredient: "فاموتيدين", latinIngredient: "famotidine", brands: ["بيبسيد", "pepcid", "فاموتيدين", "famotidine", "انتودين", "antodine"], drugClass: .h2Blocker, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قبل النوم أو قبل الوجبة بنصف ساعة.", caregiverNote: "تُعدَّل مع الكلى؛ تشوش محتمل لدى كبار السن بجرعات عالية."),
        DrugEntry(ingredient: "رانيتيدين", latinIngredient: "ranitidine", brands: ["زانتاك", "zantac", "رانيتيدين", "ranitidine", "رانتيدول", "rantidol"], drugClass: .h2Blocker, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قبل النوم أو قبل الوجبة بنصف ساعة.", caregiverNote: "سُحب من أسواق كثيرة؛ يُستبدل بالفاموتيدين."),
        DrugEntry(ingredient: "ألجينات ومضاد حموضة", latinIngredient: "alginate-antacid", brands: ["جافيسكون", "gaviscon", "مالوكس", "maalox", "موكسال", "moxal", "ريني", "rennie", "ايبيكوجيل", "epicogel"], drugClass: .antacid, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل وقبل النوم عند الحرقة.", caregiverNote: "يُفصل ساعتين عن المضادات الحيوية والحديد وهرمون الغدة."),
        DrugEntry(ingredient: "سوكرالفات", latinIngredient: "sucralfate", brands: ["اولسانيك", "ulsanic", "سوكرالفات", "sucralfate", "كارافيت", "carafate"], drugClass: .antacid, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بساعة وقبل النوم.", caregiverNote: "يرتبط بأدوية كثيرة ويمنع امتصاصها؛ يُفصل ساعتين."),
        DrugEntry(ingredient: "دومبيريدون", latinIngredient: "domperidone", brands: ["موتيليوم", "motilium", "دومبيريدون", "domperidone", "موتينورم", "motinorm"], drugClass: .antiemetic, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بربع ساعة.", caregiverNote: "يطيل QT؛ أقصر مدة وأقل جرعة لدى كبار السن."),
        DrugEntry(ingredient: "ميتوكلوبراميد", latinIngredient: "metoclopramide", brands: ["بريمبران", "primperan", "ميتوكلوبراميد", "metoclopramide", "بلاسيل", "plasil"], drugClass: .antiemetic, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بنصف ساعة.", caregiverNote: "حركات لا إرادية وتيبّس لدى كبار السن؛ لا يزيد عن ٥ أيام."),
        DrugEntry(ingredient: "أوندانسيترون", latinIngredient: "ondansetron", brands: ["زوفران", "zofran", "اوندانسيترون", "ondansetron"], drugClass: .antiemetic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "قبل الجرعة المسببة للغثيان بنصف ساعة.", caregiverNote: "إمساك وصداع؛ يطيل QT."),
        DrugEntry(ingredient: "هيوسين", latinIngredient: "hyoscine", brands: ["بسكوبان", "buscopan", "هيوسين", "hyoscine", "سكوبينال", "scopinal"], drugClass: .anticholinergic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "عند المغص فقط مع كوب ماء.", caregiverNote: "مضاد كولين؛ احتباس بول وتشوش لدى كبار السن ومرضى الزهايمر."),
        DrugEntry(ingredient: "كليدينيوم/كلورديازيبوكسيد", latinIngredient: "clidinium-chlordiazepoxide", brands: ["ليبراكس", "librax", "كليدينيوم", "clidinium"], drugClass: .anticholinergic, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بنصف ساعة.", caregiverNote: "يجمع مهدئاً ومضاد كولين؛ غير مناسب لكبار السن."),
        DrugEntry(ingredient: "ميبيفيرين", latinIngredient: "mebeverine", brands: ["دوسباتالين", "duspatalin", "ميبيفيرين", "mebeverine", "كولوفيرين", "coloverin"], drugClass: .otherGastro, timing: .withMeals, defaultInstruction: .beforeFood,
                  patientTip: "قبل الأكل بـ٢٠ دقيقة.", caregiverNote: "مضاد تشنج للقولون؛ تداخلات قليلة."),
        DrugEntry(ingredient: "لوبيراميد", latinIngredient: "loperamide", brands: ["ايموديوم", "imodium", "لوبيراميد", "loperamide"], drugClass: .otherGastro, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "بعد كل إسهال مع كوب ماء، ولا تزد عن ٤ أقراص يومياً.", caregiverNote: "يُوقف إن استمر الإسهال يومين أو ظهرت حمى."),
        DrugEntry(ingredient: "لاكتولوز", latinIngredient: "lactulose", brands: ["دوفالاك", "duphalac", "لاكتولوز", "lactulose", "لاكسولاك", "laxolac"], drugClass: .laxative, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع كوب ماء أو عصير.", caregiverNote: "يحتاج يومين للمفعول؛ انتفاخ شائع."),
        DrugEntry(ingredient: "ماكروغول", latinIngredient: "macrogol", brands: ["موفيكول", "movicol", "ماكروغول", "macrogol", "فورلاكس", "forlax"], drugClass: .laxative, timing: .morning, defaultInstruction: .none,
                  patientTip: "كيس مذاب في كوب ماء صباحاً.", caregiverNote: "آمن للاستخدام الطويل؛ يُراقَب الجفاف."),
        DrugEntry(ingredient: "بيساكوديل", latinIngredient: "bisacodyl", brands: ["دلكولاكس", "dulcolax", "بيساكوديل", "bisacodyl"], drugClass: .laxative, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم ليعمل صباحاً، ولا تمضغ القرص.", caregiverNote: "للاستخدام القصير فقط؛ مغص محتمل."),
        DrugEntry(ingredient: "سنا", latinIngredient: "senna", brands: ["سينوكوت", "senokot", "سنا", "senna", "بورسين", "pursennid"], drugClass: .laxative, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم ليعمل صباحاً.", caregiverNote: "للاستخدام القصير؛ قد يخفض البوتاسيوم مع الإفراط."),
        DrugEntry(ingredient: "سيميثيكون", latinIngredient: "simethicone", brands: ["ديسفلاتيل", "disflatyl", "سيميثيكون", "simethicone", "فلاتيديل", "flatidyl"], drugClass: .otherGastro, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل وقبل النوم للغازات.", caregiverNote: "لا يُمتص؛ آمن."),
        DrugEntry(ingredient: "حمض أورسوديوكسيكوليك", latinIngredient: "ursodeoxycholic acid", brands: ["اورسوفالك", "ursofalk", "اورسو", "urso", "ursodiol"], drugClass: .otherGastro, timing: .bedtime, defaultInstruction: .withFood,
                  patientTip: "مع العشاء أو قبل النوم.", caregiverNote: "يُفصل عن مضادات الحموضة ساعتين."),

        // MARK: الجهاز التنفسي والحساسية
        DrugEntry(ingredient: "سالبوتامول", latinIngredient: "salbutamol", brands: ["فنتولين", "ventolin", "سالبوتامول", "salbutamol", "albuterol", "بخاخ الربو"], drugClass: .bronchodilator, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "بخّتان عند ضيق النفس؛ انتظر دقيقة بين البخّتين.", caregiverNote: "إن احتاجه أكثر من مرتين أسبوعياً يُراجع الطبيب. رجفة وخفقان محتملان."),
        DrugEntry(ingredient: "تيوتروبيوم", latinIngredient: "tiotropium", brands: ["سبيريفا", "spiriva", "تيوتروبيوم", "tiotropium"], drugClass: .bronchodilator, timing: .morning, defaultInstruction: .none,
                  patientTip: "استنشاق واحد صباحاً في الوقت نفسه.", caregiverNote: "جفاف الفم شائع؛ حذر مع تضخم البروستاتا والجلوكوما."),
        DrugEntry(ingredient: "بوديزونيد/فورموتيرول", latinIngredient: "budesonide-formoterol", brands: ["سيمبيكورت", "symbicort", "بوديزونيد", "budesonide", "بولميكورت", "pulmicort"], drugClass: .inhaledCorticosteroid, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "صباحاً ومساءً، واغسل فمك بعد كل استخدام.", caregiverNote: "المضمضة تمنع فطريات الفم وبحّة الصوت."),
        DrugEntry(ingredient: "فلوتيكازون/سالميتيرول", latinIngredient: "fluticasone-salmeterol", brands: ["سيريتايد", "seretide", "فلوتيكازون", "fluticasone", "فليكسوتايد", "flixotide", "فليكسونيز", "flixonase", "افاميس", "avamys"], drugClass: .inhaledCorticosteroid, timing: .withMeals, defaultInstruction: .none,
                  patientTip: "صباحاً ومساءً، واغسل فمك بعد كل استخدام.", caregiverNote: "المضمضة تمنع فطريات الفم."),
        DrugEntry(ingredient: "موميتازون", latinIngredient: "mometasone", brands: ["نازونكس", "nasonex", "موميتازون", "mometasone", "الكوم", "elocom"], drugClass: .inhaledCorticosteroid, timing: .morning, defaultInstruction: .none,
                  patientTip: "بخّة في كل فتحة أنف صباحاً.", caregiverNote: "نزيف أنفي خفيف محتمل."),
        DrugEntry(ingredient: "مونتيلوكاست", latinIngredient: "montelukast", brands: ["سينجولير", "singulair", "مونتيلوكاست", "montelukast", "مونتيلو", "montelo"], drugClass: .leukotriene, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم.", caregiverNote: "تغيّرات المزاج والأحلام المزعجة تستدعي المراجعة."),
        DrugEntry(ingredient: "لوراتادين", latinIngredient: "loratadine", brands: ["كلاريتين", "claritine", "claritin", "لوراتادين", "loratadine", "لورين", "lorine"], drugClass: .secondGenAntihistamine, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مرة يومياً في الوقت نفسه.", caregiverNote: "البديل الآمن لمضادات الهيستامين القديمة لدى كبار السن."),
        DrugEntry(ingredient: "ديسلوراتادين", latinIngredient: "desloratadine", brands: ["ايريوس", "aerius", "ديسلوراتادين", "desloratadine"], drugClass: .secondGenAntihistamine, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مرة يومياً في الوقت نفسه.", caregiverNote: "غير مسبب للنعاس غالباً."),
        DrugEntry(ingredient: "سيتيريزين", latinIngredient: "cetirizine", brands: ["زيرتك", "zyrtec", "سيتيريزين", "cetirizine", "سيتريزين"], drugClass: .secondGenAntihistamine, timing: .evening, defaultInstruction: .none,
                  patientTip: "مساءً لأنه قد يسبب نعاساً خفيفاً.", caregiverNote: "تُعدَّل مع الكلى."),
        DrugEntry(ingredient: "ليفوسيتيريزين", latinIngredient: "levocetirizine", brands: ["زيزال", "xyzal", "ليفوسيتيريزين", "levocetirizine"], drugClass: .secondGenAntihistamine, timing: .evening, defaultInstruction: .none,
                  patientTip: "مساءً.", caregiverNote: "تُعدَّل مع الكلى."),
        DrugEntry(ingredient: "فيكسوفينادين", latinIngredient: "fexofenadine", brands: ["تلفاست", "telfast", "allegra", "فيكسوفينادين", "fexofenadine"], drugClass: .secondGenAntihistamine, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء، لا مع العصير.", caregiverNote: "عصائر الفواكه تقلل امتصاصه."),
        DrugEntry(ingredient: "هيدروكسيزين", latinIngredient: "hydroxyzine", brands: ["اتاراكس", "atarax", "هيدروكسيزين", "hydroxyzine"], drugClass: .firstGenAntihistamine, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "يسبب النعاس؛ الأفضل مساءً.", caregiverNote: "مضاد كولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر."),
        DrugEntry(ingredient: "بروميثازين", latinIngredient: "promethazine", brands: ["فينيرجان", "phenergan", "بروميثازين", "promethazine"], drugClass: .firstGenAntihistamine, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "يسبب النعاس؛ الأفضل مساءً.", caregiverNote: "مضاد كولين قوي؛ يُتجنب لدى كبار السن."),
        DrugEntry(ingredient: "ديمينهيدرينات", latinIngredient: "dimenhydrinate", brands: ["درامامين", "dramamine", "ديمينهيدرينات", "dimenhydrinate"], drugClass: .firstGenAntihistamine, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "قبل السفر بنصف ساعة؛ يسبب النعاس.", caregiverNote: "مضاد كولين؛ تشوش لدى كبار السن."),
        DrugEntry(ingredient: "سودوإيفيدرين", latinIngredient: "pseudoephedrine", brands: ["سودافيد", "sudafed", "سودوايفيدرين", "pseudoephedrine", "كلارينيز", "clarinase", "تلفاست دي", "telfast-d", "ادفيل كولد", "advil cold"], drugClass: .decongestant, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً؛ قد يسبب أرقاً إن أُخذ مساءً.", caregiverNote: "يرفع الضغط والنبض؛ يُتجنب مع الضغط والقلب والبروستاتا."),
        DrugEntry(ingredient: "ديكستروميثورفان", latinIngredient: "dextromethorphan", brands: ["ديكستروميثورفان", "dextromethorphan", "توسكان", "tusskan", "روبيتوسين", "robitussin", "دواء كحه", "شراب كحه"], drugClass: .otherMedication, timing: .bedtime, defaultInstruction: .none,
                  patientTip: "قبل النوم لتهدئة الكحة الجافة.", caregiverNote: "يُتجنب مع مضادات الاكتئاب والميمانتين."),

        // MARK: الغدد والعظام والنقرس والمناعة
        DrugEntry(ingredient: "كاربيمازول", latinIngredient: "carbimazole", brands: ["نيوميركازول", "neomercazole", "كاربيمازول", "carbimazole", "methimazole"], drugClass: .antithyroid, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً في الوقت نفسه.", caregiverNote: "التهاب الحلق أو الحمى تستدعي تحليل الدم فوراً."),
        DrugEntry(ingredient: "ألوبيورينول", latinIngredient: "allopurinol", brands: ["زيلوريك", "zyloric", "الوبيورينول", "allopurinol", "نو يوريك", "no-uric"], drugClass: .antigout, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مع كوب ماء كبير.", caregiverNote: "أي طفح جلدي يستدعي الإيقاف والطبيب فوراً؛ تُعدَّل مع الكلى."),
        DrugEntry(ingredient: "كولشيسين", latinIngredient: "colchicine", brands: ["كولشيسين", "colchicine", "كولشيكوم", "colchicum", "كولسين", "colcin"], drugClass: .antigout, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء؛ أوقفه إن بدأ الإسهال.", caregiverNote: "هامش أمان ضيق؛ خطر مع كلاريثروميسين والستاتين."),
        DrugEntry(ingredient: "فيبوكسوستات", latinIngredient: "febuxostat", brands: ["ادينوريك", "adenuric", "فيبوكسوستات", "febuxostat"], drugClass: .antigout, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "حذر مع أمراض القلب."),
        DrugEntry(ingredient: "أليندرونات", latinIngredient: "alendronate", brands: ["فوساماكس", "fosamax", "اليندرونات", "alendronate", "اوستيوفوس", "osteofos"], drugClass: .bisphosphonate, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "أول ما تصحو مع كوب ماء كبير، وابقَ واقفاً أو جالساً نصف ساعة دون أكل.", caregiverNote: "أسبوعي غالباً؛ يُؤخذ على الريق ويُفصل عن الكالسيوم والقهوة."),
        DrugEntry(ingredient: "ريزيدرونات", latinIngredient: "risedronate", brands: ["اكتونيل", "actonel", "ريزيدرونات", "risedronate"], drugClass: .bisphosphonate, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "أول ما تصحو مع كوب ماء كبير، وابقَ منتصباً نصف ساعة.", caregiverNote: "يُؤخذ على الريق ويُفصل عن الكالسيوم."),
        DrugEntry(ingredient: "إيباندرونات", latinIngredient: "ibandronate", brands: ["بونفيفا", "bonviva", "boniva", "ايباندرونات", "ibandronate"], drugClass: .bisphosphonate, timing: .morning, defaultInstruction: .emptyStomach,
                  patientTip: "مرة شهرياً أول ما تصحو، وابقَ منتصباً ساعة.", caregiverNote: "شهري؛ يُؤخذ على الريق."),
        DrugEntry(ingredient: "بريدنيزولون", latinIngredient: "prednisolone", brands: ["بريدنيزولون", "prednisolone", "prednisone", "ديلتاكورتريل", "deltacortril", "سولوبريد", "solupred"], drugClass: .corticosteroid, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار دفعة واحدة، ولا تتوقف فجأة.", caregiverNote: "يرفع السكر والضغط؛ لا يُوقف فجأة بعد أسبوعين."),
        DrugEntry(ingredient: "ديكساميثازون", latinIngredient: "dexamethasone", brands: ["ديكساميثازون", "dexamethasone", "ديكادرون", "decadron", "فورتيكورتين", "fortecortin"], drugClass: .corticosteroid, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار.", caregiverNote: "يرفع السكر بشدة؛ أرق وتقلّب مزاج."),
        DrugEntry(ingredient: "هيدروكورتيزون", latinIngredient: "hydrocortisone", brands: ["هيدروكورتيزون", "hydrocortisone", "سولوكورتيف", "solu-cortef"], drugClass: .corticosteroid, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "الجرعة الأكبر صباحاً مع الإفطار.", caregiverNote: "لا يُوقف فجأة؛ تُضاعف الجرعة عند المرض بتعليمات الطبيب."),
        DrugEntry(ingredient: "ميثوتريكسات", latinIngredient: "methotrexate", brands: ["ميثوتريكسات", "methotrexate", "تريكسال", "trexall", "ميتوجيكت", "metoject"], drugClass: .immunosuppressant, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مرة واحدة في الأسبوع فقط، في اليوم نفسه.", caregiverNote: "خطأ الجرعة اليومية قاتل؛ يُؤخذ مع حمض الفوليك ويُراقَب الدم والكبد."),
        DrugEntry(ingredient: "أزاثيوبرين", latinIngredient: "azathioprine", brands: ["ايموران", "imuran", "ازاثيوبرين", "azathioprine"], drugClass: .immunosuppressant, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "يُراقَب الدم؛ خطر مع ألوبيورينول."),
        DrugEntry(ingredient: "تامسولوسين", latinIngredient: "tamsulosin", brands: ["اومنيك", "omnic", "تامسولوسين", "tamsulosin", "فلوماكس", "flomax"], drugClass: .alphaBlocker, timing: .evening, defaultInstruction: .withFood,
                  patientTip: "بعد العشاء في الوقت نفسه، وانهض ببطء.", caregiverNote: "دوخة عند الوقوف؛ يُخبَر طبيب العيون قبل عملية الساد."),
        DrugEntry(ingredient: "ألفوزوسين", latinIngredient: "alfuzosin", brands: ["زاترال", "xatral", "الفوزوسين", "alfuzosin"], drugClass: .alphaBlocker, timing: .evening, defaultInstruction: .withFood,
                  patientTip: "بعد العشاء مباشرة.", caregiverNote: "دوخة عند الوقوف."),
        DrugEntry(ingredient: "فيناسترايد", latinIngredient: "finasteride", brands: ["بروسكار", "proscar", "فيناسترايد", "finasteride", "بروبيشيا", "propecia"], drugClass: .fiveAlphaReductase, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم.", caregiverNote: "يحتاج ٦ أشهر للمفعول؛ يخفض PSA إلى النصف."),
        DrugEntry(ingredient: "دوتاسترايد", latinIngredient: "dutasteride", brands: ["افودارت", "avodart", "دوتاسترايد", "dutasteride", "دودارت", "duodart"], drugClass: .fiveAlphaReductase, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "في الوقت نفسه كل يوم، وابلع الكبسولة كاملة.", caregiverNote: "يحتاج ٦ أشهر للمفعول."),
        DrugEntry(ingredient: "سوليفيناسين", latinIngredient: "solifenacin", brands: ["فيزيكير", "vesicare", "سوليفيناسين", "solifenacin"], drugClass: .anticholinergic, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء في الوقت نفسه.", caregiverNote: "مضاد كولين للمثانة؛ يُضعف أدوية الزهايمر ويسبب الإمساك."),
        DrugEntry(ingredient: "ميرابيغرون", latinIngredient: "mirabegron", brands: ["بيتميجا", "betmiga", "myrbetriq", "ميرابيغرون", "mirabegron"], drugClass: .otherMedication, timing: .anyTime, defaultInstruction: .none,
                  patientTip: "مع كوب ماء، وابلع القرص كاملاً.", caregiverNote: "بديل غير مضاد للكولين لفرط نشاط المثانة؛ قد يرفع الضغط."),

        // MARK: الفيتامينات والمعادن
        DrugEntry(ingredient: "فيتامين ب١٢", latinIngredient: "vitamin b12", brands: ["ب12", "b12", "فيتامين ب12", "vitamin b12", "سيانوكوبالامين", "cyanocobalamin", "ميثيل كوبالامين", "methylcobalamin", "نيوروبيون", "neurobion", "ديبوفيت", "depovit"], drugClass: .supplement, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع الإفطار.", caregiverNote: "ينقص مع الميتفورمين والأوميبرازول الطويل؛ آمن."),
        DrugEntry(ingredient: "حمض الفوليك", latinIngredient: "folic acid", brands: ["فوليك", "folic", "حمض الفوليك", "folic acid", "فوليكوم", "folicum", "فولتاب", "foltab"], drugClass: .supplement, timing: .morning, defaultInstruction: .none,
                  patientTip: "صباحاً مع الإفطار.", caregiverNote: "يُؤخذ في غير يوم الميثوتريكسات."),
        DrugEntry(ingredient: "فيتامين سي", latinIngredient: "vitamin c", brands: ["فيتامين سي", "فيتامين ج", "vitamin c", "ريدوكسون", "redoxon", "سيفيت", "cevit", "ascorbic"], drugClass: .supplement, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "يحسّن امتصاص الحديد؛ جرعات عالية قد تسبب حصى الكلى."),
        DrugEntry(ingredient: "فيتامين ب المركب", latinIngredient: "vitamin b complex", brands: ["فيتامين ب", "vitamin b", "ب كومبلكس", "b complex", "بيكوزيم", "becozyme", "بيكو", "beco"], drugClass: .supplement, timing: .morning, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار؛ قد يلوّن البول بالأصفر.", caregiverNote: "آمن."),
        DrugEntry(ingredient: "ميلاتونين", latinIngredient: "melatonin", brands: ["ميلاتونين", "melatonin", "سيركادين", "circadin"], drugClass: .supplement, timing: .bedtime, defaultInstruction: .beforeSleep,
                  patientTip: "قبل النوم بساعة.", caregiverNote: "خيار أأمن للنوم لدى كبار السن من المنوّمات."),
        DrugEntry(ingredient: "كو إنزيم كيو١٠", latinIngredient: "coenzyme q10", brands: ["كو انزيم", "coenzyme", "q10", "كيو10", "coq10"], drugClass: .supplement, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع وجبة فيها دهون.", caregiverNote: "قد يقلل تأثير الوارفارين قليلاً."),
        DrugEntry(ingredient: "بروبيوتيك", latinIngredient: "probiotic", brands: ["بروبيوتيك", "probiotic", "لاكتيول", "lacteol", "انتيروجرمينا", "enterogermina"], drugClass: .supplement, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل، وبعيداً عن المضاد الحيوي بساعتين.", caregiverNote: "آمن."),
        DrugEntry(ingredient: "مغنيسيوم", latinIngredient: "magnesium", brands: ["مغنيسيوم", "ماغنيسيوم", "magnesium", "ماجنيسيوم", "ماج", "mag"], drugClass: .mineral, timing: .evening, defaultInstruction: .withFood,
                  patientTip: "مع العشاء.", caregiverNote: "يُفصل عن المضادات الحيوية وهرمون الغدة؛ إسهال بجرعات عالية."),
        DrugEntry(ingredient: "زنك", latinIngredient: "zinc", brands: ["زنك", "زينك", "zinc", "اوكتوزنك", "octozinc", "سولفازنك", "solvazinc"], drugClass: .mineral, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل حتى لا يسبب غثياناً.", caregiverNote: "يُفصل عن المضادات الحيوية والحديد."),
        DrugEntry(ingredient: "متعدد الفيتامينات", latinIngredient: "multivitamin", brands: ["سنتروم", "centrum", "ملتي فيتامين", "multivitamin", "فيتامينات", "multivitamins", "سوبرادين", "supradyn", "فاروفيت", "pharovit"], drugClass: .mineral, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الإفطار أو الغداء.", caregiverNote: "يحتوي معادن تقلل امتصاص هرمون الغدة والمضادات الحيوية؛ يُفصل."),
        DrugEntry(ingredient: "كلوريد البوتاسيوم", latinIngredient: "potassium chloride", brands: ["بوتاسيوم", "potassium", "سلو كي", "slow-k", "كاليوم", "kalium"], drugClass: .potassium, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل وكوب ماء كبير.", caregiverNote: "يُراقَب بالتحليل؛ خطر مع أدوية الضغط والمدرّات الموفّرة."),

        // MARK: أخرى
        DrugEntry(ingredient: "فارينيكلين", latinIngredient: "varenicline", brands: ["شامبكس", "champix", "chantix", "فارينيكلين", "varenicline"], drugClass: .otherMedication, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "بعد الأكل مع كوب ماء.", caregiverNote: "غثيان وأحلام غريبة؛ تُراقَب تقلبات المزاج."),
        DrugEntry(ingredient: "بيراسيتام", latinIngredient: "piracetam", brands: ["نوتروبيل", "nootropil", "بيراسيتام", "piracetam"], drugClass: .otherMedication, timing: .withMeals, defaultInstruction: .withFood,
                  patientTip: "مع الأكل.", caregiverNote: "تُعدَّل مع الكلى."),
    ]
}
