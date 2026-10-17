import Foundation
import Observation

/// شعور المريض بعد ساعتين من تناول جرعة، مُختار بلمسة واحدة بلا كتابة.
enum CheckInFeeling: String, Codable, Equatable {
    case comfortable
    case dizzy
    case stomach
    case tired

    var title: String {
        switch self {
        case .comfortable: "مرتاح ولله الحمد"
        case .dizzy: "دوخة خفيفة"
        case .stomach: "انزعاج في المعدة"
        case .tired: "تعب عام"
        }
    }

    var symbolName: String {
        switch self {
        case .comfortable: "checkmark.circle.fill"
        case .dizzy: "point.3.filled.connected.trianglepath.dotted"
        case .stomach: "exclamationmark.triangle.fill"
        case .tired: "moon.zzz.fill"
        }
    }

    /// شعور غير مريح يستحق نصيحة فورية ومتابعة، لا مجرد تسجيلاً صامتاً.
    var isNegative: Bool { self != .comfortable }

    /// نصيحة قصيرة تظهر فوراً عند تسجيل شعور سلبي.
    var reassuranceTip: String? {
        switch self {
        case .comfortable: nil
        case .dizzy: "اجلس أو استلقِ قليلاً حتى تزول الدوخة، وتجنّب الوقوف المفاجئ."
        case .stomach: "اشرب كمية كافية من الماء، وتجنّب الاستلقاء مباشرة بعد الدواء."
        case .tired: "خذ قسطاً من الراحة؛ التعب العابر بعد الدواء شائع وعادة ما يزول."
        }
    }
}

/// تسجيل شعور واحد بعد جرعة محددة.
struct DoseCheckIn: Codable, Identifiable, Equatable {
    let id: UUID
    let doseItemID: UUID
    let doseTitle: String
    let date: Date
    let feeling: CheckInFeeling
}

/// يحفظ متابعة ما بعد الجرعة محلياً، بنفس نمط `AssessmentStore`.
@Observable
final class DoseCheckInStore {
    private(set) var entries: [DoseCheckIn] = [] {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let key = "jorah.doseCheckIns"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode([DoseCheckIn].self, from: data) {
            entries = saved
        }
    }

    func save(_ entry: DoseCheckIn) {
        entries.insert(entry, at: 0)
        if entries.count > 200 { entries.removeLast(entries.count - 200) }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: key)
        }
    }
}
