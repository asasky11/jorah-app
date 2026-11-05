import CoreLocation
import Foundation
import Observation
import UIKit
import UserNotifications

/// كشف الوصول التلقائي إلى موقع الموعد (مواصفة المواعيد ٣.٢): يحوّل عنوان المستشفى إلى إحداثيات،
/// يراقب نطاق ٥٠ متراً حوله في الخلفية خلال نافذة الموعد، وعند الدخول يعلن «لقد وصلت» ويعرض بطاقة الوصول.
@Observable
final class AppointmentArrivalMonitor: NSObject, CLLocationManagerDelegate {
    /// الموعد الذي دخل المريض نطاقه للتو وينتظر سؤاله «هل وصلت إلى الموقع؟» ثم بطاقة الوصول.
    var arrivedAppointmentID: ReminderItem.ID?
    /// الموعد الذي بدأ المريض التحرك نحوه (سرعة مشي أو قيادة) في نافذة الموعد؛ تفتح الواجهة له الخريطة تلقائياً.
    var travelStartedAppointmentID: ReminderItem.ID?
    /// آخر مسافة معروفة بالأمتار إلى وجهة الموعد المراقَب الأقرب زمناً.
    private(set) var distanceToTargetMeters: Double?
    private(set) var isMonitoring = false

    static let arrivalRadius: CLLocationDistance = 50
    private static let regionPrefix = "appointment."

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var monitored: [ReminderItem.ID: ReminderItem] = [:]
    @ObservationIgnored private var geocodedIDs: Set<ReminderItem.ID> = []
    @ObservationIgnored private var announcedIDs: Set<ReminderItem.ID> = []
    @ObservationIgnored private var travelAnnouncedIDs: Set<ReminderItem.ID> = []

    /// سرعة (م/ث) تدل على أن المريض في طريقه (مشي سريع فأكثر)، وأدنى بُعد عن الوجهة لاعتبار التحرك «انتقالاً».
    private static let travelSpeed: CLLocationSpeed = 1.5
    private static let travelMinimumDistance: CLLocationDistance = 200
    /// بعد قول المريض «لم أصل بعد» يُعاد السؤال بعد هذه المدة إن بقي داخل النطاق.
    private static let reaskDelay: Duration = .seconds(10 * 60)

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = true
    }

    // MARK: - التحويل الجغرافي

    /// يحوّل عناوين المواعيد القادمة إلى إحداثيات (مرة واحدة لكل موعد) ويعيدها لحفظها.
    func geocode(_ appointments: [ReminderItem]) async -> [(id: ReminderItem.ID, latitude: Double, longitude: Double)] {
        var results: [(ReminderItem.ID, Double, Double)] = []
        let geocoder = CLGeocoder()
        for appointment in appointments where !geocodedIDs.contains(appointment.id) {
            geocodedIDs.insert(appointment.id)
            guard let address = appointment.location, !address.isEmpty else { continue }
            // بحث مقيّد بالمنطقة العربية تقريباً لتفادي مطابقات بعيدة.
            if let placemark = try? await geocoder.geocodeAddressString(address, in: nil, preferredLocale: Locale(identifier: "ar")).first,
               let coordinate = placemark.location?.coordinate {
                results.append((appointment.id, coordinate.latitude, coordinate.longitude))
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        return results
    }

    // MARK: - المراقبة

    /// يحدّث نطاقات المراقبة لتطابق المواعيد الحالية: يضيف الجديدة ويزيل ما انتهى أو أُلغي.
    func sync(_ appointments: [ReminderItem]) {
        let wanted = Dictionary(uniqueKeysWithValues: appointments.map { ($0.id, $0) })
        for region in manager.monitoredRegions where region.identifier.hasPrefix(Self.regionPrefix) {
            let raw = String(region.identifier.dropFirst(Self.regionPrefix.count))
            if let id = UUID(uuidString: raw), wanted[id] != nil { continue }
            manager.stopMonitoring(for: region)
        }
        monitored = wanted
        guard !wanted.isEmpty else {
            isMonitoring = false
            manager.stopUpdatingLocation()
            return
        }
        guard CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self),
              [.authorizedAlways, .authorizedWhenInUse].contains(manager.authorizationStatus) else { return }
        for appointment in wanted.values {
            guard let latitude = appointment.destinationLatitude, let longitude = appointment.destinationLongitude else { continue }
            let identifier = Self.regionPrefix + appointment.id.uuidString
            guard !manager.monitoredRegions.contains(where: { $0.identifier == identifier }) else { continue }
            let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), radius: Self.arrivalRadius, identifier: identifier)
            region.notifyOnEntry = true
            region.notifyOnExit = false
            manager.startMonitoring(for: region)
            manager.requestState(for: region)
        }
        isMonitoring = true
        // تحديثات موقع خفيفة أثناء نافذة الموعد لحساب المسافة المتبقية وكشف الوصول دون انتظار النظام.
        manager.startUpdatingLocation()
    }

    func acknowledgeArrival() {
        arrivedAppointmentID = nil
    }

    /// المريض أجاب «لم أصل بعد»: يُغلق السؤال ويُعاد بعد عشر دقائق إن كان ما زال داخل النطاق.
    func declineArrival(_ id: ReminderItem.ID) {
        arrivedAppointmentID = nil
        Task { [weak self] in
            try? await Task.sleep(for: Self.reaskDelay)
            self?.announcedIDs.remove(id)
        }
    }

    func acknowledgeTravelStart() {
        travelStartedAppointmentID = nil
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        handleEntry(regionIdentifier: region.identifier)
    }

    func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        if state == .inside { handleEntry(regionIdentifier: region.identifier) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let current = locations.last else { return }
        var nearest: Double?
        for appointment in monitored.values {
            guard let latitude = appointment.destinationLatitude, let longitude = appointment.destinationLongitude else { continue }
            let distance = current.distance(from: CLLocation(latitude: latitude, longitude: longitude))
            nearest = min(nearest ?? distance, distance)
            if distance <= Self.arrivalRadius { handleEntry(regionIdentifier: Self.regionPrefix + appointment.id.uuidString) }
            handleTravel(to: appointment, from: current, distance: distance)
        }
        distanceToTargetMeters = nearest
    }

    /// التحرك نحو الموعد: سرعة مشي سريع أو أكثر وبُعد كافٍ عن الوجهة، خلال ساعة قبل الموعد إلى نصف ساعة بعده.
    /// التطبيق المفتوح يفتح الخريطة تلقائياً؛ وفي الخلفية يصل إشعار بالمعنى نفسه (iOS لا يسمح بفتح تطبيق آخر من الخلفية).
    private func handleTravel(to appointment: ReminderItem, from location: CLLocation, distance: CLLocationDistance) {
        guard !travelAnnouncedIDs.contains(appointment.id),
              appointment.arrivedAt == nil,
              location.speed >= Self.travelSpeed,
              distance > Self.travelMinimumDistance,
              location.timestamp.timeIntervalSinceNow > -30,
              appointment.time.timeIntervalSinceNow < 3600,
              appointment.time.timeIntervalSinceNow > -1800 else { return }
        travelAnnouncedIDs.insert(appointment.id)
        if UIApplication.shared.applicationState == .active {
            travelStartedAppointmentID = appointment.id
        } else {
            let content = UNMutableNotificationContent()
            content.title = "يبدو أنك في الطريق إلى موعدك 🚗"
            content.body = "موعد \(appointment.title) الساعة \(appointment.time.formatted(date: .omitted, time: .shortened)). افتح جرعة لبدء التوجيه على الخريطة."
            content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
            content.interruptionLevel = .timeSensitive
            content.threadIdentifier = "appointment"
            content.userInfo = ["itemID": appointment.id.uuidString, "kind": "travel"]
            content.attachAppLogo()
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "travel.\(appointment.id.uuidString)", content: content, trigger: nil))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        sync(Array(monitored.values))
    }

    private func handleEntry(regionIdentifier: String) {
        guard regionIdentifier.hasPrefix(Self.regionPrefix),
              let id = UUID(uuidString: String(regionIdentifier.dropFirst(Self.regionPrefix.count))),
              let appointment = monitored[id],
              !announcedIDs.contains(id) else { return }
        announcedIDs.insert(id)
        arrivedAppointmentID = id
        let content = UNMutableNotificationContent()
        content.title = "هل وصلت إلى موقع الموعد؟ 🏥"
        content.body = "يبدو أنك قرب موقع موعد \(appointment.title). افتح جرعة وأكّد وصولك لعرض بطاقة الوصول وبطاقة أدويتك للطبيب."
        content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
        content.interruptionLevel = .timeSensitive
        content.threadIdentifier = "appointment"
        content.userInfo = ["itemID": id.uuidString, "kind": "arrival"]
        content.attachAppLogo()
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "arrival.\(id.uuidString)", content: content, trigger: nil))
    }

    // MARK: - مخطط المزامنة

    /// مخطط بيانات الموعد (JSON Schema ٣.٢) لتبادله مع الوكلاء والشركاء.
    static func syncJSON(for appointment: ReminderItem, distance: Double?, hospitalName: String?) -> String {
        var payload: [String: Any] = [
            "appointment_id": "APT_\(appointment.id.uuidString.prefix(8))",
            "hospital_name": hospitalName ?? appointment.location ?? "",
            "clinic_name": appointment.title,
            "appointment_time": ISO8601DateFormatter().string(from: appointment.time),
            "navigation_state": [
                "is_en_route": appointment.arrivedAt == nil && distance != nil,
                "distance_to_target_meters": distance.map { Int($0.rounded()) } ?? NSNull() as Any,
                "arrival_confirmed": appointment.arrivedAt != nil
            ],
            "patient_view_payload": [
                "show_arrival_card": appointment.arrivedAt != nil || (distance ?? .infinity) <= arrivalRadius,
                "display_medication_summary": true,
                "instruction_ar": appointment.notes ?? ""
            ]
        ]
        if let latitude = appointment.destinationLatitude, let longitude = appointment.destinationLongitude {
            payload["destination_coordinates"] = ["latitude": latitude, "longitude": longitude]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .withoutEscapingSlashes]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}
