import Foundation

/// الجرعة التكيفية (١): تنبيه استباقي قبل جرعة دواء يتأثر بالحر.
///
/// أدوية الضغط ومدرّات البول ومثبّطات SGLT2 تزيد خطر الجفاف وهبوط الضغط والدوار عند الحر الشديد.
/// يجلب الوكيل توقعات الحرارة لموقع المريض (Open-Meteo، بلا مفتاح) ثم يجدول تنبيهاً قبل كل جرعة
/// حساسة بنصف ساعة إذا بلغت الحرارة وقتها العتبة. لا يغيّر مواعيد الجرعات ولا يمسّ الجدول الدوائي؛
/// هو نصيحة وقائية فقط، وتُخفَّف عبارتها لمن لديه قصور كلوي أو قلبي (قد يقيّد طبيبه السوائل).
enum HeatAlertAgent {
    /// الحرارة (°م) التي تُفعّل التنبيه.
    static let thresholdCelsius = 40.0
    /// كم دقيقة قبل الجرعة يصل التنبيه.
    static let leadMinutes = 30
    /// مدى النظر إلى الأمام للجرعات.
    static let horizonHours = 24

    private static let scheduledKey = "jorah.heatAlerts.scheduledIDs"
    private static let idPrefix = "heat."

    /// فئات الأدوية التي تتأثر بالحر والجفاف.
    static func isHeatSensitive(_ drugClass: DrugClass) -> Bool {
        switch drugClass {
        case .diuretic, .potassiumSparingDiuretic, .aceInhibitor, .arb,
             .dihydropyridineCCB, .nonDihydropyridineCCB, .betaBlocker, .alphaBlocker,
             .otherAntihypertensive, .sglt2Inhibitor, .nitrate:
            true
        default:
            false
        }
    }

    /// حرارة ساعة واحدة من التوقعات.
    struct HourlyTemperature: Equatable {
        let date: Date
        let celsius: Double
    }

    /// تنبيه مخطَّط لجرعة واحدة.
    struct PlannedAlert: Equatable {
        let id: String
        let medicationName: String
        let doseTime: Date
        let fireDate: Date
        let celsius: Double
    }

    // MARK: - التخطيط (دالة نقية قابلة للاختبار)

    static func plan(
        items: [ReminderItem],
        forecast: [HourlyTemperature],
        now: Date = .now,
        threshold: Double = thresholdCelsius,
        leadMinutes: Int = leadMinutes
    ) -> [PlannedAlert] {
        guard !forecast.isEmpty else { return [] }
        let lead = TimeInterval(leadMinutes * 60)
        let horizon = now.addingTimeInterval(TimeInterval(horizonHours * 3600))
        var sensitiveByName: [String: Bool] = [:]

        return items
            .filter { $0.type == .medication && $0.status == .pending && $0.time > now.addingTimeInterval(lead) && $0.time <= horizon }
            .compactMap { item -> PlannedAlert? in
                let isSensitive: Bool
                if let cached = sensitiveByName[item.title] {
                    isSensitive = cached
                } else {
                    isSensitive = DrugCatalog.entry(for: item.title).map { isHeatSensitive($0.drugClass) } ?? false
                    sensitiveByName[item.title] = isSensitive
                }
                guard isSensitive, let celsius = peakTemperature(around: item.time, in: forecast, window: lead), celsius >= threshold else { return nil }
                return PlannedAlert(
                    id: idPrefix + item.id.uuidString,
                    medicationName: item.title,
                    doseTime: item.time,
                    fireDate: item.time.addingTimeInterval(-lead),
                    celsius: celsius
                )
            }
            .sorted { $0.fireDate < $1.fireDate }
    }

    /// أعلى حرارة بين وقت التنبيه ووقت الجرعة؛ الساعة تُعدّ مغطية للفترة التي تليها حتى الساعة التالية.
    private static func peakTemperature(around dose: Date, in forecast: [HourlyTemperature], window: TimeInterval) -> Double? {
        let from = dose.addingTimeInterval(-window)
        let relevant = forecast.filter { $0.date <= dose && $0.date.addingTimeInterval(3600) > from }
        return relevant.map(\.celsius).max()
    }

    /// نص التنبيه؛ من لديه قصور كلوي أو قلبي يُحال إلى تعليمات طبيبه بدل الحث على شرب الماء.
    static func message(for alert: PlannedAlert, profile: MedicalProfile?) -> (title: String, body: String) {
        let degrees = Int(alert.celsius.rounded())
        let restrictsFluids = profile.map { $0.conditions.contains(.kidney) || $0.conditions.contains(.heart) } ?? false
        let advice = restrictsFluids
            ? "اشرب بالقدر الذي حدّده لك طبيبك، واجلس في مكان بارد قبل الجرعة."
            : "اشرب كوب ماء الآن قبل جرعتك بنصف ساعة لتقليل الدوار."
        return (
            "حرّ شديد قبل جرعة \(alert.medicationName)",
            "الحرارة حول موقعك نحو \(degrees)°م وقت جرعتك. \(advice) وقُم ببطء من الجلوس."
        )
    }

    // MARK: - الجلب والجدولة

    private static var cachedForecast: (point: GeoPoint, fetchedAt: Date, hours: [HourlyTemperature])?

    /// يجلب التوقعات (مع تخزين مؤقت لثلاث ساعات) ويعيد جدولة تنبيهات الحر، ويلغي ما لم يعد لازماً.
    @MainActor
    static func sync(items: [ReminderItem], profile: MedicalProfile?, location: GeoPoint?, isEnabled: Bool, now: Date = .now) async {
        guard isEnabled, let location else {
            cancelScheduled(keeping: [])
            return
        }
        // أي دواء حساس في الأفق؟ إن لم يوجد فلا حاجة لطلب الشبكة أصلاً.
        let horizon = now.addingTimeInterval(TimeInterval(horizonHours * 3600))
        let hasSensitiveDose = items.contains { item in
            item.type == .medication && item.status == .pending && item.time > now && item.time <= horizon
                && (DrugCatalog.entry(for: item.title).map { isHeatSensitive($0.drugClass) } ?? false)
        }
        guard hasSensitiveDose else {
            cancelScheduled(keeping: [])
            return
        }
        guard let forecast = await forecast(at: location, now: now) else { return }
        let alerts = plan(items: items, forecast: forecast, now: now)
        cancelScheduled(keeping: Set(alerts.map(\.id)))
        for alert in alerts {
            let text = message(for: alert, profile: profile)
            NotificationService.shared.schedule(
                id: alert.id,
                after: alert.fireDate.timeIntervalSince(now),
                title: text.title,
                body: text.body,
                thread: "heat"
            )
        }
        UserDefaults.standard.set(alerts.map(\.id), forKey: scheduledKey)
        AgentSupervisor.shared.log(.hydration, "تنبيه حر قبل الجرعة", outcome: .info, value: Double(alerts.count))
    }

    private static func cancelScheduled(keeping: Set<String>) {
        let previous = UserDefaults.standard.stringArray(forKey: scheduledKey) ?? []
        for id in previous where !keeping.contains(id) { NotificationService.shared.cancel(id: id) }
        UserDefaults.standard.set(Array(keeping), forKey: scheduledKey)
    }

    /// توقعات الساعات القادمة؛ الإحداثيات تُقرَّب إلى منزلتين (نحو كيلومتر) حفاظاً على الخصوصية.
    private static func forecast(at point: GeoPoint, now: Date) async -> [HourlyTemperature]? {
        if let cached = cachedForecast, now.timeIntervalSince(cached.fetchedAt) < 3 * 3600,
           abs(cached.point.latitude - point.latitude) < 0.1, abs(cached.point.longitude - point.longitude) < 0.1 {
            return cached.hours
        }
        let latitude = (point.latitude * 100).rounded() / 100
        let longitude = (point.longitude * 100).rounded() / 100
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: "\(latitude)"),
            URLQueryItem(name: "longitude", value: "\(longitude)"),
            URLQueryItem(name: "hourly", value: "temperature_2m"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "GMT"),
            URLQueryItem(name: "timeformat", value: "unixtime")
        ]
        guard let url = components?.url else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            let hours = zip(decoded.hourly.time, decoded.hourly.temperature2m).compactMap { time, celsius -> HourlyTemperature? in
                celsius.map { HourlyTemperature(date: Date(timeIntervalSince1970: TimeInterval(time)), celsius: $0) }
            }
            cachedForecast = (point, now, hours)
            return hours
        } catch {
            return nil
        }
    }

    private struct OpenMeteoResponse: Decodable {
        struct Hourly: Decodable {
            let time: [Int]
            let temperature2m: [Double?]

            enum CodingKeys: String, CodingKey {
                case time
                case temperature2m = "temperature_2m"
            }
        }
        let hourly: Hourly
    }
}
