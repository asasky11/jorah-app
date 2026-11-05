import SwiftUI

// MARK: - الألوان

extension Color {
    /// ينشئ لوناً من قيمة سداسية عشرية مثل `0x0E3A5A`.
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// لون يتكيّف مع الوضع الفاتح والداكن.
    init(light: Color, dark: Color) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return isDark ? NSColor(dark) : NSColor(light)
        })
        #else
        self = light
        #endif
    }
}

/// لوحة ألوان «جرعة» المستلهمة من القطاع الصحي (راجع DESIGN.md).
enum JorahColor {
    /// الأزرق البحري العميق: الثقة والموثوقية. للترويسة والأزرار الأساسية.
    static let primary = Color(hex: 0x0E3A5A)
    /// الأخضر المريمي: الشفاء والإنجاز. للجرعات المتناولة وأزرار التأكيد.
    static let success = Color(hex: 0x2D8A6B)
    /// المرجاني الدافئ: الانتباه. للجرعات الفائتة والأدوية الحرجة.
    static let alert = Color(hex: 0xD9534F)
    /// الخردلي الذهبي: الاستعداد والتأجيل. للمواعيد القادمة وزر التأجيل.
    static let warning = Color(hex: 0xD99B26)
    /// لون بطاقات المواعيد الطبية.
    static let appointment = Color(hex: 0x3B6E9E)

    static let background = Color(light: Color(hex: 0xF7F9FA), dark: Color(hex: 0x121B22))
    static let cardSurface = Color(light: Color(hex: 0xFFFFFF, opacity: 0.72), dark: Color(hex: 0x1A2228, opacity: 0.78))
    static let textPrimary = Color(light: Color(hex: 0x0E3A5A), dark: Color(hex: 0xFFFFFF))
    static let textSecondary = Color(light: Color(hex: 0x5B6B78), dark: Color(hex: 0x94A3B8))
    static let separator = Color(light: Color(hex: 0xE2E8F0), dark: Color(hex: 0x1E293B))
    /// لون الروابط النصية: أزرق بحري في الفاتح، وأزرق سماوي مقروء في الداكن.
    static let link = Color(light: Color(hex: 0x0E3A5A), dark: Color(hex: 0x8CC4E8))
    /// لون التمييز لعناصر التحكم النظامية (القوائم، المنتقيات، الروابط) ليبقى مقروءاً في الوضعين.
    static let tint = link
}

// MARK: - اتجاه الكتابة التلقائي

extension StringProtocol {
    /// اتجاه الكتابة الطبيعي بحسب أول حرف ذي اتجاه واضح في النص (عربي/عبري → يمين، لاتيني → يسار)،
    /// كسلوك حقول النظام الافتراضي، بدل فرض اتجاه الواجهة العام (RTL) على كل خانة نصية دائماً.
    var naturalWritingDirection: LayoutDirection {
        for scalar in unicodeScalars {
            switch scalar.value {
            // العربية والفارسية والعبرية وأشكال العرض الخاصة بها.
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF:
                return .rightToLeft
            default:
                if CharacterSet.letters.contains(scalar) { return .leftToRight }
            }
        }
        // حقل فارغ أو بلا أحرف بعد: اتجاه الواجهة الحالي (عربي غالباً).
        return .rightToLeft
    }
}

/// يحاذي النص حسب محتواه دون تغيير اتجاه التخطيط؛ تغيير `layoutDirection` أثناء الكتابة يُعيد تهيئة
/// الحقل فيضيع الحرف المكتوب لحظة تبدّل الاتجاه، ويقلب الأيقونة المجاورة معه.
private struct AdaptiveTextDirectionModifier: ViewModifier {
    let text: String
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        // `.leading` يتبع اتجاه الواجهة؛ إن خالف اتجاه النص اتجاه الواجهة (إنجليزي داخل واجهة عربية) نستخدم `.trailing`.
        content.multilineTextAlignment(text.naturalWritingDirection == layoutDirection ? .leading : .trailing)
    }
}

extension View {
    /// يحاذي خانة نصية حسب محتواها الفعلي (عربي → يمين، لاتيني → يسار) مع بقاء اتجاه التخطيط ثابتاً.
    /// يناسب حقول الاسم والعنوان والملاحظات التي قد تُكتب بالعربية أو الإنجليزية؛ لا يناسب حقول
    /// الأرقام أو البريد أو الهاتف التي تبقى يسارية دائماً بصرف النظر عن أول حرف.
    func adaptiveTextDirection(for text: some StringProtocol) -> some View {
        modifier(AdaptiveTextDirectionModifier(text: String(text)))
    }
}

// MARK: - القياسات

/// القياسات الهندسية بالنقاط وفق المواصفات (الوضع الطبيعي).
enum JorahMetrics {
    static let screenMargin: CGFloat = 16
    static let cardSpacing: CGFloat = 14
    static let cardPadding: CGFloat = 16
    static let cardCornerRadius: CGFloat = 20
    static let innerCornerRadius: CGFloat = 14
    static let buttonHeight: CGFloat = 48
    static let minTouchTarget: CGFloat = 44
    static let fabSize: CGFloat = 56
    static let timelineCardHeight: CGFloat = 84
    /// عرض بطاقة واحدة داخل حاوية التمرير الأفقي، يترك جزءاً من البطاقة التالية ظاهراً.
    static let timelineCardWidth: CGFloat = 296
    static let calendarStripHeight: CGFloat = 78
    static let dayCellWidth: CGFloat = 46
}

// MARK: - البطاقة الزجاجية

/// بطاقة زجاجية معتمة بحواف ناعمة وإطار مضيء خفيف، وهي الحاوية الأساسية في التطبيق.
struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat
    /// مفتاحان لشاشة المطوّر لعزل سبب البطء: الطمس المباشر والظل من أغلى ما يرسمه الـ GPU.
    @AppStorage(DevPerformanceFlags.disableBlurKey) private var disableBlur = false
    @AppStorage(DevPerformanceFlags.disableShadowKey) private var disableShadow = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if disableBlur {
                    shape.fill(JorahColor.background)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .background(JorahColor.cardSurface, in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
            .shadow(color: Color.black.opacity(disableShadow ? 0 : 0.08), radius: disableShadow ? 0 : 10, x: 0, y: disableShadow ? 0 : 5)
    }
}

/// مفاتيح تجارب الأداء في شاشة المطوّر؛ الافتراضي مطفأ فلا أثر لها على المستخدم العادي.
enum DevPerformanceFlags {
    static let disableBlurKey = "jorah.dev.disableBlur"
    static let disableShadowKey = "jorah.dev.disableShadow"
}

extension View {
    func glassCard(cornerRadius: CGFloat = JorahMetrics.cardCornerRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }
}

/// خلفية هادئة مع توهجين ناعمين يتسللان خلف البطاقات الزجاجية، مشتركة بين الشاشات.
/// في المناسبات التوعوية يأخذ التوهجان لوني الحملة ويظهر رمزها باهتاً في الزاوية.
struct AmbientBackground: View {
    @Environment(\.activeCampaign) private var campaign

    var body: some View {
        ZStack(alignment: .topLeading) {
            JorahColor.background
            Circle()
                .fill((campaign?.accent ?? JorahColor.primary).opacity(campaign == nil ? 0.18 : 0.26))
                .frame(width: 320, height: 320)
                .blur(radius: 90)
                .offset(x: -120, y: -220)
            Circle()
                .fill((campaign?.secondary ?? JorahColor.success).opacity(campaign == nil ? 0.14 : 0.22))
                .frame(width: 280, height: 280)
                .blur(radius: 90)
                .offset(x: 140, y: 260)
            if let campaign {
                Image(systemName: campaign.symbolName)
                    .font(.system(size: 160, weight: .light))
                    .foregroundStyle(campaign.accent.opacity(0.07))
                    .rotationEffect(.degrees(-12))
                    .offset(x: -30, y: 60)
                    .accessibilityHidden(true)
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.6), value: campaign?.id)
    }
}

// MARK: - الأزرار

/// نمط زر يتقلص قليلاً عند الضغط دون تغيير ألوانه.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
