import Foundation
import UserNotifications
#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// يمسح بيانات الحساب عند «حذف الحساب»: مستندات المستخدم في Firestore، وروابط متابعته لمرضى آخرين، وكل ما على الجهاز.
///
/// لا يحذف مستندات المصادقة نفسها (ذلك في `AuthModel.deleteAccount`)؛ ولا يستطيع حذف الدعوات المؤقتة
/// (`invites` وغيرها) لأن القواعد تمنع استعلامها، وهي تنتهي صلاحيتها وحدها.
enum AccountDataEraser {
    /// المجموعات الفرعية تحت `users/{uid}` كما في `firestore.rules`.
    private static let subcollections = [
        "data", "location", "locationAlerts", "symptomAlerts", "health", "care", "careFeed", "followers", "companions"
    ]

    /// يحذف بيانات المستخدم السحابية. يجب أن تُستدعى والمستخدم ما زال مسجّلاً (القواعد تشترط ذلك).
    /// - Parameter followedPatientUIDs: مرضى كان هذا الحساب شريك رعاية لهم؛ يُزال من متابعيهم.
    static func eraseCloudData(uid: String, followedPatientUIDs: [String]) async throws {
        #if canImport(FirebaseFirestore)
        let database = Firestore.firestore()
        for patientUID in followedPatientUIDs where patientUID != uid {
            try? await database.document("users/\(patientUID)/followers/\(uid)").delete()
            try? await database.document("users/\(patientUID)/companions/\(uid)").delete()
        }
        for name in subcollections {
            let collection = database.collection("users").document(uid).collection(name)
            // دفعات صغيرة؛ سقف الدورات يمنع حلقة لا تنتهي لو فشل حذف مستند بصمت.
            for _ in 0..<200 {
                let snapshot = try await collection.limit(to: 400).getDocuments()
                if snapshot.documents.isEmpty { break }
                let batch = database.batch()
                for document in snapshot.documents { batch.deleteDocument(document.reference) }
                try await batch.commit()
            }
        }
        #endif
    }

    /// يمسح كل بيانات التطبيق على هذا الجهاز: التفضيلات، والملفات المحفوظة، والإشعارات المجدولة.
    static func eraseLocalData() {
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        let manager = FileManager.default
        let directories: [FileManager.SearchPathDirectory] = [.applicationSupportDirectory, .documentDirectory, .cachesDirectory]
        for directory in directories {
            guard let base = manager.urls(for: directory, in: .userDomainMask).first,
                  let contents = try? manager.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { continue }
            for url in contents { try? manager.removeItem(at: url) }
        }
        // أصوات «القريب» تُحفظ في Library/Sounds (FamiliarVoiceStore).
        if let library = manager.urls(for: .libraryDirectory, in: .userDomainMask).first {
            try? manager.removeItem(at: library.appendingPathComponent("Sounds", isDirectory: true))
        }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}
