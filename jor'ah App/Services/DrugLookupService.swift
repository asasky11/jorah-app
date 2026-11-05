import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - النتيجة

/// نتيجة التعرف الذكي على اسم تجاري خارج الكتالوج المحلي: المادة الفعالة وفئتها ومصدر التعرف ودرجة الثقة.
struct DrugLookupResult: Equatable {
    enum Source: Equatable {
        /// قائمة الأدوية البشرية لهيئة الغذاء والدواء السعودية (المرجع الرسمي للأسماء التجارية المسجلة).
        case sfda
        /// الموقع الرسمي لشركة رونزاك السعودية للمكملات الغذائية (يفهم العربية والإنجليزية).
        case ronzac
        /// قاعدة RxNorm من المكتبة الوطنية الأمريكية للطب (أسماء إنجليزية، تحتاج اتصالاً).
        case rxNorm
        /// نموذج Apple Intelligence على الجهاز (يفهم الأسماء العربية ويعمل دون اتصال)؛ ليس مصدراً رسمياً فلا يُعتمد تلقائياً.
        case onDeviceIntelligence

        var title: String {
            switch self {
            case .sfda: "قائمة الأدوية البشرية لهيئة الغذاء والدواء"
            case .ronzac: DrugCatalog.ronzacSourceTitle
            case .rxNorm: "قاعدة RxNorm الدوائية"
            case .onDeviceIntelligence: "ذكاء Apple على الجهاز"
            }
        }

        var symbolName: String {
            switch self {
            case .sfda: "checkmark.shield.fill"
            case .ronzac: "leaf.fill"
            case .rxNorm: "globe"
            case .onDeviceIntelligence: "sparkles"
            }
        }

        var url: URL {
            switch self {
            case .sfda: URL(string: "https://www.sfda.gov.sa/ar/drugs-list")!
            case .ronzac: DrugCatalog.ronzacSourceURL
            case .rxNorm: URL(string: "https://rxnav.nlm.nih.gov/")!
            case .onDeviceIntelligence: URL(string: "https://www.apple.com/apple-intelligence/")!
            }
        }

        /// مصدر رسمي يصلح للإضافة التلقائية عند الجدولة.
        var isOfficial: Bool { self != .onDeviceIntelligence }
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
    /// رابط صفحة المصدر التي أُخذت منها البيانات.
    var sourceURL: URL? = nil
    /// الاسم التجاري العربي والتركيز والشكل كما سجّلتها الهيئة.
    var arabicBrand: String? = nil
    var strength: String? = nil
    var dosageForm: String? = nil
    /// هل الفئة موثّقة (من الكتالوج أو رمز ATC رسمي)؟
    var isClassVerified: Bool = true
    /// البطاقة الموثّقة في الكتالوج لهذه المادة إن وُجدت؛ تُستعار منها الفئة والنصائح السريرية.
    var catalogEntry: DrugEntry? = nil

    /// بطاقة كتالوج جاهزة للحفظ. لا تأليف: النصائح من بطاقة الكتالوج الموثّقة إن وُجدت، وإلا نصيحة عامة من طريقة التناول،
    /// والفئة إما موثّقة بمصدر أو تُعلن صراحة أنها غير محددة.
    func makeEntry() -> DrugEntry {
        var brands: [String] = []
        for brand in [brandName, arabicBrand ?? "", latinIngredient, arabicIngredient] where !brand.isEmpty {
            let key = DrugCatalog.normalizedKey(brand)
            if !brands.contains(where: { DrugCatalog.normalizedKey($0) == key }) { brands.append(brand) }
        }
        var registered = ""
        if source == .sfda {
            registered = "مسجل لدى هيئة الغذاء والدواء"
            if let arabicBrand { registered += " باسم «\(arabicBrand)»" }
            if let strength, !strength.isEmpty { registered += "، التركيز \(strength)" }
            if let dosageForm, !dosageForm.isEmpty { registered += "، \(dosageForm)" }
            registered += "."
        }
        if let base = catalogEntry {
            // بطاقة بُنيت للتو من المصدر (مثل منتج رونزاك) تحمل أسماءها الرسمية كاملة فتُضم إلى ما كتبه المستخدم.
            if base.isLearned {
                for brand in base.brands where !brands.contains(where: { DrugCatalog.normalizedKey($0) == DrugCatalog.normalizedKey(brand) }) { brands.append(brand) }
            }
            var entry = DrugEntry(
                ingredient: base.ingredient, latinIngredient: base.latinIngredient, brands: brands, drugClass: base.drugClass,
                timing: base.timing, defaultInstruction: base.defaultInstruction, patientTip: base.patientTip,
                caregiverNote: registered.isEmpty ? base.caregiverNote : "\(base.caregiverNote) \(registered)", isLearned: true
            )
            entry.source = source.title
            entry.sourceURL = sourceURL ?? source.url
            entry.verifiedAt = .now
            entry.isClassVerified = true
            return entry
        }
        let verified = isClassVerified && source.isOfficial
        let instruction: IntakeInstruction = verified ? drugClass.suggestedInstruction : .none
        let classText = verified
            ? "الفئة \(drugClass.title) وفق تصنيف ATC في \(Source.rxNorm.title)."
            : "الفئة الدوائية غير محددة بعد (لم تتوفر في المصادر الرسمية)، فلا تُحسب التعارضات لهذا الدواء؛ راجع الصيدلي."
        let note = caregiverNote ?? ["تعريف من \(source.title).", registered, classText, "تحقق من الصيدلي عند أول صرف."].filter { !$0.isEmpty }.joined(separator: " ")
        var entry = DrugEntry(
            ingredient: arabicIngredient,
            latinIngredient: latinIngredient,
            brands: brands,
            drugClass: verified ? drugClass : .otherMedication,
            timing: verified ? drugClass.suggestedTiming : .anyTime,
            defaultInstruction: instruction,
            patientTip: patientTip ?? DrugCatalog.patientTip(for: "", instruction: instruction),
            caregiverNote: note,
            isLearned: true
        )
        entry.source = source.title
        entry.sourceURL = sourceURL ?? source.url
        entry.verifiedAt = .now
        entry.isClassVerified = verified
        return entry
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
    /// ترتيب المصادر: قائمة هيئة الغذاء والدواء (الاسم التجاري المسجل ← الاسم العلمي)، ثم الموقع الرسمي لرونزاك للمكملات
    /// الغذائية (عربي وإنجليزي)، ثم RxNorm (المادة وتصنيف ATC)، وأخيراً ذكاء الجهاز للأسماء العربية فقط كاقتراح يحتاج
    /// تأكيد المستخدم ولا يُعتمد تلقائياً. لا يؤلّف شيئاً.
    static func lookup(_ rawName: String) async throws -> DrugLookupResult {
        let brand = DrugCatalog.brandName(from: rawName)
        guard brand.count >= 2 else { throw LookupError.notFound }

        // قائمة الهيئة وRxNorm تبحثان بالاسم اللاتيني كما هو مطبوع على العبوة؛ موقع رونزاك يقبل العربية أيضاً.
        let hasLatinLetters = brand.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
        var offline = false
        if hasLatinLetters {
            do {
                if let result = try await sfdaLookup(brand) { return result }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                offline = true
            }
            try Task.checkCancellation()
        }
        do {
            if let result = try await ronzacLookup(brand) { return result }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            offline = true
        }
        try Task.checkCancellation()
        if hasLatinLetters {
            do {
                if let result = try await rxNormLookup(brand) { return result }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as LookupError where error == .notFound {
                throw error
            } catch {
                offline = true
            }
            try Task.checkCancellation()
        }
        if let result = await identifyOnDevice(brand) { return result }
        throw offline ? LookupError.offline : LookupError.notFound
    }

    /// يحفظ نتيجة موثّقة في الكتالوج المتعلَّم ويعيد البطاقة.
    @discardableResult
    static func learn(_ result: DrugLookupResult) -> DrugEntry {
        let entry = result.makeEntry()
        DrugCatalog.learn(entry)
        return entry
    }

    // MARK: قائمة الأدوية البشرية لهيئة الغذاء والدواء

    private static let sfdaListURL = "https://www.sfda.gov.sa/ar/drugs-list"

    /// أملاح وصيغ تُحذف من الاسم العلمي للوصول إلى المادة الفعالة (AMLODIPINE BESILATE ← amlodipine).
    private static let saltWords: Set<String> = [
        "hydrochloride", "hcl", "besilate", "besylate", "mesilate", "mesylate", "maleate", "succinate", "tartrate", "fumarate", "citrate", "sulfate", "sulphate",
        "acetate", "phosphate", "sodium", "potassium", "calcium", "magnesium", "trihydrate", "monohydrate", "dihydrate", "sesquihydrate", "anhydrous", "hemihydrate",
        "bromide", "hydrobromide", "tosylate", "medoxomil", "cilexetil", "arginine", "axetil", "pivoxil", "etexilate", "benzoate", "lactate", "oxalate", "dipropionate",
        "propionate", "valerate", "furoate", "micronized", "base", "free", "as", "bp", "usp", "ph", "eur",
    ]

    struct SFDARegistration: Equatable {
        let scientificName: String
        let tradeName: String
        let strength: String
        let dosageForm: String
    }

    /// يحوّل الاسم العلمي للهيئة إلى مادة فعالة بصيغة الكتالوج اللاتينية؛ التركيبات تُفصل بـ «/».
    static func latinIngredient(fromScientific scientific: String) -> String {
        let known = Set(DrugCatalog.allEntries.map(\.latinIngredient))
        let parts = scientific.lowercased()
            .replacingOccurrences(of: " and ", with: ",")
            .split(whereSeparator: { $0 == "," || $0 == "+" })
            .map { part -> String in
                let full = part.replacingOccurrences(of: "[()]", with: " ", options: .regularExpression)
                    .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
                // «potassium chloride» مادة بحد ذاتها في الكتالوج، فلا تُحذف أملاحها.
                if known.contains(full) { return full }
                let words = full.split(separator: " ").map(String.init)
                let kept = words.filter { !saltWords.contains($0) }
                return (kept.isEmpty ? words : kept).joined(separator: " ")
            }
            .filter { !$0.isEmpty }
        return parts.joined(separator: "/")
    }

    /// يقرأ صفوف جدول القائمة الرسمية (الاسم العلمي، الاسم التجاري، التركيز، الشكل الصيدلاني).
    static func parseSFDAList(_ html: String) -> [SFDARegistration] {
        SFDAAlertParser.tableRows(html).compactMap { cells in
            guard cells.count >= 4 else { return nil }
            let scientific = SFDAAlertParser.stripTags(cells[0]), trade = SFDAAlertParser.stripTags(cells[1])
            guard !scientific.isEmpty, !trade.isEmpty else { return nil }
            return SFDARegistration(scientificName: scientific, tradeName: trade, strength: SFDAAlertParser.stripTags(cells[2]), dosageForm: SFDAAlertParser.stripTags(cells[3]))
        }
    }

    private static func sfdaLookup(_ brand: String) async throws -> DrugLookupResult? {
        var components = URLComponents(string: sfdaListURL)!
        components.queryItems = [URLQueryItem(name: "TradeName", value: brand)]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("ar", forHTTPHeaderField: "Accept-Language")
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), let html = String(data: data, encoding: .utf8) else { throw LookupError.offline }
        let rows = parseSFDAList(html)
        let key = DrugCatalog.normalizedKey(brand)
        guard let registration = rows.first(where: { DrugCatalog.normalizedKey($0.tradeName).contains(key) }) ?? rows.first else { return nil }
        let latin = latinIngredient(fromScientific: registration.scientificName)
        guard !latin.isEmpty else { return nil }
        // المادة في الكتالوج الموثّق: الفئة والنصائح من بطاقته، والاسم التجاري الجديد من الهيئة.
        if let catalogEntry = DrugCatalog.entries.first(where: { $0.latinIngredient == latin || $0.latinIngredient == latin.replacingOccurrences(of: "/", with: "-") }) {
            return DrugLookupResult(
                brandName: brand, latinIngredient: catalogEntry.latinIngredient, arabicIngredient: catalogEntry.ingredient, drugClass: catalogEntry.drugClass,
                confidence: 95, source: .sfda, patientTip: nil, caregiverNote: nil, sourceURL: url,
                arabicBrand: registration.tradeName, strength: registration.strength, dosageForm: registration.dosageForm, isClassVerified: true, catalogEntry: catalogEntry
            )
        }
        // المادة غير معروفة في الكتالوج: الفئة من تصنيف ATC الرسمي عبر RxNorm إن توفرت، وإلا تُعلن غير محددة.
        var drugClass = DrugClass.otherMedication
        var verified = false
        if let first = latin.split(separator: "/").first.map(String.init),
           let candidate = try? await rxNormCandidate(for: first),
           let codes = try? await rxNormATCCodes(rxcui: candidate.rxcui), !codes.isEmpty {
            drugClass = self.drugClass(fromATCCodes: codes)
            verified = true
        }
        let arabic = registration.scientificName.lowercased().split(whereSeparator: { $0 == "," || $0 == "+" }).map { $0.trimmingCharacters(in: .whitespaces).capitalized }.joined(separator: " / ")
        return DrugLookupResult(
            brandName: brand, latinIngredient: latin, arabicIngredient: arabic, drugClass: drugClass, confidence: 90, source: .sfda,
            patientTip: nil, caregiverNote: nil, sourceURL: url, arabicBrand: registration.tradeName, strength: registration.strength,
            dosageForm: registration.dosageForm, isClassVerified: verified
        )
    }

    // MARK: الموقع الرسمي لرونزاك (مكملات غذائية)

    private static let ronzacAPI = "https://ronzac.com/wp-json/wc/store/products"

    private struct RonzacStoreProduct: Decodable {
        struct Category: Decodable { let name: String }
        let id: Int
        let name: String
        let slug: String
        let permalink: String
        let sku: String
        let description: String
        let categories: [Category]
    }

    /// أقسام وصف المنتج تحت عناوين h3 (المكونات، دواعي الاستعمال، الجرعة، الشكل) كما ينشرها الموقع.
    static func ronzacSections(_ html: String) -> [String: String] {
        var sections: [String: String] = [:]
        let pattern = try! NSRegularExpression(pattern: "<h3[^>]*>(.*?)</h3>(.*?)(?=<h3|$)", options: [.dotMatchesLineSeparators])
        let range = NSRange(html.startIndex..., in: html)
        for match in pattern.matches(in: html, range: range) {
            guard let titleRange = Range(match.range(at: 1), in: html), let bodyRange = Range(match.range(at: 2), in: html) else { continue }
            sections[ronzacText(String(html[titleRange])).lowercased()] = ronzacText(String(html[bodyRange]))
        }
        return sections
    }

    private static func ronzacText(_ html: String) -> String {
        let withBreaks = html.replacingOccurrences(of: "<[^>]+>", with: "\n", options: .regularExpression)
        return SFDAAlertParser.stripTags(withBreaks)
            .replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s*\\n\\s*", with: "\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func ronzacSection(_ sections: [String: String], _ needles: String...) -> String {
        for (key, value) in sections where needles.contains(where: { key.contains($0) }) { return value }
        return ""
    }

    private static let ronzacFormWordsEN = "\\b(capsules?|caps|kapslen|tablets?|tabs?|fct|softgels?|soft gels?|gummies|vials?|bottles?|sachets?|suppositories|syrup|oral drops|drops|drink|drinkable|ointment|cream|gel|eff|eff tab|effervescent|chewable|soft|adult|pediatric|\\d+\\s*(mg|mcg|µg|iu|ml|gm|g)|(?<![-\\w])\\d+)\\b"
    private static let ronzacFormWordsAR = "(كبسولات|كبسولة|كبسولات جيلاتينية|جيلاتينية|أقراص|اقراص|قرص|مغلفة|فوّارة|فوارة|فوّار|فوار|شراب|غومي|أمبولات|امبولات|أمبولة|تحاميل|نقط بالفم|نقط|بخاخ أنف|بخاخ|مرهم|جل|العبوة|وحدة دوليّة|وحدة دولية|ميكروغرام|ملغم|ملجم|مل|IU|\\d+)"

    /// الاسم التجاري وحده دون الصيغة والتركيز وحجم العبوة («Thiozac 600 mg» ← «Thiozac»)، كما في ronzacCatalog.ts.
    static func ronzacBrandWord(_ name: String, arabic: Bool = false) -> String {
        name.replacingOccurrences(of: arabic ? ronzacFormWordsAR : ronzacFormWordsEN, with: " ", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "[®™()،,+:–-]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// اسم المنتج دون حجم العبوة واللغة.
    private static func ronzacCleanName(_ name: String) -> String {
        SFDAAlertParser.stripTags(name)
            .replacingOccurrences(of: "\\s*[,،]\\s*\\d+.*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s*\\d+\\s*(كبسولة|كبسولات|أمبولة|امبولة|أمبولات|قرص|أقراص|اقراص|غومي|قطعة|كيس|أكياس|جم|غم|مل)\\s*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+\\d+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[\\s(\\-–]+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func ronzacSimpleKey(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "[®™()،,+:–-]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func ronzacLanguage(_ permalink: String) -> String {
        if let match = permalink.range(of: "^https://ronzac\\.com/(ar|fr|de|es)/", options: .regularExpression) {
            return String(permalink[match]).replacingOccurrences(of: "https://ronzac.com/", with: "").replacingOccurrences(of: "/", with: "")
        }
        return "en"
    }

    private static func ronzacForm(_ text: String) -> String {
        let rules: [(String, String)] = [
            ("effervescent|eff tab|brause", "قرص فوّار"), ("gumm", "حلوى مضغ (غومي)"), ("softgel|soft gel", "كبسولة هلامية"),
            ("vial|ampoule", "أمبولة شرب"), ("sachet", "كيس"), ("syrup", "شراب"), ("oral drops|drops", "نقط"), ("nasal|spray", "بخاخ"),
            ("ointment", "مرهم"), ("cream", "كريم"), ("gel", "جل"), ("lotion|shampoo", "مستحضر موضعي"), ("powder", "بودرة"),
            ("tab", "قرص"), ("caps|kaps", "كبسولة"),
        ]
        for (pattern, form) in rules where text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil { return form }
        return "مكمل غذائي"
    }

    private static func ronzacIsTopical(_ form: String) -> Bool { ["مرهم", "كريم", "جل", "مستحضر موضعي", "بخاخ"].contains(form) }

    private static func ronzacClass(ingredients: String, categories: [String], form: String) -> DrugClass {
        let first = ingredients.split(whereSeparator: { $0 == "," || $0 == "\n" }).first.map { $0.lowercased() } ?? ""
        let all = ingredients.lowercased()
        let cats = categories.joined(separator: " ").lowercased()
        func has(_ pattern: String, in text: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }
        if ronzacIsTopical(form) { return .supplement }
        if has("vitamin d|cholecalciferol", in: first) { return .vitaminD }
        if has("omega|fish oil|epa|dha|sea buckthorn|krill", in: first) { return .omega3 }
        if has("^iron|ferrous|ferric", in: first) { return .iron }
        if has("^calcium", in: first) { return .calcium }
        if has("multivitamin", in: cats) || has("zinc|magnesium|selenium|calcium|iron|potassium|manganese|copper|chromium", in: first) { return .mineral }
        if has("vitamin|mineral", in: cats) && has("zinc|magnesium|selenium|iron", in: all) { return .mineral }
        return .supplement
    }

    private static func ronzacSchedule(dose: String, form: String) -> (PreferredTiming, IntakeInstruction) {
        let text = dose.lowercased()
        func has(_ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }
        if ronzacIsTopical(form) { return (.anyTime, .none) }
        if has("before (a |the )?(main )?meal|before breakfast|before food|30 min(utes)? before") { return (.withMeals, .beforeFood) }
        if has("empty stomach") { return (.morning, .emptyStomach) }
        if has("bedtime|before sleep|at night|before bed") { return (.bedtime, .beforeSleep) }
        if has("after (a |the )?(main )?meal|after food|after breakfast|after lunch|after dinner") { return (.withMeals, .withFood) }
        if has("with (a |the )?(main )?meal|with food|during meal") { return (.withMeals, .withFood) }
        if has("morning") { return (.morning, .none) }
        return (.withMeals, .withFood)
    }

    private static let ronzacClassTitles: [DrugClass: String] = [.vitaminD: "فيتامين د", .omega3: "أوميغا", .iron: "حديد", .calcium: "كالسيوم", .mineral: "معادن وفيتامينات", .supplement: "مكمل غذائي"]

    /// يبحث في الموقع الرسمي لرونزاك عن اسم (عربي أو إنجليزي). لا يُقبل منتج لمجرد ظهوره في نتائج البحث: يجب أن يطابق اسمه
    /// أو اسمه التجاري دون الصيغة ما كُتب. يعيد nil إن لم يوجد ويرمي خطأً عند تعذر الاتصال.
    private static func ronzacLookup(_ brand: String) async throws -> DrugLookupResult? {
        var components = URLComponents(string: ronzacAPI)!
        components.queryItems = [
            URLQueryItem(name: "search", value: brand), URLQueryItem(name: "per_page", value: "30"),
            URLQueryItem(name: "_fields", value: "id,name,slug,permalink,sku,description,categories"),
        ]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw LookupError.offline }
        let items = try JSONDecoder().decode([RonzacStoreProduct].self, from: data)
        let wanted = ronzacSimpleKey(brand)
        let english = items.filter { ronzacLanguage($0.permalink) == "en" }
        let arabic = items.filter { ronzacLanguage($0.permalink) == "ar" }
        func matches(_ name: String, arabic: Bool) -> Bool {
            let clean = ronzacCleanName(name)
            let key = ronzacSimpleKey(clean)
            let word = ronzacSimpleKey(ronzacBrandWord(clean, arabic: arabic))
            // الاسم كاملاً، أو الاسم التجاري دون الصيغة مطابقاً لما كُتب أو بدايةً له؛ البداية الجزئية («C-Ronz» وحدها) تطابق منتجات كثيرة فلا تُقبل.
            if key == wanted { return true }
            return word.count >= 3 && (word == wanted || wanted.hasPrefix(word + " "))
        }
        var pair: (en: RonzacStoreProduct, ar: RonzacStoreProduct?)?
        if let hit = english.first(where: { matches($0.name, arabic: false) }) {
            pair = (hit, arabic.first { $0.sku == hit.sku })
        } else if let hit = arabic.first(where: { matches($0.name, arabic: true) }), let en = english.first(where: { $0.sku == hit.sku }) {
            pair = (en, hit)
        }
        guard let (en, ar) = pair else { return nil }

        let sections = ronzacSections(en.description)
        let arabicSections = ar.map { ronzacSections($0.description) } ?? [:]
        let nameEn = ronzacCleanName(en.name)
        let nameAr = ar.map { ronzacCleanName($0.name) } ?? ""
        let presentation = ronzacSection(sections, "presentation", "darreichungsform")
        let form = ronzacForm("\(nameEn) \(presentation)")
        let ingredientsEn = ronzacSection(sections, "ingredient", "inhaltsstoffe")
        let doseEn = ronzacSection(sections, "how to use", "dose", "anwendung")
        let doseAr = ronzacSection(arabicSections, "الجرعة", "كيفية الاستخدام")
        let drugClass = ronzacClass(ingredients: ingredientsEn, categories: en.categories.map(\.name), form: form)
        let (timing, instruction) = ronzacSchedule(dose: doseEn, form: form)
        let arabicWord = ronzacBrandWord(nameAr, arabic: true)
        let id = ronzacBrandWord(nameEn).lowercased().isEmpty ? en.slug : ronzacBrandWord(nameEn).lowercased()
        let note = [
            "مكمل غذائي من رونزاك (\(ronzacClassTitles[drugClass] ?? "مكمل غذائي")).",
            ronzacSection(arabicSections, "مكونات").isEmpty ? "" : "المكونات: \(ronzacSection(arabicSections, "مكونات")).",
            ronzacSection(arabicSections, "دواعي").isEmpty ? "" : "دواعي الاستعمال: \(ronzacSection(arabicSections, "دواعي")).",
            ronzacSection(arabicSections, "شكل المنتج").isEmpty ? "" : "الشكل: \(ronzacSection(arabicSections, "شكل المنتج")).",
            "ليس دواءً مسجلاً؛ أخبر الطبيب أو الصيدلي به مع بقية الأدوية.",
        ].filter { !$0.isEmpty }.joined(separator: " ")
        // البطاقة المتعلَّمة تحمل توقيت وتعليمات الجرعة الرسمية عبر catalogEntry حتى لا تُشتق من الفئة وحدها.
        var entry = DrugEntry(
            ingredient: arabicWord.isEmpty ? (nameAr.isEmpty ? nameEn : nameAr) : arabicWord, latinIngredient: id,
            brands: [nameEn, nameAr, ronzacBrandWord(nameEn), arabicWord].filter { !$0.isEmpty },
            drugClass: drugClass, timing: timing, defaultInstruction: instruction,
            patientTip: doseAr.isEmpty ? (doseEn.isEmpty ? "بحسب إرشادات العبوة." : doseEn) : doseAr, caregiverNote: note
        )
        entry.isLearned = true
        entry.source = DrugCatalog.ronzacSourceTitle
        entry.sourceURL = URL(string: ar?.permalink ?? en.permalink)
        entry.verifiedAt = .now
        entry.isClassVerified = true
        return DrugLookupResult(
            brandName: brand, latinIngredient: id, arabicIngredient: entry.ingredient, drugClass: drugClass, confidence: 92, source: .ronzac,
            patientTip: entry.patientTip, caregiverNote: note, sourceURL: entry.sourceURL, arabicBrand: nameAr.isEmpty ? nil : nameAr,
            strength: ingredientsEn.isEmpty ? nil : ingredientsEn, dosageForm: form, isClassVerified: true, catalogEntry: entry
        )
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
                // ذكاء الجهاز ليس مصدراً رسمياً: لا تُؤخذ منه نصائح سريرية وتبقى فئته غير موثّقة حتى يؤكدها المستخدم مع الصيدلي.
                patientTip: nil,
                caregiverNote: nil,
                isClassVerified: false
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
        let codes = (try? await atcCodes) ?? []
        let drugClass = drugClass(fromATCCodes: codes)
        let latin = names.map { $0.lowercased() }.joined(separator: "/")
        return DrugLookupResult(
            brandName: brand,
            latinIngredient: latin,
            arabicIngredient: names.map(\.capitalized).joined(separator: " / "),
            drugClass: drugClass,
            confidence: max(50, min(candidate.score, 90)),
            source: .rxNorm,
            patientTip: nil,
            caregiverNote: nil,
            sourceURL: URL(string: "https://mor.nlm.nih.gov/RxNav/search?searchBy=RXCUI&searchTerm=\(candidate.rxcui)"),
            isClassVerified: !codes.isEmpty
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
