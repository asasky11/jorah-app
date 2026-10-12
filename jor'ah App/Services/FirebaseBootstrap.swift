import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif

/// تهيئة Firebase عند الإقلاع إن كانت حزمه مضافة وملف GoogleService-Info.plist موجوداً في الحزمة.
///
/// بدون الحزم أو الملف يبقى التطبيق يعمل محلياً بالكامل، وتعرض الإعدادات تعليمات الإعداد.
enum FirebaseBootstrap {
    /// هل حزم Firebase مضافة إلى المشروع عبر Swift Package Manager؟
    static var isSDKLinked: Bool {
        #if canImport(FirebaseCore)
        true
        #else
        false
        #endif
    }

    /// هل ملف الإعدادات موجود في حزمة التطبيق؟
    static var hasConfigurationFile: Bool {
        Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
    }

    /// هل Firebase مهيأ وجاهز للاستخدام (مصادقة وتخزين سحابي)؟
    static private(set) var isConfigured = false

    /// يُستدعى مرة واحدة من نقطة دخول التطبيق.
    static func configureIfPossible() {
        #if canImport(FirebaseCore)
        guard hasConfigurationFile, FirebaseApp.app() == nil else {
            isConfigured = FirebaseApp.app() != nil
            return
        }
        FirebaseApp.configure()
        isConfigured = true
        #endif
    }

    /// معرّف عميل Google من ملف الإعدادات، لازم لتسجيل الدخول عبر Google.
    static var googleClientID: String? {
        #if canImport(FirebaseCore)
        return FirebaseApp.app()?.options.clientID
        #else
        return nil
        #endif
    }

    /// وصف الحالة للمستخدم في الإعدادات.
    static var statusDescription: String {
        if isConfigured { return "متصل بـ Firebase" }
        if !isSDKLinked { return "حزم Firebase غير مضافة بعد" }
        if !hasConfigurationFile { return "ملف GoogleService-Info.plist غير موجود" }
        return "غير مهيأ"
    }
}
