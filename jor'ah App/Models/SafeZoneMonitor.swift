import Foundation
import CoreLocation
import Observation
import UserNotifications
import UIKit

/// نقطة جغرافية قابلة للحفظ والمقارنة.
struct GeoPoint: Codable, Equatable, Hashable {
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

    /// رابط ويب لهذه النقطة في تطبيق الخرائط المفضّل (Apple أو Google)، يُرسل إلى مقدم الرعاية.
    var mapsLink: String {
        MapsLauncher.shareLink(latitude: latitude, longitude: longitude, label: "موقع المريض")
    }
}

/// النطاق الآمن للمريض: ثلاثة أطواق متدرجة حول موقع المنزل.
///
/// الطوق الأخضر (`radius`) هو المنزل الآمن حيث لا مراقبة نشطة. تجاوزه يبدأ تقييماً فعلياً عبر
/// `GeofenceEvaluator`، وتجاوز الطوق الأحمر (`redRadius`) نهاراً بمفرده دون مرافق هو طوارئ فورية.
struct SafeZone: Codable, Equatable {
    var center: GeoPoint
    var radius: Double
    var isEnabled: Bool
    /// نصف قطر الطوق الأحمر؛ يجب أن يكون أكبر من الأخضر.
    var redRadius: Double
    /// مهلة السماح في الطوق الأصفر نهاراً، بالدقائق، قبل اعتبار الابتعاد المستمر طوارئ.
    var graceMinutes: Double
    /// اسم شبكة واي فاي المنزل المحفوظة؛ الاتصال بها يُلغي قفزات GPS الكاذبة خارج البيت.
    var homeWiFiSSID: String?

    init(center: GeoPoint, radius: Double, isEnabled: Bool, redRadius: Double? = nil, graceMinutes: Double = 3, homeWiFiSSID: String? = nil) {
        self.center = center
        self.radius = radius
        self.isEnabled = isEnabled
        self.redRadius = redRadius ?? max(350, radius + 150)
        self.graceMinutes = graceMinutes
        self.homeWiFiSSID = homeWiFiSSID
    }

    enum CodingKeys: String, CodingKey {
        case center, radius, isEnabled, redRadius, graceMinutes, homeWiFiSSID
    }

    /// فك ترميز متسامح: النطاقات المحفوظة قبل دعم الأطواق الثلاثة لا تحمل الحقول الجديدة.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        center = try container.decode(GeoPoint.self, forKey: .center)
        radius = try container.decode(Double.self, forKey: .radius)
        isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
        redRadius = try container.decodeIfPresent(Double.self, forKey: .redRadius) ?? max(350, radius + 150)
        graceMinutes = try container.decodeIfPresent(Double.self, forKey: .graceMinutes) ?? 3
        homeWiFiSSID = try container.decodeIfPresent(String.self, forKey: .homeWiFiSSID)
    }
}

/// حدث تغيّر حالة النطاق، يُسجَّل محلياً ليراه مقدم الرعاية.
struct ZoneEvent: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case exit, returned, accompanied, caution, emergency

        /// كل الحالات تعني أن المريض خارج المنزل الآمن، عدا العودة.
        var isOutside: Bool { self != .returned }
    }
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

/// يراقب موقع المريض بالنسبة للأطواق الثلاثة، يطبّق فلاتر الواي فاي والمرافق والوقت والحركة،
/// ويسجّل تغيّرات الحالة ويجهّز تنبيه مقدم الرعاية عند الطوارئ.
///
/// في المقدمة تُقارن تحديثات الموقع بالأطواق مباشرة عبر `GeofenceEvaluator`، وفي الخلفية يعتمد على
/// المراقبة الجغرافية للنظام (CLMonitor) حول الطوق الأخضر التي توقظ التطبيق عند مغادرة المنزل.
@Observable
final class SafeZoneMonitor: NSObject, CLLocationManagerDelegate {
    private(set) var zone: SafeZone? {
        didSet { persistZone() }
    }
    private(set) var events: [ZoneEvent] = [] {
        didSet { persistEvents() }
    }
    private(set) var currentLocation: GeoPoint?
    /// دقة آخر موقع بالأمتار، ووقت الحصول عليه، لعرضهما في شاشة «موقعي الآن».
    private(set) var currentAccuracy: Double?
    private(set) var currentLocationDate: Date?
    private(set) var isMonitoring = false
    private(set) var authorizationStatus: CLAuthorizationStatus
    /// تنبيه خروج لم يُعالج بعد؛ تلتقطه شاشة المريض لإرسال الرسالة.
    private(set) var pendingAlert: OutsideAlert?

    /// حالة النطاق الحالية بعد كل الفلاتر: آمن، برفقة، حذر، أو طوارئ.
    private(set) var zoneState: PatientZoneState = .home
    /// هل المريض يمشي أم راكب مركبة، أو غير معروف (لا يُحسب إلا خارج الطوق الأخضر).
    private(set) var currentMotion: MotionKind = .unknown
    private(set) var currentSpeed: Double?
    /// نسبة بطارية جوال المريض من صفر إلى واحد، أو `nil` إن تعذّرت القراءة.
    private(set) var batteryLevel: Double?
    private(set) var nearestCompanionName: String?
    private(set) var nearestCompanionUID: String?

    /// مواقع شركاء الرعاية الذين فعّلوا مشاركة موقعهم؛ تُحقن من الخارج عبر تدفق Firestore اللحظي.
    var companions: [CompanionLocation] = []

    /// كل الحالات تعني أن المريض خارج المنزل الآمن.
    var isOutside: Bool { zoneState != .home }

    /// رقم المراقب الصحي الذي تُرسل إليه التنبيهات.
    var caregiverPhone = ""

    /// يُستدعى مع كل تحديث موقع (النقطة، الدقة بالأمتار، حالة النطاق) لمشاركته سحابياً.
    @ObservationIgnored var onLocationUpdate: ((GeoPoint, Double, PatientZoneState) -> Void)?
    /// يُستدعى عند تسجيل حدث تغيّر حالة لنشره فوراً إلى شركاء الرعاية.
    @ObservationIgnored var onZoneEvent: ((ZoneEvent, PatientZoneState) -> Void)?

    /// هل مشاركة الموقع السحابية مفعّلة؟ تُبقي تحديثات التغير الملحوظ تعمل حتى بلا نطاق آمن.
    private var isSharingEnabled = false

    private let manager = CLLocationManager()
    private let motionService = MotionActivityService()
    private var isOnHomeWiFi = false
    private var lastWiFiCheckAt: Date?
    /// وقت ومسافة دخول الحذر الأصفر الحالي، لمعرفة هل استمر المريض بالابتعاد بعد مهلة السماح.
    private var cautionEnteredAt: Date?
    private var cautionEntryDistance: Double?
    /// مراقب النظام يُنشأ مرة واحدة فقط؛ إنشاء نسخة ثانية بالاسم نفسه يُنهي التطبيق.
    private var systemMonitor: CLMonitor?
    private var monitorEventsTask: Task<Void, Never>?
    /// النطاق المسجّل حالياً لدى مراقب النظام لتجنب إعادة التسجيل دون داعٍ.
    private var registeredZone: SafeZone?
    private let defaults: UserDefaults
    private let zoneKey = "jorah.safeZone"
    private let eventsKey = "jorah.safeZoneEvents"
    private let monitorIdentifier = "JorahSafeZone"
    private let conditionIdentifier = "safeZoneGreen"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
        if let data = defaults.data(forKey: zoneKey), let saved = try? JSONDecoder().decode(SafeZone.self, from: data) {
            zone = saved
        }
        events = Self.decodeEvents(defaults.data(forKey: eventsKey))
    }

    var hasAlwaysAuthorization: Bool { authorizationStatus == .authorizedAlways }
    var hasAnyAuthorization: Bool { authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse }

    /// موقع المنزل الذي يعود إليه المريض: مركز النطاق الآمن المحفوظ.
    var homeLocation: GeoPoint? { zone?.center }

    /// المسافة الحالية بالأمتار بين المريض والمنزل، إن عُرف الموقعان.
    var distanceFromHome: Double? {
        guard let homeLocation, let currentLocation else { return nil }
        return currentLocation.location.distance(from: homeLocation.location)
    }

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

    /// يوقف تحديثات المعاينة عند مغادرة الشاشة، ما لم تكن مراقبة النطاق نشطة.
    func stopLocationPreview() {
        guard !isMonitoring else { return }
        manager.stopUpdatingLocation()
    }

    /// هل طلب المستخدم تحديثاً فورياً ولم تصل قراءة جديدة بعد؟
    private(set) var isRefreshing = false
    /// آخر خطأ في تحديد الموقع بصيغة مفهومة، أو لا شيء.
    private(set) var locationErrorMessage: String?
    private var refreshTimeout: Task<Void, Never>?

    /// هل سمح المستخدم بالموقع التقريبي فقط (دقة بالكيلومترات)؟
    var hasReducedAccuracy: Bool {
        hasAnyAuthorization && manager.accuracyAuthorization == .reducedAccuracy
    }

    /// إعادة تحديد الموقع فوراً (زر «تحديث موقعي»): يطلب قراءة جديدة واحدة ويعيد تشغيل التحديثات،
    /// لأن الجهاز الثابت لا يرسل تحديثات جديدة من تلقاء نفسه فيبدو الزر معطلاً.
    func refreshLocation() {
        guard hasAnyAuthorization else {
            locationErrorMessage = authorizationStatus == .notDetermined ? nil : "الوصول إلى الموقع مرفوض. فعّله من إعدادات النظام ← جرعة ← الموقع."
            if authorizationStatus == .notDetermined { requestAuthorization() }
            return
        }
        isRefreshing = true
        refreshStartedAt = .now
        locationErrorMessage = nil
        manager.requestLocation()
        manager.stopUpdatingLocation()
        manager.startUpdatingLocation()
        refreshTimeout?.cancel()
        refreshTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self, self.isRefreshing else { return }
            self.isRefreshing = false
            self.locationErrorMessage = "لم تصل قراءة جديدة. تأكد من تفعيل خدمات الموقع، وجرّب في مكان مكشوف أو قرب نافذة."
        }
    }

    private var refreshStartedAt: Date?

    /// يُبقي مؤشر «جارٍ التحديث» ظاهراً لحظة على الأقل حتى يلمس المستخدم أن الضغطة أثمرت.
    private func finishRefreshing() {
        guard isRefreshing else { return }
        let elapsed = Date.now.timeIntervalSince(refreshStartedAt ?? .distantPast)
        let remaining = max(0, 0.8 - elapsed)
        guard remaining > 0 else {
            isRefreshing = false
            return
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            self?.isRefreshing = false
        }
    }

    /// يطلب الدقة الكاملة مؤقتاً عندما يكون المستخدم قد سمح بالموقع التقريبي فقط.
    func requestFullAccuracy() {
        guard hasReducedAccuracy else { return }
        // نستخدم الصيغة غير المتزامنة بدل مُغلق الإكمال حتى لا يُلتقط self الضعيف (وهو متغير)
        // داخل مهمة متداخلة، وهو ما يحذّر منه المترجم في وضع Swift 6.
        Task { @MainActor [weak self] in
            guard let self else { return }
            try? await self.manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "SafeZone")
            self.refreshLocation()
        }
    }

    /// مشاركة الموقع مع شركاء الرعاية: تحديثات التغير الملحوظ (موفّرة للبطارية وتعمل في الخلفية)
    /// حتى عندما لا تكون مراقبة النطاق الآمن نشطة.
    func setLocationSharing(_ enabled: Bool) {
        isSharingEnabled = enabled
        guard enabled else {
            manager.stopMonitoringSignificantLocationChanges()
            return
        }
        guard hasAnyAuthorization else {
            if authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
            return
        }
        manager.startMonitoringSignificantLocationChanges()
        // دفعة أولى فورية حتى لا ينتظر الشريك أول تحرك ملحوظ (التحديثات المستمرة تغطي ذلك إن كانت نشطة).
        if !isMonitoring { manager.requestLocation() }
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
        motionService.stop()
        zoneState = .home
        cautionEnteredAt = nil
        cautionEntryDistance = nil
        pendingAlert = nil
        // نزيل الشرط من مراقب النظام ونُبقي المراقب نفسه حياً لإعادة استخدامه.
        registeredZone = nil
        let conditionID = conditionIdentifier
        Task { [weak self] in
            guard let monitor = self?.systemMonitor else { return }
            await monitor.remove(conditionID)
        }
    }

    func acknowledgeAlert(sent: Bool) {
        if sent, let index = events.firstIndex(where: { $0.kind == .emergency && !$0.wasCaregiverNotified }) {
            events[index].wasCaregiverNotified = true
        }
        pendingAlert = nil
    }

    func clearEvents() {
        events = []
    }

    /// المراقبة الجغرافية للنظام حول الطوق الأخضر: توقظ التطبيق في الخلفية عند مغادرة المنزل أو العودة إليه.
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

    /// عبور حدود الطوق الأخضر في أي اتجاه يبدأ تحديثات دقيقة؛ `evaluate` هو من يقرر الحالة النهائية
    /// ويُعيد ضبط دقة المحرك تبعاً لها.
    private func handleSystemGeofence(state: CLMonitor.Event.State) {
        switch state {
        case .unsatisfied, .satisfied:
            manager.startUpdatingLocation()
        default:
            break
        }
    }

    // MARK: - التقييم

    private func evaluate(_ location: CLLocation) {
        guard let zone, zone.isEnabled, isMonitoring else { return }
        let distance = location.distance(from: zone.center.location)
        refreshWiFiIfNeeded()
        currentSpeed = location.speed >= 0 ? location.speed : nil
        currentMotion = motionService.current
        batteryLevel = Self.currentBatteryLevel()

        let nearest = companions
            .filter { !$0.isStale }
            .map { ($0, location.distance(from: $0.point.location)) }
            .min { $0.1 < $1.1 }
        nearestCompanionName = nearest?.0.name
        nearestCompanionUID = nearest?.0.followerUID

        let input = GeofenceInput(
            distanceFromHome: distance,
            horizontalAccuracy: max(location.horizontalAccuracy, 0),
            isOnHomeWiFi: isOnHomeWiFi,
            nearestCompanion: nearest.map { companion, companionDistance in
                NearbyCompanion(name: companion.name, distance: companionDistance, age: Date.now.timeIntervalSince(companion.updatedAt))
            },
            now: .now,
            motion: currentMotion,
            speedMetersPerSecond: currentSpeed,
            cautionEnteredAt: cautionEnteredAt,
            cautionEntryDistance: cautionEntryDistance,
            previousState: zoneState
        )
        let radii = ZoneRadii(green: zone.radius, red: zone.redRadius, graceMinutes: zone.graceMinutes)
        let newState = GeofenceEvaluator.evaluate(input, radii: radii)
        updateZoneState(newState, at: GeoPoint(location.coordinate), distance: distance)
    }

    private func updateZoneState(_ newState: PatientZoneState, at point: GeoPoint, distance: Double) {
        if case .caution = newState {
            if cautionEnteredAt == nil { cautionEnteredAt = .now; cautionEntryDistance = distance }
        } else {
            cautionEnteredAt = nil
            cautionEntryDistance = nil
        }

        manageActiveTrackingPower(for: newState)
        guard newState != zoneState else { return }
        zoneState = newState

        let kind: ZoneEvent.Kind
        switch newState {
        case .home: kind = .returned
        case .accompanied: kind = .accompanied
        case .caution: kind = .caution
        case .emergency: kind = .emergency
        }
        let event = ZoneEvent(id: UUID(), date: .now, kind: kind, point: point, wasCaregiverNotified: false)
        events.insert(event, at: 0)
        if events.count > 50 { events.removeLast(events.count - 50) }
        onZoneEvent?(event, newState)

        switch newState {
        case .emergency:
            pendingAlert = OutsideAlert(id: event.id, point: point, caregiverPhone: caregiverPhone)
            scheduleEmergencyNotification()
        case .home, .caution, .accompanied:
            pendingAlert = nil
        }
    }

    /// يضبط دقة المحرك واستهلاك الحركة تبعاً للحالة: اقتصاد كامل داخل المنزل، ودقة عالية في الطوارئ.
    private func manageActiveTrackingPower(for state: PatientZoneState) {
        switch state {
        case .home:
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.distanceFilter = kCLDistanceFilterNone
            motionService.stop()
        case .accompanied, .caution:
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.distanceFilter = 20
            motionService.start()
        case .emergency:
            manager.desiredAccuracy = kCLLocationAccuracyBest
            manager.distanceFilter = 10
            motionService.start()
        }
    }

    /// يطابق شبكة الواي فاي الحالية مع شبكة المنزل المحفوظة، بفحص كل ٢٠ ثانية بحد أقصى لتفادي استعلامات متكررة.
    private func refreshWiFiIfNeeded() {
        guard let ssid = zone?.homeWiFiSSID, !ssid.isEmpty else {
            isOnHomeWiFi = false
            return
        }
        if let lastWiFiCheckAt, Date.now.timeIntervalSince(lastWiFiCheckAt) < 20 { return }
        lastWiFiCheckAt = .now
        Task { @MainActor [weak self] in
            guard let self else { return }
            let current = await HomeWiFiService.currentSSID()
            self.isOnHomeWiFi = HomeWiFiService.matches(current: current, saved: ssid)
        }
    }

    private static func currentBatteryLevel() -> Double? {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        return level >= 0 ? Double(level) : nil
    }

    /// إشعار محلي حساس للوقت على هاتف المريض عند دخول الطوارئ فقط؛ الحذر الأصفر مراقبة صامتة عمداً.
    private func scheduleEmergencyNotification() {
        let center = UNUserNotificationCenter.current()
        // الصوت الحرج يتطلب استحقاقاً خاصاً وبدونه يصل الإشعار صامتاً؛ تُستخدم نغمة الإعدادات.
        let sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "أنت ابتعدت عن المنزل"
            content.body = "افتح جرعة واضغط «طريقي إلى البيت» ليرشدك إلى المنزل. سيصل موقعك إلى مقدم الرعاية."
            content.sound = sound
            content.interruptionLevel = .timeSensitive
            content.attachAppLogo()
            let request = UNNotificationRequest(
                identifier: "safeZone.emergency",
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
            if isSharingEnabled { setLocationSharing(true) }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let point = GeoPoint(latest.coordinate)
        currentLocation = point
        currentAccuracy = max(latest.horizontalAccuracy, 0)
        // وقت الاستلام لا وقت القراءة: الجهاز الثابت يعيد القراءة المخزّنة بطابعها القديم،
        // فكان «آخر تحديد» يبدو متجمداً رغم أن الموقع أُعيد التحقق منه الآن.
        currentLocationDate = .now
        locationErrorMessage = nil
        refreshTimeout?.cancel()
        finishRefreshing()
        evaluate(latest)
        if isSharingEnabled {
            onLocationUpdate?(point, max(latest.horizontalAccuracy, 0), zoneState)
        }
    }

    /// أخطاء الموقع العابرة لا توقف المراقبة، لكنها تُعرض للمستخدم بدل الانتظار الصامت.
    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let code = CLError.Code(rawValue: (error as NSError).code)
        switch code {
        case .denied:
            locationErrorMessage = "الوصول إلى الموقع مرفوض أو خدمات الموقع متوقفة. فعّلها من إعدادات النظام."
        case .network:
            locationErrorMessage = "لا يوجد اتصال كافٍ لتحديد الموقع. حاول مجدداً عند توفر الشبكة."
        case .locationUnknown:
            // عابر: يُبلَّغ به فقط إن كان المستخدم ينتظر تحديثاً يدوياً.
            if isRefreshing { locationErrorMessage = "تعذّر تحديد الموقع حالياً. اخرج إلى مكان مكشوف وأعد المحاولة." }
        default:
            if isRefreshing { locationErrorMessage = "تعذّر تحديد الموقع: \(error.localizedDescription)" }
        }
        if code != .locationUnknown || isRefreshing {
            isRefreshing = false
            refreshTimeout?.cancel()
        }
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

    /// فك ترميز متسامح لكل حدث على حدة، فحدث واحد تالف أو بنوع مجهول لا يُفقد السجل كله.
    private static func decodeEvents(_ data: Data?) -> [ZoneEvent] {
        guard let data, let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return array.compactMap { dict in
            guard let json = try? JSONSerialization.data(withJSONObject: dict) else { return nil }
            return try? JSONDecoder().decode(ZoneEvent.self, from: json)
        }
    }
}
