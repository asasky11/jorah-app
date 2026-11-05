import SwiftUI
import OSLog

/// تبويبات التطبيق الرئيسية في شريط التنقل السفلي.
enum MainTab: CaseIterable, Identifiable, Hashable {
    case home
    case calendar
    case medications
    case profile

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .home: "الرئيسية"
        case .calendar: "التقويم"
        case .medications: "الأدوية"
        case .profile: "ملفي"
        }
    }

    var symbolName: String {
        switch self {
        case .home: "house"
        case .calendar: "calendar"
        case .medications: "pills"
        case .profile: "person"
        }
    }

    /// رمز الحالة المحددة؛ «calendar» لا يملك نسخة ممتلئة في SF Symbols فيُستخدم كما هو وإلا ظهر فارغاً.
    var selectedSymbolName: String {
        switch self {
        case .calendar: "calendar"
        default: symbolName + ".fill"
        }
    }

    /// التبويبان على يمين زر الإضافة في الواجهة العربية.
    static let leading: [MainTab] = [.home, .calendar]
    /// التبويبان على يساره.
    static let trailing: [MainTab] = [.medications, .profile]
}

/// الحاوية الرئيسية بعد تسجيل الدخول: محتوى التبويب الحالي، شريط التنقل السفلي العائم،
/// وزر الإضافة (+) المرتفع في منتصفه مع نوافذ الإضافة المركزية.
struct MainTabView: View {
    let userName: String
    let auth: AuthModel
    let profileModel: ProfileModel
    let settingsModel: SettingsModel
    /// النموذجان مملوكان لجذر التطبيق ليشتركا مع شاشة وضع الزهايمر.
    let model: HomeModel
    let caregiverModel: CaregiverModel
    let safeZoneMonitor: SafeZoneMonitor
    let returnHomeMedia: ReturnHomeMediaStore
    let insightsAgent: InsightsAgent
    /// تفعيل الوضع المبسّط من زر الوضع المبسّط السريع بجانب زر الإضافة؛ الجذر (`ContentView`) ينفّذه
    /// ليُلغي أيضاً حالة «عرض مقدم الرعاية المؤقت» إن كانت مفعّلة، لا الملف الطبي وحده.
    let onActivateSimplifiedMode: () -> Void

    @State private var selectedTab: MainTab = .home
    /// التبويبات التي زارها المستخدم؛ تبقى مبنية ولا تُبنى قبل أول زيارة.
    @State private var visitedTabs: Set<MainTab> = [.home]
    @State private var isShowingAddOptions = false
    /// نافذة تسجيل عرض أو أثر جانبي، تُفتح من زر «أعراض» في الشريط السفلي.
    @State private var isLoggingSymptom = false
    @Environment(SymptomLogStore.self) private var symptomLog: SymptomLogStore?
    @State private var addSelection: ReminderType?
    /// اسم دواء مُختار من الكتالوج ليُملأ مسبقاً في نموذج الإضافة.
    @State private var addMedicationPrefill = ""
    /// نافذة استيراد عدة أدوية من صورة وصفة، تُفتح من قائمة الإضافة.
    @State private var isImportingPrescription = false
    /// نافذة الماء المطلوبة من بطاقة الرئيسية؛ تُعرض هنا لتكون فوق شريط التنقل.
    @State private var hydrationWindow: HydrationWindow?
    /// يُخفى شريط التنقل عندما تُفتح شاشة تفاصيل بالدفع الجانبي.
    @State private var isDetailPresented = false

    @Environment(\.activeCampaign) private var campaign
    /// مفتاح آخر مناسبة أُعلن عنها، حتى يظهر الإعلان مرة واحدة فقط في كل سنة.
    @AppStorage("jorah.campaign.announced") private var announcedCampaignKey = ""
    /// المناسبة المعروضة حالياً في نافذة الإعلان الوسطية.
    @State private var announcingCampaign: AwarenessCampaign?

    var body: some View {
        mainContent
            .onChange(of: selectedTab, initial: true) { _, tab in
                visitedTabs.insert(tab)
                AppHealthService.shared.currentRoute = "\(tab)"
            }
    }

    private var mainContent: some View {
        // التبويبات تبقى حية بعد أول زيارة وتُخفى بالشفافية بدل أن تُهدم وتُبنى من جديد عند كل ضغطة،
        // فلا يُعاد بناء الشاشة ولا تحميل بياناتها، وتبقى مواضع التمرير كما تُركت.
        ZStack {
            ForEach(MainTab.allCases) { tab in
                if tab == selectedTab || visitedTabs.contains(tab) {
                    TabHost(isActive: tab == selectedTab, content: tabContent(tab))
                        .equatable()
                        .opacity(tab == selectedTab ? 1 : 0)
                        .allowsHitTesting(tab == selectedTab)
                        .accessibilityHidden(tab != selectedTab)
                }
            }
        }
        // تلاشٍ قصير للتبويبات فقط؛ كان المعدِّل السابق على الحاوية كلها فيحرّك الشريط والنوافذ معها،
        // ويتداخل مع `withAnimation` في الضغط فتتسابق حركتان على التبديل نفسه.
        .animation(.easeOut(duration: 0.15), value: selectedTab)
        // الشريط طبقة علوية؛ أما حجز مساحته فيتم داخل قوائم كل تبويب عبر `tabBarInset()`
        // لأن الهامش الآمن لا يصل إلى محتوى NavigationStack.
        .overlay(alignment: .bottom) {
            if !isDetailPresented {
                FloatingTabBar(selectedTab: $selectedTab, onAdd: {
                    isShowingAddOptions = true
                })
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: isDetailPresented)
        // نوافذ الإدخال تظهر في وسط الشاشة فوق كل شيء، وفق قاعدة التطبيق.
        .environment(\.presentHydrationWindow) { hydrationWindow = $0 }
        .centeredModal(item: $hydrationWindow) { window in
            HydrationWindowContent(window: window, onDismiss: { hydrationWindow = nil })
        }
        .centeredModal(isPresented: $isLoggingSymptom) {
            SymptomLogWindow(
                medications: model.medications.map(\.name),
                onSave: { entries in
                    symptomLog?.add(entries)
                    isLoggingSymptom = false
                },
                onDismiss: { isLoggingSymptom = false }
            )
        }
        .centeredModal(isPresented: $isImportingPrescription) {
            PrescriptionImportWindow(model: model, onDismiss: { isImportingPrescription = false })
        }
        .centeredModal(item: $addSelection) { type in
            switch type {
            case .medication:
                AddMedicationView(
                    model: model,
                    profile: profileModel.profile,
                    caregiverName: caregiverModel.caregivers.first(where: { $0.status == .active })?.name ?? caregiverModel.caregivers.first?.name ?? "شريك الرعاية",
                    caregiverPhone: profileModel.profile?.caregiverPhone.isEmpty == false ? profileModel.profile?.caregiverPhone ?? "" : caregiverModel.caregivers.first(where: { !$0.phone.isEmpty })?.phone ?? "",
                    initialName: addMedicationPrefill,
                    onDismiss: { addSelection = nil; addMedicationPrefill = "" }
                )
            case .appointment:
                AddAppointmentView(model: model, profile: profileModel.profile, onDismiss: { addSelection = nil })
            }
        }
        .overlay {
            if isShowingAddOptions {
                AddOptionsPopup(
                    onSelect: { type in
                        isShowingAddOptions = false
                        addSelection = type
                    },
                    onDismiss: { isShowingAddOptions = false },
                    onImportPrescription: {
                        isShowingAddOptions = false
                        isImportingPrescription = true
                    },
                    onLogSymptom: {
                        isShowingAddOptions = false
                        isLoggingSymptom = true
                    },
                    onActivateSimplifiedMode: {
                        isShowingAddOptions = false
                        onActivateSimplifiedMode()
                    }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: isShowingAddOptions)
        // إعلان المناسبة التوعوية: نافذة وسطية مرة واحدة في بداية كل مناسبة.
        .centeredModal(item: $announcingCampaign) { campaign in
            CampaignAnnouncementWindow(
                campaign: campaign,
                onAddCheckup: {
                    dismissAnnouncement(campaign)
                    addSelection = .appointment
                },
                onDismiss: { dismissAnnouncement(campaign) }
            )
        }
        .onChange(of: campaign?.id, initial: true) {
            guard let campaign, announcedCampaignKey != campaign.yearKey(), addSelection == nil else { return }
            announcingCampaign = campaign
        }
        .tint(JorahColor.tint)
    }

    @ViewBuilder
    private func tabContent(_ tab: MainTab) -> some View {
        switch tab {
        case .home:
            HomeView(
                model: model,
                agent: insightsAgent,
                userName: userName,
                isDetailPresented: $isDetailPresented,
                onOpenProfile: { withAnimation(.spring(duration: 0.25)) { selectedTab = .profile } },
                onAddCheckup: { addSelection = .appointment },
                suggestsSimplifiedMode: (profileModel.profile?.needsSimplifiedMode ?? false) && !(profileModel.profile?.isAlzheimerModeEnabled ?? false),
                onEnableSimplifiedMode: { profileModel.update { $0.isAlzheimerModeEnabled = true } }
            )

        case .calendar:
            CalendarView(model: model, isDetailPresented: $isDetailPresented)
        case .medications:
            MedicationsView(model: model, profile: profileModel.profile, caregiverNames: caregiverModel.caregivers.map(\.name), isDetailPresented: $isDetailPresented, onLogSymptom: { isLoggingSymptom = true }, onAddMedication: { name in
                addMedicationPrefill = name
                PendingMedicationName.value = name
                addSelection = .medication
            })


        case .profile:
            ProfileHubView(
                userName: userName,
                caregiverModel: caregiverModel,
                profileModel: profileModel,
                settingsModel: settingsModel,
                auth: auth,
                home: model,
                safeZoneMonitor: safeZoneMonitor,
                returnHomeMedia: returnHomeMedia,
                insightsAgent: insightsAgent,
                isDetailPresented: $isDetailPresented
            )
        }
    }

    private func dismissAnnouncement(_ campaign: AwarenessCampaign) {
        announcedCampaignKey = campaign.yearKey()
        announcingCampaign = nil
    }
}

extension View {
    /// يحجز أسفل قوائم التبويبات مساحة شريط التنقل حتى لا يغطي آخر البطاقات.
    func tabBarInset() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: FloatingTabBar.reservedHeight)
        }
    }
}

/// يمنع إعادة حساب التبويبات المخفية عند كل تبديل: جذر التبويب يستقبل إغلاقات لا تُقارَن، فكان كل تغيّر في
/// `MainTabView` يعيد حساب التبويبات الأربعة المبنية. هنا يُتخطى التبويب ما دام مخفياً قبل التغيير وبعده؛
/// ويُعاد حسابه بمدخلات حديثة عند ظهوره، وتبقى تحديثاته من بياناته الخاصة (`@Observable`) تعمل كالمعتاد.
private struct TabHost<Content: View>: View, Equatable {
    let isActive: Bool
    let content: Content

    var body: some View { content }

    static func == (lhs: TabHost, rhs: TabHost) -> Bool {
        !lhs.isActive && !rhs.isActive
    }
}

/// شريط تنقل سفلي عائم زجاجي بارتفاع 64 نقطة، يتوسطه زر الإضافة المرتفع.
/// التوزيع متماثل: تبويبان، فراغ الزر، تبويبان؛ فيقع الزر تماماً فوق الفراغ وبعرض متساوٍ للتبويبات الأربعة.
struct FloatingTabBar: View {
    @Binding var selectedTab: MainTab
    let onAdd: () -> Void

    private static let signposter = OSSignposter(subsystem: "com.jorah.app", category: .pointsOfInterest)

    private let barHeight: CGFloat = 64
    private let raise: CGFloat = 22
    /// الارتفاع الكلي الذي يشغله الشريط فوق الحافة الآمنة: الشريط والزر المرتفع والهامش السفلي،
    /// مع 12 نقطة إضافية حتى لا تلامس آخر بطاقة زر الإضافة.
    static let reservedHeight: CGFloat = 64 + 22 + 6 + 12

    var body: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                ForEach(MainTab.leading) { tab in
                    TabBarItem(tab: tab, isSelected: tab == selectedTab) { select(tab) }
                }
                // مساحة فارغة تحت زر الإضافة المرتفع.
                Color.clear
                    .frame(width: JorahMetrics.fabSize + 16)
                ForEach(MainTab.trailing) { tab in
                    TabBarItem(tab: tab, isSelected: tab == selectedTab) { select(tab) }
                }
            }
            .frame(height: barHeight)
            .padding(.horizontal, 6)
            .glassCard(cornerRadius: 28)
            .padding(.top, raise)

            AddReminderButton(action: onAdd)
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("شريط التنقل")
    }

    private func select(_ tab: MainTab) {
        // يقيس المدة حتى تفرغ الخيط الرئيسي بعد الضغط؛ تظهر في Instruments (Points of Interest) باسم TabSwitch.
        let state = Self.signposter.beginInterval("TabSwitch", "\(String(describing: tab))")
        withAnimation(.spring(duration: 0.25)) {
            selectedTab = tab
        }
        Task { @MainActor in Self.signposter.endInterval("TabSwitch", state) }
    }
}

/// عنصر تبويب واحد: أيقونة ونص قصير؛ النشط بالأخضر المريمي مع نقطة صغيرة أسفله.
private struct TabBarItem: View {
    let tab: MainTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? tab.selectedSymbolName : tab.symbolName)
                    .font(.system(size: 21, weight: .semibold))
                    .frame(height: 24)
                    .contentTransition(.symbolEffect(.replace))
                Text(tab.title)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                Circle()
                    .fill(isSelected ? JorahColor.success : .clear)
                    .frame(width: 4, height: 4)
            }
            .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// شاشة مؤقتة للتبويبات التي لم تُبنَ بعد، تؤكد للمستخدم موقعه الحالي.
private struct PlaceholderTabView: View {
    let tab: MainTab
    let description: LocalizedStringKey

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground()
                VStack(spacing: 14) {
                    Image(systemName: tab.selectedSymbolName)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(width: 88, height: 88)
                        .background(JorahColor.tint.opacity(0.12), in: Circle())
                    Text(tab.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                    Text("قيد البناء")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.warning)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(JorahColor.warning.opacity(0.14), in: Capsule())
                }
                .padding(24)
                .frame(maxWidth: 360)
                .glassCard()
                .padding(.horizontal, JorahMetrics.screenMargin)
            }
            .navigationTitle(tab.title)
            .toolbarTitleDisplayMode(.inline)
        }
    }
}

#Preview("الوضع الداكن") {
    MainTabView(
        userName: "عبدالله",
        auth: AuthModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        profileModel: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        settingsModel: SettingsModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        model: HomeModel(items: ReminderItem.sampleItems()),
        caregiverModel: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        safeZoneMonitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        returnHomeMedia: ReturnHomeMediaStore(),
        insightsAgent: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        onActivateSimplifiedMode: {}
    )
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    MainTabView(
        userName: "عبدالله",
        auth: AuthModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        profileModel: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        settingsModel: SettingsModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        model: HomeModel(items: ReminderItem.sampleItems()),
        caregiverModel: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        safeZoneMonitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        returnHomeMedia: ReturnHomeMediaStore(),
        insightsAgent: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        onActivateSimplifiedMode: {}
    )
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}
