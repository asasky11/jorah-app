import SwiftUI
import UIKit
import UserNotifications

/// شعار التطبيق (أيقونته من كتالوج الأصول) للعرض داخل الواجهة وإرفاقه بالإشعارات المحلية.
nonisolated enum AppLogo {
    /// شعار العلامة «BrandLogo» من كتالوج الأصول (للإشعارات والتنبيهات)، ثم أيقونة التطبيق كاحتياط.
    static let image: UIImage? = {
        if let brand = UIImage(named: "BrandLogo") { return brand }
        if let image = UIImage(named: "AppIcon") { return image }
        guard let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
              let files = primary["CFBundleIconFiles"] as? [String],
              let name = files.last else { return nil }
        return UIImage(named: name)
    }()

    /// نسخة PNG مصغّرة (٢٤٠ نقطة) تُرفق بالإشعارات دون تضخيم حجمها.
    static let notificationPNG: Data? = {
        guard let image else { return nil }
        let side: CGFloat = 240
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        let rendered = renderer.image { _ in image.draw(in: CGRect(x: 0, y: 0, width: side, height: side)) }
        return rendered.pngData()
    }()

    private static let attachmentDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("jorah-notification-logo", isDirectory: true)

    /// مرفق إشعار بالشعار. النظام ينقل ملف المرفق إلى مخزنه الخاص، لذا يُكتب ملف جديد لكل إشعار.
    static func notificationAttachment() -> UNNotificationAttachment? {
        guard let data = notificationPNG else { return nil }
        try? FileManager.default.createDirectory(at: attachmentDirectory, withIntermediateDirectories: true)
        let url = attachmentDirectory.appendingPathComponent("\(UUID().uuidString).png")
        guard (try? data.write(to: url)) != nil else { return nil }
        return try? UNNotificationAttachment(
            identifier: "appLogo",
            url: url,
            options: [UNNotificationAttachmentOptionsTypeHintKey: "public.png"]
        )
    }
}

extension UNMutableNotificationContent {
    /// يضيف شعار التطبيق كصورة مرفقة ليظهر بارزاً في شريط الإشعار وشاشة القفل ومركز الإشعارات،
    /// إلى جانب أيقونة التطبيق الصغيرة التي يعرضها النظام تلقائياً.
    nonisolated func attachAppLogo() {
        guard attachments.isEmpty, let attachment = AppLogo.notificationAttachment() else { return }
        attachments = [attachment]
    }
}

/// شعار التطبيق داخل الواجهة بزوايا مستديرة كأيقونة الشاشة الرئيسية.
struct AppLogoView: View {
    var size: CGFloat = 52

    var body: some View {
        Group {
            if let image = AppLogo.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "pills.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(JorahColor.primary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
        .accessibilityLabel("شعار جرعة")
    }
}

#Preview {
    HStack(spacing: 16) {
        AppLogoView(size: 40)
        AppLogoView(size: 52)
        AppLogoView(size: 80)
    }
    .padding()
    .background(JorahColor.background)
}
