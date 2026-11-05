import SwiftUI
import Playgrounds
import UserNotifications

struct ContentView: View {
    /// تُعرض شاشة الترحيب مرة واحدة فقط عند أول تشغيل.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var auth = AuthModel()
    @State private var profileModel = ProfileModel()
    @State private var settingsModel = SettingsModel()
    /// التذكيرات محفوظة محلياً حتى تبقى معرّفات الجرعات ثابتة لإشعاراتها بين التشغيلات.
    @State private var homeModel = HomeModel.restored()
    @State private var caregiverModel = CaregiverModel()
    /// يجدول إشعارات الجرعات والمواعيد من بيانات `homeModel`.
    @State private var reminderScheduler = ReminderScheduler()
    @State private var notificationAgent = NotificationAgent.shared
    @State private var safeZoneMonitor = SafeZoneMonitor()
    /// صورة المنزل ورسالة العودة الصوتية لشاشة الطوارئ؛ مملوكة للجذر لتبقى متزامنة بين الإعدادات ووضع الزهايمر.
    @State private var returnHomeMedia = ReturnHomeMediaStore()
    /// كشف الوصول التلقائي إلى موقع الموعد (المواعيد ٣.٢).
    @State private var arrivalMonitor = AppointmentArrivalMonitor()

    @State private var insightsAgent = InsightsAgent()
    @State private var cloudSync = CloudSyncService()
    /// مشاركة موقع المريض تلقائياً مع شركاء الرعاية عبر السحاب.
    @State private var locationShare = LocationShareService()
    /// ارتباط هذا الجهاز بمريض عندما يكون المستخدم شريك رعاية.
    @State private var patientLink = PatientLinkModel()
    /// ينشر موقع هذا الجهاز (بموافقته) للمريض الذي فعّل مشاركة المرافقة معه، ليتحقق نطاقه الآمن من مرافقته عند خروجه.
    @State private var companionBeacon = CompanionBeacon()
    /// جهة الشريك: مهمة مراقبة تنبيهات كل مريض متابَع، مستمرة على مستوى التطبيق لا شاشة موقعه فقط.
    @State private var alertWatchTasks: [String: Task<Void, Never>] = [:]
    /// جهة الشريك: مهمة مراقبة تنبيهات الألم الشديد لكل مريض متابَع.
    @State private var symptomAlertWatchTasks: [String: Task<Void, Never>] = [:]
    /// جهة الشريك: مراقبة سجل العائلة لكل مريض متابَع.
    @State private var careFeedWatchTasks: [String: Task<Void, Never>] = [:]
    /// جهة الشريك: النشرة المسائية لكل مريض متابَع.
    @State private var digestWatchTasks: [String: Task<Void, Never>] = [:]
    /// جهة الشريك: مراقبة بطارية هاتف كل مريض متابَع.
    @State private var batteryWatchTasks: [String: Task<Void, Never>] = [:]


    /// سجل العائلة (حلقة الرعاية) وخدمته السحابية والمنبه العاطفي.
    @State private var careFeedStore = CareFeedStore()
    @State private var careFeedService = CareFeedService()
    @State private var sfdaAlerts = SFDAAlertService()
    @State private var familiarVoice = FamiliarVoiceStore()

    /// ينشر تنبيه الألم الشديد من بطاقة المزاج والأعراض اليومية إلى شريك الرعاية.
    @State private var symptomShare = SymptomShareService()
    /// متابعة ما بعد الجرعة (سؤال الساعتين) وبطاقة المزاج والأعراض اليومية.
    @State private var doseCheckInStore = DoseCheckInStore()
    @State private var symptomLogStore = SymptomLogStore()
    @State private var dailyCheckInStore = DailyCheckInStore()
    @State private var isShowingDailyCheckIn = false
    /// تاريخ آخر عرض لبطاقة اليوم (ثوانٍ منذ 1970)، فلا تُعرض أكثر من مرة في اليوم.
    @AppStorage("jorah.dailyCheckIn.lastShownAt") private var lastDailyCheckInShownAt: Double = 0
    /// مشاركة جدول الجرعات والمواعيد مع شركاء الرعاية المرتبطين (ما يحق لهم رؤيته فقط).
    @State private var careShare = CareShareService()
    /// النسخ الاحتياطي والمزامنة عبر iCloud (CloudKit) بلا حساب جرعة، حسب مفتاح الإعدادات.
    @State private var iCloudBackup = ICloudBackupService()
    /// يقرأ الإشعار بصوت عربي مسموع عند وصوله والتطبيق مفتوح (وضع الزهايمر أو نغمة «تنبيه منطوق»).
    @State private var announcer = VoiceGuide()
    /// سجل شرب الماء اليومي (عدد الأكواب مقابل الهدف)، لبطاقة الشاشة الرئيسية.
    @State private var hydrationLog = HydrationLogModel()
    /// مؤشرات Apple Watch من صحتي؛ مملوكة للجذر لتُزامَن تلقائياً عند كل عودة وتُحفظ محلياً.
    @State private var health = HealthKitService()
    /// مشاركة ملخص المؤشرات مع شركاء الرعاية عبر السحاب (بإذن من الإعدادات).
    @State private var healthShare = HealthShareService()
    /// القياسات اليدوية (ضغط الدم، سكر الدم، الوزن) لمن لا يملك ساعة.
    @State private var vitalsStore = VitalsStore()

    /// قفل التطبيق بـ Face ID أو رمز الجهاز عند تفعيله من الإعدادات.
    @State private var appLock = AppLockService()
    /// مزامنة المواعيد الطبية مع تقويم iPhone (Apple أو Google) عند تفعيلها من الإعدادات.
    @State private var calendarSync = CalendarSyncService()

    /// مفتاح مزامنة التقويم: أي تغيير في الخيارين أو في المواعيد يعيد المزامنة.
    private var calendarSyncKey: CalendarSyncKey {
        CalendarSyncKey(
            apple: settingsModel.settings.appleCalendarSync,
            google: settingsModel.settings.googleCalendarSync,
            appointments: homeModel.items.filter { $0.type == .appointment }
        )
    }
    /// وقت آخر تعديل محلي على البيانات (ثوانٍ منذ 1970)، لحسم أيهما أحدث عند الاستعادة من السحاب.
    @AppStorage("jorah.cloud.lastLocalChangeAt") private var lastLocalChangeAt: Double = 0
    /// معرّف الحساب السحابي الذي تخصه البيانات المحلية الحالية.
    @AppStorage("jorah.cloud.lastLocalOwnerUID") private var lastLocalOwnerUID = ""
    /// آخر إصدار رأى المستخدم ملاحظاته، لعرض «ما الجديد» مرة واحدة بعد كل تحديث.
    @AppStorage("jorah.lastSeenBuild") private var lastSeenBuild = ""
    /// وقت آخر شريك عُرف انضمامه، حتى يُعلَم المريض بالجدد فقط.
    @AppStorage("jorah.followers.lastSeenAt") private var lastFollowerSeenAt: Double = 0
    @State private var isShowingWhatsNew = false
    /// استطلاع الرأي التلقائي بعد مدة استخدام محددة (SurveyPrompt).
    @State private var isShowingSurveyPrompt = false
    /// الموعد الذي أكّد المريض وصوله للتو (تظهر له بطاقة الوصول بعد سؤال «هل وصلت؟»).
    @State private var confirmedArrivalID: ReminderItem.ID?
    /// الموعد الذي حان وقته وتُعرض له نافذة «حان وقت موعدك»، والمواعيد التي عُرضت نافذتها سابقاً.
    @State private var dueAppointmentID: ReminderItem.ID?
    @State private var dueShownIDs: Set<ReminderItem.ID> = []
    /// شريك قبل الدعوة للتو، لعرض نافذة الإعلام.
    @State private var joinedFollower: FollowerRecord?
    /// دعوة واردة ببريد المستخدم من مريض يريد مشاركة رعايته.
    @State private var incomingInvite: PartnerInvite?
    /// الدعوة الموجّهة التي يراجعها المستخدم قبل الموافقة على ربط الحساب.
    @State private var incomingInviteForReview: PartnerInvite?
    @State private var incomingResolvedInvite: ResolvedInvite?
    /// مفتاح آخر دعوة أجّلها المستخدم (البريد|الرمز) حتى لا تُعرض مجدداً في كل تشغيل.
    @AppStorage("jorah.partnerInvite.dismissed") private var dismissedPartnerInvite = ""
    /// روابط الدعوة التي تفتح التطبيق (مسح QR بكاميرا iPhone).
    @State private var inviteRouter = InviteLinkRouter.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    /// معرّف Firebase للحساب الحالي؛ وجوده يفعّل الرفع والاستعادة من السحاب.
    private var cloudUID: String? { auth.account?.firebaseUID }

    /// لقطة البيانات الحالية التي تُرفع إلى السحاب.
    private var currentSnapshot: CloudSnapshot {
        CloudSnapshot(
            updatedAt: .now,
            profile: profileModel.profile,
            medications: homeModel.medications,
            items: homeModel.items,
            caregivers: caregiverModel.caregivers,
            safeZone: safeZoneMonitor.zone,
            settings: settingsModel.settings
        )
    }

    /// لقطة النسخ الاحتياطي على iCloud: البيانات الحقيقية فقط دون أي بيانات تجريبية لوضع الضيف.
    private var iCloudSnapshot: CloudSnapshot {
        var snapshot = currentSnapshot
        snapshot.items.removeAll(where: \.isSampleData)
        snapshot.caregivers.removeAll(where: \.isSampleData)
        if snapshot.profile?.isDemoData == true { snapshot.profile = nil }
        let remainingMeds = Set(snapshot.items.filter { $0.type == .medication }.map(\.title))
        snapshot.medications.removeAll { MedicationInfo.sampleNames.contains($0.name) && !remainingMeds.contains($0.name) }
        return snapshot
    }

    /// خطة تذكيرات الماء الحالية؛ أي تغيير فيها يعيد جدولة الإشعارات.
    private var hydrationPlan: HydrationPlan {
        HydrationPlan(
            isEnabled: settingsModel.settings.waterReminders && auth.isSignedIn,
            intervalHours: settingsModel.settings.waterIntervalHours,
            routine: profileModel.profile?.routine ?? .standard,
            tone: settingsModel.settings.tone
        )
    }
    /// في وضع الزهايمر: هل فتح مقدم الرعاية التطبيق الكامل مؤقتاً؟
    @State private var isCaregiverViewActive = false
    /// المناسبة التوعوية القائمة اليوم (إن كانت الميزة مفعّلة)، تُحدَّث مع كل عودة للتطبيق.
    @State private var activeCampaign: AwarenessCampaign?

    /// مشاركة الموقع تعمل عندما تكون مفعّلة في الإعدادات والمستخدم مسجّل بحساب سحابي.
    private var isLocationSharingActive: Bool {
        settingsModel.settings.shareLocationWithCaregivers && cloudUID != nil
    }

    /// اسم المريض كما يظهر لشركاء الرعاية.
    private var patientDisplayName: String {
        if let name = profileModel.profile?.name, !name.isEmpty { return name }
        return auth.account?.displayName ?? "المريض"
    }

    /// رقم المراقب الصحي الذي تُرسل إليه تنبيهات الخروج من النطاق.
    private var caregiverPhone: String {
        if let phone = profileModel.profile?.caregiverPhone, !phone.isEmpty { return phone }
        return caregiverModel.caregivers.first(where: { !$0.phone.isEmpty })?.phone ?? ""
    }

    /// اسم مقدم الرعاية الأول كما يُذكر في إشعارات المريض.
    private var caregiverDisplayName: String {
        caregiverModel.caregivers.first(where: { $0.status == .active })?.name
            ?? caregiverModel.caregivers.first?.name
            ?? "مقدم الرعاية"
    }

    /// خطة الإشعارات الحالية: العناصر والإعدادات ووضع الزهايمر.
    private var reminderPlan: ReminderScheduler.Plan {
        ReminderScheduler.Plan(
            items: homeModel.items,
            medications: homeModel.medications,
            medicationsEnabled: settingsModel.settings.medicationNotifications,
            appointmentsEnabled: settingsModel.settings.appointmentNotifications,
            timeSensitive: settingsModel.settings.timeSensitiveAlerts,
            isAlzheimerMode: profileModel.profile?.isAlzheimerModeEnabled ?? false,
            caregiverName: caregiverDisplayName,
            tone: settingsModel.settings.tone,
            streakDays: homeModel.currentStreakDays(),
            familiarAssets: profileModel.profile?.isAlzheimerModeEnabled == true
                ? familiarVoice.assets(for: homeModel.medications.map(\.name))
                : [:],
            agentPlan: notificationAgent.plan
        )
    }

    /// مدخلات منسق الإشعارات: الجرعات والملف الطبي والمتابعات بعد الجرعة.
    /// يتغيّر عند فتح التطبيق أو تغيّر الجرعات المعلّقة أو توفّر الموقع، فيُعاد حساب تنبيهات الحر.
    private var heatAlertKey: [String] {
        let pending = homeModel.items.filter { $0.type == .medication && $0.status == .pending }
        return [
            "\(scenePhase)",
            "\(settingsModel.settings.heatAlerts)",
            "\(pending.count)",
            "\(pending.map(\.time.timeIntervalSince1970).reduce(0, +))",
            "\((safeZoneMonitor.currentLocation ?? safeZoneMonitor.homeLocation) != nil)"
        ]
    }

    private var notificationAgentInput: NotificationAgent.Input {
        NotificationAgent.Input(items: homeModel.items, profile: profileModel.profile, doseCheckIns: doseCheckInStore.entries)
    }


    /// المظهر المطبّق: تفضيل الإعدادات، وإلا الواجهة الفاتحة إن اختيرت في الملف الطبي، وإلا نمط النظام.
    private var colorScheme: ColorScheme? {
        switch settingsModel.settings.appearance {
        case .dark: return .dark
        case .light: return .light
        case .system: return profileModel.profile?.prefersLightInterface == true ? .light : nil
        }
    }

    // السلسلة مقسّمة إلى دوال لأن المترجم يعجز عن التحقق من أنواع سلسلة واحدة بهذا الطول.
    var body: some View {
        watchWiring(arrivalWiring(appointmentWiring(engagementWiring(lifecycleWiring(safeZoneWiring(rootScreen))))))
            .environment(health)
            .environment(dailyCheckInStore)
            .environment(doseCheckInStore)
            .environment(symptomLogStore)

            .environment(healthShare)
            .environment(vitalsStore)
            .environment(careFeedStore)
            .environment(careFeedService)
            .environment(sfdaAlerts)
            .environment(familiarVoice)


            .environment(hydrationLog)
            .environment(appLock)
            .environment(calendarSync)
            // نغمة الإشعارات المختارة تُطبَّق على كل الإشعارات المحلية.
            .onChange(of: settingsModel.settings.tone, initial: true) { _, tone in
                NotificationService.shared.preferredTone = tone
            }
            .onChange(of: settingsModel.settings.soundVolume, initial: true) { _, volume in
                announcer.volume = Float(volume)
            }
            .onChange(of: settingsModel.settings.awarenessCampaigns) { refreshCampaign() }
            .environment(\.activeCampaign, activeCampaign)
            // نافذة اختيار تطبيق الخرائط (Apple أو Google) تُعرض من هنا فوق كل الشاشات.
            .mapsChooserHost()
            .environment(cloudSync)
            .environment(locationShare)
            .environment(patientLink)
            .environment(careShare)
            .environment(iCloudBackup)
            // الملف الطبي متاح لشاشات التفاصيل (مثل ربط الموعد برقم الملف في المستشفى).
            .environment(profileModel)
            .preferredColorScheme(colorScheme)
            // الواجهة عربية أولاً: اتجاه من اليمين لليسار وتنسيق التواريخ بالعربية.
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
    }

    /// الشاشة الجذر بحسب حالة الدخول والملف الطبي ووضع الزهايمر.
    private var rootScreen: some View {
        Group {
            if !hasCompletedOnboarding {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        hasCompletedOnboarding = true
                    }
                }
                .transition(.opacity)
            } else if let account = auth.account {
                if let profile = profileModel.profile {
                    if profile.isAlzheimerModeEnabled && !isCaregiverViewActive {
                        AlzheimerHomeView(
                            home: homeModel,
                            caregivers: caregiverModel,
                            profile: profile,
                            homeAddress: settingsModel.settings.homeAddress,
                            monitor: safeZoneMonitor,
                            returnHomeMedia: returnHomeMedia,
                            onOpenFullApp: { withAnimation(.easeInOut(duration: 0.35)) { isCaregiverViewActive = true } },
                            onDisableMode: {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    profileModel.update { $0.isAlzheimerModeEnabled = false }
                                    isCaregiverViewActive = false
                                }
                            },
                            cloudUID: cloudUID
                        )

                        .transition(.opacity)
                    } else {
                        fullApp(displayName: profile.name.isEmpty ? account.displayName : profile.name, showsReturnBanner: profile.isAlzheimerModeEnabled)
                            .transition(.opacity)
                    }
                } else {
                    ProfileSetupView(model: profileModel, initialName: account.displayName)
                        .transition(.opacity)
                }
            } else {
                LoginView(model: auth)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: auth.isSignedIn)
        .animation(.easeInOut(duration: 0.35), value: profileModel.isComplete)
        .animation(.easeInOut(duration: 0.35), value: isCaregiverViewActive)
    }

    /// ربط النطاق الآمن ومشاركة الموقع بحالة الملف والإعدادات.
    private func safeZoneWiring(_ view: some View) -> some View {
        view
        // مراقبة النطاق الآمن تعمل ما دام وضع الزهايمر مفعّلاً والنطاق محدداً.
        .onChange(of: profileModel.profile?.isAlzheimerModeEnabled ?? false, initial: true) { _, isEnabled in
            safeZoneMonitor.caregiverPhone = caregiverPhone
            if isEnabled { safeZoneMonitor.startMonitoring() } else { safeZoneMonitor.stopMonitoring() }
        }
        .onChange(of: caregiverPhone) { _, phone in
            safeZoneMonitor.caregiverPhone = phone
        }
        // مشاركة الموقع: ربط تحديثات الموقع وأحداث النطاق بالنشر السحابي، وتشغيلها أو إيقافها حسب الإعداد.
        .onAppear(perform: configureLocationSharing)
        .onChange(of: isLocationSharingActive, initial: true) { _, isActive in
            safeZoneMonitor.setLocationSharing(isActive)
            guard let uid = cloudUID else { return }
            let name = patientDisplayName
            if isActive {
                // يُعلَن التشغيل حتى تختفي رسالة «أوقف المشاركة» عند الشريك فوراً.
                Task { await locationShare.setSharingStatus(true, uid: uid, patientName: name) }
            } else {
                // الحساب موجود، فالإيقاف من الإعداد: يُحذف آخر موقع ويُعلَم الشريك أن المشاركة متوقفة.
                Task {
                    await locationShare.clearPublishedLocation(uid: uid)
                    await locationShare.setSharingStatus(false, uid: uid, patientName: name)
                }
            }
        }
        // جهة المريض: مواقع شركاء الرعاية الذين فعّلوا مشاركة المرافقة تغذّي فلتر «المرافق».
        .task(id: cloudUID) { await watchCompanions() }
        // جهة المريض: ينشر الأطواق كلما تغيّرت ليرسمها شريك الرعاية على خريطته.
        .onChange(of: safeZoneMonitor.zone, initial: true) { _, zone in
            guard let zone, let uid = cloudUID else { return }
            Task { await locationShare.publishZone(zone, uid: uid) }
        }
        // جهة الشريك: ينشر موقعه الخاص فقط للمريض الذي وافق على مشاركته معه (قد يتابع أكثر من مريض).
        .onChange(of: patientLink.patients, initial: true) { _, _ in syncCompanionBeacon() }
        .onChange(of: cloudUID) { _, _ in syncCompanionBeacon() }
        // جهة الشريك: إشعار محلي بأي تنبيه جديد لأي مريض متابَع، حتى لو لم تكن شاشة موقعه مفتوحة.
        .onChange(of: patientLink.patients.map(\.uid), initial: true) { _, uids in
            syncAlertWatchers(for: Set(uids))
            syncSymptomAlertWatchers(for: Set(uids))
            syncCareFeedWatchers(for: Set(uids))
            syncDigestWatchers(for: Set(uids))
            syncBatteryWatchers(for: Set(uids))
        }
    }

    // MARK: - بطارية المريض

    /// جهة الشريك: تنبيه تنبؤي عندما تنخفض بطارية هاتف المريض عن ٢٠٪ حتى لا ينقطع التتبع، مرة كل ست ساعات.
    private func syncBatteryWatchers(for uids: Set<String>) {
        for uid in batteryWatchTasks.keys where !uids.contains(uid) {
            batteryWatchTasks[uid]?.cancel()
            batteryWatchTasks[uid] = nil
        }
        for uid in uids where batteryWatchTasks[uid] == nil {
            batteryWatchTasks[uid] = Task { await watchPatientBattery(uid: uid) }
        }
    }

    private func watchPatientBattery(uid: String) async {
        guard locationShare.isAvailable else { return }
        var lastAlertAt: Date?
        for await location in locationShare.locationUpdates(patientUID: uid) {
            if Task.isCancelled { return }
            guard let location, let battery = location.batteryLevel else { continue }
            if battery > 0.2 { continue }
            if let lastAlertAt, Date.now.timeIntervalSince(lastAlertAt) < 6 * 3600 { continue }
            lastAlertAt = .now
            let name = patientLink.patient(uid: uid)?.name ?? location.patientName
            let content = UNMutableNotificationContent()
            content.title = "🔋 بطارية هاتف \(name) منخفضة (\(Int(battery * 100))٪)"
            content.body = "قد ينقطع تتبع موقعه وتنبيهاته. ذكّره بشحن الهاتف أو اطلب من مرافقه ذلك."
            content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
            content.threadIdentifier = "patientBattery"
            content.attachAppLogo()
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientBattery.\(uid)", content: content, trigger: nil))

        }
    }



    // MARK: - سجل العائلة

    /// جهة المريض: يستقبل أحداث شركائه ويطبّقها محلياً: رسالة طمأنة (إشعار)، تذكير بصوت القريب (يُحفظ للمنبه
    /// العاطفي)، وتوثيق بالصورة أو تأكيد عن بُعد (تُسجَّل الجرعة مأخوذة باسم من أكّدها).
    private func watchOwnCareFeed(uid: String) async {
        guard careFeedService.isAvailable else { return }
        var knownIDs: Set<String>?
        for await events in careFeedService.updates(patientUID: uid) {
            if Task.isCancelled { return }
            careFeedStore.merge(events, for: uid)
            let ids = Set(events.map(\.id))
            defer { knownIDs = ids }
            let fresh: [CareFeedEvent]
            if let known = knownIDs {
                fresh = events.filter { !known.contains($0.id) && $0.authorUID != uid }
            } else {
                // أول تحميل: تُطبَّق فقط الأحداث التي لم تُطبَّق بعد (تأكيدات لجرعات ما زالت معلّقة) دون إشعارات.
                fresh = events.filter { $0.authorUID != uid && Date.now.timeIntervalSince($0.date) < 12 * 3600 }
                for event in fresh { applyIncomingCareEvent(event, notify: false) }
                continue
            }
            for event in fresh.reversed() { applyIncomingCareEvent(event, notify: true) }
        }
    }

    private func applyIncomingCareEvent(_ event: CareFeedEvent, notify: Bool) {
        switch event.kind {
        case .photoProof, .doseTaken:
            if let itemID = event.itemID, let item = homeModel.item(withID: itemID), item.status == .pending {
                homeModel.confirmRemotely(itemID, by: event.authorName, at: event.date)
            }
        case .voiceReminder:
            guard let data = event.mediaData else { return }
            familiarVoice.saveVoice(data, for: event.medicationName, caregiverName: event.authorName)
            if let photo = event.authorPhotoData { familiarVoice.saveFacePhoto(photo, for: event.medicationName) }
            if notify {
                NotificationService.shared.post(
                    id: "voiceReminder.\(event.id)",
                    title: "\(event.authorName) سجّل تذكيراً بصوته",
                    body: "سيُشغَّل صوته عند وقت \(event.medicationName ?? "الدواء").",
                    thread: "family"
                )
            }
        case .voiceDrop:
            guard notify else { return }
            NotificationService.shared.post(
                id: "voiceDrop.\(event.id)",
                title: "رسالة طمأنة من \(event.authorName) 🎙️",
                body: "افتح جرعة والمس البطاقة لتسمعه.",
                level: .timeSensitive,
                thread: "family"
            )
        case .appointmentClaim:
            guard notify else { return }
            NotificationService.shared.post(
                id: "claim.\(event.id)",
                title: "\(event.authorName) سيرافقك",
                body: "في موعد \(event.itemTitle ?? "").",
                thread: "family"
            )
        case .familyPlan:
            // خطة القريب تُقرأ للمريض بصوت مسموع إن كان التطبيق مفتوحاً في الوضع المبسّط.
            guard notify, profileModel.profile?.isAlzheimerModeEnabled == true, let text = event.text else { return }
            announcer.stop()
            announcer.speak("\(event.authorName) يقول: \(text)")
        case .textCard:
            guard notify, let text = event.text else { return }
            NotificationService.shared.post(id: "textCard.\(event.id)", title: "رسالة من \(event.authorName) 💬", body: text, level: .timeSensitive, thread: "family")
            announcer.stop()
            announcer.speak("رسالة من \(event.authorName): \(text)")

        case .note, .helpRequest, .voiceMessage, .agentAlert:
            break
        }
    }


    // MARK: - النشرة المسائية

    /// جهة الشريك: يجدول في التاسعة مساءً ملخصاً قصيراً ليوم كل مريض متابَع، ويحدّث نصه مع كل تغيير في جدوله.
    private func syncDigestWatchers(for uids: Set<String>) {
        for uid in digestWatchTasks.keys where !uids.contains(uid) {
            digestWatchTasks[uid]?.cancel()
            digestWatchTasks[uid] = nil
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["eveningDigest.\(uid)"])
        }
        for uid in uids where digestWatchTasks[uid] == nil {
            digestWatchTasks[uid] = Task { await watchPatientDigest(uid: uid) }
        }
    }

    private func watchPatientDigest(uid: String) async {
        guard careShare.isAvailable else { return }
        for await summary in careShare.summaryUpdates(patientUID: uid) {
            if Task.isCancelled { return }
            guard let summary else { continue }
            let status = PatientDailyStatus(summary: summary)
            let name = patientLink.patient(uid: uid)?.name ?? summary.patientName
            let health = await firstValue(of: healthShare.summaryUpdates(patientUID: uid))
            let alerts = await firstValue(of: locationShare.alertUpdates(patientUID: uid)) ?? []
            let calendar = Calendar.current
            let wasOutside = alerts.contains { $0.kind.isOutside && calendar.isDateInToday($0.date) }
            let events = careFeedStore.events(for: uid).filter { calendar.isDateInToday($0.date) }
            let text = CareAgent.eveningDigest(
                patientName: name,
                status: status,
                wasOutsideToday: wasOutside,
                helpRequestsToday: events.filter { $0.kind == .helpRequest }.count,
                sleepHours: health??.sleepHours,
                notesToday: events.filter { $0.kind == .note }.count
            )
            scheduleEveningDigest(uid: uid, patientName: name, text: text)
        }
    }

    private func scheduleEveningDigest(uid: String, patientName: String, text: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["eveningDigest.\(uid)"])
        let calendar = Calendar.current
        guard var fireDate = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: .now) else { return }
        // بعد التاسعة تُؤجَّل النشرة إلى مساء الغد بنصها الحالي؛ ستُحدَّث مع أول تغيير في الجدول.
        if fireDate <= .now { fireDate = calendar.date(byAdding: .day, value: 1, to: fireDate) ?? fireDate }
        let content = UNMutableNotificationContent()
        content.title = "ملخص يوم \(patientName) 🌿"
        content.body = text
        content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
        content.threadIdentifier = "family"
        content.attachAppLogo()
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        center.add(UNNotificationRequest(identifier: "eveningDigest.\(uid)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))
    }

    /// أول قيمة من تدفق لحظي ثم إنهاء الاشتراك.
    private func firstValue<T>(of stream: AsyncStream<T>) async -> T? {
        for await value in stream { return value }
        return nil
    }


    /// جهة الشريك: يراقب سجل عائلة كل مريض متابَع ويُشعر محلياً بالأحداث المهمة.
    private func syncCareFeedWatchers(for uids: Set<String>) {
        for uid in careFeedWatchTasks.keys where !uids.contains(uid) {
            careFeedWatchTasks[uid]?.cancel()
            careFeedWatchTasks[uid] = nil
        }
        for uid in uids where careFeedWatchTasks[uid] == nil {
            careFeedWatchTasks[uid] = Task { await watchPatientCareFeed(uid: uid) }
        }
    }

    private func watchPatientCareFeed(uid: String) async {
        guard careFeedService.isAvailable else { return }
        let prefs = await locationShare.followerNotifications(patientUID: uid, followerUID: cloudUID ?? "")
        var knownIDs: Set<String>?
        for await events in careFeedService.updates(patientUID: uid) {
            if Task.isCancelled { return }
            careFeedStore.merge(events, for: uid)
            let ids = Set(events.map(\.id))
            defer { knownIDs = ids }
            guard let known = knownIDs else { continue }
            let patientName = patientLink.patient(uid: uid)?.name ?? "المريض"
            for event in events.filter({ !known.contains($0.id) && $0.authorUID != cloudUID }).reversed() {
                postCareFeedNotification(event, patientName: patientName, prefs: prefs)
            }
        }
    }

    private func postCareFeedNotification(_ event: CareFeedEvent, patientName: String, prefs: CaregiverNotifications) {
        let content = UNMutableNotificationContent()
        switch event.kind {
        case .helpRequest:
            let isLocationShare = (event.text ?? "").contains("موقع")
            content.title = isLocationShare ? "📍 أرسل \(patientName) موقعه لعائلته" : "🤝 \(patientName) يحتاج للتحدث مع العائلة الآن"
            var parts = [isLocationShare ? "افتح جرعة لرؤية موقعه بدقة على الخريطة." : "افتح جرعة لرؤية موقعه واتصل به."]

            if let battery = event.batteryLevel { parts.append("بطارية هاتفه \(Int(battery * 100))٪.") }
            content.body = parts.joined(separator: " ")
            content.interruptionLevel = .timeSensitive
        case .doseTaken, .photoProof:
            guard prefs.doseTaken || event.kind == .photoProof else { return }
            content.title = event.kind == .photoProof ? "📷 \(event.authorName) وثّق إعطاء الدواء" : "✅ \(patientName) أخذ الدواء"
            content.body = "\(event.itemTitle ?? "الجرعة") · \(event.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar"))))"
            content.interruptionLevel = .active
        case .appointmentClaim:
            content.title = "\(event.authorName) سيرافق \(patientName)"
            content.body = "في موعد \(event.itemTitle ?? ""). لا حاجة لأن يذهب غيره."
            content.interruptionLevel = .active
        case .voiceMessage:
            let isUrgent = (event.text ?? "").hasPrefix("⚠️") || event.tone == CareAgent.Tone.pain.rawValue
            content.title = isUrgent ? "🎙️🚨 \(patientName) تحدث الآن ويحتاجك" : "🎙️ تحدث \(patientName) قبل قليل"
            content.body = "وكيل جرعة: \(event.text ?? "رسالة صوتية جديدة")"
            content.interruptionLevel = isUrgent ? .timeSensitive : .active
        case .agentAlert:
            guard event.isAddressed(to: cloudUID) else { return }
            content.title = "💛 \(patientName) يسأل عنك"
            content.body = event.text ?? ""
            content.interruptionLevel = .active
        case .note, .voiceDrop, .voiceReminder, .familyPlan, .textCard:
            return
        }

        content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)

        content.threadIdentifier = "family"
        content.attachAppLogo()
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "careFeed.\(event.id)", content: content, trigger: nil))
    }


    /// يوقف مراقبة الألم للمرضى الذين لم يعودوا متابَعين، ويبدأ مراقبة الجدد.
    private func syncSymptomAlertWatchers(for uids: Set<String>) {
        for uid in symptomAlertWatchTasks.keys where !uids.contains(uid) {
            symptomAlertWatchTasks[uid]?.cancel()
            symptomAlertWatchTasks[uid] = nil
        }
        for uid in uids where symptomAlertWatchTasks[uid] == nil {
            symptomAlertWatchTasks[uid] = Task { await watchPatientSymptomAlerts(uid: uid) }
        }
    }

    /// يُعلم شريك الرعاية محلياً بكل تنبيه ألم شديد جديد من بطاقة المزاج والأعراض اليومية.
    private func watchPatientSymptomAlerts(uid: String) async {
        guard symptomShare.isAvailable else { return }
        var knownIDs: Set<String>?
        for await alerts in symptomShare.symptomAlertUpdates(patientUID: uid) {
            if Task.isCancelled { return }
            let ids = Set(alerts.map(\.id))
            defer { knownIDs = ids }
            guard let known = knownIDs else { continue }
            guard let fresh = alerts.first(where: { !known.contains($0.id) }) else { continue }
            postSymptomAlertNotification(fresh)
        }
    }

    private func postSymptomAlertNotification(_ alert: SymptomAlert) {
        let zoneName = BodyZone(rawValue: alert.bodyZone)?.title ?? "جسمه"
        let content = UNMutableNotificationContent()
        content.title = "🚨 \(alert.patientName) يشعر بألم شديد"
        content.body = "سجّل ألماً في \(zoneName) بدرجة \(alert.painLevel) من ١٠. افتح جرعة للاطمئنان عليه."
        content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
        content.interruptionLevel = .timeSensitive
        content.attachAppLogo()
        let request = UNNotificationRequest(identifier: "symptomAlert.\(alert.id)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    /// يوقف مراقبة المرضى الذين لم يعودوا متابَعين، ويبدأ مراقبة الجدد.
    private func syncAlertWatchers(for uids: Set<String>) {
        for uid in alertWatchTasks.keys where !uids.contains(uid) {
            alertWatchTasks[uid]?.cancel()
            alertWatchTasks[uid] = nil
        }
        for uid in uids where alertWatchTasks[uid] == nil {
            alertWatchTasks[uid] = Task { await watchPatientAlerts(uid: uid) }
        }
    }

    /// يُعلم شريك الرعاية محلياً بكل تنبيه خروج أو تغيّر حالة جديد لمريض متابَع، على مستوى التطبيق كله.
    /// يُحترَم مفتاح «الخروج من النطاق الآمن» الذي ضبطه هذا المريض لهذا الشريك تحديداً.
    private func watchPatientAlerts(uid: String) async {
        guard locationShare.isAvailable else { return }
        let prefs = await locationShare.followerNotifications(patientUID: uid, followerUID: cloudUID ?? "")
        guard prefs.safeZoneExit else { return }
        var knownAlertIDs: Set<String>?
        for await alerts in locationShare.alertUpdates(patientUID: uid) {
            if Task.isCancelled { return }
            let ids = Set(alerts.map(\.id))
            defer { knownAlertIDs = ids }
            // أول تحميل: التنبيهات الموجودة سلفاً معروفة، فلا يُنبَّه عنها.
            guard let known = knownAlertIDs else { continue }
            guard let fresh = alerts.first(where: { $0.kind.isOutside && !known.contains($0.id) }) else { continue }
            postAlertNotification(fresh)
        }
    }

    private func postAlertNotification(_ alert: LocationAlert) {
        let content = UNMutableNotificationContent()
        switch alert.kind {
        case .emergency: content.title = "🚨 \(alert.patientName) خارج النطاق الآمن بمفرده"
        case .caution: content.title = "\(alert.patientName) ابتعد قليلاً عن المنزل"
        case .accompanied: content.title = "\(alert.patientName) خرج برفقة \(alert.companionName ?? "أحد أفراد العائلة")"
        case .exit: content.title = "خرج \(alert.patientName) من النطاق الآمن"
        case .returned: return
        }
        content.body = "افتح جرعة لمتابعة موقعه الحالي والتوجيه إليه."
        content.sound = NotificationService.sound(for: NotificationService.shared.preferredTone)
        content.interruptionLevel = alert.kind == .emergency ? .timeSensitive : .active
        content.attachAppLogo()
        let request = UNNotificationRequest(identifier: "patientExit.\(alert.id)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    /// يراقب مواقع شركاء الرعاية الذين فعّلوا مشاركة موقعهم للتحقق من المرافقة، ويغذّي بها مراقب النطاق.
    private func watchCompanions() async {
        guard let uid = cloudUID, locationShare.isAvailable else {
            safeZoneMonitor.companions = []
            return
        }
        for await companions in locationShare.companionUpdates(patientUID: uid) {
            safeZoneMonitor.companions = companions
        }
    }

    /// يشغّل نشر موقع هذا الجهاز للمريض الأول الذي وافق على مشاركته معه، ويوقفه إن لم يعد أحد موافقاً.
    /// يستهدف مريضاً واحداً في كل مرة؛ متابعة المرافقة لعدة مرضى معاً دفعة قادمة.
    private func syncCompanionBeacon() {
        guard let target = patientLink.patients.first(where: \.sharesCompanionLocation), let followerUID = cloudUID else {
            companionBeacon.stop()
            return
        }
        if let active = companionBeacon.activePatientUID, active != target.uid {
            companionBeacon.stop()
        }
        companionBeacon.start(
            patientUID: target.uid,
            followerUID: followerUID,
            followerName: patientDisplayName,
            locationShare: locationShare
        )
    }

    private var dueAppointmentBinding: Binding<ReminderItem?> {
        Binding(
            get: { dueAppointmentID.flatMap { homeModel.item(withID: $0) } },
            set: { if $0 == nil { dueAppointmentID = nil } }
        )
    }

    /// سؤال «هل وصلت؟» يظهر لحين تأكيد المريض.
    private var arrivalQuestionBinding: Binding<ReminderItem?> {
        Binding(
            get: {
                guard let id = arrivalMonitor.arrivedAppointmentID, confirmedArrivalID != id else { return nil }
                return homeModel.item(withID: id)
            },
            set: { if $0 == nil, confirmedArrivalID == nil { arrivalMonitor.acknowledgeArrival() } }
        )
    }

    /// بطاقة الوصول بعد تأكيد المريض.
    private var arrivalCardBinding: Binding<ReminderItem?> {
        Binding(
            get: {
                guard let id = arrivalMonitor.arrivedAppointmentID, confirmedArrivalID == id else { return nil }
                return homeModel.item(withID: id)
            },
            set: { if $0 == nil { arrivalMonitor.acknowledgeArrival(); confirmedArrivalID = nil } }
        )
    }

    /// المواعيد الطبية: مراقبة الوصول، نافذة «حان وقت موعدك»، فتح الخريطة عند التحرك، وسؤال «هل وصلت؟».
    private func appointmentWiring(_ view: some View) -> some View {
        view
        // المواعيد: تحويل العناوين إلى إحداثيات ثم مراقبة نطاق ٥٠ متراً حول المستشفى في نافذة الموعد.
        .onChange(of: homeModel.items.filter { $0.type == .appointment }.map { "\($0.id)|\($0.location ?? "")|\($0.time.timeIntervalSince1970)|\($0.hasDestination)|\($0.status.rawValue)" }, initial: true) {
            Task { await syncAppointmentArrival() }
        }
        // عند حلول وقت الموعد: نافذة «حان وقت موعدك» مع بدء التوجيه على الخريطة.
        .task {
            while !Task.isCancelled {
                presentDueAppointmentIfNeeded()
                try? await Task.sleep(for: .seconds(30))
            }
        }
        .centeredModal(item: dueAppointmentBinding) { appointment in
            AppointmentDueWindow(
                appointment: appointment,
                onStartNavigation: {
                    startNavigation(to: appointment)
                    dueAppointmentID = nil
                },
                onDismiss: { dueAppointmentID = nil }
            )
        }
        // التحرك نحو الموعد: تُفتح الخريطة تلقائياً بالتوجيه إلى الوجهة.
        .onChange(of: arrivalMonitor.travelStartedAppointmentID) { _, id in
            guard let id, let appointment = homeModel.item(withID: id) else { return }
            arrivalMonitor.acknowledgeTravelStart()
            dueAppointmentID = nil
            startNavigation(to: appointment)
        }
    }

    /// نافذتا الوصول: سؤال «هل وصلت؟» ثم بطاقة الوصول بعد التأكيد.
    private func arrivalWiring(_ view: some View) -> some View {
        view
        // دخول نطاق موقع الموعد: أولاً يُسأل المريض «هل وصلت إلى الموقع؟».
        .centeredModal(item: arrivalQuestionBinding) { appointment in
            ArrivalConfirmationWindow(
                appointment: appointment,
                onArrived: { confirmedArrivalID = appointment.id },
                onNotYet: { arrivalMonitor.declineArrival(appointment.id) }
            )
        }
        // بطاقة الوصول بعد تأكيد المريض وصوله.
        .centeredModal(item: arrivalCardBinding) { appointment in
            ArrivalCardWindow(
                appointment: appointment,
                hospitalRecord: profileModel.profile?.hospitalRecord(id: appointment.hospitalRecordID),
                medicalID: MedicalIDData(
                    profile: profileModel.profile ?? MedicalProfile(name: patientDisplayName),
                    medications: homeModel.medications,
                    caregiverName: caregiverDisplayName,
                    caregiverPhone: caregiverPhone,
                    homeAddress: settingsModel.settings.homeAddress,
                    emergencyContacts: profileModel.profile?.emergencyContacts ?? []
                ),
                onConfirm: {
                    homeModel.markArrived(appointment.id)
                    publishCareNote("وصل \(patientDisplayName) إلى موعد \(appointment.title) وأكّد حضوره.", tag: .other)
                    arrivalMonitor.acknowledgeArrival()
                    confirmedArrivalID = nil
                },
                onDismiss: {
                    arrivalMonitor.acknowledgeArrival()
                    confirmedArrivalID = nil
                }
            )
        }
    }

    /// نوافذ الترحيب و«ما الجديد» وقبول الشركاء، وتذكيرات الماء.
    private func engagementWiring(_ view: some View) -> some View {
        view
        // شكر وترحيب مرة واحدة بعد إنشاء حساب جديد.
        .centeredModal(isPresented: Binding(get: { auth.pendingWelcome }, set: { if !$0 { auth.pendingWelcome = false } })) {
            WelcomeWindow(name: auth.account?.displayName ?? "", onDismiss: { auth.pendingWelcome = false })
        }
        .centeredModal(isPresented: $isShowingWhatsNew) {
            WhatsNewWindow(note: ReleaseNotes.current, onDismiss: markReleaseNotesSeen)
        }
        // استطلاع الرأي يظهر تلقائياً بعد مدة استخدام فعلية (SurveyPrompt.requiredUsage) ولا يُلحّ.
        .centeredModal(isPresented: $isShowingSurveyPrompt) {
            SurveyWindow(uid: cloudUID, trigger: .auto, onDismiss: { isShowingSurveyPrompt = false })
        }
        // عند حدوث خطأ جسيم: نافذة لإرسال بلاغ إلى المطور بموافقة المستخدم ووصفه.
        .centeredModal(item: Binding(
            get: { AppHealthService.shared.pendingPrompt },
            set: { if $0 == nil { AppHealthService.shared.dismissPrompt() } }
        )) { issue in
            BugReportWindow(
                issue: issue,
                onSend: { note in await AppHealthService.shared.submitPrompt(note: note, uid: cloudUID) },
                onSendByMail: { note in
                    if let url = AppHealthService.shared.mailURL(for: issue, note: note) { UIApplication.shared.open(url) }
                },
                onIgnore: {
                    AppHealthService.shared.setStatus(.ignored, for: issue.id)
                    AppHealthService.shared.dismissPrompt()
                },
                onDismiss: { AppHealthService.shared.dismissPrompt() }
            )
        }
        // بطاقة المزاج والأعراض اليومية: مرة واحدة في اليوم، بلا كتابة إطلاقاً.
        .centeredModal(isPresented: $isShowingDailyCheckIn) {
            DailyCheckInWindow(
                upcoming: homeModel.items,
                onSave: { checkIn in
                    dailyCheckInStore.save(checkIn)
                    applyCheckInDecisions(checkIn)
                    if checkIn.isSeverePain, let uid = cloudUID {

                        let name = patientDisplayName
                        let zone = checkIn.bodyZone
                        let level = checkIn.painLevel ?? 0
                        Task { await symptomShare.publishSymptomAlert(bodyZone: zone, painLevel: level, uid: uid, patientName: name) }
                    }
                    isShowingDailyCheckIn = false
                },
                onDismiss: { isShowingDailyCheckIn = false }
            )
        }
        // تسجيل قياس يدوي جديد (أو حذفه) يحدّث الملخص المنشور لشركاء الرعاية.
        .onChange(of: vitalsStore.entries) {
            publishHealthIfEnabled(health.snapshot)
        }
        // المزاج والألم وتنبيهات إعادة الصرف تصل للشركاء ضمن ملخص الرعاية.
        .onChange(of: dailyCheckInStore.entries) { scheduleCareShare() }
        .onChange(of: homeModel.medications.map { "\($0.name)|\($0.remainingCount)" }) { scheduleCareShare() }

        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            // بطاقة الحساب تعكس الجلسة السحابية الفعلية لا علامة «ضيف» قديمة.
            auth.reconcileWithCloudSession()
            Task { await auth.restoreCloudSessionIfNeeded() }

            // تمديد جداول الأدوية المتكررة حتى تغطي الأسبوعين القادمين دائماً.
            homeModel.extendSchedulesIfNeeded()


            // تأخير متعمَّد: صلاحيات النظام (الإشعارات والموقع) تُطلَب تلقائياً في أول ثوانٍ من الإقلاع،

            // وظهور نافذتنا الوسطية في نفس اللحظة يتسبب أحياناً بتجمّد نافذة النظام دون إمكانية الضغط على
            // «السماح» أو «عدم السماح». الانتظار يفسح المجال لتلك الصلاحيات لتظهر وتُحسم أولاً.
            Task {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, scenePhase == .active else { return }
                presentDailyCheckInIfNeeded()
                presentSurveyIfDue()
            }
        }
        // عدّ زمن الاستخدام الفعلي لاستطلاع الرأي التلقائي: يبدأ مع المقدمة وينتهي مع الخلفية.
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard auth.isSignedIn, profileModel.profile != nil else { return }
            if phase == .active { SurveyPrompt.sessionBegan() } else { SurveyPrompt.sessionEnded() }
        }
        // إحصائيات الاستخدام للوحة المطور (جلسات وزمن يومي فقط)، بموافقة «مشاركة إحصائيات مجهولة الهوية».
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard auth.isSignedIn, let uid = cloudUID else { return }
            let enabled = settingsModel.settings.shareAnonymousAnalytics
            if phase == .active {
                UsageStatsService.sessionBegan()
                if enabled { Task { await UsageStatsService.flush(uid: uid) } }
            } else {
                UsageStatsService.sessionEnded(uid: uid, enabled: enabled)
            }
        }
        .centeredModal(item: $joinedFollower) { follower in
            FollowerJoinedWindow(follower: follower, onDismiss: { joinedFollower = nil })
        }
        // الدعوة الواردة بالبريد تُراجع أولاً ثم تنتقل إلى صفحة الموافقة قبل الربط.
        .centeredModal(item: $incomingInvite) { invite in
            IncomingInviteWindow(
                invite: invite,
                onReview: { await reviewIncomingInvite(invite) },
                onLater: {
                    dismissedPartnerInvite = "\(invite.contactKey)|\(invite.code)"
                    incomingInvite = nil
                }
            )
        }
        .fullScreenCover(item: $incomingResolvedInvite) { resolvedInvite in
            ShareAuthorizationPage(
                invite: resolvedInvite,
                followerName: auth.account?.displayName ?? patientDisplayName,
                followerEmail: auth.account?.email,
                onConfirm: { displayName, shareEmail in
                    guard let invite = incomingInviteForReview else {
                        return LocationShareService.LinkError.notFound.errorDescription
                    }
                    return await acceptIncomingInvite(
                        invite,
                        resolvedInvite: resolvedInvite,
                        displayName: displayName,
                        shareEmail: shareEmail
                    )
                },
                onBack: {
                    incomingResolvedInvite = nil
                    incomingInviteForReview = nil
                },
                onDismiss: {
                    incomingResolvedInvite = nil
                    incomingInviteForReview = nil
                }
            )
        }
        // رمز ربط وصل عبر رابط jorah://invite: نافذة الانضمام بالرمز مملوءاً (بعد تسجيل الدخول).
        .centeredModal(item: Binding(
            get: { auth.isSignedIn ? inviteRouter.pending : nil },
            set: { if $0 == nil { inviteRouter.pending = nil } }
        )) { pending in
            JoinPatientWindow(
                followerUID: cloudUID,
                followerName: patientDisplayName,
                followerEmail: auth.account?.email,
                initialCode: pending.code,
                onLinked: { patient in
                    patientLink.link(patient)
                    inviteRouter.pending = nil
                },
                onDismiss: { inviteRouter.pending = nil }
            )
        }
        .task(id: auth.account?.email) { await checkIncomingInvite() }
        // عند العودة إلى التطبيق يُعاد فحص الدعوات الواردة حتى تظهر دون إعادة تشغيل.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await checkIncomingInvite() }
        }
        .onChange(of: auth.isSignedIn, initial: true) { _, isSignedIn in
            if isSignedIn { checkReleaseNotes() }
        }
        // وضع الضيف يعمل ببيانات تجريبية؛ تُزال فور الخروج منه أو الدخول بحساب حقيقي.
        .onChange(of: auth.account?.provider, initial: true) { _, provider in
            if provider == .guest {
                applyGuestDemoData()
            } else {
                stripDemoData()
            }
        }
        // مراقبة قبول الدعوات ما دام المستخدم بحساب سحابي.
        .task(id: cloudUID) { await watchFollowers() }
        .onChange(of: hydrationPlan, initial: true) { _, plan in
            HydrationReminderScheduler.sync(plan)
        }
        // بعد حذف الحساب تُمسح بيانات القرص بينما نماذج الذاكرة تحمل القديم؛ الإغلاق يمنع إعادة كتابتها.
        .alert("تم حذف الحساب", isPresented: Binding(get: { auth.accountWasDeleted }, set: { _ in })) {
            Button("إغلاق التطبيق", role: .cancel) { exit(0) }
        } message: {
            Text("حُذف حسابك وبياناتك نهائياً. سيُغلق التطبيق الآن لإكمال التنظيف، ويمكنك فتحه من جديد في أي وقت.")
        }
        // الجرعة التكيفية: تنبيه حر استباقي قبل جرعات أدوية الضغط والمدرّات، يُعاد حسابه عند فتح التطبيق وتغيّر الجرعات.
        .task(id: heatAlertKey) {
            guard auth.isSignedIn, scenePhase == .active else { return }
            await HeatAlertAgent.sync(
                items: homeModel.items,
                profile: profileModel.profile,
                location: safeZoneMonitor.currentLocation ?? safeZoneMonitor.homeLocation,
                isEnabled: settingsModel.settings.heatAlerts
            )
        }
        // مزامنة المواعيد مع التقويم عند تغيّر الخيارين أو المواعيد؛ بعد تسجيل الدخول فقط.
        .onChange(of: calendarSyncKey, initial: true) { _, key in
            guard auth.isSignedIn else { return }
            Task { await calendarSync.sync(items: homeModel.items, apple: key.apple, google: key.google) }
        }
        // قفل التطبيق: يُقفل عند الذهاب للخلفية، يُحجب عند عدم النشاط، ويُطلب التحقق عند العودة.
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard settingsModel.settings.appLockWithBiometrics else {
                appLock.setShielded(false)
                return
            }
            switch phase {
            case .background:
                appLock.lock()
                appLock.setShielded(false)
            case .inactive:
                appLock.setShielded(true)
            case .active:
                appLock.setShielded(false)
                if appLock.isLocked { Task { await appLock.unlock() } }
            @unknown default:
                break
            }
        }
        .overlay {
            if settingsModel.settings.appLockWithBiometrics && (appLock.isLocked || appLock.isShielded) {
                LockScreenView(lock: appLock, isShieldOnly: !appLock.isLocked)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: appLock.isLocked)
    }

    /// دورة الحياة: المزامنة عند العودة، الاستعادة والرفع السحابي، إشعارات التذكير، ومشاركة المؤشرات.
    /// جرعات اليوم والغد تُرسل إلى Apple Watch مع كل تغيير، وعند كل عودة إلى التطبيق (قد يتبدل اليوم).
    private func watchWiring(_ view: some View) -> some View {
        view
            .onChange(of: homeModel.items, initial: true) {
                WatchSyncService.shared.push(items: homeModel.items)
                WidgetSyncService.push(items: homeModel.items)   // ويدجت شاشة القفل والشاشة الرئيسية
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                WatchSyncService.shared.push(items: homeModel.items)
            }
    }

    /// تغيّر الجرعات أو الملف الطبي يعيد حساب خطة منسق الإشعارات (وتغيّرها يعيد بناء التذكيرات عبر reminderPlan).
    private func notificationAgentWiring(_ view: some View) -> some View {
        view
            .onChange(of: homeModel.items) { _, _ in notificationAgent.refreshPlan(notificationAgentInput) }
            .onChange(of: profileModel.profile) { _, _ in notificationAgent.refreshPlan(notificationAgentInput) }
    }

    private func lifecycleWiring(_ view: some View) -> some View {
        notificationAgentWiring(view)
        // المساعد الذكي يفحص البيانات كلما عاد التطبيق إلى المقدمة ويرسل إشعاراً عن أي خلل جديد.
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, auth.isSignedIn else { return }
            // منسق الإشعارات: تسجيل فتح التطبيق، تفريغ الملخص المعروض، وإعادة حساب الخطة حسب الحالة والاستخدام.
            notificationAgent.recordAppOpen()
            notificationAgent.flushDigestIfShown()
            notificationAgent.refreshPlan(notificationAgentInput)
            // إعادة بناء الإشعارات عند كل عودة، فقد تغيّر اليوم أو انتهى أفق الجدولة.
            reminderScheduler.scheduleSync(reminderPlan)
            // يُصفَّر عدّاد أكواب الماء إن تبدّل اليوم والتطبيق مفتوح منذ قبل منتصف الليل.
            hydrationLog.refreshIfNeeded()
            refreshCampaign()
            // مزامنة مؤشرات الساعة تلقائياً إن سبق منح الإذن، لتُحفظ وتُرفع دون فتح لوحة الصحة.
            Task {
                await health.refreshAuthorizationState()
                if health.authorizationState == .requested { await health.sync() }
            }
            Task {
                await insightsAgent.runProactiveCheck(
                    home: homeModel,
                    monitor: safeZoneMonitor,
                    caregivers: caregiverModel,
                    profile: profileModel.profile,
                    isEnabled: settingsModel.settings.assistantNotifications
                )
            }
            // تحذيرات هيئة الغذاء والدواء: تحديث من الموقع الرسمي كل ست ساعات، وإشعار بما يخصّ أدوية المريض.
            Task { await refreshSFDAAlerts() }
            // وكيل مراقبة التطبيق: رفع الأعطال المتراكمة إلى حساب المطور عند العودة للنشاط.
            // الأعراض الجانبية من نشرات FDA الرسمية لأدوية المستخدم المجدولة (تُحفظ محلياً وتتجدد شهرياً).
            Task { await DrugSideEffectStore.shared.refresh(medications: homeModel.medications.map(\.name)) }
            Task { await AppHealthService.shared.uploadPendingReports(uid: cloudUID, enabled: settingsModel.settings.shareAnonymousAnalytics) }
        }
        // وكيل مراقبة التطبيق: الخلفية إغلاق طبيعي، والنشاط جلسة جارية (لرصد الانهيار عند الإقلاع التالي).
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: AppHealthService.shared.markSession(active: false)
            case .active: AppHealthService.shared.markSession(active: true)
            default: break
            }
        }
        // النسخ الاحتياطي على iCloud: عند تفعيله تُستعاد النسخة الأحدث ثم تُحفظ نسخة من البيانات الحالية.
        .onChange(of: settingsModel.settings.iCloudBackup, initial: true) { _, isOn in
            guard isOn else { return }
            Task { await syncWithICloud() }
        }
        // عند العودة إلى التطبيق تُلتقط النسخ المحفوظة من أجهزة المستخدم الأخرى.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, settingsModel.settings.iCloudBackup else { return }
            Task { await syncWithICloud() }
        }
        // عند الدخول بحساب سحابي تُستعاد آخر لقطة من Firestore (إن وُجدت) قبل أي رفع.
        .onChange(of: cloudUID, initial: true) { _, uid in
            guard let uid else { return }
            Task { await restoreFromCloud(uid: uid) }
        }
        // عند الانتقال إلى الخلفية تُكتب التذكيرات ومرفقاتها على القرص فوراً وتُرفع أي لقطة مؤجلة قبل أن يُعلَّق التطبيق.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background else { return }
            homeModel.saveNow()
            Task { await cloudSync.flushPendingUpload() }
        }
        // كل تغيير محلي يُرفع إلى السحاب بعد ثوانٍ من آخر تعديل.
        .onChange(of: homeModel.items) { scheduleCloudUpload(); scheduleCareShare() }
        .onChange(of: homeModel.medications) { scheduleCloudUpload() }


        .onChange(of: profileModel.profile?.isAlzheimerModeEnabled) { scheduleCareShare() }
        .onChange(of: profileModel.profile?.name) { scheduleCareShare() }
        // بعد كل دخول بحساب سحابي يُنشر الملخص ليراه الشركاء حتى لو لم يتغير الجدول محلياً.
        .onChange(of: cloudUID, initial: true) { _, uid in
            guard uid != nil else { return }
            scheduleCareShare(delay: .seconds(6))
        }
        .onChange(of: caregiverModel.caregivers) { scheduleCloudUpload() }
        .onChange(of: profileModel.profile) { scheduleCloudUpload() }
        .onChange(of: safeZoneMonitor.zone) { scheduleCloudUpload() }
        .onChange(of: settingsModel.settings) { scheduleCloudUpload() }
        // أي تغيير في الجدول أو الإعدادات أو وضع الزهايمر يعيد بناء إشعارات التذكير.
        .onChange(of: reminderPlan) { _, plan in
            guard auth.isSignedIn else { return }
            reminderScheduler.scheduleSync(plan)
        }

        // أزرار الإشعار (أخذت الدواء، تأجيل، تخطّي، طريقي إلى العيادة) تُنفَّذ هنا على البيانات.
        .onAppear {
            NotificationService.shared.onResponse = handleNotificationResponse
            WatchSyncService.shared.onAction = handleWatchAction
            NotificationService.shared.onForegroundNotification = announceIfNeeded
            health.onSnapshotUpdated = publishHealthIfEnabled
            // كل جرعة تُؤخذ تبدأ متابعة ما بعد الجرعة: سؤال «كيف تشعر الآن؟» بعد ساعتين بأزرار بلا كتابة،
            // وتُسجَّل في سجل العائلة اللحظي (ما لم تكن تأكيداً وصل من مرافق عن بُعد فهو مسجّل أصلاً).
            homeModel.onDoseTaken = { item in
                reminderScheduler.scheduleCheckIn(for: item)
                guard item.confirmedBy == nil, let uid = cloudUID, careFeedService.isAvailable else { return }
                let event = CareFeedEvent(kind: .doseTaken, authorUID: uid, authorName: patientDisplayName, itemID: item.id, itemTitle: item.title)
                careFeedStore.insert(event, for: uid)
                Task { await careFeedService.publish(event, patientUID: uid) }
            }
        }
        // جهة المريض: سجل العائلة الخاص به (رسائل الطمأنة، التذكيرات بصوت القريب، التأكيدات عن بُعد).
        .task(id: cloudUID) {
            guard let uid = cloudUID else { return }
            await watchOwnCareFeed(uid: uid)
        }

        // إيقاف مشاركة المؤشرات يحذف الملخص المنشور، وتفعيلها ينشر آخر لقطة محفوظة فوراً.
        .onChange(of: settingsModel.settings.shareHealthWithCaregivers) { _, isEnabled in

            guard let uid = cloudUID else { return }
            if isEnabled {
                publishHealthIfEnabled(health.snapshot)
            } else {
                Task { await healthShare.clearPublished(uid: uid) }
            }
        }
    }

    // MARK: - مشاركة الموقع

    /// يربط مراقب الموقع بخدمة النشر: كل تحديث موقع يُرسل بشكل مخفف (أسرع أثناء الطوارئ)، وكل تغيّر حالة يُرسل فوراً.
    private func configureLocationSharing() {
        safeZoneMonitor.onLocationUpdate = { point, accuracy, state in
            guard isLocationSharingActive, let uid = cloudUID else { return }
            let name = patientDisplayName
            let context = locationContext(for: state)
            Task {
                await locationShare.publishIfNeeded(
                    point, accuracy: accuracy, isOutside: state != .home, uid: uid, patientName: name,
                    context: context,
                    // نشر أسرع أثناء الطوارئ، ونشر احتياطي فوري قبل نفاد بطارية جوال المريض.
                    force: safeZoneMonitor.batteryLevel.map { $0 <= 0.1 } ?? false,
                    minInterval: state.isEmergency ? 10 : 60,
                    minDistance: state.isEmergency ? 15 : 50
                )
            }
        }
        safeZoneMonitor.onZoneEvent = { event, state in
            guard isLocationSharingActive, let uid = cloudUID else { return }
            let name = patientDisplayName
            let context = locationContext(for: state)
            Task { await locationShare.publishAlert(event, uid: uid, patientName: name, context: context) }
        }
    }

    /// يبني بيانات السياق الإضافية (الحالة وسببها والحركة والبطارية والمرافق) من مراقب النطاق الحالي.
    private func locationContext(for state: PatientZoneState) -> LocationContext {
        var context = LocationContext()
        switch state {
        case .home: context.state = "home"
        case .accompanied(let name):
            context.state = "accompanied"
            context.companionName = name
        case .caution: context.state = "caution"
        case .emergency(let reason):
            context.state = "emergency"
            context.reason = reason
        }
        switch safeZoneMonitor.currentMotion {
        case .walking: context.motion = "walking"
        case .automotive: context.motion = "automotive"
        case .stationary: context.motion = "stationary"
        case .unknown: break
        }
        context.speed = safeZoneMonitor.currentSpeed
        context.batteryLevel = safeZoneMonitor.batteryLevel
        context.nearestFollowerUID = safeZoneMonitor.nearestCompanionUID
        return context
    }

    // MARK: - المناسبات التوعوية

    /// يحدّد المناسبة القائمة اليوم ويجدول إشعارات بداية المناسبات، أو يزيل كل ذلك عند إيقاف الميزة.
    private func refreshCampaign() {
        let isEnabled = settingsModel.settings.awarenessCampaigns
        withAnimation(.easeInOut(duration: 0.4)) {
            activeCampaign = isEnabled ? AwarenessCampaign.active() : nil
        }
        AwarenessCampaign.scheduleAnnouncements(enabled: isEnabled)
    }

    // MARK: - استجابات الإشعارات

    /// ينفّذ إجراء الإشعار على الجرعة أو الموعد المطابق، ويفتح التوجيه إلى العيادة عند طلبه.
    // MARK: - ما الجديد وقبول الدعوات

    /// يعرض «ما الجديد» عند أول تشغيل بعد تحديث. التثبيت الجديد (بلا ملف طبي بعد) يُسجَّل بصمت.
    private func checkReleaseNotes() {
        let build = ReleaseNotes.currentBuildKey
        if lastSeenBuild.isEmpty && !profileModel.isComplete {
            lastSeenBuild = build
            return
        }
        guard lastSeenBuild != build, !auth.pendingWelcome else { return }
        isShowingWhatsNew = true
    }

    private func markReleaseNotesSeen() {
        lastSeenBuild = ReleaseNotes.currentBuildKey
        isShowingWhatsNew = false
    }

    /// يعرض بطاقة المزاج والأعراض اليومية مرة واحدة في اليوم فقط، بعد إكمال الملف الطبي،
    /// وما لم تكن نافذة وسطية أخرى معروضة بالفعل حتى لا تتراكب نافذتان في نفس اللحظة.
    private func presentDailyCheckInIfNeeded() {
        guard auth.isSignedIn, profileModel.profile != nil else { return }
        guard !auth.pendingWelcome, !isShowingWhatsNew, joinedFollower == nil, incomingInvite == nil else { return }
        let lastShown = Date(timeIntervalSince1970: lastDailyCheckInShownAt)
        guard !Calendar.current.isDateInToday(lastShown) else { return }
        lastDailyCheckInShownAt = Date.now.timeIntervalSince1970
        isShowingDailyCheckIn = true
    }

    /// يعرض استطلاع الرأي تلقائياً عند بلوغ مدة الاستخدام المطلوبة، لحساب حقيقي فقط ودون تراكب مع نافذة أخرى.
    private func presentSurveyIfDue() {
        guard auth.isSignedIn, cloudUID != nil, profileModel.profile != nil else { return }
        guard !auth.pendingWelcome, !isShowingWhatsNew, !isShowingDailyCheckIn, joinedFollower == nil, incomingInvite == nil else { return }
        guard SurveyPrompt.isDue else { return }
        isShowingSurveyPrompt = true
    }

    // MARK: - وضع الضيف

    /// يملأ التطبيق ببيانات تجريبية للضيف: ملف طبي، جرعات ومواعيد، وشركاء رعاية، دون المساس بما أضافه بنفسه.
    private func applyGuestDemoData() {
        if profileModel.profile == nil { profileModel.save(.demo()) }
        homeModel.seedDemoData()
        caregiverModel.seedDemoData()
    }

    /// يحذف كل ما هو تجريبي (الملف والجرعات والشركاء) ويبقي بيانات المستخدم الحقيقية.
    private func stripDemoData() {
        homeModel.removeSampleData()
        caregiverModel.removeSampleData()
        if profileModel.profile?.isDemoData == true { profileModel.reset() }
    }

    /// يبحث عن دعوة موجّهة إلى بريد الحساب الحالي ويعرضها ما لم تكن مؤجَّلة أو مقبولة سابقاً.
    private func checkIncomingInvite() async {
        guard let email = auth.account?.email, cloudUID != nil, locationShare.isAvailable else { return }
        guard let invite = await locationShare.fetchPartnerInvite(forEmail: email) else { return }
        guard dismissedPartnerInvite != "\(invite.contactKey)|\(invite.code)",
              !patientLink.patients.contains(where: { $0.uid == invite.patientUID }) else { return }
        incomingInvite = invite
    }

    /// يتحقق من الدعوة الموجهة قبل إظهار صفحة الموافقة الموحدة على المشاركة والربط.
    private func reviewIncomingInvite(_ invite: PartnerInvite) async -> String? {
        guard let cloudUID else { return LocationShareService.LinkError.notSignedIn.errorDescription }
        do {
            let resolved = try await locationShare.resolveInvite(code: invite.code, followerUID: cloudUID)
            incomingInviteForReview = invite
            incomingResolvedInvite = resolved
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// يربط الحساب بعد الموافقة الصريحة، ثم يحذف الدعوة الموجهة من السحاب.
    private func acceptIncomingInvite(
        _ invite: PartnerInvite,
        resolvedInvite: ResolvedInvite,
        displayName: String,
        shareEmail: Bool
    ) async -> String? {
        do {
            let patient = try await locationShare.link(
                resolvedInvite,
                followerUID: cloudUID,
                followerName: displayName,
                followerEmail: shareEmail ? auth.account?.email : nil
            )
            patientLink.link(patient)
            await locationShare.deletePartnerInvite(contactKey: invite.contactKey)
            incomingInvite = nil
            incomingInviteForReview = nil
            incomingResolvedInvite = nil
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// يراقب قائمة الشركاء في السحاب؛ أي شريك انضم بعد آخر فحص يُفعَّل محلياً ويُعلَم به المريض بنافذة وإشعار.
    private func watchFollowers() async {
        guard let uid = cloudUID, locationShare.isAvailable else { return }
        for await followers in locationShare.followerUpdates(patientUID: uid) {
            // أول مراقبة على هذا الجهاز: الموجودون معروفون سلفاً فلا يُنبَّه عنهم.
            if lastFollowerSeenAt == 0 {
                lastFollowerSeenAt = max(followers.map(\.joinedAt).max() ?? .now, .now).timeIntervalSince1970
                continue
            }
            let lastSeen = Date(timeIntervalSince1970: lastFollowerSeenAt)
            let fresh = followers.filter { $0.joinedAt > lastSeen }.sorted { $0.joinedAt < $1.joinedAt }
            guard let newest = fresh.last else { continue }
            lastFollowerSeenAt = newest.joinedAt.timeIntervalSince1970
            for follower in fresh { caregiverModel.activate(follower: follower) }
            // ينشر الجدول فوراً حتى يرى الشريك الجديد البيانات لحظة قبوله.
            scheduleCareShare(delay: .zero)
            joinedFollower = newest
            NotificationService.shared.post(
                id: "follower.\(newest.uid)",
                title: "\(newest.name) وافق على متابعتك",
                body: "أصبح يرى جرعاتك ومواعيدك وموقعك حسب إعداداتك في تطبيق جرعة.",
                thread: "caregivers"
            )
        }
    }

    /// خوارزمية إعادة الجدولة حسب الأعراض والألم (ملف التعليمات ٢.٠): بلا كتابة، من لمسة واحدة على الشاشة.
    private func applyCheckInDecisions(_ checkIn: DailyCheckIn) {
        let level = checkIn.painLevel ?? 0
        if let suggestion = ScheduleAdvisor.rescheduleSuggestion(for: checkIn, upcoming: homeModel.items) {
            homeModel.shiftUpcomingDosesToday(of: suggestion.medicationName, byMinutes: suggestion.minutesShift)
            NotificationService.shared.post(id: "checkin.reschedule", title: "عُدّل موعد جرعتك القادمة", body: suggestion.reason, thread: "assistant")
            AgentSupervisor.shared.log(.scheduleAdvisor, "إعادة جدولة حسب الأعراض", outcome: .info, detail: suggestion.reason, value: Double(suggestion.minutesShift))
        }
        // دوخة أو خمول: تنبيه المرافق في المنزل للانتباه من السقوط.
        // انزعاج بالمعدة بلا ألم شديد: ملخص هادئ لمقدم الرعاية مع ما عُدّل.
        if (checkIn.symptoms.contains(.stomach) || checkIn.bodyZone == .stomach), !checkIn.isSeverePain, !(4...6).contains(level) {
            publishCareNote("سجّل \(patientDisplayName) انزعاجاً في المعدة اليوم؛ أُجّلت جرعته القادمة لتكون بعد الأكل.", tag: .other)
        }
        if checkIn.symptoms.contains(.dizziness) || checkIn.symptoms.contains(.drowsiness) {

            publishCareNote("يشعر \(patientDisplayName) بدوخة أو خمول اليوم؛ انتبهوا له من السقوط.", tag: .other)
        }
        // ألم متوسط: تنبيه شريك الرعاية.
        if (4...6).contains(level) {
            publishCareNote("سجّل \(patientDisplayName) ألماً متوسطاً (\(level)/١٠) في \(checkIn.bodyZone.title)؛ عُدّل توقيت جرعته القادمة.", tag: .other)
        }
        // ألم شديد في المعدة: إيقاف المهيّج مؤقتاً لبقية اليوم.
        let paused = ScheduleAdvisor.irritantsToPause(for: checkIn, medications: homeModel.medications)
        for name in paused {
            homeModel.pauseRemainingDosesToday(of: name, reason: "أُوقف مؤقتاً بسبب ألم شديد في المعدة (\(level)/١٠)")
        }
        if !paused.isEmpty {
            NotificationService.shared.post(
                id: "checkin.pause",
                title: "أُوقفت مؤقتاً جرعات اليوم المتبقية من \(paused.joined(separator: "، "))",
                body: "بسبب الألم الشديد في المعدة. تناول المسكن الآمن المسجّل في ملفك إن وُجد، وراجع الطبيب قبل استئناف الدواء.",
                level: .timeSensitive,
                thread: "safety"
            )
        }
        // قلق أو ضيق: تذكير بصوت القريب وتخفيف الإشعارات غير الضرورية اليوم.
        if ScheduleAdvisor.prefersCalmNotifications(checkIn) {
            if let next = homeModel.nextDue, familiarVoice.asset(for: next.title).hasVoice {
                familiarVoice.play(for: next.title)
            }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["checkin.reschedule"])
        }
    }

    /// أول موعد طبي معلّق حان وقته (خلال ساعتين الماضيتين) ولم تُعرض نافذته بعد؛ لا تُعرض فوق نافذة وصول قائمة.
    private func presentDueAppointmentIfNeeded(now: Date = .now) {
        guard dueAppointmentID == nil, arrivalMonitor.arrivedAppointmentID == nil, auth.isSignedIn else { return }
        guard let due = homeModel.items
            .filter({ $0.type == .appointment && $0.status == .pending && $0.arrivedAt == nil
                && $0.time <= now && $0.time > now.addingTimeInterval(-2 * 3600) && !dueShownIDs.contains($0.id) })
            .min(by: { $0.time < $1.time }) else { return }
        dueShownIDs.insert(due.id)
        dueAppointmentID = due.id
    }

    /// يفتح الخريطة بالتوجيه إلى موقع الموعد: بالإحداثيات المعروفة وإلا بالعنوان النصي، في التطبيق المفضّل (Apple افتراضياً).
    private func startNavigation(to appointment: ReminderItem) {
        let provider = MapsPreference.current.fixedProvider ?? .appleMaps
        let request: MapsRequest
        if let latitude = appointment.destinationLatitude, let longitude = appointment.destinationLongitude {
            request = .directions(toLatitude: latitude, longitude: longitude, label: appointment.location ?? appointment.title)
        } else if let location = appointment.location, !location.isEmpty {
            request = .directions(to: location)
        } else {
            return
        }
        MapsLauncher.open(request, in: provider, using: openURL)
    }

    /// يحوّل عناوين المواعيد الجديدة إلى إحداثيات ويحدّث نطاقات مراقبة الوصول.
    private func syncAppointmentArrival() async {
        let geocoded = await arrivalMonitor.geocode(homeModel.appointmentsNeedingGeocoding())
        for result in geocoded {
            homeModel.setDestination(latitude: result.latitude, longitude: result.longitude, for: result.id)
        }
        arrivalMonitor.sync(homeModel.appointmentsToMonitorArrival())
    }

    /// يكتب ملاحظة تلقائية في سجل العائلة ليراها الشركاء (بلا حساب سحابي لا شيء يُرسل).

    private func publishCareNote(_ text: String, tag: BehaviorTag) {
        guard let uid = cloudUID, careFeedService.isAvailable else { return }
        let event = CareFeedEvent(kind: .note, authorUID: uid, authorName: "وكيل جرعة", text: text, tag: tag)
        careFeedStore.insert(event, for: uid)
        Task { await careFeedService.publish(event, patientUID: uid) }
    }

    /// يرفع ملخص المؤشرات إلى شركاء الرعاية عندما تكون المشاركة مفعّلة والمستخدم بحساب سحابي.

    private func publishHealthIfEnabled(_ snapshot: HealthSnapshot) {
        let manualBloodPressure = vitalsStore.latestBloodPressure
        guard settingsModel.settings.shareHealthWithCaregivers, let uid = cloudUID, !snapshot.isEmpty || manualBloodPressure != nil else { return }
        let name = patientDisplayName
        Task { await healthShare.publish(snapshot, manualBloodPressure: manualBloodPressure, uid: uid, patientName: name) }
    }


    /// عند وصول تذكير والتطبيق مفتوح: يُقرأ نصه بصوت مسموع (يتجاوز وضع الصامت) لمريض الزهايمر،
    /// أو لمن اختار نغمة «تنبيه منطوق». يقتصر على تذكيرات الدواء والمواعيد وتنبيهات السلامة.
    private func announceIfNeeded(_ info: ForegroundNotificationInfo) {
        let shouldSpeak = (profileModel.profile?.isAlzheimerModeEnabled ?? false) || settingsModel.settings.tone.speaksReminderAloud
        guard shouldSpeak else { return }
        let isReminder = [ReminderScheduler.medicationCategory, ReminderScheduler.appointmentCategory].contains(info.categoryIdentifier)
            || info.threadIdentifier == "safety"
            || info.requestIdentifier.hasPrefix("safeZone")
        guard isReminder else { return }
        announcer.stop()
        announcer.speak("\(info.title). \(info.body)")
    }

    private func handleNotificationResponse(_ info: NotificationResponseInfo) {
        if let action = ReminderScheduler.action(for: info) {
            switch action {
            case .taken(let id):
                homeModel.markTaken(id)
            case .snooze(let id):
                homeModel.snooze(id)
            case .snoozeHour(let id):
                homeModel.snooze(id, minutes: 60)

            case .skip(let id):
                homeModel.skip(id)
            case .directions(let id):
                guard let item = homeModel.item(withID: id), let location = item.location, !location.isEmpty else { return }
                let provider = MapsPreference.current.fixedProvider ?? .appleMaps
                MapsLauncher.open(.directions(to: location), in: provider, using: openURL)
            case .open:
                break
            }
            return
        }
        if let (doseID, feeling) = ReminderScheduler.checkInAction(for: info) {
            notificationAgent.recordResponse(kind: "checkIn", latencyMinutes: 0)
            handleDoseCheckIn(doseID: doseID, feeling: feeling)
        }
    }

    /// زر ضغطه المستخدم على Apple Watch (من التطبيق أو من إشعار ظهر على الساعة).
    private func handleWatchAction(_ action: WatchDoseAction) {
        guard let item = homeModel.item(withID: action.doseID) else { return }
        switch action.kind {
        case .taken:
            homeModel.markTaken(item.id, now: action.date)
        case .skip:
            homeModel.skip(item.id, now: action.date)
        case .snooze:
            // إن أُجِّلت الجرعة من الإشعار على الآيفون نفسه فقد تغيّر وقتها، فلا تُؤجَّل مرتين.
            guard abs(item.time.timeIntervalSince(action.expectedTime)) < 1 else { return }
            homeModel.snooze(item.id, minutes: action.minutes, now: action.date)
        }
    }

    /// يسجّل شعور المريض بعد الجرعة، ويعرض نصيحة قصيرة فوراً إن كان الشعور سلبياً،
    /// ثم يمرّر التسجيل إلى المقيّم الدوائي ليحكم على تحمّل الدواء ويُصعّد للعائلة والطبيب عند الحاجة.
    private func handleDoseCheckIn(doseID: ReminderItem.ID, feeling: CheckInFeeling) {
        let doseTitle = homeModel.item(withID: doseID)?.title ?? "الدواء"
        let checkIn = DoseCheckIn(id: UUID(), doseItemID: doseID, doseTitle: doseTitle, date: .now, feeling: feeling)
        doseCheckInStore.save(checkIn)
        if let tip = feeling.reassuranceTip {
            NotificationService.shared.post(id: "checkinTip.\(doseID.uuidString)", title: feeling.title, body: tip, thread: "checkin")
        }
        evaluateMedicationResponse(after: checkIn)
    }

    /// يجلب تحذيرات الهيئة ويُشعر المريض، ويُبلّغ العائلة بما يطابق أدويته (ملاحظة واحدة لكل تحذير).
    private func refreshSFDAAlerts() async {
        await sfdaAlerts.refresh()
        let names = homeModel.medications.map(\.name)
        let result = sfdaAlerts.notifyNewAlerts(medicationNames: names, enabled: settingsModel.settings.sfdaAlerts)
        let keywords = SFDAAlertParser.medicationKeywords(names)
        for alert in result.matched {
            let matched = SFDAAlertParser.matchedMedications(alert, keywords: keywords).joined(separator: "، ")
            publishCareNote("هيئة الغذاء والدواء أصدرت تحذيراً يخصّ \(matched): \(alert.title). يُستحسن مراجعة الصيدلي قبل الجرعة القادمة.", tag: .other)
        }
    }

    /// المقيّم الدوائي: تقييم فوري بعد كل تسجيل، بلا أي تعديل تلقائي على الجرعات.
    private func evaluateMedicationResponse(after checkIn: DoseCheckIn) {
        let supervisor = AgentSupervisor.shared
        let finding = MedicationResponseAgent.evaluate(
            latest: checkIn, home: homeModel, doseCheckIns: doseCheckInStore.entries, profile: profileModel.profile
        )
        supervisor.log(.medicationResponse, "تقييم بعد الجرعة", outcome: .info, detail: "\(checkIn.doseTitle): \(checkIn.feeling.title) → \(finding.tolerance.title)")
        guard checkIn.feeling.isNegative else { return }

        if let message = finding.patientMessage {
            NotificationService.shared.post(id: "response.\(checkIn.doseItemID.uuidString)", title: "عن \(checkIn.doseTitle)", body: message, thread: "checkin")
        }
        // ملاحظة واحدة للعائلة عن الدواء نفسه في الأسبوع، حتى لا تتكرر التنبيهات.
        let weekLog: [AgentLogEntry] = supervisor.entries(for: .medicationResponse, days: 7)
        let drugName: String = checkIn.doseTitle
        let notifiedRecently: Bool = weekLog.contains { (entry: AgentLogEntry) -> Bool in
            entry.action == "تنبيه العائلة" && entry.detail == drugName
        }
        if let note = finding.caregiverNote, !notifiedRecently {
            publishCareNote(note, tag: .other)
            supervisor.log(.medicationResponse, "تنبيه العائلة", outcome: .accepted, detail: drugName)
        }
        let escalatedRecently: Bool = weekLog.contains { (entry: AgentLogEntry) -> Bool in
            entry.action == "تصعيد للطبيب" && entry.detail == drugName
        }
        if finding.suggestsDoctor, !escalatedRecently {
            supervisor.log(.medicationResponse, "تصعيد للطبيب", outcome: .info, detail: drugName)
        }
    }

    // MARK: - المزامنة السحابية

    /// ملخص ما يراه الشركاء من الجدول (جرعات اليوم والمواعيد القادمة ووضع الزهايمر).
    private var currentCareSummary: SharedCareSummary {
        SharedCareSummary(items: homeModel.items, medications: homeModel.medications, profile: profileModel.profile, patientName: patientDisplayName, latestCheckIn: dailyCheckInStore.latest)

    }

    /// ينشر ملخص الرعاية للشركاء بعد مهلة قصيرة؛ لا يحتاج أي إعداد لأن الشريك لا يصل إليه إلا بعد قبول الدعوة.
    private func scheduleCareShare(delay: Duration = .seconds(2)) {
        guard let uid = cloudUID, careShare.isAvailable else { return }
        careShare.schedulePublish(currentCareSummary, uid: uid, delay: delay)
    }

    private func scheduleCloudUpload() {
        // يُسجَّل وقت آخر تعديل محلي دائماً (حتى دون حساب سحابي) ليُقارن بلقطة السحاب عند الاستعادة.
        lastLocalChangeAt = Date.now.timeIntervalSince1970
        if settingsModel.settings.iCloudBackup {
            iCloudBackup.scheduleBackup(iCloudSnapshot)
        }
        guard let uid = cloudUID, cloudSync.isAvailable else { return }
        cloudSync.scheduleUpload(currentSnapshot, uid: uid)
    }

    // MARK: - iCloud

    /// يقارن نسخة iCloud بالبيانات المحلية: الأحدث يُعتمد، وإن كانت المحلية أحدث تُرفع نسخة منها.
    private func syncWithICloud() async {
        await iCloudBackup.refreshAccountStatus()
        guard iCloudBackup.isAccountAvailable else { return }
        let localHasData = !iCloudSnapshot.items.isEmpty || !iCloudSnapshot.caregivers.isEmpty || iCloudSnapshot.profile != nil
        guard let snapshot = await iCloudBackup.fetchSnapshot() else {
            if localHasData { await iCloudBackup.backup(iCloudSnapshot) }
            return
        }
        let remoteStamp = snapshot.updatedAt.timeIntervalSince1970
        if localHasData && lastLocalChangeAt >= remoteStamp {
            // المحلي أحدث أو مطابق: نرفع فقط إن كان أحدث فعلاً.
            if lastLocalChangeAt > remoteStamp { await iCloudBackup.backup(iCloudSnapshot) }
            return
        }
        apply(snapshot)
    }

    /// يطبّق لقطة مستعادة (من Firestore أو iCloud) محلياً ويعتمد وقتها كآخر تعديل.
    private func apply(_ snapshot: CloudSnapshot) {
        homeModel.replaceAll(items: snapshot.items, medications: snapshot.medications)
        caregiverModel.replaceAll(snapshot.caregivers)
        if let profile = snapshot.profile { profileModel.save(profile) }
        if let zone = snapshot.safeZone { safeZoneMonitor.saveZone(zone) }
        // الإعدادات تتبع الحساب لا الجهاز: الإشعارات والنغمة والمظهر وغيرها.
        if let settings = snapshot.settings { settingsModel.settings = settings }
        // ما طُبّق يصبح الحالة المحلية المعتمدة بوقت لقطته، لا بوقت التطبيق الآن.
        lastLocalChangeAt = snapshot.updatedAt.timeIntervalSince1970
    }

    /// يستعيد لقطة السحاب ويطبّقها محلياً إن كانت أحدث من آخر تعديل محلي؛ وإلا يرفع البيانات المحلية.
    ///
    /// بذلك لا تضيع تعديلات أُجريت دون اتصال أو قبل تسجيل الدخول، ولا تُستبدل عند كل تشغيل بلقطة أقدم.
    /// عند الدخول بحساب مختلف عن مالك البيانات المحلية تُعتمد لقطة السحاب كما كانت تُعتمد سابقاً.
    private func restoreFromCloud(uid: String) async {
        guard cloudSync.isAvailable else { return }
        // بيانات الضيف التجريبية لا تُرفع أبداً ولا تُعدّ تعديلاً محلياً يفوق لقطة السحاب.
        stripDemoData()
        let localOwnerMatches = lastLocalOwnerUID.isEmpty || lastLocalOwnerUID == uid
        let localHasData = !homeModel.items.isEmpty || !caregiverModel.caregivers.isEmpty || profileModel.profile != nil
        defer { lastLocalOwnerUID = uid }

        guard let snapshot = await cloudSync.download(uid: uid) else {
            await cloudSync.upload(currentSnapshot, uid: uid)
            return
        }
        let localIsNewer = localOwnerMatches && localHasData && lastLocalChangeAt > snapshot.updatedAt.timeIntervalSince1970
        // لقطة سحابية فارغة (رُفعت بالخطأ بعد فشل قراءة محلي) لا تُطبَّق أبداً فوق بيانات محلية موجودة.
        let cloudIsEmpty = snapshot.items.isEmpty && snapshot.medications.isEmpty
        if localIsNewer || (cloudIsEmpty && localHasData && localOwnerMatches) {

            await cloudSync.upload(currentSnapshot, uid: uid)
            return
        }
        apply(snapshot)
        // لقطات السحاب القديمة قد تحمل البيانات التجريبية؛ تُنظَّف مرة واحدة ثم تُرفع النسخة النظيفة.
        homeModel.purgeSampleDataIfNeeded(flagKey: "jorah.reminders.samplesPurged.cloud")
        caregiverModel.purgeSampleDataIfNeeded(flagKey: "jorah.caregivers.samplesPurged.cloud")
    }

    /// التطبيق الكامل، مع شريط علوي للعودة إلى شاشة المريض عندما يكون وضع الزهايمر مفعّلاً.
    private func fullApp(displayName: String, showsReturnBanner: Bool) -> some View {
        VStack(spacing: 0) {
            if showsReturnBanner {
                CaregiverViewBanner {
                    withAnimation(.easeInOut(duration: 0.35)) { isCaregiverViewActive = false }
                }
            }
            MainTabView(
                userName: displayName,
                auth: auth,
                profileModel: profileModel,
                settingsModel: settingsModel,
                model: homeModel,
                caregiverModel: caregiverModel,
                safeZoneMonitor: safeZoneMonitor,
                returnHomeMedia: returnHomeMedia,
                insightsAgent: insightsAgent,
                onActivateSimplifiedMode: {
                    withAnimation(.easeInOut(duration: 0.35)) { isCaregiverViewActive = false }
                    profileModel.update {
                        $0.isAlzheimerModeEnabled = true
                        $0.prefersLightInterface = true
                    }
                }
            )
        }
    }
}

/// ما تعتمد عليه مزامنة التقويم؛ يُقارن لإعادة المزامنة عند أي تغيير فقط.
private struct CalendarSyncKey: Equatable {
    var apple: Bool
    var google: Bool
    var appointments: [ReminderItem]
}

/// شريط يذكّر مقدم الرعاية بأنه في التطبيق الكامل ويعيده إلى شاشة المريض.
private struct CaregiverViewBanner: View {
    let onReturn: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.2.fill")
                .font(.subheadline.weight(.semibold))
            Text("وضع مقدم الرعاية")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Button {
                onReturn()
            } label: {
                Label("شاشة المريض", systemImage: "arrow.uturn.backward")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(Color.white.opacity(0.2), in: Capsule())
            }
            .buttonStyle(.pressable)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, JorahMetrics.screenMargin)
        .frame(height: 40)
        .background(JorahColor.success)
    }
}

#Preview {
    ContentView()
}

#Playground {
    _ = 1 + 2
}
