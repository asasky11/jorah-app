import Foundation
import Observation

/// نوع القياس اليدوي.
enum VitalKind: String, Codable, CaseIterable, Identifiable, Equatable {
    case bloodPressure
    case glucose
    case weight

    var id: Self { self }

    var title: String {
        switch self {
        case .bloodPressure: "ضغط الدم"
        case .glucose: "سكر الدم"
        case .weight: "الوزن"
        }
    }

    var unit: String {
        switch self {
        case .bloodPressure: "ملم زئبق"
        case .glucose: "ملغ/دل"
        case .weight: "كغ"
        }
    }

    var symbolName: String {
        switch self {
        case .bloodPressure: "drop.fill"
        case .glucose: "testtube.2"
        case .weight: "scalemass.fill"
        }
    }
}

/// مستوى تنبيه بسيط للعرض (لون البطاقة)؛ ليس تشخيصاً.
enum VitalLevel: Equatable {
    case normal
    case elevated
    case high
}

/// قياس يدوي واحد (ضغط الدم، سكر الدم، الوزن) لمن لا يملك ساعة أو جهاز قياس متصلاً.
struct VitalEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let kind: VitalKind
    let date: Date
    /// القيمة الرئيسية: الانقباضي، أو السكر (ملغ/دل)، أو الوزن (كغ).
    let value: Double
    /// الانبساطي لضغط الدم فقط.
    let secondary: Double?
    let note: String?

    init(id: UUID = UUID(), kind: VitalKind, date: Date = .now, value: Double, secondary: Double? = nil, note: String? = nil) {
        self.id = id
        self.kind = kind
        self.date = date
        self.value = value
        self.secondary = secondary
        self.note = note
    }

    var formattedValue: String {
        switch kind {
        case .bloodPressure: "\(Int(value.rounded()))/\(Int((secondary ?? 0).rounded()))"
        case .glucose: "\(Int(value.rounded()))"
        case .weight: value.formatted(.number.precision(.fractionLength(1)))
        }
    }

    var level: VitalLevel {
        switch kind {
        case .bloodPressure:
            let diastolic = secondary ?? 0
            if value >= 180 || diastolic >= 120 || value < 90 { return .high }
            if value >= 140 || diastolic >= 90 { return .elevated }
            return .normal
        case .glucose:
            if value < 70 || value >= 250 { return .high }
            if value >= 180 { return .elevated }
            return .normal
        case .weight:
            return .normal
        }
    }

    /// ملاحظة قصيرة عند القراءة غير الطبيعية.
    var levelNote: String? {
        switch (kind, level) {
        case (.bloodPressure, .high): "قراءة خارج النطاق الآمن. إن تكررت أو صاحبها صداع أو دوخة تواصل مع الطبيب."
        case (.bloodPressure, .elevated): "الضغط مرتفع نسبياً. أعد القياس بعد راحة ٥ دقائق."
        case (.glucose, .high): "سكر منخفض أو مرتفع جداً. اتبع تعليمات طبيبك وأعد القياس."
        case (.glucose, .elevated): "السكر أعلى من المعتاد. راقب القراءات التالية."
        default: nil
        }
    }

    /// حدود القبول البسيطة لكل قياس.
    static func isPlausible(kind: VitalKind, value: Double, secondary: Double?) -> Bool {
        switch kind {
        case .bloodPressure:
            guard let secondary else { return false }
            return value >= 60 && value <= 260 && secondary >= 30 && secondary <= 160 && secondary < value
        case .glucose:
            return value >= 20 && value <= 700
        case .weight:
            return value >= 15 && value <= 400
        }
    }

    /// يحوّل نصاً قد يحوي أرقاماً عربية أو فاصلة عشرية عربية إلى رقم.
    static func parseNumber(_ text: String) -> Double? {
        var normalized = ""
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x30...0x39: normalized.append(Character(scalar))
            case 0x0660...0x0669: normalized.append(String(scalar.value - 0x0660))
            case 0x06F0...0x06F9: normalized.append(String(scalar.value - 0x06F0))
            case 0x2E, 0x66B, 0x2C: normalized.append(".")
            default: continue
            }
        }
        guard !normalized.isEmpty, normalized != "." else { return nil }
        return Double(normalized)
    }
}

/// يحفظ القياسات اليدوية محلياً (الأحدث أولاً)، بنفس نمط `DoseCheckInStore`.
@Observable
final class VitalsStore {
    private(set) var entries: [VitalEntry] = [] {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let key = "jorah.vitals"
    private static let maxEntries = 500

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode([VitalEntry].self, from: data) {
            entries = saved.sorted { $0.date > $1.date }
        }
    }

    @discardableResult
    func add(kind: VitalKind, value: Double, secondary: Double? = nil, note: String? = nil, date: Date = .now) -> VitalEntry {
        let entry = VitalEntry(kind: kind, date: date, value: value, secondary: secondary, note: note)
        var next = entries
        next.append(entry)
        next.sort { $0.date > $1.date }
        if next.count > Self.maxEntries { next.removeLast(next.count - Self.maxEntries) }
        entries = next
        return entry
    }

    func remove(_ id: VitalEntry.ID) {
        entries.removeAll { $0.id == id }
    }

    func entries(of kind: VitalKind) -> [VitalEntry] {
        entries.filter { $0.kind == kind }
    }

    func latest(of kind: VitalKind) -> VitalEntry? {
        entries.first { $0.kind == kind }
    }

    /// آخر قياس يدوي لضغط الدم بصيغة قراءة صحتي، لدمجه مع قراءة الساعة (الأحدث يغلب).
    var latestBloodPressure: BloodPressureReading? {
        guard let entry = latest(of: .bloodPressure), let diastolic = entry.secondary else { return nil }
        return BloodPressureReading(systolic: entry.value, diastolic: diastolic, date: entry.date)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: key)
        }
    }
}

extension BloodPressureReading {
    /// الأحدث من قراءتين (الساعة/الجهاز المتصل أو الإدخال اليدوي).
    static func newest(_ first: BloodPressureReading?, _ second: BloodPressureReading?) -> BloodPressureReading? {
        switch (first, second) {
        case (nil, nil): nil
        case (let reading?, nil), (nil, let reading?): reading
        case (let a?, let b?): a.date >= b.date ? a : b
        }
    }
}
