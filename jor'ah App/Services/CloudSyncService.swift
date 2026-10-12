import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// لقطة كاملة من بيانات المستخدم تُحفظ في Firestore تحت مسار المستخدم فقط.
struct CloudSnapshot: Codable, Equatable {
    var updatedAt: Date
    var profile: MedicalProfile?
    var medications: [MedicationInfo]
    var items: [ReminderItem]
    var caregivers: [Caregiver]
    var safeZone: SafeZone?
}

/// المزامنة السحابية: تحفظ لقطة البيانات في `users/{uid}/data/snapshot` وتستعيدها عند الدخول من جهاز آخر.
///
/// النهج محلي أولاً: البيانات تُحفظ على الجهاز فوراً، ثم تُرفع إلى السحاب بعد ثوانٍ من آخر تغيير.
@Observable
final class CloudSyncService {
    enum Status: Equatable {
        case unavailable
        case idle
        case syncing
        case synced(Date)
        case failed(String)
    }

    private(set) var status: Status = FirebaseBootstrap.isConfigured ? .idle : .unavailable
    private var pendingUpload: Task<Void, Never>?

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    var statusText: String {
        switch status {
        case .unavailable: FirebaseBootstrap.statusDescription
        case .idle: "جاهز للمزامنة"
        case .syncing: "جارٍ المزامنة…"
        case .synced(let date): "آخر مزامنة \(date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "ar"))))"
        case .failed(let message): "تعذرت المزامنة: \(message)"
        }
    }

    /// يرفع اللقطة بعد مهلة قصيرة لدمج التغييرات المتتابعة في طلب واحد.
    func scheduleUpload(_ snapshot: CloudSnapshot, uid: String, delay: Duration = .seconds(2)) {
        guard isAvailable else { return }
        pendingUpload?.cancel()
        pendingUpload = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.upload(snapshot, uid: uid)
        }
    }

    func upload(_ snapshot: CloudSnapshot, uid: String) async {
        guard isAvailable else { return }
        status = .syncing
        #if canImport(FirebaseFirestore)
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try await Firestore.firestore()
                .document("users/\(uid)/data/snapshot")
                .setData([
                    "json": String(decoding: data, as: UTF8.self),
                    "updatedAt": snapshot.updatedAt,
                    "schemaVersion": 1
                ])
            status = .synced(.now)
        } catch {
            status = .failed(error.localizedDescription)
        }
        #else
        status = .unavailable
        #endif
    }

    func download(uid: String) async -> CloudSnapshot? {
        guard isAvailable else { return nil }
        status = .syncing
        #if canImport(FirebaseFirestore)
        do {
            let document = try await Firestore.firestore().document("users/\(uid)/data/snapshot").getDocument()
            guard let json = document.data()?["json"] as? String else {
                status = .idle
                return nil
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let snapshot = try decoder.decode(CloudSnapshot.self, from: Data(json.utf8))
            status = .synced(.now)
            return snapshot
        } catch {
            status = .failed(error.localizedDescription)
            return nil
        }
        #else
        status = .unavailable
        return nil
        #endif
    }
}
