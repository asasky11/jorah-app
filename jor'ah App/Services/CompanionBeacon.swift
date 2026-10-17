import Foundation
import Observation
import CoreLocation

/// ينشر موقع شريك الرعاية نفسه (بموافقته الصريحة) ليتحقق النطاق الآمن هل هو برفقة المريض فعلاً عند خروجه.
///
/// يعمل بالتغيّرات الملحوظة في الخلفية (موفّرة للبطارية) وبتحديثات مستمرة أثناء فتح التطبيق؛
/// الدقة في الخلفية محدودة بطبيعة التغيّرات الملحوظة، فقد يتأخر اكتشاف المرافقة لحظة انطلاق الرحلة.
@Observable
final class CompanionBeacon: NSObject, CLLocationManagerDelegate {
    private(set) var isActive = false
    private(set) var activePatientUID: String?
    private(set) var authorizationStatus: CLAuthorizationStatus

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var patientUID: String?
    @ObservationIgnored private var followerUID: String?
    @ObservationIgnored private var followerName = ""
    @ObservationIgnored private var locationShare: LocationShareService?
    @ObservationIgnored private var lastPublishedAt: Date?
    @ObservationIgnored private var lastPublishedPoint: GeoPoint?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
    }

    var hasAnyAuthorization: Bool {
        authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse
    }

    func start(patientUID: String, followerUID: String, followerName: String, locationShare: LocationShareService) {
        self.patientUID = patientUID
        self.followerUID = followerUID
        self.followerName = followerName
        self.locationShare = locationShare
        isActive = true
        activePatientUID = patientUID
        guard hasAnyAuthorization else {
            manager.requestAlwaysAuthorization()
            return
        }
        manager.allowsBackgroundLocationUpdates = authorizationStatus == .authorizedAlways
        manager.startMonitoringSignificantLocationChanges()
        manager.startUpdatingLocation()
    }

    func stop() {
        isActive = false
        activePatientUID = nil
        manager.stopMonitoringSignificantLocationChanges()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        if let patientUID, let followerUID, let locationShare {
            Task { await locationShare.deleteCompanion(patientUID: patientUID, followerUID: followerUID) }
        }
        patientUID = nil
        followerUID = nil
        self.locationShare = nil
        lastPublishedAt = nil
        lastPublishedPoint = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        guard isActive, hasAnyAuthorization else { return }
        manager.allowsBackgroundLocationUpdates = authorizationStatus == .authorizedAlways
        manager.startMonitoringSignificantLocationChanges()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isActive, let latest = locations.last,
              let patientUID, let followerUID, let locationShare else { return }
        let point = GeoPoint(latest.coordinate)
        // ينشر كل ١٥ ثانية إن تحرك ١٠ أمتار على الأقل، أو كل دقيقة بأي حال حتى يبقى «آخر تحديث» طازجاً.
        if let lastPublishedAt, let lastPublishedPoint {
            let elapsed = Date.now.timeIntervalSince(lastPublishedAt)
            let moved = point.location.distance(from: lastPublishedPoint.location)
            guard (elapsed >= 15 && moved >= 10) || elapsed >= 60 else { return }
        }
        lastPublishedAt = .now
        lastPublishedPoint = point
        Task {
            await locationShare.publishCompanion(
                point,
                accuracy: max(latest.horizontalAccuracy, 0),
                patientUID: patientUID,
                followerUID: followerUID,
                followerName: followerName
            )
        }
    }
}
