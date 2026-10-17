import Foundation

/// تصنيف جهة الاتصال الهامة، يحدد أيقونتها وتسميتها في البطاقات.
enum EmergencyContactRole: String, Codable, CaseIterable, Identifiable, Equatable {
    case doctor
    case pharmacy
    case relative
    case other

    var id: Self { self }

    var title: String {
        switch self {
        case .doctor: "طبيب"
        case .pharmacy: "صيدلية"
        case .relative: "قريب آخر"
        case .other: "أخرى"
        }
    }

    var symbolName: String {
        switch self {
        case .doctor: "stethoscope"
        case .pharmacy: "cross.vial.fill"
        case .relative: "person.2.fill"
        case .other: "phone.fill"
        }
    }
}

/// رقم هام يضيفه مقدم الرعاية (طبيب، صيدلية، قريب آخر...) ليظهر قابلاً للاتصال في بطاقة المريض.
struct EmergencyContact: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var role: EmergencyContactRole = .other
    var phone: String = ""

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !phone.trimmingCharacters(in: .whitespaces).isEmpty
    }
}
