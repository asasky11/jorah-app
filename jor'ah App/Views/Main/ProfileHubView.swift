import SwiftUI

/// وجهات التنقل داخل تبويب «ملفي».
enum ProfileRoute: Hashable {
    case caregivers
    case medicalProfile
    case settings
    case safeZone
    case insights
}

/// تبويب «ملفي»: بطاقة المستخدم وقائمة أقسام الملف والرعاية والإعدادات.
struct ProfileHubView: View {
    let userName: String
    let caregiverModel: CaregiverModel
    let profileModel: ProfileModel
    let settingsModel: SettingsModel
    let auth: AuthModel
    let home: HomeModel
    let safeZoneMonitor: SafeZoneMonitor
    /// مساعد الرعاية الذكي (مملوك لجذر التطبيق ليرسل إشعاراته من أي شاشة).
    let insightsAgent: InsightsAgent
    /// يُبلّغ الحاوية بوجود شاشة مدفوعة لإخفاء شريط التنقل.
    @Binding var isDetailPresented: Bool

    /// رقم المراقب الصحي: من الملف الطبي أولاً ثم من أول شريك له رقم.
    private var caregiverPhone: String {
        if let phone = profileModel.profile?.caregiverPhone, !phone.isEmpty { return phone }
        return caregiverModel.caregivers.first(where: { !$0.phone.isEmpty })?.phone ?? ""
    }

    private var caregiverName: String {
        caregiverModel.caregivers.first(where: { $0.status == .active })?.name
            ?? caregiverModel.caregivers.first?.name
            ?? "مقدم الرعاية"
    }

    @State private var path: [ProfileRoute] = []
    @State private var isConfirmingSignOut = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        HStack(spacing: 14) {
                            ProfileAvatar(photoData: profileModel.profile?.photoData, size: 56)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(userName)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text(profileModel.profile?.ageGroup.title ?? "مريض • الحساب الرئيسي")
                                    .font(.footnote)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(JorahMetrics.cardPadding)
                        .glassCard()

                        VStack(spacing: 0) {
                            NavigationLink(value: ProfileRoute.caregivers) {
                                HubRow(
                                    symbolName: "person.2.fill",
                                    title: "شركاء الرعاية",
                                    subtitle: caregiverModel.caregivers.isEmpty ? "لم تتم إضافة أحد بعد" : "\(caregiverModel.activeCount) نشط من \(caregiverModel.caregivers.count)",
                                    tint: JorahColor.success
                                )
                            }
                            .buttonStyle(.pressable)

                            FormDivider().padding(.horizontal, 12)

                            NavigationLink(value: ProfileRoute.medicalProfile) {
                                HubRow(
                                    symbolName: "heart.text.square.fill",
                                    title: "ملفي الطبي",
                                    subtitle: medicalSubtitle,
                                    tint: JorahColor.alert
                                )
                            }
                            .buttonStyle(.pressable)

                            FormDivider().padding(.horizontal, 12)

                            NavigationLink(value: ProfileRoute.insights) {
                                HubRow(
                                    symbolName: "brain.head.profile",
                                    title: "مساعد الرعاية الذكي",
                                    subtitle: "أنماط سلوك المريض ونصائح لتحسين يومه",
                                    tint: JorahColor.warning
                                )
                            }
                            .buttonStyle(.pressable)

                            FormDivider().padding(.horizontal, 12)

                            NavigationLink(value: ProfileRoute.settings) {
                                HubRow(
                                    symbolName: "gearshape.fill",
                                    title: "الإعدادات",
                                    subtitle: "التنبيهات والمظهر والخصوصية",
                                    tint: JorahColor.tint
                                )
                            }
                            .buttonStyle(.pressable)
                        }
                        .padding(.vertical, 6)
                        .glassCard()

                        Button(role: .destructive) {
                            isConfirmingSignOut = true
                        } label: {
                            Label("تسجيل الخروج", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.headline)
                                .foregroundStyle(JorahColor.alert)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
                        }
                        .buttonStyle(.pressable)
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .tabBarInset()
            }
            .navigationTitle("ملفي")
            .toolbarTitleDisplayMode(.inline)
            .alert("تسجيل الخروج؟", isPresented: $isConfirmingSignOut) {
                Button("تسجيل الخروج", role: .destructive) { auth.signOut() }
                Button("تراجع", role: .cancel) {}
            } message: {
                Text("ستبقى بياناتك محفوظة على هذا الجهاز ويمكنك الدخول مجدداً في أي وقت.")
            }
            .navigationDestination(for: ProfileRoute.self) { route in
                switch route {
                case .caregivers:
                    CaregiverSyncView(model: caregiverModel, patientName: userName)
                case .medicalProfile:
                    MedicalProfileView(model: profileModel, fallbackName: userName)
                case .settings:
                    SettingsView(settingsModel: settingsModel, profileModel: profileModel, auth: auth, home: home, caregivers: caregiverModel, safeZoneMonitor: safeZoneMonitor)
                case .safeZone:
                    SafeZoneSettingsView(monitor: safeZoneMonitor, caregiverPhone: caregiverPhone, caregiverName: caregiverName)
                case .insights:
                    InsightsView(agent: insightsAgent, home: home, monitor: safeZoneMonitor, caregivers: caregiverModel, profile: profileModel.profile)
                }
            }
        }
        .onChange(of: path) {
            isDetailPresented = !path.isEmpty
        }
    }

    private var medicalSubtitle: String {
        guard let profile = profileModel.profile else { return "لم يُستكمل بعد" }
        let count = profile.conditions.count
        if count == 0 { return "لا أمراض مزمنة مسجّلة" }
        return "\(count) حالة مزمنة" + (profile.isAlzheimerModeEnabled ? " • وضع الزهايمر مفعّل" : "")
    }
}

/// صف قسم في قائمة الملف الشخصي.
private struct HubRow: View {
    let symbolName: String
    let title: LocalizedStringKey
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.textSecondary)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }
}

#Preview {
    let defaults = UserDefaults(suiteName: "preview") ?? .standard
    ProfileHubView(
        userName: "عبدالله",
        caregiverModel: CaregiverModel(defaults: defaults),
        profileModel: ProfileModel(defaults: defaults),
        settingsModel: SettingsModel(defaults: defaults),
        auth: AuthModel(defaults: defaults),
        home: HomeModel(items: ReminderItem.sampleItems()),
        safeZoneMonitor: SafeZoneMonitor(defaults: defaults),
        insightsAgent: InsightsAgent(defaults: defaults),
        isDetailPresented: .constant(false)
    )
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
