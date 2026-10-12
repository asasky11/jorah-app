import Foundation
import Observation

/// الفئة العمرية للمريض؛ تؤثر لاحقاً في أحجام الواجهة والتنبيهات.
enum AgeGroup: String, Codable, CaseIterable, Identifiable, Equatable {
    case under18
    case from18To39
    case from40To59
    case over60

    var id: Self { self }

    var title: String {
        switch self {
        case .under18: "أقل من ١٨ سنة"
        case .from18To39: "١٨ – ٣٩ سنة"
        case .from40To59: "٤٠ – ٥٩ سنة"
        case .over60: "٦٠ سنة فأكثر"
        }
    }
}

/// الأمراض المزمنة الشائعة التي يختار منها المريض.
enum ChronicCondition: String, Codable, CaseIterable, Identifiable, Equatable {
    case diabetes
    case hypertension
    case heart
    case asthma
    case kidney
    case thyroid
    case cholesterol
    case alzheimer

    var id: Self { self }

    var title: String {
        switch self {
        case .diabetes: "السكري"
        case .hypertension: "ضغط الدم"
        case .heart: "القلب"
        case .asthma: "الربو"
        case .kidney: "الكلى"
        case .thyroid: "الغدة الدرقية"
        case .cholesterol: "الكوليسترول"
        case .alzheimer: "الزهايمر"
        }
    }

    var symbolName: String {
        switch self {
        case .diabetes: "drop.fill"
        case .hypertension: "waveform.path.ecg"
        case .heart: "heart.fill"
        case .asthma: "lungs.fill"
        case .kidney: "cross.vial.fill"
        case .thyroid: "circle.hexagongrid.fill"
        case .cholesterol: "chart.line.uptrend.xyaxis"
        case .alzheimer: "brain.head.profile"
        }
    }
}

/// الهوية الصحية للمريض كما تُجمع في شاشة إعداد الملف الشخصي.
struct MedicalProfile: Codable, Equatable {
    var name: String = ""
    var ageGroup: AgeGroup = .from40To59
    var conditions: Set<ChronicCondition> = []
    var healthNotes: String = ""
    /// وضع رعاية الزهايمر الميسّر: واجهة مبسطة وربط بمقدم رعاية.
    var isAlzheimerModeEnabled = false
    var caregiverPhone: String = ""
    /// الواجهة الفاتحة الدافئة المخصصة لكبار السن.
    var prefersLightInterface = false
    /// صورة الملف الشخصي مصغّرة.
    var photoData: Data?
}

/// يحفظ الملف الطبي محلياً ويعرض حالته للواجهة.
@Observable
final class ProfileModel {
    private(set) var profile: MedicalProfile?

    var isComplete: Bool { profile != nil }

    private let storageKey = "jorah.medicalProfile"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(MedicalProfile.self, from: data) {
            profile = saved
        }
    }

    func save(_ newProfile: MedicalProfile) {
        profile = newProfile
        if let data = try? JSONEncoder().encode(newProfile) {
            defaults.set(data, forKey: storageKey)
        }
    }

    /// يعدّل جزءاً من الملف المحفوظ (مثل تفعيل وضع الزهايمر من الإعدادات).
    func update(_ change: (inout MedicalProfile) -> Void) {
        var updated = profile ?? MedicalProfile()
        change(&updated)
        save(updated)
    }

    func reset() {
        profile = nil
        defaults.removeObject(forKey: storageKey)
    }
}
