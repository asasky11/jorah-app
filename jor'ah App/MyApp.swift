import SwiftUI

#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

#if canImport(UIKit)
/// مندوب التطبيق وفق النمط الرسمي لـ Firebase: التهيئة في `didFinishLaunching`.
///
/// نستخدم `FirebaseBootstrap` بدل استدعاء `FirebaseApp.configure()` مباشرة حتى لا ينهار
/// التطبيق إن غاب ملف GoogleService-Info.plist، وحتى يبقى المشروع قابلاً للبناء دون الحزم.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseBootstrap.configureIfPossible()
        // الواجهة عربية من اليمين إلى اليسار دائماً، مهما كانت لغة الجهاز: يشمل ذلك عناصر UIKit
        // التي لا تتبع بيئة SwiftUI (شريط التنقل، نوافذ التنبيه، ورقة المشاركة، المنتقيات).
        UIView.appearance().semanticContentAttribute = .forceRightToLeft
        // مندوب الإشعارات وفئات أزرارها يجب أن يكونا جاهزين قبل انتهاء الإقلاع،
        // حتى تصل استجابة الإشعار الذي فتح التطبيق من شاشة القفل.
        _ = NotificationService.shared
        ReminderScheduler.registerCategories()
        // جلسة Apple Watch: تستقبل أزرار الساعة حتى لو وصلت قبل ظهور الواجهة.
        WatchSyncService.shared.activate()
        return true
    }

    // ملاحظة: معالجة روابط العودة (Google Sign-In) تتم عبر `onOpenURL` في المشهد أدناه،
    // وهو المسار الرسمي في دورة حياة UIScene؛ لذا لا حاجة لـ `application(_:open:options:)` المهجور.
}
#endif

@main struct MyApp: App {
    #if canImport(UIKit)
    // تسجيل مندوب التطبيق لتهيئة Firebase.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #else
    init() {
        FirebaseBootstrap.configureIfPossible()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    // روابط الدعوة jorah://invite/CODE (من مسح QR بالكاميرا) تُحوَّل إلى نافذة الانضمام.
                    if InviteLinkRouter.shared.handle(url) { return }
                    // عودة تسجيل الدخول عبر Google من المتصفح إلى التطبيق (مشاهد SwiftUI).
                    #if canImport(GoogleSignIn)
                    _ = GIDSignIn.sharedInstance.handle(url)
                    #endif
                }
        }
    }
}
