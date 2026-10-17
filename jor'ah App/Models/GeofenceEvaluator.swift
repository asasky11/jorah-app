import Foundation

/// حالة النطاق الآمن للمريض بعد تطبيق كل الفلاتر.
enum PatientZoneState: Equatable {
    case home
    case accompanied(name: String)
    case caution(since: Date)
    case emergency(reason: String)

    var isEmergency: Bool {
        if case .emergency = self { return true }
        return false
    }
}

/// نوع حركة المريض كما يكشفه CoreMotion.
enum MotionKind: Equatable {
    case stationary
    case walking
    case automotive
    case unknown
}

/// نصف قطر الأطواق ومهلة السماح النهارية، بالأمتار والدقائق.
struct ZoneRadii: Equatable {
    var green: Double
    var red: Double
    var graceMinutes: Double
}

/// أقرب شريك رعاية إلى المريض الآن، إن وصل موقعه.
struct NearbyCompanion {
    var name: String
    var distance: Double
    /// عمر القراءة؛ القراءات القديمة تُهمل حتى لا تُعطي طمأنينة كاذبة.
    var age: TimeInterval
}

/// مدخلات لحظة تقييم واحدة لحالة النطاق.
struct GeofenceInput {
    var distanceFromHome: Double
    var horizontalAccuracy: Double
    var isOnHomeWiFi: Bool
    var nearestCompanion: NearbyCompanion?
    var now: Date
    var motion: MotionKind
    var speedMetersPerSecond: Double?
    /// وقت دخول الحذر الأصفر الحالي، إن كانت الحالة السابقة حذراً.
    var cautionEnteredAt: Date?
    /// المسافة عن المنزل لحظة دخول الحذر، لمعرفة هل استمر بالابتعاد أم ثبت مكانه.
    var cautionEntryDistance: Double?
    var previousState: PatientZoneState
}

/// يحوّل موقع المريض وإشارات الفلاتر إلى قرار واحد: آمن، برفقة، حذر، أو طوارئ.
///
/// دالة نقية بلا أثر جانبي، لتسهيل اختبار كل سيناريو على حدة؛ `SafeZoneMonitor` هو من يحتفظ
/// بالحالة بين الاستدعاءات (`cautionEnteredAt`, `cautionEntryDistance`) وينفّذ القرار.
enum GeofenceEvaluator {
    static let companionDistanceTolerance: Double = 30
    static let companionMaxAge: TimeInterval = 120
    static let nightStartHour = 21
    static let nightEndHour = 6
    static let automotiveSpeedThreshold: Double = 20 / 3.6
    /// بعد انتهاء المهلة: استمرار الابتعاد هذا المقدار عن نقطة دخول الحذر يُعدّ طوارئ، لا مجرد وقوف عند الجار.
    static let cautionDriftMargin: Double = 30
    /// هامش العودة للطوق الأخضر أقل من نصف قطره، لمنع التذبذب عند الحافة بسبب دقة GPS.
    static let returnHysteresis: Double = 10

    static func isNight(hour: Int) -> Bool {
        hour >= nightStartHour || hour < nightEndHour
    }

    static func evaluate(_ input: GeofenceInput, radii: ZoneRadii) -> PatientZoneState {
        // دقة رديئة جداً: لا يمكن الوثوق بهذه القراءة إطلاقاً، فتُهمل دون تغيير الحالة.
        if input.horizontalAccuracy > 100 {
            return input.previousState
        }
        // أفضل احتمال للقراءة يضع المريض داخل الأخضر: يُمنح حُسن الظن ويُعدّ في البيت،
        // سواء كانت الحالة السابقة منزلاً (لا تغيير) أو طوارئ/حذر/مرافقة (عودة فعلية لم تُحتسب).
        if (input.distanceFromHome - input.horizontalAccuracy) < radii.green {
            return .home
        }

        let homeThreshold = input.previousState == .home ? radii.green : max(0, radii.green - returnHysteresis)
        if input.distanceFromHome <= homeThreshold {
            return .home
        }

        // فلتر الواي فاي: قفزة GPS كاذبة بينما الجهاز ما زال على شبكة المنزل.
        if input.isOnHomeWiFi && input.distanceFromHome < radii.red {
            return .home
        }

        // فلتر المرافق: شريك رعاية بجانبه فعلاً وبقراءة موقع طازجة.
        if let companion = input.nearestCompanion,
           companion.age <= companionMaxAge,
           companion.distance <= companionDistanceTolerance {
            return .accompanied(name: companion.name)
        }

        let hour = Calendar.current.component(.hour, from: input.now)
        let night = isNight(hour: hour)
        let aloneInVehicle = input.motion == .automotive || (input.speedMetersPerSecond ?? 0) > automotiveSpeedThreshold

        if night {
            return .emergency(reason: "خروج ليلي من المنزل")
        }
        if aloneInVehicle {
            return .emergency(reason: "تحرك سريع بمركبة خارج المنزل بمفرده")
        }
        if input.distanceFromHome > radii.red {
            return .emergency(reason: "تجاوز النطاق الجغرافي الآمن (\(Int(input.distanceFromHome)) متر)")
        }

        // الطوق الأصفر نهاراً: مراقبة صامتة بمهلة سماح قبل أي قرار نهائي.
        guard case .caution(let since) = input.previousState else {
            return .caution(since: input.now)
        }
        let elapsed = input.now.timeIntervalSince(since)
        guard elapsed >= radii.graceMinutes * 60 else {
            return input.previousState
        }
        let keptDrifting = (input.cautionEntryDistance.map { input.distanceFromHome > $0 + cautionDriftMargin }) ?? true
        if keptDrifting {
            return .emergency(reason: "استمر بالابتعاد بعد مهلة المراقبة")
        }
        return input.previousState
    }
}
