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
                    // عودة تسجيل الدخول عبر Google من المتصفح إلى التطبيق (مشاهد SwiftUI).
                    #if canImport(GoogleSignIn)
                    _ = GIDSignIn.sharedInstance.handle(url)
                    #else
                    _ = url
                    #endif
                }
        }
    }
}
