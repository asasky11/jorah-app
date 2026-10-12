import Foundation
import CoreLocation
import Observation
import UserNotifications

/// نقطة جغرافية قابلة للحفظ والمقارنة.
struct GeoPoint: Codable, Equatable {
    var latitude: Double
    var longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
    }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }

    /// رابط خرائط Apple لهذه النقطة، يُرسل إلى مقدم الرعاية.
    var mapsLink: String { "https://maps.apple.com/?ll=\(latitude),\(longitude)&q=\("موقع المريض".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")" }
}

/// النطاق الآمن للمريض: مركز ونصف قطر بالأمتار.
struct SafeZone: Codable, Equatable {
    var center: GeoPoint
    var radius: Double
    var isEnabled: Bool
}

/// حدث خروج من النطاق أو عودة إليه، يُسجَّل محلياً ليراه مقدم الرعاية.
struct ZoneEvent: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case exit, returned }
    let id: UUID
    let date: Date
    let kind: Kind
    let point: GeoPoint
    var wasCaregiverNotified: Bool
}

/// تنبيه خروج ينتظر الإرسال إلى مقدم الرعاية.
struct OutsideAlert: Identifiable, Equatable {
    let id: UUID
    let point: GeoPoint
    let caregiverPhone: String

    var message: String {
        "⚠️ تنبيه من تطبيق جرعة: خرج المريض من النطاق الآمن. موقعه الحالي: \(point.mapsLink)"
    }

    /// رابط فتح تطبيق الرسائل برسالة جاهزة إلى مقدم الرعاية.
    var smsURL: URL? {
        let digits = PhoneDialer.normalizedDigits(caregiverPhone)
        guard !digits.isEmpty,
              let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "sms:\(digits)&body=\(body)")
    }
}

/// يراقب موقع المريض بالنسبة للنطاق الآمن، ويسجّل الخروج ويجهّز تنبيه مقدم الرعاية.
///
/// في المقدمة تُقارن تحديثات الموقع بنصف القطر مباشرة، وفي الخلفية يعتمد على المراقبة
/// الجغرافية للنظام (CLMonitor) التي توقظ التطبيق عند عبور الحدود.
@Observable
final class SafeZoneMonitor: NSObject, CLLocationManagerDelegate {
    private(set) var zone: SafeZone? {
        didSet { persistZone() }
    }
    private(set) var events: [ZoneEvent] = [] {
        didSet { persistEvents() }
    }
    private(set) var currentLocation: GeoPoint?
    private(set) var isOutside = false
    private(set) var isMonitoring = false
    private(set) var authorizationStatus: CLAuthorizationStatus
    /// تنبيه خروج لم يُعالج بعد؛ تلتقطه شاشة المريض لإرسال الرسالة.
    private(set) var pendingAlert: OutsideAlert?

    /// رقم المراقب الصحي الذي تُرسل إليه التنبيهات.
    var caregiverPhone = ""

    private let manager = CLLocationManager()
    /// مراقب النظام يُنشأ مرة واحدة فقط؛ إنشاء نسخة ثانية بالاسم نفسه يُنهي التطبيق.
    private var systemMonitor: CLMonitor?
    private var monitorEventsTask: Task<Void, Never>?
    /// النطاق المسجّل حالياً لدى مراقب النظام لتجنب إعادة التسجيل دون داعٍ.
    private var registeredZone: SafeZone?
    private let defaults: UserDefaults
    private let zoneKey = "jorah.safeZone"
    private let eventsKey = "jorah.safeZoneEvents"
    private let monitorIdentifier = "JorahSafeZone"
    private let conditionIdentifier = "safeZone"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.pausesLocationUpdatesAutomatically = false
        if let data = defaults.data(forKey: zoneKey), let saved = try? JSONDecoder().decode(SafeZone.self, from: data) {
            zone = saved
        }
        if let data = defaults.data(forKey: eventsKey), let saved = try? JSONDecoder().decode([ZoneEvent].self, from: data) {
            events = saved
        }
    }

    var hasAlwaysAuthorization: Bool { authorizationStatus == .authorizedAlways }
    var hasAnyAuthorization: Bool { authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse }

    // MARK: - الصلاحيات

    /// يطلب الوصول أثناء الاستخدام أولاً، ثم «دائماً» ليعمل الرصد في الخلفية.
    func requestAuthorization() {
        switch authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    /// تحديثات الموقع في المقدمة لعرض موقع المستخدم على الخريطة وتحديد المركز.
    func startLocationPreview() {
        guard hasAnyAuthorization else { return }
        manager.startUpdatingLocation()
    }

    // MARK: - النطاق

    func saveZone(_ newZone: SafeZone) {
        zone = newZone
        if newZone.isEnabled {
            startMonitoring()
        } else {
            stopMonitoring()
        }
    }

    func disableZone() {
        guard var current = zone else { return }
        current.isEnabled = false
        saveZone(current)
    }

    // MARK: - المراقبة

    func startMonitoring() {
        guard let zone, zone.isEnabled, hasAnyAuthorization else { return }
        isMonitoring = true
        manager.allowsBackgroundLocationUpdates = hasAlwaysAuthorization
        manager.startUpdatingLocation()
        startSystemGeofence(for: zone)
    }

    func stopMonitoring() {
        isMonitoring = false
        manager.allowsBackgroundLocationUpdates = false
        manager.stopUpdatingLocation()
        isOutside = false
        // نزيل الشرط من مراقب النظام ونُبقي المراقب نفسه حياً لإعادة استخدامه.
        registeredZone = nil
        let conditionID = conditionIdentifier
        Task { [weak self] in
            guard let monitor = self?.systemMonitor else { return }
            await monitor.remove(conditionID)
        }
    }

    func acknowledgeAlert(sent: Bool) {
        if sent, let index = events.firstIndex(where: { $0.kind == .exit && !$0.wasCaregiverNotified }) {
            events[index].wasCaregiverNotified = true
        }
        pendingAlert = nil
    }

    func clearEvents() {
        events = []
    }

    /// المراقبة الجغرافية للنظام: توقظ التطبيق في الخلفية عند عبور حدود النطاق.
    ///
    /// يُنشأ المراقب وحلقة أحداثه مرة واحدة فقط، وعند تغيّر النطاق يُستبدل الشرط المسجّل فيه.
    private func startSystemGeofence(for zone: SafeZone) {
        guard registeredZone != zone else { return }
        registeredZone = zone
        let conditionID = conditionIdentifier
        Task { [weak self] in
            guard let self else { return }
            let monitor = await self.sharedSystemMonitor()
            await monitor.remove(conditionID)
            let condition = CLMonitor.CircularGeographicCondition(center: zone.center.coordinate, radius: zone.radius)
            await monitor.add(condition, identifier: conditionID, assuming: .satisfied)
        }
    }

    /// يعيد مراقب النظام الوحيد، وينشئه مع حلقة الأحداث عند أول طلب.
    private func sharedSystemMonitor() async -> CLMonitor {
        if let systemMonitor { return systemMonitor }
        let monitor = await CLMonitor(monitorIdentifier)
        systemMonitor = monitor
        let conditionID = conditionIdentifier
        monitorEventsTask = Task { [weak self] in
            do {
                for try await event in await monitor.events {
                    guard event.identifier == conditionID else { continue }
                    self?.handleSystemGeofence(state: event.state)
                }
            } catch {
                // انتهاء تدفق الأحداث لا يحتاج معالجة إضافية.
            }
        }
        return monitor
    }

    private func handleSystemGeofence(state: CLMonitor.Event.State) {
        switch state {
        case .unsatisfied:
            updateOutside(true, at: currentLocation ?? manager.location.map { GeoPoint($0.coordinate) })
        case .satisfied:
            updateOutside(false, at: currentLocation)
        default:
            break
        }
    }

    // MARK: - التقييم

    private func evaluate(_ location: CLLocation) {
        guard let zone, zone.isEnabled, isMonitoring else { return }
        let distance = location.distance(from: zone.center.location)
        // هامش لدقة GPS حتى لا يُحتسب خروج وهمي عند حافة النطاق.
        let tolerance = min(max(location.horizontalAccuracy, 0), 50)
        let outside = distance > zone.radius + tolerance
        updateOutside(outside, at: GeoPoint(location.coordinate))
    }

    private func updateOutside(_ outside: Bool, at point: GeoPoint?) {
        guard outside != isOutside else { return }
        isOutside = outside
        guard let point else { return }
        let event = ZoneEvent(id: UUID(), date: .now, kind: outside ? .exit : .returned, point: point, wasCaregiverNotified: false)
        events.insert(event, at: 0)
        if events.count > 50 { events.removeLast(events.count - 50) }
        if outside {
            pendingAlert = OutsideAlert(id: event.id, point: point, caregiverPhone: caregiverPhone)
            scheduleExitNotification()
        }
    }

    /// إشعار محلي حساس للوقت على هاتف المريض عند الخروج من النطاق.
    private func scheduleExitNotification() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "أنت خارج النطاق الآمن"
            content.body = "افتح جرعة واضغط «طريقي إلى البيت». سيصل موقعك إلى مقدم الرعاية."
            content.sound = .defaultCritical
            content.interruptionLevel = .timeSensitive
            let request = UNNotificationRequest(
                identifier: "safeZone.exit",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            )
            center.add(request)
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if hasAnyAuthorization {
            manager.startUpdatingLocation()
            if zone?.isEnabled == true { startMonitoring() }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        currentLocation = GeoPoint(latest.coordinate)
        evaluate(latest)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        // أخطاء الموقع العابرة لا توقف المراقبة.
    }

    // MARK: - الحفظ

    private func persistZone() {
        if let zone, let data = try? JSONEncoder().encode(zone) {
            defaults.set(data, forKey: zoneKey)
        } else {
            defaults.removeObject(forKey: zoneKey)
        }
    }

    private func persistEvents() {
        if let data = try? JSONEncoder().encode(events) {
            defaults.set(data, forKey: eventsKey)
        }
    }
}
