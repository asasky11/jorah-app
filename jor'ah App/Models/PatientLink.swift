import Foundation
import Observation

/// مريض ربط هذا الجهاز حسابه به عبر رمز الدعوة؛ يتيح متابعة موقعه وتنبيهاته.
struct LinkedPatient: Codable, Equatable, Identifiable {
    let uid: String
    var name: String
    let code: String
    let linkedAt: Date
    /// هل وافق هذا الشريك على نشر موقعه الخاص ليتحقق النطاق الآمن من مرافقته لهذا المريض عند خروجه؟
    var sharesCompanionLocation: Bool

    var id: String { uid }

    init(uid: String, name: String, code: String, linkedAt: Date, sharesCompanionLocation: Bool = false) {
        self.uid = uid
        self.name = name
        self.code = code
        self.linkedAt = linkedAt
        self.sharesCompanionLocation = sharesCompanionLocation
    }

    enum CodingKeys: String, CodingKey {
        case uid, name, code, linkedAt, sharesCompanionLocation
    }

    /// فك ترميز متسامح: الروابط المحفوظة قبل دعم فلتر المرافق لا تحمل هذا الحقل.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        uid = try container.decode(String.self, forKey: .uid)
        name = try container.decode(String.self, forKey: .name)
        code = try container.decode(String.self, forKey: .code)
        linkedAt = try container.decode(Date.self, forKey: .linkedAt)
        sharesCompanionLocation = try container.decodeIfPresent(Bool.self, forKey: .sharesCompanionLocation) ?? false
    }
}

/// يحفظ ارتباط هذا الجهاز بمريض واحد أو أكثر (جهة شريك الرعاية يتابع عدة مرضى).
@Observable
final class PatientLinkModel {
    private(set) var patients: [LinkedPatient] = [] {
        didSet { persist() }
    }

    private let storageKey = "jorah.linkedPatient"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: storageKey) else { return }
        if let saved = try? JSONDecoder().decode([LinkedPatient].self, from: data) {
            patients = saved
        } else if let legacy = try? JSONDecoder().decode(LinkedPatient.self, from: data) {
            // صيغة قديمة من قبل دعم تعدد المرضى: مريض واحد مخزَّن ككائن مفرد.
            patients = [legacy]
        }
    }

    var isLinked: Bool { !patients.isEmpty }

    func patient(uid: String) -> LinkedPatient? {
        patients.first { $0.uid == uid }
    }

    /// يضيف المريض، أو يحدّث اسمه إن كان مرتبطاً به من قبل بنفس الحساب.
    func link(_ patient: LinkedPatient) {
        if let index = patients.firstIndex(where: { $0.uid == patient.uid }) {
            patients[index] = patient
        } else {
            patients.append(patient)
        }
    }

    func unlink(uid: String) {
        patients.removeAll { $0.uid == uid }
    }

    /// يفعّل أو يوقف مشاركة موقع هذا الشريك مع مريض محدد، دون التأثير على بقية بياناته.
    func setCompanionSharing(_ isSharing: Bool, patientUID: String) {
        guard let index = patients.firstIndex(where: { $0.uid == patientUID }) else { return }
        patients[index].sharesCompanionLocation = isSharing
    }

    private func persist() {
        if !patients.isEmpty, let data = try? JSONEncoder().encode(patients) {
            defaults.set(data, forKey: storageKey)
        } else {
            defaults.removeObject(forKey: storageKey)
        }
    }
}
