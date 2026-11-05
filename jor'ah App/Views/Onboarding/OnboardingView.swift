import SwiftUI

/// شاشة الترحيب والتعريف: تُعرض عند أول تشغيل فقط لشرح فكرة التطبيق ومزاياه الأساسية.
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var pageIndex = 0

    private let pages = OnboardingPage.all
    private var isLastPage: Bool { pageIndex == pages.count - 1 }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                OnboardingTopBar(isLastPage: isLastPage, onSkip: onFinish)

                TabView(selection: $pageIndex) {
                    ForEach(pages) { page in
                        OnboardingPageView(page: page)
                            .tag(page.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                VStack(spacing: 20) {
                    PageDots(count: pages.count, current: pageIndex)

                    PrimaryButton(
                        title: isLastPage ? "ابدأ الآن" : "التالي",
                        symbolName: isLastPage ? "arrow.left.circle.fill" : "chevron.left"
                    ) {
                        if isLastPage {
                            onFinish()
                        } else {
                            pageIndex += 1
                        }
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, 24)
            }
        }
    }
}

/// شريط علوي بزر «تخطي» يختفي في الصفحة الأخيرة.
private struct OnboardingTopBar: View {
    let isLastPage: Bool
    let onSkip: () -> Void

    var body: some View {
        HStack {
            Spacer()
            Button {
                onSkip()
            } label: {
                Text("تخطي")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.pressable)
            .opacity(isLastPage ? 0 : 1)
            .disabled(isLastPage)
            .animation(.easeOut(duration: 0.2), value: isLastPage)
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.top, 8)
    }
}

/// صفحة تعريفية واحدة: أيقونة كبيرة، عنوان، وصف، وقائمة مزايا في بطاقة زجاجية.
private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 0)

            if page.showsAppLogo {
                VStack(spacing: 12) {
                    AppLogoView(size: 136)
                        .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
                        .accessibilityHidden(true)
                    Text("تجربة صحية رقمية")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            } else {
                OnboardingIcon(symbolName: page.symbolName, badgeSymbolName: page.badgeSymbolName, tint: page.tint)
            }

            VStack(spacing: 10) {
                Text(page.title)
                    .font(.title.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text(page.subtitle)
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)

            VStack(alignment: .leading, spacing: 14) {
                ForEach(page.features) { feature in
                    FeatureRow(symbolName: feature.symbolName, text: feature.text, tint: page.tint)
                }
            }
            .padding(JorahMetrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
            .padding(.horizontal, JorahMetrics.screenMargin)

            Spacer(minLength: 0)
        }
    }
}

/// أيقونة الصفحة داخل دائرة ملونة مع شارة صغيرة في الزاوية.
private struct OnboardingIcon: View {
    let symbolName: String
    let badgeSymbolName: String?
    let tint: Color

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: symbolName)
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 136, height: 136)
                .background(tint.opacity(0.14), in: Circle())
                .overlay(Circle().strokeBorder(tint.opacity(0.25), lineWidth: 1.5))

            if let badgeSymbolName {
                Image(systemName: badgeSymbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(JorahColor.primary, in: Circle())
                    .overlay(Circle().strokeBorder(JorahColor.background, lineWidth: 3))
            }
        }
        .accessibilityHidden(true)
    }
}

/// سطر ميزة واحدة: أيقونة صغيرة في دائرة ونص قصير.
private struct FeatureRow: View {
    let symbolName: String
    let text: LocalizedStringKey
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.14), in: Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// مؤشر الصفحات: الصفحة الحالية كبسولة أعرض بلون أساسي.
private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? JorahColor.primary : JorahColor.textSecondary.opacity(0.3))
                    .frame(width: index == current ? 22 : 7, height: 7)
                    .animation(.spring(duration: 0.3), value: current)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الصفحة \(current + 1) من \(count)")
    }
}

// MARK: - المحتوى

struct OnboardingFeature: Identifiable {
    let id = UUID()
    let symbolName: String
    let text: LocalizedStringKey
}

struct OnboardingPage: Identifiable {
    let id: Int
    let symbolName: String
    let badgeSymbolName: String?
    let tint: Color
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let features: [OnboardingFeature]
    /// صفحة الترحيب تعرض شعار التطبيق بدل الأيقونة الرمزية.
    var showsAppLogo = false

    static let all: [OnboardingPage] = [
        OnboardingPage(
            id: 0,
            symbolName: "pills.fill",
            badgeSymbolName: "clock.fill",
            tint: JorahColor.success,
            title: "مرحباً بك في جرعة",
            subtitle: "منظّم أدويتك ومواعيدك الطبية في مكان واحد، بتصميم هادئ وسهل.",
            features: [
                OnboardingFeature(symbolName: "calendar", text: "تقويم يومي وأسبوعي لجرعاتك ومواعيدك"),
                OnboardingFeature(symbolName: "checkmark.circle", text: "تأكيد التناول بلمسة واحدة"),
                OnboardingFeature(symbolName: "lock.shield", text: "بياناتك الصحية محمية ولا تُشارك مع أحد")
            ],
            showsAppLogo: true
        ),
        OnboardingPage(
            id: 1,
            symbolName: "alarm.fill",
            badgeSymbolName: "pills.fill",
            tint: JorahColor.warning,
            title: "لا تفوّت جرعة",
            subtitle: "تنبيهات دقيقة في وقتها، حتى بدون اتصال بالإنترنت.",
            features: [
                OnboardingFeature(symbolName: "bell.badge", text: "تنبيه في وقت الجرعة مع خيارات التأجيل والتخطي"),
                OnboardingFeature(symbolName: "iphone.gen3", text: "تأكيد التناول من شاشة القفل دون فتح التطبيق"),
                OnboardingFeature(symbolName: "chart.pie", text: "متابعة نسبة التزامك اليومي")
            ]
        ),
        OnboardingPage(
            id: 2,
            symbolName: "stethoscope",
            badgeSymbolName: "mappin",
            tint: JorahColor.appointment,
            title: "مواعيدك الطبية بتفاصيلها",
            subtitle: "الطبيب والعيادة والموقع والتعليمات في بطاقة واحدة.",
            features: [
                OnboardingFeature(symbolName: "map", text: "الوصول إلى العيادة عبر الخرائط بضغطة"),
                OnboardingFeature(symbolName: "bell.and.waves.left.and.right", text: "تنبيه مسبق قبل الموعد بالمدة التي تختارها"),
                OnboardingFeature(symbolName: "doc.text.image", text: "إرفاق التقارير والتحاليل وتذكرة الموعد")
            ]
        ),
        OnboardingPage(
            id: 3,
            symbolName: "person.2.fill",
            badgeSymbolName: "heart.fill",
            tint: JorahColor.alert,
            title: "رعاية مشتركة مع من تحب",
            subtitle: "اربط حسابك بقريب أو مقدم رعاية ليتابع معك عن بُعد.",
            features: [
                OnboardingFeature(symbolName: "square.and.arrow.up", text: "مشاركة الجدول والمواعيد مع العائلة"),
                OnboardingFeature(symbolName: "textformat.size.larger", text: "وضع مبسّط لكبار السن ومرضى الزهايمر وأصحاب الأمراض المزمنة"),
                OnboardingFeature(symbolName: "location.fill", text: "تنبيه مقدم الرعاية عند تأخر الجرعة أو مغادرة المنزل")
            ]
        )
    ]
}

#Preview("الوضع الداكن") {
    OnboardingView(onFinish: {})
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    OnboardingView(onFinish: {})
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}
