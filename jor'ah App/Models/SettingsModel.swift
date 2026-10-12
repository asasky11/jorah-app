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
        case .familiarVoice: "صوت القريب المسجّل"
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

/// تفضيلات التطبيق القابلة للحفظ.
struct AppSettings: Codable, Equatable {
    var appearance: AppAppearance = .system
    var medicationNotifications = true
    var appointmentNotifications = true
    var refillReminders = true
    var timeSensitiveAlerts = true
    var tone: NotificationTone = .gentleBell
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
        appleCalendarSync = try container.decodeIfPresent(Bool.self, forKey: .appleCalendarSync) ?? defaults.appleCalendarSync
        googleCalendarSync = try container.decodeIfPresent(Bool.self, forKey: .googleCalendarSync) ?? defaults.googleCalendarSync
        autoSync = try container.decodeIfPresent(Bool.self, forKey: .autoSync) ?? defaults.autoSync
        travelTimeZoneAlerts = try container.decodeIfPresent(Bool.self, forKey: .travelTimeZoneAlerts) ?? defaults.travelTimeZoneAlerts
        appLockWithBiometrics = try container.decodeIfPresent(Bool.self, forKey: .appLockWithBiometrics) ?? defaults.appLockWithBiometrics
        shareAnonymousAnalytics = try container.decodeIfPresent(Bool.self, forKey: .shareAnonymousAnalytics) ?? defaults.shareAnonymousAnalytics
        iCloudBackup = try container.decodeIfPresent(Bool.self, forKey: .iCloudBackup) ?? defaults.iCloudBackup
        homeAddress = try container.decodeIfPresent(String.self, forKey: .homeAddress) ?? defaults.homeAddress
        assistantNotifications = try container.decodeIfPresent(Bool.self, forKey: .assistantNotifications) ?? defaults.assistantNotifications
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

