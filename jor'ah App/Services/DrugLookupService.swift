import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - النتيجة

/// نتيجة التعرف الذكي على اسم تجاري خارج الكتالوج المحلي: المادة الفعالة وفئتها ومصدر التعرف ودرجة الثقة.
struct DrugLookupResult: Equatable {
    enum Source: Equatable {
        /// نموذج Apple Intelligence على الجهاز (يفهم الأسماء العربية ويعمل دون اتصال).
        case onDeviceIntelligence
        /// قاعدة RxNorm من المكتبة الوطنية الأمريكية للطب (أسماء إنجليزية، تحتاج اتصالاً).
        case rxNorm

        var title: String {
            switch self {
            case .onDeviceIntelligence: "ذكاء Apple على الجهاز"
            case .rxNorm: "قاعدة RxNorm الدوائية"
            }
        }

        var symbolName: String {
            switch self {
            case .onDeviceIntelligence: "sparkles"
            case .rxNorm: "globe"
            }
        }
    }

    /// الاسم التجاري كما كتبه المستخدم بعد حذف التركيز والصيغة.
    let brandName: String
    let latinIngredient: String
    let arabicIngredient: String
    let drugClass: DrugClass
    /// من ٠ إلى ١٠٠.
    let confidence: Int
    let source: Source
    let patientTip: String?
    let caregiverNote: String?

    /// بطاقة كتالوج جاهزة للحفظ، بتوقيت وتعليمات مشتقة من الفئة.
    func makeEntry() -> DrugEntry {
        let instruction = drugClass.suggestedInstruction
        var brands: [String] = []
        for brand in [brandName, latinIngredient, arabicIngredient] where !brand.isEmpty {
            let key = DrugCatalog.normalizedKey(brand)
            if !brands.contains(where: { DrugCatalog.normalizedKey($0) == key }) { brands.append(brand) }
        }
        return DrugEntry(
            ingredient: arabicIngredient,
            latinIngredient: latinIngredient,
            brands: brands,
            drugClass: drugClass,
            timing: drugClass.suggestedTiming,
            defaultInstruction: instruction,
            patientTip: patientTip ?? DrugCatalog.patientTip(for: "", instruction: instruction),
            caregiverNote: caregiverNote ?? "تعرُّف آلي عبر \(source.title): الفئة \(drugClass.title). تحقق من الصيدلي عند أول صرف.",
            isLearned: true
        )
    }
}

// MARK: - الخدمة

/// يتعرف على الاسم التجاري الذي يكتبه المستخدم عندما لا يجده الكتالوج المحلي:
/// أولاً نموذج Apple Intelligence على الجهاز (يفهم العربية)، ثم قاعدة RxNorm للأسماء الإنجليزية.
///
/// النتيجة اقتراح يؤكده المستخدم بلمسة، ثم تُحفظ في الكتالوج المتعلَّم لتعمل مع التعارضات والجدولة.
enum DrugLookupService {
    enum LookupError: LocalizedError, Equatable {
        case notFound
        case offline

        var errorDescription: String? {
            switch self {
            case .notFound: "لم نتعرف على هذا الاسم."
            case .offline: "تعذّر الاتصال بقاعدة الأدوية. تحقق من الإنترنت ثم أعد المحاولة."
            }
        }
    }

    /// هل يتوفر الذكاء على الجهاز؟ عندها تُفهم الأسماء العربية دون اتصال.
    static var isOnDeviceIntelligenceAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    /// يتعرف على الاسم أو يرمي خطأً مفهوماً للمستخدم.
    static func lookup(_ rawName: String) async throws -> DrugLookupResult {
        let brand = DrugCatalog.brandName(from: rawName)
        guard brand.count >= 2 else { throw LookupError.notFound }

        if let result = await identifyOnDevice(brand) { return result }
        try Task.checkCancellation()

        // RxNorm لا يعرف إلا الأسماء اللاتينية.
        let hasLatinLetters = brand.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
        if hasLatinLetters {
            do {
                if let result = try await rxNormLookup(brand) { return result }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as LookupError {
                throw error
            } catch {
                throw LookupError.offline
            }
        }
        throw LookupError.notFound
    }

    // MARK: الذكاء على الجهاز

    private static func identifyOnDevice(_ brand: String) async -> DrugLookupResult? {
        #if canImport(FoundationModels)
        guard #available(iOS 26, macOS 26, visionOS 26, *), SystemLanguageModel.default.isAvailable else { return nil }
        let classList = DrugClass.allCases.map { "\($0.rawValue): \($0.title)" }.joined(separator: "\n")
        let session = LanguageModelSession(instructions: """
        أنت صيدلي خبير بالأدوية المتداولة في السعودية والخليج والعالم العربي.
        يعطيك المستخدم اسماً تجارياً لدواء (بالعربية أو الإنجليزية، وقد يكون مكتوباً بأخطاء إملائية) وعليك تحديد مادته الفعالة وفئته الدوائية.
        - latinIngredient: الاسم العلمي للمادة الفعالة بالإنجليزية بحروف صغيرة، مثل bisoprolol. للمركبات افصل بشرطة مائلة مثل amlodipine/valsartan. إن لم تعرف الدواء اتركه فارغاً.
        - arabicIngredient: الاسم العلمي نفسه بالعربية، مثل بيسوبرولول.
        - drugClassKey: مفتاح واحد فقط من القائمة التالية (اكتب المفتاح قبل النقطتين حرفياً)، أو otherMedication إن لم تنطبق أي فئة:
        \(classList)
        - confidence: ثقتك من 0 إلى 100. لا تخمّن؛ إن لم تكن متأكداً من الدواء اجعلها أقل من 50.
        - patientTip: جملة واحدة قصيرة ودافئة للمريض عن كيفية التناول.
        - caregiverNote: جملة واحدة سريرية مختصرة لمقدم الرعاية.
        """)
        do {
            let response = try await session.respond(to: "الاسم التجاري: \(brand)", generating: DrugIdentification.self)
            let content = response.content
            let latin = content.latinIngredient.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !latin.isEmpty, content.confidence >= AgentSupervisor.shared.policy.drugLookupMinConfidence else { return nil }

            let classKey = content.drugClassKey.trimmingCharacters(in: .whitespacesAndNewlines)
            let arabic = content.arabicIngredient.trimmingCharacters(in: .whitespacesAndNewlines)
            return DrugLookupResult(
                brandName: brand,
                latinIngredient: latin,
                arabicIngredient: arabic.isEmpty ? latin : arabic,
                drugClass: DrugClass(rawValue: classKey) ?? .otherMedication,
                // النموذج المحلي صغير؛ لا تُعرض ثقة أعلى من ٩٠ مهما قال.
                confidence: min(content.confidence, 90),
                source: .onDeviceIntelligence,
                patientTip: nonEmpty(content.patientTip),
                caregiverNote: nonEmpty(content.caregiverNote)
            )
        } catch {
            // أي خطأ من النموذج (حواجز الأمان، انتهاء السياق…) يُسقط هذه المرحلة بصمت وتُجرَّب RxNorm.
            return nil
        }
        #else
        return nil
        #endif
    }

    private static func nonEmpty(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // MARK: RxNorm

    private static let rxNormBase = "https://rxnav.nlm.nih.gov/REST/"

    private static func rxNormLookup(_ brand: String) async throws -> DrugLookupResult? {
        guard let candidate = try await rxNormCandidate(for: brand) else { return nil }
        try Task.checkCancellation()
        async let ingredientNames = rxNormIngredients(rxcui: candidate.rxcui)
        async let atcCodes = rxNormATCCodes(rxcui: candidate.rxcui)
        let names = try await ingredientNames
        guard !names.isEmpty else { return nil }
        let drugClass = drugClass(fromATCCodes: (try? await atcCodes) ?? [])
        let latin = names.map { $0.lowercased() }.joined(separator: "/")
        return DrugLookupResult(
            brandName: brand,
            latinIngredient: latin,
            arabicIngredient: names.map(\.capitalized).joined(separator: " / "),
            drugClass: drugClass,
            confidence: max(50, min(candidate.score, 90)),
            source: .rxNorm,
            patientTip: nil,
            caregiverNote: nil
        )
    }

    private struct ApproximateResponse: Decodable {
        struct Group: Decodable {
            struct Candidate: Decodable {
                let rxcui: String
                /// اسم المفهوم؛ يغيب عن بعض المرشّحين بحسب المصدر.
                let name: String?
            }
            let candidate: [Candidate]?
        }
        let approximateGroup: Group
    }

    private struct RelatedResponse: Decodable {
        struct Group: Decodable {
            struct ConceptGroup: Decodable {
                struct Property: Decodable { let name: String }
                let tty: String?
                let conceptProperties: [Property]?
            }
            let conceptGroup: [ConceptGroup]?
        }
        let relatedGroup: Group
    }

    private struct ClassResponse: Decodable {
        struct List: Decodable {
            struct Info: Decodable {
                struct Item: Decodable {
                    let classId: String
                    let className: String
                }
                let rxclassMinConceptItem: Item
            }
            let rxclassDrugInfo: [Info]?
        }
        let rxclassDrugInfoList: List?
    }

    /// أقرب مفهوم في RxNorm للاسم المكتوب، بعد التحقق من أن اسمه يطابق ما كُتب فعلاً.
    ///
    /// درجة التقريب التي يعيدها RxNorm مقياس مفتوح لا يصلح حداً، وقد يعيد أسماء بعيدة
    /// («concor» ← «Concord grape»)، لذا يُقبل المرشّح فقط إن تطابق اسمه كاملاً أو كلمته الأولى
    /// مع الاسم المكتوب، أو اختلف عنه بحرف واحد في الأسماء الطويلة.
    private static func rxNormCandidate(for brand: String) async throws -> (rxcui: String, score: Int)? {
        let response = try await fetch(ApproximateResponse.self, path: "approximateTerm.json", query: [
            URLQueryItem(name: "term", value: brand),
            URLQueryItem(name: "maxEntries", value: "6")
        ])
        let wanted = brand.lowercased().trimmingCharacters(in: .whitespaces)
        for candidate in response.approximateGroup.candidate ?? [] {
            guard let name = candidate.name?.lowercased().trimmingCharacters(in: .whitespaces), !name.isEmpty else { continue }
            let firstWord = name.split(separator: " ").first.map(String.init) ?? name
            if name == wanted || firstWord == wanted { return (candidate.rxcui, 85) }
            // تسامح بحرف واحد للأسماء الطويلة فقط وبنفس البداية؛ تعريف دواء خاطئ أسوأ من عدم التعرف.
            if wanted.count >= 8, name.prefix(3) == wanted.prefix(3), editDistance(name, wanted) <= 1 { return (candidate.rxcui, 70) }
        }
        return nil
    }

    /// مسافة ليفنشتاين البسيطة بين اسمين قصيرين.
    private static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    /// المواد الفعالة (IN) المرتبطة بالمفهوم.
    private static func rxNormIngredients(rxcui: String) async throws -> [String] {
        let response = try await fetch(RelatedResponse.self, path: "rxcui/\(rxcui)/related.json", query: [
            URLQueryItem(name: "tty", value: "IN")
        ])
        let names = (response.relatedGroup.conceptGroup ?? [])
            .filter { $0.tty == "IN" }
            .flatMap { $0.conceptProperties ?? [] }
            .map(\.name)
        var unique: [String] = []
        for name in names where !unique.contains(name) { unique.append(name) }
        return unique
    }

    /// رموز ATC لكل مستويات التصنيف المرتبطة بالمفهوم.
    private static func rxNormATCCodes(rxcui: String) async throws -> [String] {
        let response = try await fetch(ClassResponse.self, path: "rxclass/class/byRxcui.json", query: [
            URLQueryItem(name: "rxcui", value: rxcui),
            URLQueryItem(name: "relaSource", value: "ATC")
        ])
        return (response.rxclassDrugInfoList?.rxclassDrugInfo ?? []).map(\.rxclassMinConceptItem.classId)
    }

    private static func fetch<T: Decodable>(_ type: T.Type, path: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: rxNormBase + path)
        components?.queryItems = query
        guard let url = components?.url else { throw LookupError.notFound }
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LookupError.offline
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: تحويل ATC إلى فئات جرعة

    /// بادئات ATC مرتبطة بفئات الكتالوج؛ تُطابَق الأطول أولاً لأنها الأكثر تحديداً.
    private static let atcPrefixes: [(prefix: String, drugClass: DrugClass)] = [
        ("C07", .betaBlocker), ("C08D", .nonDihydropyridineCCB), ("C08C", .dihydropyridineCCB),
        ("C09A", .aceInhibitor), ("C09B", .aceInhibitor), ("C09C", .arb), ("C09D", .arb),
        ("C03A", .diuretic), ("C03B", .diuretic), ("C03C", .diuretic), ("C03D", .potassiumSparingDiuretic),
        ("C02CA", .alphaBlocker), ("G04CA", .alphaBlocker), ("G04CB", .fiveAlphaReductase), ("C02", .otherAntihypertensive),
        ("C01AA", .cardiacGlycoside), ("C01B", .antiarrhythmic), ("C01DA", .nitrate), ("G04BE", .pde5Inhibitor), ("C01", .otherCardiac),
        ("C10AA", .statin), ("C10BA", .statin), ("C10AB", .fibrate), ("C10AX06", .omega3), ("C10", .otherLipid),
        ("B01AA", .anticoagulant), ("B01AE", .anticoagulant), ("B01AF", .anticoagulant), ("B01AC", .antiplatelet),
        ("M01A", .nsaid), ("N02BA", .nsaid), ("N02B", .analgesic), ("N02A", .opioid), ("N02CC", .triptan),
        ("A10BA", .biguanide), ("A10BB", .sulfonylurea), ("A10A", .insulin), ("A10BH", .dpp4Inhibitor),
        ("A10BK", .sglt2Inhibitor), ("A10BJ", .glp1Agonist), ("A10B", .otherAntidiabetic),
        ("A02BC", .protonPumpInhibitor), ("A02BA", .h2Blocker), ("A02A", .antacid), ("A06", .laxative),
        ("A04", .antiemetic), ("A03FA", .antiemetic), ("A02", .otherGastro), ("A03", .otherGastro), ("A07", .otherGastro),
        ("H03AA", .thyroid), ("H03B", .antithyroid), ("H02", .corticosteroid),
        ("A12AA", .calcium), ("B03A", .iron), ("A11CC", .vitaminD), ("A12BA", .potassium), ("A12", .mineral), ("A11", .supplement),
        ("N06DA", .cholinesteraseInhibitor), ("N06DX01", .nmdaAntagonist),
        ("N05BA", .benzodiazepine), ("N05CD", .benzodiazepine), ("N05CF", .zDrug),
        ("R06AA", .firstGenAntihistamine), ("R06AB", .firstGenAntihistamine), ("R06AD", .firstGenAntihistamine),
        ("R06AE", .secondGenAntihistamine), ("R06AX", .secondGenAntihistamine),
        ("G04BD", .anticholinergic), ("N06AB", .ssri), ("N06AX16", .snri), ("N06AX21", .snri), ("N06AX23", .snri),
        ("N06AA", .tricyclic), ("N06AX", .otherAntidepressant), ("N05A", .antipsychotic),
        ("N03AX12", .gabapentinoid), ("N03AX16", .gabapentinoid), ("N03A", .anticonvulsant),
        ("J01MA", .fluoroquinolone), ("J01C", .penicillin), ("J01FA", .macrolide), ("J01D", .cephalosporin),
        ("J01A", .tetracycline), ("J01", .otherAntibiotic), ("J02", .antifungal), ("J05", .antiviral),
        ("N04BA", .levodopa), ("N04BC", .dopamineAgonist),
        ("R03AC", .bronchodilator), ("R03BB", .bronchodilator), ("R03BA", .inhaledCorticosteroid), ("R03DC", .leukotriene),
        ("R01A", .decongestant), ("R01B", .decongestant), ("M04", .antigout), ("M05BA", .bisphosphonate), ("L04", .immunosuppressant)
    ]

    private static func drugClass(fromATCCodes codes: [String]) -> DrugClass {
        let upper = codes.map { $0.uppercased() }
        var best: (length: Int, drugClass: DrugClass)?
        for (prefix, drugClass) in atcPrefixes where upper.contains(where: { $0.hasPrefix(prefix) }) {
            if prefix.count > (best?.length ?? 0) { best = (prefix.count, drugClass) }
        }
        return best?.drugClass ?? .otherMedication
    }
}

// MARK: - توقيت وتعليمات افتراضية من الفئة

extension DrugClass {
    /// التوقيت الحيوي المعتاد للفئة عندما لا توجد بطاقة مدمجة.
    var suggestedTiming: PreferredTiming {
        switch self {
        case .statin: .evening
        case .protonPumpInhibitor, .thyroid, .iron, .bisphosphonate, .diuretic, .potassiumSparingDiuretic, .aceInhibitor, .arb, .betaBlocker,
             .sulfonylurea, .ssri, .snri, .corticosteroid, .dpp4Inhibitor, .sglt2Inhibitor, .otherAntihypertensive: .morning
        case .benzodiazepine, .zDrug, .firstGenAntihistamine, .tricyclic, .cholinesteraseInhibitor: .bedtime
        case .nsaid, .biguanide, .insulin, .calcium, .vitaminD, .omega3, .mineral, .supplement, .levodopa, .glp1Agonist: .withMeals
        default: .anyTime
        }
    }

    /// تعليمات التناول المعتادة للفئة.
    var suggestedInstruction: IntakeInstruction {
        switch self {
        case .protonPumpInhibitor, .thyroid, .iron, .bisphosphonate: .emptyStomach
        case .nsaid, .biguanide, .calcium, .vitaminD, .omega3, .mineral, .supplement, .corticosteroid: .withFood
        case .sulfonylurea, .insulin, .levodopa: .beforeFood
        case .benzodiazepine, .zDrug, .firstGenAntihistamine, .tricyclic: .beforeSleep
        default: .none
        }
    }
}

// MARK: - مخطط النموذج

#if canImport(FoundationModels)
/// ما يطلبه التطبيق من نموذج الجهاز عن اسم تجاري واحد.
@available(iOS 26, macOS 26, visionOS 26, *)
@Generable(description: "تعريف دواء من اسمه التجاري")
private nonisolated struct DrugIdentification {
    @Guide(description: "الاسم العلمي للمادة الفعالة بالإنجليزية بحروف صغيرة، أو نص فارغ إن لم تعرف الدواء")
    var latinIngredient: String
    @Guide(description: "الاسم العلمي بالعربية")
    var arabicIngredient: String
    @Guide(description: "مفتاح الفئة الدوائية من القائمة في التعليمات، أو otherMedication")
    var drugClassKey: String
    @Guide(description: "درجة الثقة من 0 إلى 100", .range(0...100))
    var confidence: Int
    @Guide(description: "نصيحة قصيرة للمريض بالعربية عن طريقة التناول")
    var patientTip: String
    @Guide(description: "ملاحظة سريرية مختصرة بالعربية لمقدم الرعاية")
    var caregiverNote: String
}
#endif
