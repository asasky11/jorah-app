import SwiftUI
import Playgrounds

struct ContentView: View {
    /// تُعرض شاشة الترحيب مرة واحدة فقط عند أول تشغيل.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var auth = AuthModel()
    @State private var profileModel = ProfileModel()
    @State private var settingsModel = SettingsModel()
    @State private var homeModel = HomeModel(items: ReminderItem.sampleItems())
    @State private var caregiverModel = CaregiverModel()
    @State private var safeZoneMonitor = SafeZoneMonitor()
    @State private var insightsAgent = InsightsAgent()
    @State private var cloudSync = CloudSyncService()
    @Environment(\.scenePhase) private var scenePhase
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
            safeZone: safeZoneMonitor.zone
        )
    }
    /// في وضع الزهايمر: هل فتح مقدم الرعاية التطبيق الكامل مؤقتاً؟
    @State private var isCaregiverViewActive = false

    /// رقم المراقب الصحي الذي تُرسل إليه تنبيهات الخروج من النطاق.
    private var caregiverPhone: String {
        if let phone = profileModel.profile?.caregiverPhone, !phone.isEmpty { return phone }
        return caregiverModel.caregivers.first(where: { !$0.phone.isEmpty })?.phone ?? ""
    }

    /// المظهر المطبّق: تفضيل الإعدادات، وإلا الواجهة الفاتحة إن اختيرت في الملف الطبي، وإلا نمط النظام.
    private var colorScheme: ColorScheme? {
        switch settingsModel.settings.appearance {
        case .dark: return .dark
        case .light: return .light
        case .system: return profileModel.profile?.prefersLightInterface == true ? .light : nil
        }
    }

    var body: some View {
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
                            onOpenFullApp: { withAnimation(.easeInOut(duration: 0.35)) { isCaregiverViewActive = true } },
                            onDisableMode: {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    profileModel.update { $0.isAlzheimerModeEnabled = false }
                                    isCaregiverViewActive = false
                                }
                            }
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
        // مراقبة النطاق الآمن تعمل ما دام وضع الزهايمر مفعّلاً والنطاق محدداً.
        .onChange(of: profileModel.profile?.isAlzheimerModeEnabled ?? false, initial: true) { _, isEnabled in
            safeZoneMonitor.caregiverPhone = caregiverPhone
            if isEnabled { safeZoneMonitor.startMonitoring() } else { safeZoneMonitor.stopMonitoring() }
        }
        .onChange(of: caregiverPhone) { _, phone in
            safeZoneMonitor.caregiverPhone = phone
        }
        // المساعد الذكي يفحص البيانات كلما عاد التطبيق إلى المقدمة ويرسل إشعاراً عن أي خلل جديد.
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, auth.isSignedIn else { return }
            Task {
                await insightsAgent.runProactiveCheck(
                    home: homeModel,
                    monitor: safeZoneMonitor,
                    caregivers: caregiverModel,
                    profile: profileModel.profile,
                    isEnabled: settingsModel.settings.assistantNotifications
                )
            }
        }
        // عند الدخول بحساب سحابي تُستعاد آخر لقطة من Firestore (إن وُجدت) قبل أي رفع.
        .onChange(of: cloudUID, initial: true) { _, uid in
            guard let uid else { return }
            Task { await restoreFromCloud(uid: uid) }
        }
        // كل تغيير محلي يُرفع إلى السحاب بعد ثوانٍ من آخر تعديل.
        .onChange(of: homeModel.items) { scheduleCloudUpload() }
        .onChange(of: homeModel.medications) { scheduleCloudUpload() }
        .onChange(of: caregiverModel.caregivers) { scheduleCloudUpload() }
        .onChange(of: profileModel.profile) { scheduleCloudUpload() }
        .onChange(of: safeZoneMonitor.zone) { scheduleCloudUpload() }
        .environment(cloudSync)
        .preferredColorScheme(colorScheme)
        // الواجهة عربية أولاً: اتجاه من اليمين لليسار وتنسيق التواريخ بالعربية.
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
    }

    // MARK: - المزامنة السحابية

    private func scheduleCloudUpload() {
        guard let uid = cloudUID, cloudSync.isAvailable else { return }
        cloudSync.scheduleUpload(currentSnapshot, uid: uid)
    }

    /// يستعيد لقطة السحاب ويطبّقها محلياً؛ وإن لم توجد لقطة يرفع البيانات المحلية كأول نسخة.
    private func restoreFromCloud(uid: String) async {
        guard cloudSync.isAvailable else { return }
        guard let snapshot = await cloudSync.download(uid: uid) else {
            await cloudSync.upload(currentSnapshot, uid: uid)
            return
        }
        homeModel.replaceAll(items: snapshot.items, medications: snapshot.medications)
        caregiverModel.replaceAll(snapshot.caregivers)
        if let profile = snapshot.profile { profileModel.save(profile) }
        if let zone = snapshot.safeZone { safeZoneMonitor.saveZone(zone) }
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
                insightsAgent: insightsAgent
            )
        }
    }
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
