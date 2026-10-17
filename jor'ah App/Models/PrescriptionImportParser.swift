import Foundation

/// يحلل نص وصفة طبية مُلصقاً أو مستخرجاً من صورة (عبر OCR) سطراً سطراً، ويفرز منه الأدوية التي
/// يتعرّف عليها كتالوج جرعة بثقة؛ الأسطر الأخرى (التاريخ، اسم الطبيب، العيادة…) تُتجاهل تلقائياً
/// لأنها لا تطابق أي اسم تجاري معروف.
enum PrescriptionImportParser {
    /// دواء مكتشف من سطر واحد في النص: الاسم المعتمد للحفظ، السطر الأصلي للمراجعة، وعدد مرات الاستخدام المقترح.
    struct ExtractedMedication: Identifiable, Equatable {
        let id = UUID()
        let rawLine: String
        let name: String
        let dosesPerDay: Int
        let match: DrugMatch?
    }

    /// يحلل النص الكامل إلى قائمة أدوية مكتشفة، بلا تكرار لنفس المادة الفعالة.
    static func extractMedications(from text: String) -> [ExtractedMedication] {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count >= 2 }

        var results: [ExtractedMedication] = []
        var seenIngredientIDs = Set<String>()
        for line in lines {
            guard let match = DrugCatalog.matches(for: line, limit: 1).first(where: { $0.isConfident }) else { continue }
            guard seenIngredientIDs.insert(match.entry.id).inserted else { continue }
            results.append(ExtractedMedication(
                rawLine: line,
                name: match.matchedBrand,
                dosesPerDay: frequency(in: line),
                match: match
            ))
        }
        return results
    }

    /// عدد مرات الاستخدام اليومي من الصيغ الشائعة في الوصفات؛ مرة واحدة افتراضياً إن لم يُذكر غير ذلك.
    /// تُحذف الفراغات قبل المطابقة حتى تتساوى «3 مرات» و«3مرات».
    private static func frequency(in line: String) -> Int {
        let key = DrugCatalog.normalizedKey(line).replacingOccurrences(of: " ", with: "")
        if containsAny(key, ["4مرات", "اربعمرات", "كل6ساعات", "qid"]) { return 4 }
        if containsAny(key, ["3مرات", "ثلاثمرات", "كل8ساعات", "tid"]) { return 3 }
        if containsAny(key, ["مرتين", "2مرات", "كل12ساعة", "bid"]) { return 2 }
        return 1
    }

    private static func containsAny(_ key: String, _ needles: [String]) -> Bool {
        needles.contains { key.contains($0) }
    }
}
