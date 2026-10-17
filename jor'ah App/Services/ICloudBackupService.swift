import Foundation
import Observation
import CloudKit

/// النسخ الاحتياطي والمزامنة عبر iCloud (CloudKit، قاعدة البيانات الخاصة للمستخدم).
///
/// يعمل بلا حساب جرعة: يكفي أن يكون الجهاز مسجّلاً في iCloud. يحفظ لقطة البيانات نفسها التي
/// ترفعها المزامنة السحابية (`CloudSnapshot`) في سجل واحد باسم `snapshot`، ويستعيدها على
/// أجهزة المستخدم الأخرى حين تكون أحدث من البيانات المحلية. حجم اللقطة قد يتجاوز حد الحقول
/// النصية في CloudKit، لذا تُخزَّن كملف (`CKAsset`).
@Observable
final class ICloudBackupService {
    enum Status: Equatable {
        /// لم يُفحص حساب iCloud بعد.
        case unknown
        /// الجهاز غير مسجّل في iCloud أو الوصول مقيّد.
        case noAccount(String)
        case idle
        case syncing
        case backedUp(Date)
        case failed(String)
    }

    static let containerIdentifier = "iCloud.com.abdullahalmuwallad.jorahApp"
    private static let recordType = "JorahSnapshot"
    private static let recordName = "snapshot"
    private static let schemaVersion = 1

    private(set) var status: Status = .unknown
    /// وقت آخر لقطة في iCloud كما قرأناها (للعرض في الإعدادات).
    private(set) var remoteUpdatedAt: Date?
    private var pendingUpload: Task<Void, Never>?

    private var container: CKContainer { CKContainer(identifier: Self.containerIdentifier) }
    private var database: CKDatabase { container.privateCloudDatabase }

    var isAccountAvailable: Bool {
        switch status {
        case .unknown, .noAccount: false
        default: true
        }
    }

    var statusText: String {
        switch status {
        case .unknown: "جارٍ التحقق من حساب iCloud…"
        case .noAccount(let reason): reason
        case .idle: "جاهز؛ تُحفظ نسخة بعد أي تغيير"
        case .syncing: "جارٍ النسخ إلى iCloud…"
        case .backedUp(let date): "آخر نسخة \(date.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "ar"))))"
        case .failed(let message): "تعذّر النسخ: \(message)"
        }
    }

    // MARK: - الحساب

    /// يفحص حالة حساب iCloud على الجهاز؛ يُستدعى عند التشغيل وعند تفعيل المفتاح.
    func refreshAccountStatus() async {
        do {
            let account = try await container.accountStatus()
            switch account {
            case .available:
                if case .noAccount = status { status = .idle }
                if case .unknown = status { status = .idle }
            case .noAccount:
                status = .noAccount("سجّل الدخول إلى iCloud من إعدادات الجهاز لتفعيل النسخ الاحتياطي.")
            case .restricted:
                status = .noAccount("الوصول إلى iCloud مقيّد على هذا الجهاز (قيود الوالدين أو إدارة الجهاز).")
            case .temporarilyUnavailable:
                status = .noAccount("iCloud غير متاح مؤقتاً. حاول لاحقاً.")
            case .couldNotDetermine:
                status = .noAccount("تعذّر التحقق من حساب iCloud.")
            @unknown default:
                status = .noAccount("تعذّر التحقق من حساب iCloud.")
            }
        } catch {
            status = .noAccount(Self.arabicMessage(for: error))
        }
    }

    // MARK: - الرفع

    /// يحفظ اللقطة بعد مهلة قصيرة لدمج التغييرات المتتابعة في طلب واحد.
    func scheduleBackup(_ snapshot: CloudSnapshot, delay: Duration = .seconds(3)) {
        pendingUpload?.cancel()
        pendingUpload = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.backup(snapshot)
        }
    }

    func backup(_ snapshot: CloudSnapshot) async {
        if case .unknown = status { await refreshAccountStatus() }
        guard isAccountAvailable else { return }
        status = .syncing
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("jorah-icloud-\(UUID().uuidString).json")
            try data.write(to: fileURL, options: .atomic)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            let record = CKRecord(recordType: Self.recordType, recordID: CKRecord.ID(recordName: Self.recordName))
            record["json"] = CKAsset(fileURL: fileURL)
            record["updatedAt"] = snapshot.updatedAt as NSDate
            record["schemaVersion"] = Self.schemaVersion as NSNumber
            // سجل واحد لكل مستخدم؛ الكتابة الكاملة تحسم أي تعارض لصالح آخر جهاز رفع (ولا نرفع إلا ما هو أحدث محلياً).
            _ = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            remoteUpdatedAt = snapshot.updatedAt
            status = .backedUp(.now)
        } catch {
            status = .failed(Self.arabicMessage(for: error))
        }
    }

    // MARK: - الاستعادة

    /// يقرأ آخر لقطة محفوظة في iCloud؛ لا شيء إن لم تُحفظ نسخة بعد.
    func fetchSnapshot() async -> CloudSnapshot? {
        if case .unknown = status { await refreshAccountStatus() }
        guard isAccountAvailable else { return nil }
        do {
            let record = try await database.record(for: CKRecord.ID(recordName: Self.recordName))
            guard let asset = record["json"] as? CKAsset, let url = asset.fileURL else { return nil }
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var snapshot = try decoder.decode(CloudSnapshot.self, from: data)
            if let updatedAt = record["updatedAt"] as? Date { snapshot.updatedAt = updatedAt }
            remoteUpdatedAt = snapshot.updatedAt
            if case .syncing = status {} else { status = .backedUp(snapshot.updatedAt) }
            return snapshot
        } catch let error as CKError where error.code == .unknownItem {
            // لا توجد نسخة بعد: حالة طبيعية عند أول تفعيل.
            if case .noAccount = status {} else { status = .idle }
            return nil
        } catch {
            status = .failed(Self.arabicMessage(for: error))
            return nil
        }
    }

    /// يحذف النسخة من iCloud (عند إيقاف المفتاح بطلب صريح).
    func deleteBackup() async {
        guard isAccountAvailable else { return }
        do {
            _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: Self.recordName))
            remoteUpdatedAt = nil
            status = .idle
        } catch let error as CKError where error.code == .unknownItem {
            remoteUpdatedAt = nil
            status = .idle
        } catch {
            status = .failed(Self.arabicMessage(for: error))
        }
    }

    // MARK: - رسائل

    private static func arabicMessage(for error: Error) -> String {
        guard let ckError = error as? CKError else { return error.localizedDescription }
        switch ckError.code {
        case .notAuthenticated: return "سجّل الدخول إلى iCloud من إعدادات الجهاز."
        case .networkUnavailable, .networkFailure: return "لا يوجد اتصال بالإنترنت."
        case .quotaExceeded: return "مساحة iCloud ممتلئة."
        case .requestRateLimited, .serviceUnavailable, .zoneBusy: return "iCloud مشغول الآن؛ سيُعاد النسخ تلقائياً."
        case .permissionFailure: return "لا تملك صلاحية الوصول إلى حاوية iCloud."
        default: return ckError.localizedDescription
        }
    }
}
