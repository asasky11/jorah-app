import Foundation

/// ملف تعليمات وكيل واحد (Agents/<id>.md) كما يقرؤه المشرف: الدور، المهام، القواعد، معايير الجودة القابلة للقياس،
/// وقواعد التسليم بين الوكلاء. تعديل الملف يغيّر ما يراجعه المشرف دون تغيير الكود.
struct AgentInstructions: Equatable {
    /// معيار جودة قابل للقياس: `key >= 60 — وصف`.
    struct QualityTarget: Equatable, Identifiable {
        enum Comparison: String { case atLeast = ">=", atMost = "<=" }
        var id: String { key }
        let key: String
        let comparison: Comparison
        let threshold: Double
        let title: String

        func isMet(_ value: Double) -> Bool {
            switch comparison {
            case .atLeast: value >= threshold
            case .atMost: value <= threshold
            }
        }

        var thresholdText: String {
            let number = threshold.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(threshold))" : "\(threshold)"
            return comparison == .atLeast ? "≥ \(number)" : "≤ \(number)"
        }
    }

    /// قاعدة تسليم: `المحفّز → الوكيل المستلم`.
    struct Handoff: Equatable, Identifiable {
        var id: String { "\(trigger)|\(target)" }
        let trigger: String
        let target: String
    }

    let agent: SupervisedAgent
    let title: String
    let role: String
    let tasks: [String]
    let inputs: String
    let outputs: String
    let rules: [String]
    let qualityTargets: [QualityTarget]
    let handoffs: [Handoff]
    let rawText: String

    // MARK: - التحميل

    private static var cache: [SupervisedAgent: AgentInstructions] = [:]

    /// يقرأ ملف التعليمات من حزمة التطبيق ويحلّله؛ لا شيء إن لم يوجد الملف.
    static func load(_ agent: SupervisedAgent, bundle: Bundle = .main) -> AgentInstructions? {
        if let cached = cache[agent] { return cached }
        guard let url = bundle.url(forResource: agent.rawValue, withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let parsed = parse(text, agent: agent)
        cache[agent] = parsed
        return parsed
    }

    static func loadAll(bundle: Bundle = .main) -> [SupervisedAgent: AgentInstructions] {
        var result: [SupervisedAgent: AgentInstructions] = [:]
        for agent in SupervisedAgent.allCases {
            if let instructions = load(agent, bundle: bundle) { result[agent] = instructions }
        }
        return result
    }

    // MARK: - التحليل

    static func parse(_ text: String, agent: SupervisedAgent) -> AgentInstructions {
        var title = agent.title
        var sections: [String: [String]] = [:]
        var current = ""
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("# ") {
                title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("## ") {
                current = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                sections[current] = []
            } else if !line.isEmpty, !current.isEmpty {
                sections[current, default: []].append(line)
            }
        }

        func bullets(_ name: String) -> [String] {
            (sections[name] ?? []).map { $0.hasPrefix("- ") ? String($0.dropFirst(2)) : $0 }
        }
        func paragraph(_ name: String) -> String { (sections[name] ?? []).joined(separator: " ") }

        let targets: [QualityTarget] = bullets("معايير الجودة").compactMap { line in
            // key >= 60 — وصف
            let parts = line.components(separatedBy: " — ")
            let expression = parts[0].trimmingCharacters(in: .whitespaces)
            let description = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : expression
            for comparison in [QualityTarget.Comparison.atLeast, .atMost] {
                let pieces = expression.components(separatedBy: " \(comparison.rawValue) ")
                guard pieces.count == 2, let value = Double(pieces[1].trimmingCharacters(in: .whitespaces)) else { continue }
                return QualityTarget(key: pieces[0].trimmingCharacters(in: .whitespaces), comparison: comparison, threshold: value, title: description)
            }
            return nil
        }

        let handoffs: [Handoff] = bullets("التسليم والتصعيد").compactMap { line in
            let parts = line.components(separatedBy: "→")
            guard parts.count == 2 else { return nil }
            return Handoff(trigger: parts[0].trimmingCharacters(in: .whitespaces), target: parts[1].trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: ".")))
        }

        return AgentInstructions(
            agent: agent,
            title: title,
            role: paragraph("الدور"),
            tasks: bullets("المهام"),
            inputs: paragraph("المدخلات"),
            outputs: paragraph("المخرجات"),
            rules: bullets("القواعد"),
            qualityTargets: targets,
            handoffs: handoffs,
            rawText: text
        )
    }
}

// MARK: - توزيع المهام

/// نتيجة مراجعة المشرف لتوزيع المهام بين كل الوكلاء من ملفات تعليماتهم.
struct TaskDistributionReview: Equatable {
    /// مهمة ظهرت لدى أكثر من وكيل (تداخل محتمل).
    struct Overlap: Equatable, Identifiable {
        var id: String { keyword }
        let keyword: String
        let agents: [SupervisedAgent]
    }

    /// تسليم إلى وكيل غير معرّف في الملفات.
    struct BrokenHandoff: Equatable, Identifiable {
        var id: String { "\(from.rawValue)|\(target)" }
        let from: SupervisedAgent
        let target: String
    }

    let totalTasks: Int
    let overlaps: [Overlap]
    let brokenHandoffs: [BrokenHandoff]
    let agentsWithoutInstructions: [SupervisedAgent]

    /// كلمات مفتاحية تميّز مجالات المهام؛ ظهورها في مهام أكثر من وكيل يعني تداخلاً يستحق المراجعة.
    private static let domains: [(keyword: String, patterns: [String])] = [
        ("تنبيه الشركاء", ["تنبيه الشرك", "تنبيه الأقرب", "تنبيه القريب"]),
        ("إزاحة الجرعة", ["إزاحة", "إزاحة الجرعة"]),
        ("التعرف على الدواء", ["المادة الفعالة", "تطبيع الاسم"]),
        ("الأثر الجانبي", ["أثر جانبي", "الأثر الجانبي"]),
        ("توسيع النطاق", ["توسيع النطاق"]),
        ("التقرير", ["تقرير الطبيب", "التقرير"])
    ]

    static func build(from instructions: [SupervisedAgent: AgentInstructions]) -> TaskDistributionReview {
        var overlaps: [Overlap] = []
        for domain in domains {
            let owners = instructions.values.filter { file in
                file.tasks.contains { task in domain.patterns.contains { task.contains($0) } }
            }.map(\.agent).sorted { $0.rawValue < $1.rawValue }
            if owners.count > 1 { overlaps.append(Overlap(keyword: domain.keyword, agents: owners)) }
        }
        let titles = Set(instructions.values.map(\.title)) .union(Set(SupervisedAgent.allCases.map(\.title)))
        var broken: [BrokenHandoff] = []
        for file in instructions.values {
            for handoff in file.handoffs {
                let known = handoff.target.hasPrefix("المشرف") || titles.contains { title in
                    let short = title.components(separatedBy: " (").first ?? title
                    return handoff.target.contains(short) || short.contains(handoff.target)
                } || SupervisedAgent.allCases.contains { handoff.target.contains($0.shortTitle) }
                if !known { broken.append(BrokenHandoff(from: file.agent, target: handoff.target)) }
            }
        }
        return TaskDistributionReview(
            totalTasks: instructions.values.reduce(0) { $0 + $1.tasks.count },
            overlaps: overlaps,
            brokenHandoffs: broken,
            agentsWithoutInstructions: SupervisedAgent.allCases.filter { instructions[$0] == nil }
        )
    }
}

extension SupervisedAgent {
    /// الاسم المختصر كما يُذكر في قواعد التسليم.
    var shortTitle: String {
        switch self {
        case .careAgent: "وكيل الرعاية"
        case .scheduleAdvisor: "محرك الجدولة"
        case .drugLookup: "التعرف على الدواء"
        case .insights: "مساعد الأنماط"
        case .reminders: "مجدول التذكيرات"
        case .safeZone: "مراقب النطاق"
        case .familyCoordinator: "منسق العائلة"
        case .doctorReport: "مُعدّ التقرير"
        case .hydration: "مذكّر الماء"
        case .medicationResponse: "المقيّم الدوائي"
        case .appHealth: "مراقب التطبيق"
        case .notifications: "منسق الإشعارات"
        }
    }
}
