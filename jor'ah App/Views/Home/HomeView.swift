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
                        if let next = model.nextDue {
                            NextDoseCard(item: next, model: model)
                                .transition(.scale(scale: 0.95).combined(with: .opacity))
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
