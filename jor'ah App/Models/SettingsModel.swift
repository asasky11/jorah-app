import Foundation
import Observation

/// مظهر التطبيق: يتبع النظام، أو داكن طبيعي، أو فاتح دافئ لكبار السن.
enum AppAppearance: String, Codable, CaseIterable, Identifiable, Equatable {
    case system, dark, light

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "تلقائي"
        case .dark: "داكن"
        case .light: "فاتح"
        }
    }

    var symbolName: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .dark: "moon.fill"
        case .light: "sun.max.fill"
        }
    }
}

/// نغمات التنبيه الهادئة المقترحة في المواصفات.
enum NotificationTone: String, Codable, CaseIterable, Identifiable, Equatable {
    case system, gentleBell, waterDrops, softChime, familiarVoice

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "نغمة النظام"
        case .gentleBell: "جرس خفيف"
        case .waterDrops: "قطرات ماء"
        case .softChime: "رنين هادئ"
        case .familiarVoice: "تنبيه منطوق بالعربية"
        }
    }

    var symbolName: String {
        switch self {
        case .system: "bell"
        case .gentleBell: "bell.badge"
        case .waterDrops: "drop"
        case .softChime: "music.note"
        case .familiarVoice: "waveform"
        }
    }
}

/// ملفات النغمات في حزمة التطبيق (مجلد Sounds) وسلوك النطق. معزولة عن الخيط الرئيسي لتُستخدم من مندوب الإشعارات.
nonisolated extension NotificationTone {
    /// اسم ملف النغمة في الحزمة، أو لا شيء للخيارات التي تعتمد صوت النظام.
    var soundFileName: String? {
        switch self {
        case .gentleBell: "gentleBell.caf"
        case .waterDrops: "waterDrops.caf"
        case .softChime: "softChime.caf"
        case .system, .familiarVoice: nil
        }
    }

    /// رابط ملف النغمة إن كان مضمّناً في الحزمة.
    var soundFileURL: URL? {
        soundFileName.flatMap { Bundle.main.url(forResource: $0, withExtension: nil) }
    }

    /// هل يُقرأ نص التذكير بصوت عربي مسموع عند وصوله والتطبيق مفتوح؟
    var speaksReminderAloud: Bool { self == .familiarVoice }
}

/// تفضيلات التطبيق القابلة للحفظ.
struct AppSettings: Codable, Equatable {
    var appearance: AppAppearance = .system
    var medicationNotifications = true
    var appointmentNotifications = true
    var refillReminders = true
    var timeSensitiveAlerts = true
    var tone: NotificationTone = .gentleBell
    /// درجة صوت النغمة المسموعة داخل التطبيق (عيّنة الاختيار وقراءة التذكير المنطوقة)، من ٠٫١ إلى ١.
    var soundVolume = 1.0
    var appleCalendarSync = false
    var googleCalendarSync = false
    var autoSync = true
    var travelTimeZoneAlerts = true
    var appLockWithBiometrics = false
    var shareAnonymousAnalytics = true
    var iCloudBackup = false
    /// عنوان المنزل لزر «طريقي إلى البيت» في وضع الزهايمر.
    var homeAddress = ""
    /// إشعارات مساعد الرعاية الذكي عن الأنماط والتغييرات وملخص الحالة.
    var assistantNotifications = true
    /// إرسال موقع المريض تلقائياً عبر السحاب إلى شركاء الرعاية المرتبطين بالتطبيق.
    var shareLocationWithCaregivers = true
    /// ثيم وإعلان المناسبات التوعوية (شهر سرطان الثدي، اليوم العالمي للسكري…).
    var awarenessCampaigns = true
    /// رفع ملخص مؤشرات Apple Watch (النبض، الأكسجين، النوم) إلى شركاء الرعاية المرتبطين. معطّل افتراضياً لحساسية البيانات.
    var shareHealthWithCaregivers = false
    /// تذكيرات شرب الماء مع رسائل توعية، موزّعة بين الاستيقاظ والنوم.
    var waterReminders = false
    /// الفاصل بين تذكيرات الماء بالساعات (٢ أو ٣ أو ٤).
    var waterIntervalHours = 2
    /// إشعارات تحذيرات هيئة الغذاء والدواء (المطابقة لأدوية المريض فوراً، والعامة مجمّعة).
    var sfdaAlerts = true
    /// تنبيه الحر قبل جرعات الأدوية المتأثرة به (الجرعة التكيفية)؛ يستخدم الموقع التقريبي لجلب الطقس.
    var heatAlerts = true

    init() {}

    /// فك ترميز متسامح: أي مفتاح جديد غير موجود في التفضيلات المحفوظة يأخذ قيمته الافتراضية.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        appearance = try container.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? defaults.appearance
        medicationNotifications = try container.decodeIfPresent(Bool.self, forKey: .medicationNotifications) ?? defaults.medicationNotifications
        appointmentNotifications = try container.decodeIfPresent(Bool.self, forKey: .appointmentNotifications) ?? defaults.appointmentNotifications
        refillReminders = try container.decodeIfPresent(Bool.self, forKey: .refillReminders) ?? defaults.refillReminders
        timeSensitiveAlerts = try container.decodeIfPresent(Bool.self, forKey: .timeSensitiveAlerts) ?? defaults.timeSensitiveAlerts
        tone = try container.decodeIfPresent(NotificationTone.self, forKey: .tone) ?? defaults.tone
        soundVolume = try container.decodeIfPresent(Double.self, forKey: .soundVolume) ?? defaults.soundVolume
        appleCalendarSync = try container.decodeIfPresent(Bool.self, forKey: .appleCalendarSync) ?? defaults.appleCalendarSync
        googleCalendarSync = try container.decodeIfPresent(Bool.self, forKey: .googleCalendarSync) ?? defaults.googleCalendarSync
        autoSync = try container.decodeIfPresent(Bool.self, forKey: .autoSync) ?? defaults.autoSync
        travelTimeZoneAlerts = try container.decodeIfPresent(Bool.self, forKey: .travelTimeZoneAlerts) ?? defaults.travelTimeZoneAlerts
        appLockWithBiometrics = try container.decodeIfPresent(Bool.self, forKey: .appLockWithBiometrics) ?? defaults.appLockWithBiometrics
        shareAnonymousAnalytics = try container.decodeIfPresent(Bool.self, forKey: .shareAnonymousAnalytics) ?? defaults.shareAnonymousAnalytics
        iCloudBackup = try container.decodeIfPresent(Bool.self, forKey: .iCloudBackup) ?? defaults.iCloudBackup
        homeAddress = try container.decodeIfPresent(String.self, forKey: .homeAddress) ?? defaults.homeAddress
        assistantNotifications = try container.decodeIfPresent(Bool.self, forKey: .assistantNotifications) ?? defaults.assistantNotifications
        shareLocationWithCaregivers = try container.decodeIfPresent(Bool.self, forKey: .shareLocationWithCaregivers) ?? defaults.shareLocationWithCaregivers
        awarenessCampaigns = try container.decodeIfPresent(Bool.self, forKey: .awarenessCampaigns) ?? defaults.awarenessCampaigns
        shareHealthWithCaregivers = try container.decodeIfPresent(Bool.self, forKey: .shareHealthWithCaregivers) ?? defaults.shareHealthWithCaregivers
        waterReminders = try container.decodeIfPresent(Bool.self, forKey: .waterReminders) ?? defaults.waterReminders
        waterIntervalHours = try container.decodeIfPresent(Int.self, forKey: .waterIntervalHours) ?? defaults.waterIntervalHours
        sfdaAlerts = try container.decodeIfPresent(Bool.self, forKey: .sfdaAlerts) ?? defaults.sfdaAlerts
        heatAlerts = try container.decodeIfPresent(Bool.self, forKey: .heatAlerts) ?? defaults.heatAlerts
    }
}

/// يحفظ تفضيلات التطبيق محلياً ويعرضها للواجهة.
@Observable
final class SettingsModel {
    var settings: AppSettings {
        didSet { persist() }
    }

    private let storageKey = "jorah.settings"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = AppSettings()
        }
    }

    /// رقم الإصدار والبناء من حزمة التطبيق.
    var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "الإصدار \(version) (\(build))"
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: storageKey)
        }
    }
}

