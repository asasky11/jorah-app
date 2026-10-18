import SwiftUI

/// وجهات التنقل داخل تبويب «ملفي».
enum ProfileRoute: Hashable {
    case caregivers
    case medicalProfile
    case settings
    case safeZone
    case insights
    /// موقع أحد المرضى المتابَعين (جهة شريك الرعاية المرتبط برمز)؛ يحمل معرّف ذلك المريض.
    case patientLocation(uid: String)
    /// موقعي الحالي على الخريطة مع المشاركة.
    case myLocation
    /// بيانات Apple Watch من تطبيق صحتي.
    case health
    /// الاختبارات المعرفية بنقاط لكل إجابة (خطر ما قبل السكري وغيره).
    case assessments
    /// بطاقة التعريف الطبية القابلة للمشاركة والطباعة.
    case medicalID
    /// تقرير حالة المريض للطبيب.
    case doctorReport

    /// تعديل بيانات الملف الطبي مباشرة (معالج الإعداد في وضع التعديل).
    case editProfile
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
    let returnHomeMedia: ReturnHomeMediaStore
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

    /// ارتباط هذا الجهاز بمريض (إن كان المستخدم شريك رعاية).
    @Environment(PatientLinkModel.self) private var patientLink: PatientLinkModel?

    @State private var path: [ProfileRoute] = []
    @State private var isConfirmingSignOut = false
    /// خدمة صحتي تعيش مع التبويب حتى تبقى القراءات بعد الرجوع من الشاشة.
    @Environment(HealthKitService.self) private var healthService
    /// سجل نتائج التقييمات الصحية.
    @State private var assessmentStore = AssessmentStore()

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        VStack(spacing: 14) {
                            HStack(spacing: 14) {
                                ProfileAvatar(photoData: profileModel.profile?.photoData, size: 56, photoURL: auth.account?.photoURL)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(userName)
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                    if let account = auth.account, let email = account.email, !email.isEmpty,
                                       account.provider == .google || account.provider == .apple {
                                        HStack(spacing: 5) {
                                            accountProviderIcon(account.provider)
                                            Text(email)
                                                .font(.caption)
                                                .foregroundStyle(JorahColor.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                    }
                                    Text(profileModel.profile?.ageGroup.title ?? "مريض • الحساب الرئيسي")
                                        .font(.footnote)
                                        .foregroundStyle(JorahColor.textSecondary)
                                }
                                Spacer()
                            }

                            // استعراض البيانات أو تعديلها مباشرة من أعلى الشاشة.
                            HStack(spacing: 10) {
                                NavigationLink(value: ProfileRoute.medicalProfile) {
                                    Label("استعراض بياناتي", systemImage: "person.text.rectangle")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(
                                            RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                                                .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                                        )
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.pressable)

                                NavigationLink(value: ProfileRoute.editProfile) {
                                    Label("تعديل بياناتي", systemImage: "pencil")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                        .padding(JorahMetrics.cardPadding)
                        .glassCard()

                        if auth.needsReauthentication {
                            ExpiredSessionBanner { auth.reauthenticate() }
                        }
                        if auth.account?.provider == .guest {

                            GuestDemoBanner { auth.signOut() }
                        }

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

                            NavigationLink(value: ProfileRoute.myLocation) {
                                HubRow(
                                    symbolName: "location.fill",
                                    title: "موقعي الآن",
                                    subtitle: "تحديد موقعك على الخريطة ومشاركته",
                                    tint: JorahColor.primary
                                )
                            }
                            .buttonStyle(.pressable)

                            ForEach(patientLink?.patients ?? []) { patient in
                                FormDivider().padding(.horizontal, 12)

                                NavigationLink(value: ProfileRoute.patientLocation(uid: patient.uid)) {
                                    HubRow(
                                        symbolName: "figure.walk.motion",
                                        title: "موقع \(patient.name)",
                                        subtitle: "يصلك تلقائياً مع تنبيه عند الخروج من النطاق",
                                        tint: JorahColor.appointment
                                    )
                                }
                                .buttonStyle(.pressable)
                            }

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

                            NavigationLink(value: ProfileRoute.medicalID) {
                                HubRow(
                                    symbolName: "person.text.rectangle.fill",
                                    title: "بطاقة التعريف الطبية",
                                    subtitle: "الاسم والأمراض والأدوية ورقم الطوارئ، للمشاركة والطباعة",
                                    tint: JorahColor.primary
                                )
                            }
                            .buttonStyle(.pressable)

                            FormDivider().padding(.horizontal, 12)

                            NavigationLink(value: ProfileRoute.doctorReport) {
                                HubRow(
                                    symbolName: "doc.text.fill",
                                    title: "تقرير الطبيب",
                                    subtitle: "ملخص الالتزام والأعراض والقياسات لعرضه على طبيبك، مع تصدير PDF",
                                    tint: JorahColor.success
                                )
                            }
                            .buttonStyle(.pressable)


                            if HealthKitService.isAvailable {
                                FormDivider().padding(.horizontal, 12)

                                NavigationLink(value: ProfileRoute.health) {
                                    HubRow(
                                        symbolName: "applewatch",
                                        title: "صحتي وApple Watch",
                                        subtitle: healthSubtitle,
                                        tint: Color(hex: 0xC2185B)
                                    )
                                }
                                .buttonStyle(.pressable)
                            }

                            FormDivider().padding(.horizontal, 12)

                            NavigationLink(value: ProfileRoute.assessments) {
                                HubRow(
                                    symbolName: "checklist.checked",
                                    title: "التقييمات الصحية",
                                    subtitle: assessmentsSubtitle,
                                    tint: JorahColor.primary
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
                    CaregiverSyncView(
                        model: caregiverModel,
                        patientName: userName,
                        cloudUID: auth.account?.firebaseUID,
                        cloudEmail: auth.account?.email,
                        isLocationSharingEnabled: settingsModel.settings.shareLocationWithCaregivers,
                        onSetLocationSharing: { settingsModel.settings.shareLocationWithCaregivers = $0 }
                    )
                case .myLocation:
                    MyLocationView(monitor: safeZoneMonitor, cloudUID: auth.account?.firebaseUID, userName: userName)
                case .patientLocation(let uid):
                    if let patient = patientLink?.patient(uid: uid) {
                        PatientLocationView(patient: patient, onUnlink: {
                            patientLink?.unlink(uid: uid)
                            path.removeAll { if case .patientLocation(let routeUID) = $0 { return routeUID == uid }; return false }
                        }, cloudUID: auth.account?.firebaseUID,
                        authorName: profileModel.profile?.name.isEmpty == false ? profileModel.profile?.name ?? userName : (auth.account?.displayName ?? userName),
                        authorPhotoData: profileModel.profile?.photoData)

                    } else {
                        ContentUnavailableView("لا يوجد مريض مرتبط", systemImage: "person.crop.circle.badge.questionmark")
                    }
                case .medicalProfile:
                    MedicalProfileView(model: profileModel, fallbackName: userName)
                case .editProfile:
                    ProfileSetupView(model: profileModel, initialName: userName, existing: profileModel.profile)
                case .settings:
                    SettingsView(settingsModel: settingsModel, profileModel: profileModel, auth: auth, home: home, caregivers: caregiverModel, safeZoneMonitor: safeZoneMonitor)
                case .safeZone:
                    SafeZoneSettingsView(monitor: safeZoneMonitor, caregiverPhone: caregiverPhone, caregiverName: caregiverName, mediaStore: returnHomeMedia)
                case .insights:
                    InsightsView(agent: insightsAgent, home: home, monitor: safeZoneMonitor, caregivers: caregiverModel, profile: profileModel.profile)
                case .health:
                    HealthDashboardView(health: healthService, settingsModel: settingsModel)
                case .assessments:
                    AssessmentsHubView(store: assessmentStore, home: home, profile: profileModel.profile)
                case .doctorReport:

                    DoctorReportView(
                        home: home,
                        profile: profileModel.profile,
                        fallbackName: userName,
                        assessmentStore: assessmentStore,
                        caregiverName: caregiverModel.caregivers.isEmpty ? nil : caregiverName,
                        cloudUID: auth.account?.firebaseUID
                    )


                case .medicalID:
                    MedicalIDCardScreen(data: MedicalIDData(
                        profile: profileModel.profile ?? MedicalProfile(name: userName),
                        medications: home.medications,
                        caregiverName: caregiverName,
                        caregiverPhone: caregiverPhone,
                        homeAddress: settingsModel.settings.homeAddress
                    ))
                }
            }
        }
        .onChange(of: path) {
            isDetailPresented = !path.isEmpty
        }
    }

    /// آخر نبض معروف إن وُجد، وإلا دعوة للربط.
    private var healthSubtitle: String {
        if let heartRate = healthService.snapshot.heartRate {
            return "آخر نبض \(Int(heartRate.value)) نبضة/دقيقة • النوم والأكسجين وتخطيط القلب"
        }
        return healthService.lastSyncDate == nil ? "اربط صحتي لعرض بيانات الساعة" : "نبض القلب، الأكسجين، النوم، تخطيط القلب"
    }

    /// آخر نتيجة اختبار إن وُجدت، وإلا دعوة للبدء.
    private var assessmentsSubtitle: String {
        if let latest = assessmentStore.results.first {
            return "آخر نتيجة: \(latest.bandTitle) (\(latest.score) من \(latest.maxScore))"
        }
        return "اختبار خطر ما قبل السكري بنقاط لكل إجابة"
    }

    private var medicalSubtitle: String {
        guard let profile = profileModel.profile else { return "لم يُستكمل بعد" }
        let count = profile.conditions.count
        if count == 0 { return "لا أمراض مزمنة مسجّلة" }
        return "\(count) حالة مزمنة" + (profile.isAlzheimerModeEnabled ? " • الوضع المبسّط مفعّل" : "")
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

/// شارة صغيرة لمزوّد الدخول (Google أو Apple) بجانب بريد الحساب في ترويسة «ملفي».
@ViewBuilder
private func accountProviderIcon(_ provider: AuthModel.Provider) -> some View {
    switch provider {
    case .google:
        GoogleLogo().frame(width: 14, height: 14)
    case .apple:
        Image(systemName: "applelogo")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(JorahColor.textSecondary)
    case .email, .guest:
        EmptyView()
    }
}

/// تنبيه وضع الضيف: البيانات تجريبية، مع زر الانتقال إلى تسجيل الدخول لحفظ البيانات الحقيقية.
private struct GuestDemoBanner: View {
    let onSignIn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("أنت في وضع الضيف ببيانات تجريبية", systemImage: "person.crop.circle.dashed")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.warning)
            Text("الجرعات والمواعيد والشركاء المعروضون أمثلة للاستكشاف. سجّل الدخول لتبدأ ببياناتك الحقيقية مع الحفظ السحابي ومشاركة الرعاية.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "تسجيل الدخول أو إنشاء حساب", symbolName: "person.badge.key", tint: JorahColor.warning, height: 44) {
                onSignIn()
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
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
        returnHomeMedia: ReturnHomeMediaStore(),
        insightsAgent: InsightsAgent(defaults: defaults),
        isDetailPresented: .constant(false)
    )
    .environment(HealthKitService(defaults: defaults))
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

/// تنبيه انتهاء الجلسة السحابية: الحساب محفوظ على الجهاز لكن Firebase لم يعد يعرفه، فتتوقف المزامنة والمشاركة حتى إعادة الدخول.
private struct ExpiredSessionBanner: View {
    let onReauthenticate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("انتهت جلسة حسابك السحابي", systemImage: "exclamationmark.icloud.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.alert)
            Text("بياناتك محفوظة على الجهاز، لكن المزامنة ومشاركة الرعاية وموقعك متوقفة حتى تعيد تسجيل الدخول بالحساب نفسه.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "إعادة تسجيل الدخول", symbolName: "arrow.clockwise", tint: JorahColor.alert, height: 44) { onReauthenticate() }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}
