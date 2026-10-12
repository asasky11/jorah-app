import SwiftUI

/// شاشة الإعدادات العامة والتخصيص: الحساب، التنبيهات والأدوية، المظهر ووضع الزهايمر،
/// التقويم والمزامنة، الخصوصية والنسخ الاحتياطي، الدعم، وتسجيل الخروج.
struct SettingsView: View {
    let settingsModel: SettingsModel
    let profileModel: ProfileModel
    let auth: AuthModel
    let home: HomeModel
    let caregivers: CaregiverModel
    /// مراقب النطاق الآمن ليُضمَّن النطاق في لقطة المزامنة اليدوية.
    var safeZoneMonitor: SafeZoneMonitor? = nil

    /// خدمة المزامنة يملكها جذر التطبيق؛ قد تغيب في المعاينات.
    @Environment(CloudSyncService.self) private var cloudSync: CloudSyncService?

    @State private var isPickingTone = false
    @State private var isShowingAbout = false
    @State private var isConfirmingSignOut = false
    @State private var infoMessage: String?

    var body: some View {
        @Bindable var settingsModel = settingsModel
        let settings = settingsModel.settings

        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    AccountCard(account: auth.account, profile: profileModel.profile)

                    CloudSyncCard(
                        statusText: cloudSync?.statusText ?? FirebaseBootstrap.statusDescription,
                        isAvailable: cloudSync?.isAvailable ?? false,
                        isSyncing: cloudSync?.status == .syncing,
                        hasCloudAccount: auth.account?.firebaseUID != nil,
                        onSyncNow: syncNow
                    )

                    FormCard(title: "التنبيهات والأدوية", symbolName: "bell.badge.fill", tint: JorahColor.warning) {
                        SettingToggle(symbolName: "pills", title: "إشعارات الأدوية", isOn: $settingsModel.settings.medicationNotifications)
                        FormDivider()
                        SettingToggle(symbolName: "stethoscope", title: "إشعارات المواعيد", isOn: $settingsModel.settings.appointmentNotifications)
                        FormDivider()
                        SettingToggle(symbolName: "shippingbox", title: "التذكير بإعادة التعبئة", isOn: $settingsModel.settings.refillReminders)
                        FormDivider()
                        SettingToggle(symbolName: "exclamationmark.bubble", title: "تنبيهات حساسة للوقت", subtitle: "تظهر فوراً وتتخطى ملخص الإشعارات", isOn: $settingsModel.settings.timeSensitiveAlerts)
                        FormDivider()
                        SettingToggle(symbolName: "brain.head.profile", title: "إشعارات مساعد الرعاية", subtitle: "عند اكتشاف خلل أو تعديل الجدول، وملخص يومي صباحاً", isOn: $settingsModel.settings.assistantNotifications)
                        FormDivider()
                        SettingLinkRow(symbolName: settings.tone.symbolName, title: "صوت التنبيهات", value: settings.tone.title) {
                            isPickingTone = true
                        }
                    }

                    AppearanceCard(
                        appearance: $settingsModel.settings.appearance,
                        homeAddress: $settingsModel.settings.homeAddress,
                        isAlzheimerModeEnabled: profileModel.profile?.isAlzheimerModeEnabled ?? false,
                        onToggleAlzheimer: { isOn in
                            profileModel.update { profile in
                                profile.isAlzheimerModeEnabled = isOn
                                if isOn { profile.prefersLightInterface = true }
                            }
                            if isOn { settingsModel.settings.appearance = .light }
                        }
                    )

                    FormCard(title: "التقويم والمواعيد", symbolName: "calendar.badge.clock", tint: JorahColor.appointment) {
                        SettingToggle(symbolName: "calendar", title: "ربط تقويم Apple", isOn: $settingsModel.settings.appleCalendarSync)
                        FormDivider()
                        SettingToggle(symbolName: "globe", title: "ربط تقويم Google", isOn: $settingsModel.settings.googleCalendarSync)
                        FormDivider()
                        SettingToggle(symbolName: "arrow.triangle.2.circlepath", title: "المزامنة التلقائية", subtitle: "مع شركاء الرعاية فور أي تغيير", isOn: $settingsModel.settings.autoSync)
                        FormDivider()
                        SettingToggle(symbolName: "airplane", title: "تنبيهات السفر والمنطقة الزمنية", isOn: $settingsModel.settings.travelTimeZoneAlerts)
                    }

                    FormCard(title: "الخصوصية والأمان", symbolName: "lock.shield.fill", tint: JorahColor.success) {
                        SettingToggle(symbolName: "faceid", title: "قفل التطبيق بـ Face ID", isOn: $settingsModel.settings.appLockWithBiometrics)
                        FormDivider()
                        SettingToggle(symbolName: "chart.bar.xaxis", title: "مشاركة إحصائيات مجهولة الهوية", subtitle: "لتحسين التطبيق دون أي بيانات شخصية", isOn: $settingsModel.settings.shareAnonymousAnalytics)
                        FormDivider()
                        SettingToggle(symbolName: "icloud", title: "النسخ الاحتياطي على iCloud", isOn: $settingsModel.settings.iCloudBackup)
                    }

                    FormCard(title: "الدعم وعن التطبيق", symbolName: "questionmark.circle.fill", tint: JorahColor.tint) {
                        Link(destination: URL(string: "mailto:support@jorah.app")!) {
                            SettingRowLabel(symbolName: "envelope", title: "تواصل معنا", value: nil)
                        }
                        .buttonStyle(.pressable)
                        FormDivider()
                        Link(destination: URL(string: "https://jorah.app/faq")!) {
                            SettingRowLabel(symbolName: "questionmark.bubble", title: "الأسئلة الشائعة", value: nil)
                        }
                        .buttonStyle(.pressable)
                        FormDivider()
                        SettingLinkRow(symbolName: "info.circle", title: "حول جرعة", value: nil) { isShowingAbout = true }
                        FormDivider()
                        SettingLinkRow(symbolName: "star", title: "تقييم التطبيق", value: nil) {
                            infoMessage = "سيتوفر التقييم بعد نشر التطبيق في App Store."
                        }
                    }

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

                    Text(settingsModel.versionText)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .padding(.top, 4)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("الإعدادات")
        .toolbarTitleDisplayMode(.inline)
        .toolbar((isPickingTone || isShowingAbout) ? .hidden : .visible, for: .navigationBar)
        .centeredModal(isPresented: $isPickingTone) {
            TonePickerWindow(selection: settingsModel.settings.tone, onSelect: { tone in
                settingsModel.settings.tone = tone
                isPickingTone = false
            }, onDismiss: { isPickingTone = false })
        }
        .centeredModal(isPresented: $isShowingAbout) {
            AboutWindow(versionText: settingsModel.versionText, onDismiss: { isShowingAbout = false })
        }
        .alert("تسجيل الخروج؟", isPresented: $isConfirmingSignOut) {
            Button("تسجيل الخروج", role: .destructive) { auth.signOut() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("ستبقى بياناتك محفوظة على هذا الجهاز ويمكنك الدخول مجدداً في أي وقت.")
        }
        .alert("معلومة", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(infoMessage ?? "")
        }
        .tint(JorahColor.tint)
    }

    /// رفع فوري للقطة الحالية من زر «مزامنة الآن».
    private func syncNow() {
        guard let cloudSync, let uid = auth.account?.firebaseUID else {
            infoMessage = auth.account?.provider == .guest
                ? "المزامنة السحابية تتطلب تسجيل الدخول بحساب Google أو Apple أو البريد."
                : "المزامنة السحابية غير مفعّلة بعد. راجع دليل الإعداد FIREBASE_SETUP.md في المشروع."
            return
        }
        let snapshot = CloudSnapshot(
            updatedAt: .now,
            profile: profileModel.profile,
            medications: home.medications,
            items: home.items,
            caregivers: caregivers.caregivers,
            safeZone: safeZoneMonitor?.zone
        )
        Task { await cloudSync.upload(snapshot, uid: uid) }
    }
}

// MARK: - البطاقات

/// بطاقة المزامنة السحابية: الحالة، زر المزامنة الفورية، أو إرشاد الإعداد عند غيابها.
private struct CloudSyncCard: View {
    let statusText: String
    let isAvailable: Bool
    let isSyncing: Bool
    let hasCloudAccount: Bool
    let onSyncNow: () -> Void

    private var statusTint: Color {
        if !isAvailable { return JorahColor.warning }
        return hasCloudAccount ? JorahColor.success : JorahColor.textSecondary
    }

    var body: some View {
        FormCard(title: "المزامنة السحابية", symbolName: "icloud.and.arrow.up.fill", tint: JorahColor.appointment) {
            HStack(spacing: 10) {
                Image(systemName: isAvailable ? (hasCloudAccount ? "checkmark.icloud" : "person.icloud") : "icloud.slash")
                    .font(.body)
                    .foregroundStyle(statusTint)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isAvailable ? "Firebase" : "غير مفعّلة")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
                if isSyncing {
                    ProgressView()
                }
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            FormDivider()

            if isAvailable {
                Button {
                    onSyncNow()
                } label: {
                    Label("مزامنة الآن", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
                .disabled(isSyncing)
                Text(hasCloudAccount
                     ? "تُحفظ أدويتك ومواعيدك وملفك الطبي وشركاء الرعاية تلقائياً بعد كل تغيير، وتُستعاد عند الدخول من أي جهاز."
                     : "سجّل الدخول بحساب Google أو Apple أو البريد لتفعيل الحفظ السحابي لهذا الحساب.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 4)
            } else {
                Text("لتفعيل الحفظ السحابي وتسجيل الدخول عبر Google: أضف حزمتي Firebase وGoogleSignIn وملف GoogleService-Info.plist إلى المشروع. الخطوات كاملة في ملف FIREBASE_SETUP.md.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 4)
            }
        }
    }
}

/// بطاقة الحساب: الصورة والاسم وطريقة الدخول.
private struct AccountCard: View {
    let account: AuthModel.Account?
    let profile: MedicalProfile?

    private var providerText: String {
        switch account?.provider {
        case .apple: "تسجيل الدخول عبر Apple"
        case .google: "تسجيل الدخول عبر Google"
        case .email: account?.email ?? "البريد الإلكتروني"
        case .guest: "ضيف (دون حساب)"
        case nil: "غير مسجّل"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ProfileAvatar(photoData: profile?.photoData, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(profile?.name.isEmpty == false ? profile!.name : (account?.displayName ?? "مستخدم جرعة"))
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(providerText)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// المظهر (تلقائي / داكن / فاتح) ومفتاح وضع الزهايمر الفائق.
private struct AppearanceCard: View {
    @Binding var appearance: AppAppearance
    @Binding var homeAddress: String
    let isAlzheimerModeEnabled: Bool
    let onToggleAlzheimer: (Bool) -> Void

    var body: some View {
        FormCard(title: "المظهر ونمط الرعاية", symbolName: "paintpalette.fill", tint: JorahColor.alert) {
            HStack(spacing: 8) {
                ForEach(AppAppearance.allCases) { option in
                    let isSelected = option == appearance
                    Button {
                        withAnimation(.spring(duration: 0.25)) { appearance = option }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: option.symbolName)
                                .font(.title3)
                            Text(option.title)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 64)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                    .disabled(isAlzheimerModeEnabled && option != .light)
                    .opacity(isAlzheimerModeEnabled && option != .light ? 0.4 : 1)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)

            FormDivider()

            Toggle(isOn: Binding(get: { isAlzheimerModeEnabled }, set: onToggleAlzheimer)) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "brain.head.profile")
                        .font(.body)
                        .foregroundStyle(JorahColor.success)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("وضع رعاية الزهايمر الميسّر")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("واجهة فاتحة بعناصر كبيرة وربط بمقدم الرعاية")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)

            if isAlzheimerModeEnabled {
                FormDivider()
                IconTextField(symbolName: "house", placeholder: "عنوان المنزل لزر «طريقي إلى البيت»", text: $homeAddress)
                Text("يُستخدم لتوجيه المريض إلى المنزل. إن تُرك فارغاً تُستخدم بطاقة «المنزل» في الخرائط.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                FormDivider()
                NavigationLink(value: ProfileRoute.safeZone) {
                    SettingRowLabel(symbolName: "location.circle.fill", title: "النطاق الآمن وتتبع الخروج", value: nil)
                }
                .buttonStyle(.pressable)
            }
        }
        .animation(.spring(duration: 0.3), value: isAlzheimerModeEnabled)
    }
}

// MARK: - الصفوف

private struct SettingToggle: View {
    let symbolName: String
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: symbolName)
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(JorahColor.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            }
        }
        .tint(JorahColor.success)
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

private struct SettingLinkRow: View {
    let symbolName: String
    let title: LocalizedStringKey
    let value: String?
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            SettingRowLabel(symbolName: symbolName, title: title, value: value)
        }
        .buttonStyle(.pressable)
    }
}

private struct SettingRowLabel: View {
    let symbolName: String
    let title: LocalizedStringKey
    let value: String?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            if let value {
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
            }
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
        .contentShape(Rectangle())
    }
}

// MARK: - النوافذ

/// نافذة مركزية لاختيار نغمة التنبيه.
private struct TonePickerWindow: View {
    let selection: NotificationTone
    let onSelect: (NotificationTone) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "صوت التنبيهات", onCancel: onDismiss)
            VStack(spacing: 8) {
                ForEach(NotificationTone.allCases) { tone in
                    let isSelected = tone == selection
                    Button {
                        onSelect(tone)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
                            Label(tone.title, systemImage: tone.symbolName)
                                .font(.body.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(JorahColor.textPrimary)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.success.opacity(0.12)) : AnyShapeStyle(Color.primary.opacity(0.05)),
                            in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                }
                Text("نغمة «صوت القريب المسجّل» تتطلب تسجيل مقدم الرعاية لصوته من شاشة شركاء الرعاية.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 6)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

/// نافذة «حول جرعة».
private struct AboutWindow: View {
    let versionText: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "حول جرعة", onCancel: onDismiss)
            VStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: "pills.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(JorahColor.success)
                        .frame(width: 72, height: 72)
                        .background(JorahColor.success.opacity(0.14), in: Circle())
                    Image(systemName: "clock.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(JorahColor.primary, in: Circle())
                }
                Text("جرعة | Jor'ah")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text("منظّم الأدوية والمواعيد الطبية، مع رعاية مشتركة للعائلة ووضع ميسّر لكبار السن ومرضى الزهايمر. بياناتك الصحية تُحفظ مشفّرة ولا تُشارك مع أي طرف إعلاني.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                Text(versionText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView(
            settingsModel: SettingsModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            profileModel: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            auth: AuthModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            home: HomeModel(items: ReminderItem.sampleItems()),
            caregivers: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard)
        )
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
