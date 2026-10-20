import SwiftUI

/// شاشة إدارة المشاركة وشريك الرعاية: ربط حساب المريض بعائلته،
/// دعوة الأقارب برمز QR أو رابط، وتحديد صلاحيات وتنبيهات كل شريك.
struct CaregiverSyncView: View {
    let model: CaregiverModel
    /// اسم المستخدم الحالي (المريض عند الدعوة، أو الشريك عند الانضمام).
    let patientName: String
    /// معرّف الحساب السحابي للمستخدم الحالي؛ لازم لتسجيل رمز الدعوة وللانضمام كشريك.
    var cloudUID: String? = nil
    /// بريد الحساب السحابي للمستخدم الحالي؛ يُسجَّل مع الانضمام كشريك ليتعرف عليه المريض.
    var cloudEmail: String? = nil
    /// هل مشاركة الموقع مفعّلة في الإعدادات؟
    var isLocationSharingEnabled = true
    /// يشغّل مشاركة الموقع أو يوقفها (الإعداد نفسه في الإعدادات ← الخصوصية).
    var onSetLocationSharing: ((Bool) -> Void)? = nil

    @Environment(LocationShareService.self) private var locationShare: LocationShareService?
    @Environment(PatientLinkModel.self) private var patientLink: PatientLinkModel?
    @Environment(CareFeedStore.self) private var careFeedStore: CareFeedStore?
    @Environment(CareFeedService.self) private var careFeedService: CareFeedService?

    @State private var isShowingInvite = false

    @State private var editingCaregiver: Caregiver?
    @State private var isAddingCaregiver = false
    @State private var isJoiningPatient = false
    /// الربط العكسي: الشريك يعرض رمزه، والمريض يمسح رمز قريبه.
    @State private var isShowingMyCode = false
    @State private var isScanningCaregiverCode = false

    /// الرمز لا يعمل على هاتف القريب دون حساب سحابي للمريض؛ يُنبَّه قبل عرضه.
    @State private var isShowingSignInRequired = false
    @State private var inviteError: String?
    @State private var composeWindow: CareComposeWindow?

    /// أدوات الإرسال لسجل العائلة من هاتف المريض، متاحة فقط بحساب سحابي.
    private var feedComposer: CareFeedComposer? {
        guard let cloudUID, let careFeedStore, let careFeedService, careFeedService.isAvailable else { return nil }
        return CareFeedComposer(patientUID: cloudUID, authorUID: cloudUID, authorName: patientName, service: careFeedService, store: careFeedStore)
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    SyncStatusCard(activeCount: model.activeCount, totalCount: model.caregivers.count)

                    InviteCard(
                        onShowCode: { showInvite(role: .viewOnly) },
                        onAddManually: { isAddingCaregiver = true },
                        onScanCaregiverCode: cloudUID == nil ? nil : { isScanningCaregiverCode = true }
                    )


                    LocationSharingCard(
                        isEnabled: isLocationSharingEnabled,
                        isAvailable: locationShare?.isAvailable ?? false,
                        hasCloudAccount: cloudUID != nil,
                        statusText: locationShare?.statusText ?? "",
                        onToggle: onSetLocationSharing
                    )

                    FollowPatientCard(
                        patients: patientLink?.patients ?? [],
                        onJoin: { isJoiningPatient = true },
                        onShowMyCode: cloudUID == nil ? nil : { isShowingMyCode = true }
                    )


                    PartnersSection(caregivers: model.caregivers) { caregiver in
                        editingCaregiver = caregiver
                    }

                    // سجل العائلة على هاتف المريض: ما وصل من الشركاء (توثيق، ملاحظات، مرافقة) وتأكيداته.
                    if let cloudUID, let careFeedStore, feedComposer != nil {
                        CareFeedCard(events: careFeedStore.events(for: cloudUID)) { composeWindow = $0 }
                    }
                }

                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("شركاء الرعاية")
        .toolbarTitleDisplayMode(.inline)
        .alert("سجّل الدخول أولاً", isPresented: $isShowingSignInRequired) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("لإنشاء رمز ربط يتعرف عليه تطبيق جرعة على هاتف قريبك، سجّل الدخول بحساب Google أو Apple أو البريد من شاشة «ملفي».")
        }
        .alert("تعذّر إنشاء رابط الدعوة", isPresented: Binding(
            get: { inviteError != nil },
            set: { if !$0 { inviteError = nil } }
        )) {
            Button("حسناً", role: .cancel) { inviteError = nil }
        } message: {
            Text(inviteError ?? "")
        }
        .careComposeWindows($composeWindow, composer: feedComposer)
        .centeredModal(isPresented: $isShowingInvite) {
            if let invite = model.currentInvite {
                ShareAndLinkWindow(
                    invite: invite,
                    patientName: patientName,
                    onRoleChange: { role in showInvite(role: role) },
                    onDismiss: { isShowingInvite = false }
                )
            }
        }
        // إضافة شخص شاشة كاملة بالدفع الجانبي (البحث وجهات الاتصال والاقتراحات).
        .navigationDestination(isPresented: $isAddingCaregiver) {
            AddPartnerView(model: model, cloudUID: cloudUID, patientName: patientName)
        }
        .centeredModal(item: $editingCaregiver) { caregiver in
            CaregiverEditorWindow(
                existing: caregiver,
                onSave: { updated in
                    model.update(updated)
                    // مزامنة تفضيلات التنبيه إلى مستند الشريك العام ليقرأها جهازه بنفسه.
                    if let cloudUID, let followerUID = updated.followerUID {
                        Task { await locationShare?.updateFollowerNotifications(patientUID: cloudUID, followerUID: followerUID, notifications: updated.notifications) }
                    }
                    editingCaregiver = nil
                },
                onRemove: {
                    model.remove(caregiver.id)
                    if let cloudUID, let followerUID = caregiver.followerUID {
                        Task { await locationShare?.removeFollower(patientUID: cloudUID, followerUID: followerUID) }
                    }
                    editingCaregiver = nil
                },
                onDismiss: { editingCaregiver = nil }
            )
        }
        .centeredModal(isPresented: $isShowingMyCode) {
            CaregiverCodeWindow(
                caregiverUID: cloudUID,
                caregiverName: patientName,
                onLinked: { patient in patientLink?.link(patient) },
                onDismiss: { isShowingMyCode = false }
            )
        }
        .centeredModal(isPresented: $isScanningCaregiverCode) {
            ScanCaregiverCodeWindow(
                patientUID: cloudUID,
                patientName: patientName,
                onAccepted: { accepted in
                    // يُضاف الشريك نشطاً فوراً؛ إن كان موجوداً بالاسم تُحدَّث بطاقته بمعرّفه السحابي.
                    if let existing = model.caregivers.first(where: { $0.followerUID == accepted.caregiverUID || $0.name == accepted.caregiverName }) {
                        var updated = existing
                        updated.followerUID = accepted.caregiverUID
                        updated.status = .active
                        model.update(updated)
                    } else {
                        model.add(Caregiver(name: accepted.caregiverName, relation: .relative, status: .active, followerUID: accepted.caregiverUID))
                    }
                },
                onDismiss: { isScanningCaregiverCode = false }
            )
        }
        .centeredModal(isPresented: $isJoiningPatient) {

            JoinPatientWindow(
                followerUID: cloudUID,
                followerName: patientName,
                followerEmail: cloudEmail,
                onLinked: { patient in
                    patientLink?.link(patient)
                    isJoiningPatient = false
                },
                onDismiss: { isJoiningPatient = false }
            )
        }
        .tint(JorahColor.tint)
    }

    /// ينشئ رمز ربط بالصلاحية المطلوبة (أو يعيد الحالي إن طابقها) ويسجّله سحابياً، ثم يعرض نافذة المشاركة.
    /// يُستدعى عند فتح «رمز الربط» أول مرة، وعند تغيير الصلاحية من داخل نافذة المشاركة.
    private func showInvite(role: CaregiverRole) {
        // الرمز يُحل على هاتف القريب من السحاب؛ بلا حساب سحابي لن يتعرف عليه التطبيق هناك.
        guard let cloudUID, let locationShare, locationShare.isAvailable else {
            isShowingSignInRequired = true
            return
        }
        let invite = model.createInvite(role: role)
        Task {
            do {
                try await locationShare.registerInvite(invite, patientUID: cloudUID, patientName: patientName)
                isShowingInvite = true
            } catch {
                inviteError = error.localizedDescription
            }
        }
    }
}

// MARK: - مشاركة الموقع

/// بطاقة جهة المريض: حالة الإرسال التلقائي لموقعه إلى الشركاء المرتبطين.
private struct LocationSharingCard: View {
    let isEnabled: Bool
    let isAvailable: Bool
    let hasCloudAccount: Bool
    let statusText: String
    /// فارغ عند عرض الحالة فقط دون إمكانية التبديل.
    let onToggle: ((Bool) -> Void)?

    @State private var isConfirmingStop = false

    private var state: (title: String, detail: String, tint: Color) {
        if !isEnabled {
            return ("متوقفة", onToggle == nil
                    ? "فعّل «مشاركة موقعي مع شركاء الرعاية» من الإعدادات ← الخصوصية."
                    : "لا يصل موقعك لأي شريك، ويرى شركاؤك أنك أوقفت المشاركة.", JorahColor.textSecondary)
        }
        if !isAvailable {
            return ("غير متاحة", "المشاركة السحابية غير متاحة حالياً على هذا الجهاز.", JorahColor.warning)
        }
        if !hasCloudAccount {
            return ("تتطلب حساباً", "سجّل الدخول بحساب Google أو Apple أو البريد ليصل موقعك إلى شركائك.", JorahColor.warning)
        }
        return ("تعمل تلقائياً", "\(statusText). يصل موقعك إلى كل شريك ربط حسابه برمزك، وفوراً عند الخروج من النطاق الآمن.", JorahColor.success)
    }

    var body: some View {
        FormCard(title: "مشاركة موقعي", symbolName: "location.fill.viewfinder", tint: JorahColor.success) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isEnabled && isAvailable && hasCloudAccount ? "dot.radiowaves.left.and.right" : "location.slash")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(state.tint, in: Circle())
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(state.detail)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if onToggle != nil {
                    Toggle("مشاركة موقعي", isOn: Binding(
                        get: { isEnabled },
                        set: { newValue in
                            // الإيقاف يحذف آخر موقع منشور، فيُؤكَّد أولاً؛ التشغيل فوري.
                            if newValue { onToggle?(true) } else { isConfirmingStop = true }
                        }
                    ))
                    .labelsHidden()
                    .tint(JorahColor.success)
                }
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .animation(.spring(duration: 0.3), value: isEnabled)
        }
        .alert("إيقاف مشاركة الموقع؟", isPresented: $isConfirmingStop) {
            Button("إيقاف", role: .destructive) { onToggle?(false) }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيُحذف آخر موقع أرسلته، ولن يصل موقعك ولا تنبيهات خروجك من النطاق الآمن إلى شركائك عبر التطبيق حتى تعيد التفعيل.")
        }
    }
}

/// بطاقة جهة الشريك: الانضمام برمز مريض جديد، وفتح شاشة موقع أي مريض مرتبط حالياً (يمكن متابعة أكثر من مريض).
private struct FollowPatientCard: View {
    let patients: [LinkedPatient]
    let onJoin: () -> Void
    /// الربط العكسي: عرض رمز الشريك ليمسحه المريض.
    var onShowMyCode: (() -> Void)? = nil


    var body: some View {
        FormCard(title: "متابعة مريض", symbolName: "figure.walk.motion", tint: JorahColor.appointment) {
            if patients.isEmpty {
                Text("هل أنت قريب أو مقدم رعاية؟ أدخل رمز الربط من هاتف المريض ليصلك موقعه تلقائياً.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            } else {
                VStack(spacing: 8) {
                    ForEach(patients) { patient in
                        NavigationLink(value: ProfileRoute.patientLocation(uid: patient.uid)) {
                            HStack(spacing: 12) {
                                CaregiverAvatar(initial: String(patient.name.prefix(1)), isActive: true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("موقع \(patient.name)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                    Text("يصلك موقعه تلقائياً وتنبيه فوري عند خروجه من النطاق الآمن.")
                                        .font(.caption)
                                        .foregroundStyle(JorahColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.left")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            .padding(12)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.bottom, 12)
            }
            PrimaryButton(
                title: patients.isEmpty ? "الانضمام برمز الربط" : "متابعة مريض آخر برمز جديد",
                symbolName: "person.badge.key",
                tint: JorahColor.appointment,
                height: 48
            ) {
                onJoin()
            }
            if let onShowMyCode {
                Button(action: onShowMyCode) {
                    Label("أو اعرض رمزي ليمسحه المريض", systemImage: "qrcode")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.appointment)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
                .padding(.top, 4)
            }
        }
    }
}


// MARK: - حالة المزامنة

/// بطاقة علوية تشرح فكرة الرعاية المشتركة وتعرض عدد الشركاء النشطين.
private struct SyncStatusCard: View {
    let activeCount: Int
    let totalCount: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "person.2.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(JorahColor.success, in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("الرعاية المشتركة")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(totalCount == 0
                     ? "اربط حسابك بقريب ليتابع جرعاتك ومواعيدك عن بُعد."
                     : "\(activeCount) من \(totalCount) شركاء نشطون، والبيانات تتزامن فورياً.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

// MARK: - الدعوة

/// بطاقة الدعوة: رمز ربط QR أو إضافة شخص يدوياً.
private struct InviteCard: View {
    let onShowCode: () -> Void
    let onAddManually: () -> Void
    /// الربط العكسي: المريض يمسح رمز قريبه بدل أن يعرض رمزه.
    var onScanCaregiverCode: (() -> Void)? = nil


    var body: some View {
        FormCard(title: "دعوة قريب", symbolName: "link.badge.plus", tint: JorahColor.tint) {
            Text("يمسح قريبك رمز QR من تطبيق جرعة على هاتفه، أو ترسل له رابط الدعوة. الرمز صالح لعشر دقائق ولمرة واحدة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)

            HStack(spacing: 10) {
                PrimaryButton(title: "رمز الربط", symbolName: "qrcode", tint: JorahColor.success, height: 48) {
                    onShowCode()
                }
                Button {
                    onAddManually()
                } label: {
                    Label("إضافة شخص", systemImage: "person.badge.plus")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
            if let onScanCaregiverCode {
                Button(action: onScanCaregiverCode) {
                    Label("أو امسح رمز القريب من هاتفه", systemImage: "qrcode.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.appointment)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
                .padding(.top, 4)
            }

        }
    }
}

// MARK: - الشركاء

/// قائمة الشركاء النشطين وبانتظار القبول.
private struct PartnersSection: View {
    let caregivers: [Caregiver]
    let onSelect: (Caregiver) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.appointment)
                    .frame(width: 28, height: 28)
                    .background(JorahColor.appointment.opacity(0.14), in: Circle())
                Text("الشركاء")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if !caregivers.isEmpty {
                    Text("\(caregivers.count)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.appointment)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(JorahColor.appointment.opacity(0.14), in: Capsule())
                }
            }

            if caregivers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "person.2.slash")
                        .font(.title2)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text("لا يوجد شركاء بعد")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("أنشئ رمز ربط أو أضف شخصاً لتبدأ الرعاية المشتركة.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                VStack(spacing: 10) {
                    ForEach(caregivers) { caregiver in
                        PartnerRow(caregiver: caregiver) { onSelect(caregiver) }
                    }
                }
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// صف شريك واحد: صورة رمزية، الاسم والقرابة والصلاحية، وشارة الحالة.
private struct PartnerRow: View {
    let caregiver: Caregiver
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                CaregiverAvatar(initial: caregiver.initial, isActive: caregiver.status == .active)

                VStack(alignment: .leading, spacing: 3) {
                    Text(caregiver.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    HStack(spacing: 4) {
                        Text(caregiver.relation.title)
                        Text("•")
                        Image(systemName: caregiver.role.symbolName)
                            .font(.caption2)
                        Text(caregiver.role.shortTitle)
                    }
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                }

                Spacer(minLength: 4)

                CaregiverStatusChip(status: caregiver.status)

                Image(systemName: "chevron.left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يفتح صلاحيات الشريك وتنبيهاته")
    }
}

/// الحرف الأول في دائرة؛ النشط بالأخضر وبانتظار القبول بالخردلي.
struct CaregiverAvatar: View {
    let initial: String
    let isActive: Bool
    var size: CGFloat = 44

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(isActive ? JorahColor.success : JorahColor.warning, in: Circle())
    }
}

/// شارة الحالة: نشط / بانتظار القبول.
struct CaregiverStatusChip: View {
    let status: CaregiverStatus

    var body: some View {
        let isActive = status == .active
        Text(isActive ? "نشط" : "بانتظار القبول")
            .font(.caption2.weight(.bold))
            .foregroundStyle(isActive ? JorahColor.success : JorahColor.warning)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((isActive ? JorahColor.success : JorahColor.warning).opacity(0.14), in: Capsule())
    }
}

#Preview("مع شركاء") {
    NavigationStack {
        CaregiverSyncView(model: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard), patientName: "عبدالله")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}

#Preview("بدون شركاء") {
    NavigationStack {
        CaregiverSyncView(model: CaregiverModel(defaults: UserDefaults(suiteName: "preview-empty") ?? .standard), patientName: "عبدالله")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.light)
}
