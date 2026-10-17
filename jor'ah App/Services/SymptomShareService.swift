import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// تنبيه ألم نشره المريض من بطاقة المزاج والأعراض اليومية، ليصل فوراً إلى شركاء الرعاية المرتبطين.
struct SymptomAlert: Identifiable, Equatable {
    let id: String
    let date: Date
    let bodyZone: String
    let painLevel: Int
    let patientName: String
}

/// ينشر تنبيهات الألم الشديد من بطاقة المزاج والأعراض اليومية، بنفس نمط تنبيهات النطاق الآمن
/// في `LocationShareService` لكن في مسار مستقل (`symptomAlerts`) لا علاقة له بالموقع الجغرافي.
@Observable
final class SymptomShareService {
    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    /// ينشر تنبيه ألم شديد (من ٧ إلى ١٠) ليصل فوراً إلى شركاء الرعاية المرتبطين.
    func publishSymptomAlert(bodyZone: BodyZone, painLevel: Int, uid: String, patientName: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        let id = UUID().uuidString
        try? await Firestore.firestore()
            .document("users/\(uid)/symptomAlerts/\(id)")
            .setData([
                "bodyZone": bodyZone.rawValue,
                "painLevel": painLevel,
                "patientName": patientName,
                "date": FieldValue.serverTimestamp()
            ])
        #endif
    }

    /// تدفق لحظي بآخر تنبيهات الألم الشديد (الأحدث أولاً، بحد أقصى ٢٠).
    func symptomAlertUpdates(patientUID: String) -> AsyncStream<[SymptomAlert]> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .collection("users/\(patientUID)/symptomAlerts")
                .order(by: "date", descending: true)
                .limit(to: 20)
                .addSnapshotListener { snapshot, _ in
                    let alerts = snapshot?.documents.compactMap { Self.symptomAlert(id: $0.documentID, from: $0.data()) } ?? []
                    continuation.yield(alerts)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    #if canImport(FirebaseFirestore)
    private static func symptomAlert(id: String, from data: [String: Any]) -> SymptomAlert? {
        guard let bodyZone = data["bodyZone"] as? String,
              let painLevel = data["painLevel"] as? Int else { return nil }
        return SymptomAlert(
            id: id,
            date: (data["date"] as? Timestamp)?.dateValue() ?? .now,
            bodyZone: bodyZone,
            painLevel: painLevel,
            patientName: data["patientName"] as? String ?? "المريض"
        )
    }
    #endif
}
