import SwiftUI

/// الشاشة الرئيسية (المتابعة اليومية): قلب تطبيق «جرعة».
///
/// الترتيب من الأعلى: الترويسة، شريط التقويم الأسبوعي (ثابتان)، ثم محتوى قابل للتمرير
/// يضم بطاقة الجرعة التالية وجدول اليوم. زر الإضافة ونوافذه يملكها شريط التنقل السفلي.
struct HomeView: View {
    let model: HomeModel
    /// مساعد الرعاية الذكي، لعرض رسائله في شاشة التنبيهات وشارة الجرس.
    let agent: InsightsAgent
    /// اسم المستخدم من الملف الطبي أو حساب الدخول، يُعرض في ترحيب الترويسة.
    let userName: String
    /// يُبلّغ الحاوية بفتح شاشة تفاصيل لإخفاء شريط التنقل.
    @Binding var isDetailPresented: Bool
    /// زر الملف الشخصي في الترويسة ينتقل إلى تبويب «ملفي».
    let onOpenProfile: () -> Void
    /// زر «أضف موعد فحص» في بطاقة المناسبة التوعوية يفتح نافذة إضافة موعد.
    var onAddCheckup: () -> Void = {}
    /// يُعرض اقتراح الوضع المبسّط عندما تناسبه حالة المريض (كبار السن، الأمراض المزمنة والمستعصية، الزهايمر).
    var suggestsSimplifiedMode = false
    var onEnableSimplifiedMode: () -> Void = {}
    @AppStorage("jorah.simplifiedMode.suggestionDismissed") private var dismissedSimplifiedSuggestion = false


    @Environment(\.activeCampaign) private var campaign
    @Environment(HydrationLogModel.self) private var hydrationLog: HydrationLogModel?
    /// مفتاح المناسبة التي أخفى المستخدم بطاقتها هذه السنة.
    @AppStorage("jorah.campaign.dismissed") private var dismissedCampaignKey = ""

    /// الموعد المفتوح في شاشة التفاصيل (دفع جانبي).
    @State private var openedAppointmentID: ReminderItem.ID?
    @State private var isShowingAlerts = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            VStack(spacing: 0) {
                HomeHeaderView(
                    userName: model.userName,
                    date: model.selectedDate,
                    takenCount: model.takenCount,
                    totalDoses: model.totalDoses
                )

                WeekCalendarStrip(selectedDate: $model.selectedDate, eventDays: model.eventDays)
                    .padding(.bottom, 4)

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        // بطاقة المناسبة التوعوية القائمة، ما لم يخفها المستخدم هذه السنة.
                        if suggestsSimplifiedMode, !dismissedSimplifiedSuggestion {
                            SimplifiedModeSuggestionCard(
                                onEnable: onEnableSimplifiedMode,
                                onDismiss: { withAnimation(.spring(duration: 0.35)) { dismissedSimplifiedSuggestion = true } }
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        if let campaign, dismissedCampaignKey != campaign.yearKey() {

                            CampaignBannerCard(
                                campaign: campaign,
                                onAddCheckup: onAddCheckup,
                                onDismiss: { withAnimation(.spring(duration: 0.35)) { dismissedCampaignKey = campaign.yearKey() } }
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        // تُبرز بطاقة الجرعة التالية فقط ما حان وقته؛ قبل ذلك تبقى الجرعات مطوية ويُكتفى بتنويه موجز.
                        TimelineView(.everyMinute) { context in
                            if let next = model.nextDue, next.isActionable(at: context.date) {
                                NextDoseCard(item: next, model: model)
                                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                            } else if model.totalDoses > 0 {
                                NoDoseNowCard(next: model.nextDue)
                                    .transition(.opacity)
                            }
                        }
                        if let hydrationLog {
                            HydrationCard(hydration: hydrationLog)
                        }
                        TodayTimelineView(model: model) { id in
                            openedAppointmentID = id
                        }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .animation(.spring(duration: 0.4), value: model.nextDue?.id)
                }
                .scrollIndicators(.hidden)
                .tabBarInset()
            }
            .background(AmbientBackground())
            // شريط التأكيد والتراجع بعد أي إجراء على جرعة، يختفي بعد ست ثوانٍ.
            .overlay(alignment: .bottom) {
                if let action = model.lastDoseAction {
                    DoseActionToast(action: action) {
                        withAnimation(.spring(duration: 0.35)) { model.undoLastDoseAction() }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.bottom, JorahMetrics.fabSize + 36)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(action.id)
                    .task(id: action.id) {
                        try? await Task.sleep(for: .seconds(6))
                        guard !Task.isCancelled, model.lastDoseAction?.id == action.id else { return }
                        withAnimation(.spring(duration: 0.35)) { model.clearLastDoseAction() }
                    }
                }
            }
            .animation(.spring(duration: 0.35), value: model.lastDoseAction?.id)
            .sensoryFeedback(trigger: model.lastDoseAction?.id) { _, new in
                guard new != nil, let kind = model.lastDoseAction?.kind else { return nil }
                switch kind {
                case .taken: return .success
                case .skipped, .outOfStock: return .warning
                case .snoozed: return .impact(weight: .light)
                case .stopped: return .warning
                }
            }

            .navigationTitle("المتابعة اليومية")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(item: $openedAppointmentID) { id in
                AppointmentDetailsView(model: model, itemID: id)
            }
            .navigationDestination(isPresented: $isShowingAlerts) {
                AlertsView(model: model, agent: agent)
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    AlertsToolbarButton(badgeCount: model.overdueCount + model.medications.filter(\.isLowStock).count + agent.unreadCount) {
                        isShowingAlerts = true
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("الملف الشخصي", systemImage: "person.crop.circle") {
                        onOpenProfile()
                    }
                }
            }
        }
        .onChange(of: openedAppointmentID) {
            isDetailPresented = openedAppointmentID != nil || isShowingAlerts
        }
        .onChange(of: isShowingAlerts) {
            isDetailPresented = openedAppointmentID != nil || isShowingAlerts
        }
        .onChange(of: userName, initial: true) {
            model.userName = userName
        }
        .tint(JorahColor.tint)
    }
}

/// زر الجرس في الترويسة مع نقطة حمراء عند وجود تنبيهات عاجلة (جرعات فائتة أو مخزون منخفض).
private struct AlertsToolbarButton: View {
    let badgeCount: Int
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: badgeCount > 0 ? "bell.badge" : "bell")
                .symbolRenderingMode(.palette)
                .foregroundStyle(JorahColor.alert, JorahColor.tint)
        }
        .accessibilityLabel(badgeCount > 0 ? "التنبيهات، \(badgeCount) تنبيهات عاجلة" : "التنبيهات")
        .accessibilityHint("يفتح شاشة التنبيهات والإشعارات")
    }
}

#Preview("الوضع الداكن") {
    HomeView(model: HomeModel(items: ReminderItem.sampleItems()), agent: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard), userName: "عبدالله", isDetailPresented: .constant(false), onOpenProfile: {})
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    HomeView(model: HomeModel(items: ReminderItem.sampleItems()), agent: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard), userName: "عبدالله", isDetailPresented: .constant(false), onOpenProfile: {})
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}

/// اقتراح الوضع المبسّط لمن تناسبه حالته: واجهة بعناصر كبيرة، وكيل رعاية يتحدث معه، وحلقة عائلة تتابعه.
private struct SimplifiedModeSuggestionCard: View {
    let onEnable: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "textformat.size.larger")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color(hex: 0x6B4E9E), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("الوضع المبسّط يناسب حالتك")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("لكبار السن وأصحاب الأمراض المزمنة والمستعصية والزهايمر: شاشة بعناصر كبيرة، تذكير بصوت القريب، وكيل رعاية يسمعك ويجيبك، وعائلة تتابعك بهدوء.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                Button(action: onEnable) {
                    Label("تفعيل الوضع المبسّط", systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                        .background(Color(hex: 0x6B4E9E), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.pressable)
                Button("ليس الآن", action: onDismiss)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(height: JorahMetrics.minTouchTarget)
                    .padding(.horizontal, 12)
                    .buttonStyle(.pressable)
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}
