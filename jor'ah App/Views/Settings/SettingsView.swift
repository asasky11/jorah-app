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
    /// قفل التطبيق بـ Face ID؛ للتحقق قبل تفعيل الخيار.
    @Environment(AppLockService.self) private var appLock: AppLockService?
    /// حالة ربط التقويم لعرضها تحت مفتاحي Apple وGoogle.
    @Environment(CalendarSyncService.self) private var calendarSync: CalendarSyncService?
    @Environment(ICloudBackupService.self) private var iCloudBackup: ICloudBackupService?
    /// المرضى الذين هذا الحساب شريك رعاية لهم؛ يُزال منهم عند حذف الحساب.
    @Environment(PatientLinkModel.self) private var patientLink: PatientLinkModel?

    @State private var isPickingTone = false
    @State private var isShowingAbout = false
    @State private var shownPolicy: LegalPolicy?
    @State private var isShowingWhatsNew = false
    @State private var isTakingSurvey = false
    @State private var isConfirmingSignOut = false
    @State private var isDeletingAccount = false
    @State private var infoMessage: String?

    /// الأعطال المفتوحة (بلا تحذيرات التطوير) لعرض عددها بجانب رابط سجل المطور.

    var body: some View {
        @Bindable var settingsModel = settingsModel
        let settings = settingsModel.settings

        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    // المزامنة السحابية تعمل في الخلفية تلقائياً؛ لا تحتاج بطاقة أو زراً.
                    AccountCard(account: auth.account, profile: profileModel.profile, sessionState: auth.sessionState) {
                        auth.reauthenticate()
                    }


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
                        SettingToggle(symbolName: "megaphone.fill", title: "مناسبات التوعية الصحية", subtitle: "ثيم وإعلان في شهر سرطان الثدي واليوم العالمي للسكري وغيرها", isOn: $settingsModel.settings.awarenessCampaigns)
                        FormDivider()
                        SettingToggle(symbolName: "checkmark.shield.fill", title: "تحذيرات هيئة الغذاء والدواء", subtitle: "من الموقع الرسمي sfda.gov.sa: ما يخصّ أدويتك فوراً، وتحذيرات الغذاء والدواء العامة مجمّعة", isOn: $settingsModel.settings.sfdaAlerts)
                        FormDivider()
                        SettingToggle(symbolName: "thermometer.sun.fill", title: "تنبيه الحر قبل الجرعة", subtitle: "قبل جرعة أدوية الضغط والمدرّات بنصف ساعة عند بلوغ الحرارة ٤٠°م، مع نصيحة بالماء. يرسل موقعاً تقريبياً إلى خدمة الطقس", isOn: $settingsModel.settings.heatAlerts)
                        FormDivider()
                        SettingLinkRow(symbolName: settings.tone.symbolName, title: "صوت التنبيهات", value: settings.tone.title) {
                            isPickingTone = true
                        }
                    }

                    NotificationPlanCard()

                    WaterReminderCard(settingsModel: settingsModel, routine: profileModel.profile?.routine ?? .standard)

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
                        SettingToggle(symbolName: "calendar", title: "ربط تقويم Apple", subtitle: "تُضاف مواعيدك الطبية إلى تقويم «جرعة» في iCloud مع تنبيه قبل الموعد", isOn: $settingsModel.settings.appleCalendarSync)
                        CalendarSyncStatusRow(status: calendarSync?.status(for: .apple) ?? .off, isSyncing: calendarSync?.isSyncing ?? false)
                        FormDivider()
                        SettingToggle(symbolName: "globe", title: "ربط تقويم Google", subtitle: "عبر حساب Google المضاف إلى تقويم iPhone", isOn: $settingsModel.settings.googleCalendarSync)
                        CalendarSyncStatusRow(status: calendarSync?.status(for: .google) ?? .off, isSyncing: calendarSync?.isSyncing ?? false)
                        FormDivider()
                        SettingToggle(symbolName: "arrow.triangle.2.circlepath", title: "المزامنة التلقائية", subtitle: "مع شركاء الرعاية فور أي تغيير", isOn: $settingsModel.settings.autoSync)
                        FormDivider()
                        SettingToggle(symbolName: "airplane", title: "تنبيهات السفر والمنطقة الزمنية", isOn: $settingsModel.settings.travelTimeZoneAlerts)
                        FormDivider()
                        MapsProviderRow()
                    }

                    FormCard(title: "الخصوصية والأمان", symbolName: "lock.shield.fill", tint: JorahColor.success) {
                        SettingToggle(
                            symbolName: appLock?.biometry.symbolName ?? "faceid",
                            title: "قفل التطبيق بـ \(appLock?.biometry.title ?? "Face ID")",
                            subtitle: "يُطلب التحقق عند فتح التطبيق وبعد العودة من الخلفية، مع الرجوع إلى رمز الجهاز",
                            isOn: Binding(
                                get: { settings.appLockWithBiometrics },
                                set: { isOn in toggleAppLock(isOn) }
                            )
                        )
                        FormDivider()
                        SettingToggle(symbolName: "location.fill.viewfinder", title: "مشاركة موقعي مع شركاء الرعاية", subtitle: "يُرسل تلقائياً عبر السحاب لمن ربط حسابه بك، وفوراً عند الخروج من النطاق الآمن", isOn: $settingsModel.settings.shareLocationWithCaregivers)
                        FormDivider()
                        SettingToggle(symbolName: "chart.bar.xaxis", title: "مشاركة إحصائيات مجهولة الهوية", subtitle: "لتحسين التطبيق دون أي بيانات شخصية", isOn: $settingsModel.settings.shareAnonymousAnalytics)
                        FormDivider()
                        SettingToggle(symbolName: "icloud", title: "النسخ الاحتياطي على iCloud", subtitle: "تُحفظ نسخة من بياناتك في iCloud الخاص بك وتُستعاد تلقائياً على أجهزتك الأخرى، دون الحاجة إلى حساب", isOn: $settingsModel.settings.iCloudBackup)
                        if settingsModel.settings.iCloudBackup, let iCloudBackup {
                            ICloudStatusRow(service: iCloudBackup)
                        }
                    }

                    FormCard(title: "الدعم وعن التطبيق", symbolName: "questionmark.circle.fill", tint: JorahColor.tint) {
                        Link(destination: URL(string: "mailto:support@jorah.app")!) {
                            SettingRowLabel(symbolName: "envelope", title: "تواصل معنا", value: nil)
                        }
                        .buttonStyle(.pressable)
                        FormDivider()
                        NavigationLink {
                            FAQView()
                        } label: {
                            SettingRowLabel(symbolName: "questionmark.bubble", title: "الأسئلة الشائعة", value: nil)
                        }
                        .buttonStyle(.pressable)
                        FormDivider()
                        SettingLinkRow(symbolName: LegalPolicy.privacy.symbolName, title: LocalizedStringKey(LegalPolicy.privacy.title), value: nil) { shownPolicy = .privacy }
                        FormDivider()
                        SettingLinkRow(symbolName: LegalPolicy.terms.symbolName, title: LocalizedStringKey(LegalPolicy.terms.title), value: nil) { shownPolicy = .terms }
                        FormDivider()
                        SettingLinkRow(symbolName: "info.circle", title: "حول جرعة", value: nil) { isShowingAbout = true }
                        FormDivider()
                        SettingLinkRow(symbolName: "sparkles", title: "ما الجديد في هذا الإصدار", value: ReleaseNotes.currentBuildKey) { isShowingWhatsNew = true }
                        FormDivider()
                        SettingLinkRow(symbolName: "star", title: "استطلاع الرأي", value: SurveyService.lastRating.map { String(repeating: "★", count: $0) }) {
                            isTakingSurvey = true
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

                    Button {
                        isDeletingAccount = true
                    } label: {
                        Label(auth.account?.provider == .guest ? "حذف بياناتي من الجهاز" : "حذف الحساب", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .frame(maxWidth: .infinity)
                            .frame(height: JorahMetrics.minTouchTarget)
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
        .toolbar((isPickingTone || isShowingAbout || isShowingWhatsNew || isDeletingAccount || isTakingSurvey || shownPolicy != nil) ? .hidden : .visible, for: .navigationBar)
        .centeredModal(isPresented: $isTakingSurvey) {
            SurveyWindow(uid: auth.account?.firebaseUID, onDismiss: { isTakingSurvey = false })
        }
        .centeredModal(isPresented: $isShowingWhatsNew) {
            WhatsNewWindow(note: ReleaseNotes.current, onDismiss: { isShowingWhatsNew = false })
        }
        .centeredModal(isPresented: $isPickingTone) {
            TonePickerWindow(selection: settingsModel.settings.tone, volume: $settingsModel.settings.soundVolume, onSelect: { tone in
                settingsModel.settings.tone = tone
                isPickingTone = false
            }, onDismiss: { isPickingTone = false })
        }
        .centeredModal(item: $shownPolicy) { policy in
            PolicyWindow(policy: policy, onDismiss: { shownPolicy = nil })
        }
        .centeredModal(isPresented: $isDeletingAccount) {
            DeleteAccountWindow(
                auth: auth,
                onConfirm: { password, apple in
                    let patientUIDs = patientLink?.patients.map(\.uid) ?? []
                    let succeeded = await auth.deleteAccount(password: password, apple: apple, followedPatientUIDs: patientUIDs)
                    if succeeded {
                        await iCloudBackup?.deleteBackup()
                        isDeletingAccount = false
                    }
                    return succeeded
                },
                onDismiss: { isDeletingAccount = false }
            )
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
    /// تفعيل القفل يتطلب نجاح تحقق واحد أولاً حتى لا يُقفل المستخدم على نفسه بجهاز بلا Face ID أو رمز.
    private func toggleAppLock(_ isOn: Bool) {
        guard isOn else {
            settingsModel.settings.appLockWithBiometrics = false
            return
        }
        guard let appLock else {
            settingsModel.settings.appLockWithBiometrics = true
            return
        }
        guard appLock.canAuthenticate else {
            infoMessage = "لا يمكن تفعيل القفل: عيّن رمز قفل للجهاز أو سجّل Face ID من إعدادات النظام أولاً."
            return
        }
        Task {
            if await appLock.verifyBeforeEnabling() {
                settingsModel.settings.appLockWithBiometrics = true
                infoMessage = "تم تفعيل قفل التطبيق. سيُطلب \(appLock.biometry.title) عند فتح التطبيق وبعد العودة من الخلفية."
            } else if let message = appLock.errorMessage {
                infoMessage = message
            }
        }
    }
}

// MARK: - البطاقات

/// بطاقة الحساب: الصورة والاسم وطريقة الدخول.
private struct AccountCard: View {
    let account: AuthModel.Account?
    let profile: MedicalProfile?
    var sessionState: AuthModel.SessionState = .signedOut
    var onReauthenticate: () -> Void = {}

    private var sessionLine: (text: String, symbol: String, tint: Color)? {
        switch sessionState {
        case .cloud: ("متصل بالسحاب · المزامنة ومشاركة الرعاية مفعّلة", "checkmark.icloud", JorahColor.success)
        case .expired: ("انتهت جلسة الحساب السحابي؛ أعد تسجيل الدخول لاستعادة المزامنة", "exclamationmark.icloud", JorahColor.alert)
        case .localOnly: ("حساب على هذا الجهاز فقط؛ المزامنة غير مفعّلة", "icloud.slash", JorahColor.warning)
        case .guest, .signedOut: nil
        }
    }


    private var providerText: String {
        switch account?.provider {
        case .apple: "تسجيل الدخول عبر Apple"
        case .google: "تسجيل الدخول عبر Google"
        case .email: account?.email ?? "البريد الإلكتروني"
        case .guest: "ضيف • بيانات تجريبية"
        case nil: "غير مسجّل"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ProfileAvatar(photoData: profile?.photoData, size: 56, photoURL: account?.photoURL)
            VStack(alignment: .leading, spacing: 4) {
                Text(profile?.name.isEmpty == false ? profile!.name : (account?.displayName ?? "مستخدم جرعة"))
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(providerText)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                // البريد يظهر تحت طريقة الدخول لحسابات Google وApple حتى يعرف المستخدم أي حساب مسجّل.
                if let email = account?.email, !email.isEmpty, account?.provider != .email {
                    Text(email)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .lineLimit(1)
                        .environment(\.layoutDirection, .leftToRight)
                }
                if let sessionLine {
                    Label(sessionLine.text, systemImage: sessionLine.symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(sessionLine.tint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
        .overlay(alignment: .bottom) {
            if sessionState == .expired {
                Button(action: onReauthenticate) {
                    Label("إعادة تسجيل الدخول", systemImage: "arrow.clockwise.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(JorahColor.alert, in: Capsule())
                }
                .buttonStyle(.pressable)
                .offset(y: 18)
            }
        }
        .padding(.bottom, sessionState == .expired ? 18 : 0)


    }
}

/// سطر حالة تحت مفتاح iCloud: آخر نسخة، أو سبب التعذر مع رابط إعدادات النظام.
private struct ICloudStatusRow: View {
    let service: ICloudBackupService

    private var tint: Color {
        switch service.status {
        case .backedUp, .idle: JorahColor.success
        case .syncing, .unknown: JorahColor.textSecondary
        case .noAccount, .failed: JorahColor.warning
        }
    }

    private var symbolName: String {
        switch service.status {
        case .backedUp: "checkmark.icloud"
        case .idle: "icloud"
        case .syncing, .unknown: "arrow.triangle.2.circlepath.icloud"
        case .noAccount: "icloud.slash"
        case .failed: "exclamationmark.icloud"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbolName)
                .font(.footnote)
                .foregroundStyle(tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(service.statusText)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if case .noAccount = service.status, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("فتح الإعدادات", destination: url)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                }
            }
            Spacer(minLength: 0)
            if case .syncing = service.status { ProgressView().controlSize(.small) }
        }
        .padding(.top, 2)
        .animation(.spring(duration: 0.3), value: service.statusText)
    }
}

/// سطر حالة تحت مفتاح ربط التقويم: متصل وعدد المواعيد، أو سبب التعذر مع رابط إعدادات النظام.
private struct CalendarSyncStatusRow: View {
    let status: CalendarSyncService.TargetStatus
    let isSyncing: Bool

    var body: some View {
        if let text = status.text {
            HStack(alignment: .top, spacing: 8) {
                if isSyncing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: status.isProblem ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(status.isProblem ? JorahColor.warning : JorahColor.success)
                }
                Text(text)
                    .font(.caption)
                    .foregroundStyle(status.isProblem ? JorahColor.warning : JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if status == .accessDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("الإعدادات", destination: url)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                }
            }
            .padding(.leading, 34)
            .padding(.bottom, 6)
            .transition(.opacity)
        }
    }
}

/// تذكيرات شرب الماء: تفعيل، الفاصل بالساعات، معاينة الأوقات وفق روتين المريض، ونصيحة اليوم.
private struct WaterReminderCard: View {
    let settingsModel: SettingsModel
    let routine: DailyRoutine

    private let arabic = Locale(identifier: "ar")

    private var plan: HydrationPlan {
        HydrationPlan(
            isEnabled: settingsModel.settings.waterReminders,
            intervalHours: settingsModel.settings.waterIntervalHours,
            routine: routine,
            tone: settingsModel.settings.tone
        )
    }

    private var timesText: String {
        HydrationReminderScheduler.reminderMinutes(for: plan)
            .map { routine.time($0).formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)) }
            .joined(separator: "، ")
    }

    var body: some View {
        @Bindable var settings = settingsModel
        FormCard(title: "تذكير شرب الماء", symbolName: "drop.fill", tint: JorahColor.appointment) {
            SettingToggle(symbolName: "drop", title: "تذكيرات شرب الماء", subtitle: "مع رسائل توعية صحية في كل تذكير", isOn: $settings.settings.waterReminders)

            if settings.settings.waterReminders {
                FormDivider()
                FormRow(symbolName: "clock.arrow.2.circlepath", title: "كل") {
                    Picker("الفاصل", selection: $settings.settings.waterIntervalHours) {
                        ForEach(HydrationReminderScheduler.intervalOptions, id: \.self) { hours in
                            Text(hours == 2 ? "ساعتين" : "\(hours) ساعات").tag(hours)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 220)
                }
                Text(timesText.isEmpty ? "عدّل أوقات الاستيقاظ والنوم في الملف الطبي لتوزيع التذكيرات." : "الأوقات: \(timesText)")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }

            FormDivider()
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.appointment)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("نصيحة اليوم")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text(HydrationReminderScheduler.tipOfTheDay())
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
        }
        .animation(.spring(duration: 0.3), value: settings.settings.waterReminders)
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
                        Text("الوضع المبسّط")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("واجهة فاتحة بعناصر كبيرة وربط بمقدم الرعاية، للزهايمر وكبار السن وأصحاب الأمراض المزمنة")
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
                    .adaptiveTextDirection(for: homeAddress)
                Text("احتياطي فقط: إن حُدد موقع المنزل في النطاق الآمن فهو وجهة العودة الدقيقة. وإن تُرك هذا فارغاً أيضاً تُستخدم بطاقة «المنزل» في الخرائط.")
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

/// تفضيل تطبيق الخرائط: السؤال عند كل مرة، أو خرائط Apple أو Google دائماً.
private struct MapsProviderRow: View {
    @AppStorage(MapsPreference.storageKey) private var preferenceRaw = MapsPreference.askEveryTime.rawValue

    private var preference: MapsPreference { MapsPreference(rawValue: preferenceRaw) ?? .askEveryTime }

    private var hintText: String {
        switch preference {
        case .askEveryTime:
            "عند الضغط على أي زر خريطة تظهر نافذة لاختيار خرائط Apple أو Google."
        case .appleMaps:
            "تُفتح مواقع العيادات والتوجيه إلى المنزل في خرائط Apple مباشرة."
        case .googleMaps:
            MapsLauncher.isGoogleMapsInstalled
                ? "تطبيق خرائط Google مثبت وسيُستخدم مباشرة للتوجيه وروابط الموقع."
                : "تطبيق خرائط Google غير مثبت؛ ستُفتح الروابط في نسخة الويب من خرائط Google حتى تثبته."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "map")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text("تطبيق الخرائط")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
            }

            HStack(spacing: 8) {
                ForEach(MapsPreference.allCases) { option in
                    let isSelected = option == preference
                    Button {
                        withAnimation(.spring(duration: 0.25)) { preferenceRaw = option.rawValue }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: option.symbolName)
                                .font(.title3)
                            Text(option.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 64)
                            .background(
                                isSelected ? AnyShapeStyle(JorahColor.appointment) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            Text(hintText)
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }
}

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
    @Binding var volume: Double
    let onSelect: (NotificationTone) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "صوت التنبيهات", onCancel: onDismiss)
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "speaker.fill")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Slider(value: $volume, in: 0.1...1) { isEditing in
                        // عند ترك المنزلق تُسمع العيّنة بالدرجة الجديدة.
                        if !isEditing { TonePreviewPlayer.shared.preview(selection, volume: Float(volume)) }
                    }
                    .tint(JorahColor.success)
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                .accessibilityLabel("درجة الصوت")
                ForEach(NotificationTone.allCases) { tone in
                    let isSelected = tone == selection
                    Button {
                        // تُسمع عيّنة النغمة فور الاختيار ليتأكد المستخدم أنها مسموعة على جهازه.
                        TonePreviewPlayer.shared.preview(tone, volume: Float(volume))
                        onSelect(tone)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
                            Label(tone.title, systemImage: tone.symbolName)
                                .font(.body.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(JorahColor.textPrimary)
                            Spacer()
                            Image(systemName: "speaker.wave.2")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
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
                Text("تُسمع عيّنة عند اختيار أي نغمة. خيار «تنبيه منطوق» يرنّ بنغمة النظام في شاشة القفل، ويقرأ نص التذكير بصوت عربي عندما يصل والتطبيق مفتوح. إن كان الهاتف على الصامت فلن يُسمع إلا التنبيه المنطوق. درجة الصوت أعلاه تخص العيّنة والقراءة المنطوقة داخل التطبيق، أما صوت الإشعار نفسه عند إغلاق التطبيق فيتحكم به صوت الهاتف.")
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
                Text("جرعة منظّم للأدوية والمواعيد الطبية، مع رعاية مشتركة للعائلة ووضع مبسّط لكبار السن ومرضى الزهايمر وأصحاب الأمراض المزمنة. نواكب رؤية المملكة العربية السعودية في تطوير الصحة وجودة الحياة، ونبتكر تجربة صحية رقمية تخدم صحة المريض والقائمين على رعاية مرضاهم. بياناتك الصحية تُحفظ مشفّرة ولا تُشارك مع أي طرف إعلاني.")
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
