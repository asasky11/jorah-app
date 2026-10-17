import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// ملخص المؤشرات الحيوية الذي يراه شريك الرعاية: القيم الأهم فقط، دون تتبع الدورة أو التفاصيل الخاصة.
struct SharedHealthSummary: Equatable {
    var heartRate: Double?
    var heartRateAt: Date?
    var restingHeartRate: Double?
    var bloodOxygen: Double?
    var respiratoryRate: Double?
    var systolic: Double?
    var diastolic: Double?
    var sleepHours: Double?
    var ecgVerdict: ECGSummary.Verdict?
    var patientName: String
    var updatedAt: Date

    /// يُعدّ الملخص قديماً بعد ٦ ساعات دون مزامنة من هاتف المريض.
    var isStale: Bool { Date.now.timeIntervalSince(updatedAt) > 6 * 3600 }

    /// - Parameter manualBloodPressure: آخر قياس يدوي للضغط؛ يُعتمد الأحدث بينه وبين قراءة الساعة/الجهاز المتصل.
    init(snapshot: HealthSnapshot, manualBloodPressure: BloodPressureReading? = nil, patientName: String, updatedAt: Date = .now) {
        heartRate = snapshot.heartRate?.value
        heartRateAt = snapshot.heartRate?.date
        restingHeartRate = snapshot.restingHeartRate?.value
        bloodOxygen = snapshot.bloodOxygen?.value
        respiratoryRate = snapshot.respiratoryRate?.value
        let bloodPressure = BloodPressureReading.newest(snapshot.bloodPressure, manualBloodPressure)
        systolic = bloodPressure?.systolic
        diastolic = bloodPressure?.diastolic

        sleepHours = snapshot.sleep.map { $0.asleepSeconds / 3600 }
        ecgVerdict = snapshot.ecg?.verdict
        self.patientName = patientName
        self.updatedAt = updatedAt
    }

    init(heartRate: Double?, heartRateAt: Date?, restingHeartRate: Double?, bloodOxygen: Double?, respiratoryRate: Double?, systolic: Double?, diastolic: Double?, sleepHours: Double?, ecgVerdict: ECGSummary.Verdict?, patientName: String, updatedAt: Date) {
        self.heartRate = heartRate
        self.heartRateAt = heartRateAt
        self.restingHeartRate = restingHeartRate
        self.bloodOxygen = bloodOxygen
        self.respiratoryRate = respiratoryRate
        self.systolic = systolic
        self.diastolic = diastolic
        self.sleepHours = sleepHours
        self.ecgVerdict = ecgVerdict
        self.patientName = patientName
        self.updatedAt = updatedAt
    }
}

/// مشاركة ملخص مؤشرات Apple Watch مع شركاء الرعاية عبر Firestore، بإذن المريض من الإعدادات.
///
/// المسار: `users/{uid}/health/latest`. يكتبه المريض بعد كل مزامنة، ويقرؤه الشريك المرتبط لحظياً.
@Observable
final class HealthShareService {
    enum Status: Equatable {
        case unavailable
        case idle
        case shared(Date)
        case failed(String)
    }

    private(set) var status: Status = FirebaseBootstrap.isConfigured ? .idle : .unavailable

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    // MARK: - جهة المريض

    /// ينشر الملخص؛ القيم غير المتوفرة لا تُكتب أصلاً حتى لا تُعرض كأصفار.
    func publish(_ snapshot: HealthSnapshot, manualBloodPressure: BloodPressureReading? = nil, uid: String, patientName: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        let summary = SharedHealthSummary(snapshot: snapshot, manualBloodPressure: manualBloodPressure, patientName: patientName)

        var fields: [String: Any] = [
            "patientName": patientName,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if let value = summary.heartRate { fields["heartRate"] = value }
        if let date = summary.heartRateAt { fields["heartRateAt"] = date }
        if let value = summary.restingHeartRate { fields["restingHeartRate"] = value }
        if let value = summary.bloodOxygen { fields["bloodOxygen"] = value }
        if let value = summary.respiratoryRate { fields["respiratoryRate"] = value }
        if let value = summary.systolic { fields["systolic"] = value }
        if let value = summary.diastolic { fields["diastolic"] = value }
        if let value = summary.sleepHours { fields["sleepHours"] = value }
        if let verdict = summary.ecgVerdict { fields["ecgVerdict"] = verdict.rawValue }
        do {
            // استبدال كامل (دون دمج) حتى تختفي القيم التي لم تعد متوفرة.
            try await Firestore.firestore().document("users/\(uid)/health/latest").setData(fields)
            status = .shared(.now)
        } catch {
            status = .failed(error.localizedDescription)
        }
        #endif
    }

    /// يحذف الملخص المنشور عند إيقاف المشاركة.
    func clearPublished(uid: String) async {
        guard isAvailable else { return }
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().document("users/\(uid)/health/latest").delete()
        #endif
        status = .idle
    }

    // MARK: - جهة الشريك

    /// تدفق لحظي لملخص مؤشرات المريض؛ يعيد لا شيء عندما لا يشارك المريض مؤشراته.
    func summaryUpdates(patientUID: String) -> AsyncStream<SharedHealthSummary?> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .document("users/\(patientUID)/health/latest")
                .addSnapshotListener { document, _ in
                    continuation.yield(Self.summary(from: document?.data()))
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield(nil)
            continuation.finish()
            #endif
        }
    }

    #if canImport(FirebaseFirestore)
    private static func summary(from data: [String: Any]?) -> SharedHealthSummary? {
        guard let data else { return nil }
        return SharedHealthSummary(
            heartRate: data["heartRate"] as? Double,
            heartRateAt: (data["heartRateAt"] as? Timestamp)?.dateValue(),
            restingHeartRate: data["restingHeartRate"] as? Double,
            bloodOxygen: data["bloodOxygen"] as? Double,
            respiratoryRate: data["respiratoryRate"] as? Double,
            systolic: data["systolic"] as? Double,
            diastolic: data["diastolic"] as? Double,
            sleepHours: data["sleepHours"] as? Double,
            ecgVerdict: (data["ecgVerdict"] as? String).flatMap(ECGSummary.Verdict.init(rawValue:)),
            patientName: data["patientName"] as? String ?? "المريض",
            updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue() ?? .now
        )
    }
    #endif
}
