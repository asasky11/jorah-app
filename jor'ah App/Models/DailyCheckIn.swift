import Foundation
import Observation

/// الحالة النفسية العامة لليوم، تُختار بلمسة وجه واحد بلا كتابة.
enum Mood: String, Codable, Equatable, CaseIterable {
    case comfortable
    case tired
    case anxious
    case upset

    var title: String {
        switch self {
        case .comfortable: "مرتاح"
        case .tired: "مرهق"
        case .anxious: "قلق"
        case .upset: "متضايق"
        }
    }

    var emoji: String {
        switch self {
        case .comfortable: "😊"
        case .tired: "😴"
        case .anxious: "😟"
        case .upset: "😔"
        }
    }
}

/// عرض جانبي يُختار باللمس من قائمة محدودة، بلا كتابة.
enum Symptom: String, Codable, Equatable, CaseIterable {
    case dizziness
    case stomach
    case drowsiness
    case palpitations

    var title: String {
        switch self {
        case .dizziness: "دوخة"
        case .stomach: "انزعاج بالمعدة"
        case .drowsiness: "خمول ونعاس"
        case .palpitations: "خفقان"
        }
    }

    var symbolName: String {
        switch self {
        case .dizziness: "point.3.filled.connected.trianglepath.dotted"
        case .stomach: "exclamationmark.triangle.fill"
        case .drowsiness: "moon.zzz.fill"
        case .palpitations: "heart.fill"
        }
    }
}

/// مكان الألم في الجسم، إن وُجد.
enum BodyZone: String, Codable, Equatable, CaseIterable {
    case none
    case head
    case stomach
    case backJoints
    case chest

    var title: String {
        switch self {
        case .none: "لا يوجد ألم"
        case .head: "الرأس"
        case .stomach: "المعدة والبطن"
        case .backJoints: "الظهر والمفاصل"
        case .chest: "الصدر"
        }
    }

    var symbolName: String {
        switch self {
        case .none: "checkmark.circle"
        case .head: "brain.head.profile"
        case .stomach: "exclamationmark.triangle.fill"
        case .backJoints: "figure.walk"
        case .chest: "lungs.fill"
        }
    }
}

/// بطاقة يومية بلا كتابة: المزاج، الأعراض، مكان الألم إن وُجد، وشدته من ١ إلى ١٠.
struct DailyCheckIn: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let mood: Mood
    var symptoms: Set<Symptom>
    var bodyZone: BodyZone
    /// من ١ إلى ١٠؛ له قيمة فقط عند اختيار عرض أو منطقة ألم.
    var painLevel: Int?

    /// ألم شديد يستحق تنبيه شريك الرعاية فوراً، دون تفعيل أي دواء تلقائياً.
    var isSeverePain: Bool { (painLevel ?? 0) >= 7 }
}

/// يحفظ بطاقات المزاج والأعراض اليومية محلياً، بنفس نمط `AssessmentStore`.
@Observable
final class DailyCheckInStore {
    private(set) var entries: [DailyCheckIn] = [] {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let key = "jorah.dailyCheckIns"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode([DailyCheckIn].self, from: data) {
            entries = saved
        }
    }

    var latest: DailyCheckIn? { entries.first }

    func save(_ entry: DailyCheckIn) {
        entries.insert(entry, at: 0)
        if entries.count > 200 { entries.removeLast(entries.count - 200) }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: key)
        }
    }
}
