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
    /// تفضيلات التطبيق لتتبع الحساب نفسه على أي جهاز؛ اختيارية لتوافق اللقطات القديمة.
    var settings: AppSettings? = nil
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
    /// آخر لقطة مؤجلة لم تُرفع بعد، لرفعها فوراً إن انتقل التطبيق إلى الخلفية قبل انقضاء المهلة.
    private var pendingSnapshot: (snapshot: CloudSnapshot, uid: String)?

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
        pendingSnapshot = (snapshot, uid)
        pendingUpload = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            self.pendingSnapshot = nil
            await self.upload(snapshot, uid: uid)
        }
    }

    /// يرفع فوراً أي لقطة مؤجلة؛ يُستدعى عند الانتقال إلى الخلفية حتى لا يضيع آخر تغيير إن أُغلق التطبيق.
    func flushPendingUpload() async {
        guard let pending = pendingSnapshot else { return }
        pendingUpload?.cancel()
        pendingUpload = nil
        pendingSnapshot = nil
        await upload(pending.snapshot, uid: pending.uid)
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
            AppHealthService.shared.report(.sync, "فشل رفع النسخة السحابية: \(error.localizedDescription)", context: "cloudSync")
            status = .failed(error.localizedDescription)
        }
        #else
        status = .unavailable
        #endif
    }

    /// يقرأ لقطة مريض آخر (لشريك الرعاية) دون تغيير حالة مزامنة هذا الجهاز.
    func fetchSnapshot(uid: String) async -> CloudSnapshot? {
        guard isAvailable else { return nil }
        #if canImport(FirebaseFirestore)
        do {
            let document = try await Firestore.firestore().document("users/\(uid)/data/snapshot").getDocument()
            guard let json = document.data()?["json"] as? String else { return nil }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(CloudSnapshot.self, from: Data(json.utf8))
        } catch {
            return nil
        }
        #else
        return nil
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
