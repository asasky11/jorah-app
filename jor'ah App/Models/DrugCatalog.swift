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
    /// المصدر الرسمي الذي أُخذ منه التعريف (هيئة الغذاء والدواء أو RxNorm)؛ غيابه يعني تعريفاً قديماً أو من ذكاء الجهاز.
    var source: String? = nil
    /// رابط المصدر للتحقق.
    var sourceURL: URL? = nil
    /// تاريخ التحقق.
    var verifiedAt: Date? = nil
    /// هل الفئة الدوائية من مصدر رسمي (الكتالوج أو ATC)؟ `false` تعني غير محددة فلا تُحسب التعارضات.
    var isClassVerified: Bool? = nil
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

    /// نتائج `entry(for:)` مخزّنة بالاسم: كل استدعاء مسح مطابقة كامل للكتالوج، وقائمة الأدوية تستدعيه
    /// لكل زوج أدوية عند كل بناء للشاشة. يُفرَّغ المخزن عند تغيّر البطاقات المتعلَّمة.
    private static var entryCache: [String: DrugEntry?] = [:]

    static func entry(for name: String) -> DrugEntry? {
        if let cached = entryCache[name] { return cached }
        let found = normalize(name).entry
        if entryCache.count > 500 { entryCache.removeAll() }
        entryCache[name] = .some(found)
        return found
    }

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
                let brandKey = cachedBrandKey(brand)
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

    /// مفاتيح الأسماء التجارية ثابتة، فتُحسب مرة واحدة بدل إعادة حسابها لكل دواء مع كل حرف يُكتب.
    private static var brandKeyCache: [String: String] = [:]
    private static var foldedBrandKeyCache: [String: String] = [:]

    private static func cachedBrandKey(_ brand: String) -> String {
        if let cached = brandKeyCache[brand] { return cached }
        let key = normalizedKey(brand)
        brandKeyCache[brand] = key
        return key
    }

    private static func cachedFoldedBrandKey(_ brandKey: String) -> String {
        if let cached = foldedBrandKeyCache[brandKey] { return cached }
        let folded = phoneticFold(brandKey)
        foldedBrandKeyCache[brandKey] = folded
        return folded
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
            let foldedBrand = cachedFoldedBrandKey(brandKey)
            let foldedInput = phoneticFold(inputKey)
            if foldedInput == foldedBrand { return 90 }
            if foldedInput.count >= 4, foldedBrand.hasPrefix(foldedInput) { return 75 }
            return 0
        }

        var best = 0
        let foldedBrand = cachedFoldedBrandKey(brandKey)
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
        didSet {
            entryCache.removeAll()
            persistLearnedEntries()
        }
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

    /// البطاقات المدمجة مشتركة مع أندرويد وتُولَّد من mobile/src/lib/drugCatalog.ts (انظر DrugCatalogEntries.swift)،
    /// يليها مكملات رونزاك الغذائية من موقعها الرسمي (RonzacCatalog.swift).
    static let entries: [DrugEntry] = sharedEntries + ronzacEntries
}
