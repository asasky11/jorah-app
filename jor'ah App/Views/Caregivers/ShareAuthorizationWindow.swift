import SwiftUI

/// صفحة المشاركة والتفويض التي تظهر بعد التحقق من رمز الربط وقبل تسجيله:
/// تعرض للشريك ما سيُشارك معه من بيانات المريض وما يبقى خاصاً به، وتتيح له تحديد ما يفوّض به
/// المريضَ من بياناته هو (اسمه وبريده)، ثم تطلب موافقته الصريحة قبل إتمام الربط.
struct ShareAuthorizationPage: View {
    let invite: ResolvedInvite
    /// بريد حساب الشريك إن وُجد؛ يقرر هنا هل يظهر للمريض.
    let followerEmail: String?
    /// يُتمّ الربط بالاسم الظاهر وقرار مشاركة البريد؛ يعيد رسالة خطأ عند الفشل أو لا شيء عند النجاح.
    let onConfirm: (_ displayName: String, _ shareEmail: Bool) async -> String?
    /// العودة إلى خطوة إدخال الرمز.
    let onBack: () -> Void
    let onDismiss: () -> Void

    @State private var displayName: String
    @State private var shareEmail = false
    @State private var hasAgreed = false
    @State private var isLinking = false
    @State private var errorMessage: String?

    init(
        invite: ResolvedInvite,
        followerName: String,
        followerEmail: String?,
        onConfirm: @escaping (_ displayName: String, _ shareEmail: Bool) async -> String?,
        onBack: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.invite = invite
        self.followerEmail = followerEmail
        self.onConfirm = onConfirm
        self.onBack = onBack
        self.onDismiss = onDismiss
        _displayName = State(initialValue: followerName)
    }

    private var trimmedName: String { displayName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canConfirm: Bool { hasAgreed && !trimmedName.isEmpty && !isLinking }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                navigationHeader

                ScrollView {
                    VStack(spacing: 18) {
                        patientHeader

                        AuthorizationList(
                            title: "ما الذي سيُشارك معك",
                            symbolName: "checkmark.shield.fill",
                            tint: JorahColor.success,
                            items: SharedDataItem.shared
                        )

                        AuthorizationList(
                            title: "ما يبقى خاصاً بالمريض",
                            symbolName: "lock.shield.fill",
                            tint: JorahColor.textSecondary,
                            items: SharedDataItem.private
                        )

                        identitySection

                        consentRow
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.top, 18)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionFooter
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: - الأقسام

    private var navigationHeader: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Label("تغيير الرمز", systemImage: "chevron.backward")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
            .disabled(isLinking)

            Spacer(minLength: 4)

            Text("مراجعة المشاركة")
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)

            Spacer(minLength: 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                    .background(Color.primary.opacity(0.07), in: Circle())
            }
            .accessibilityLabel("إلغاء طلب الربط")
            .disabled(isLinking)
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.top, 6)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }

    private var actionFooter: some View {
        VStack(spacing: 8) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.alert)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            PrimaryButton(
                title: isLinking ? "جارٍ ربط الحساب…" : "أوافق وأربط الحساب",
                symbolName: isLinking ? "hourglass" : "link",
                tint: JorahColor.success,
                height: 54
            ) {
                confirm()
            }
            .disabled(!canConfirm)

            Text("لن يبدأ الربط أو عرض البيانات إلا بعد موافقتك.")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    /// من يدعو، وما الرمز المستخدم، وحتى متى يصلح.
    private var patientHeader: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(JorahColor.success.opacity(0.12))
                    .frame(width: 88, height: 88)
                CaregiverAvatar(initial: String(invite.patientName.prefix(1)), isActive: true, size: 68)
            }

            VStack(spacing: 6) {
                Text("\(invite.patientName) يدعوك لمشاركة الرعاية")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("راجع التفاصيل واختر ما توافق على مشاركته قبل ربط الحساب.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Label(invite.role.title, systemImage: invite.role.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.success)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(JorahColor.success.opacity(0.12), in: Capsule())

            if let expiresAt = invite.expiresAt {
                Label {
                    Text("صالح لمرة واحدة حتى \(Text(expiresAt, format: .dateTime.weekday(.wide).hour().minute()))")
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .glassCard(cornerRadius: JorahMetrics.cardCornerRadius)
    }

    /// ما يفوّض به الشريك المريضَ من بياناته هو: الاسم الذي سيظهر له، وهل يرى بريده.
    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("ما يراه \(invite.patientName) عنك", systemImage: "person.text.rectangle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "person.fill")
                        .foregroundStyle(JorahColor.primary)
                        .frame(width: 24)
                    TextField("اسمك كما سيظهر للمريض", text: $displayName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .foregroundStyle(JorahColor.textPrimary)
                        .adaptiveTextDirection(for: displayName)
                        .onChange(of: displayName) { _, newValue in
                            // قواعد السحاب تقبل ٨٠ حرفاً كحد أقصى للاسم.
                            if newValue.count > 80 { displayName = String(newValue.prefix(80)) }
                            errorMessage = nil
                        }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)

                if let followerEmail, !followerEmail.isEmpty {
                    FormDivider()
                    Toggle(isOn: $shareEmail) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("إظهار بريدي للمريض")
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textPrimary)
                            Text(followerEmail)
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    .tint(JorahColor.success)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    Text("اختياري؛ لن يظهر بريدك للمريض ما لم تفعّل هذا الخيار.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

            Text("الصلاحية الممنوحة لك: \(invite.role.title). يستطيع المريض إلغاء الربط في أي وقت.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// الموافقة الصريحة؛ زر الربط لا يعمل قبلها.
    private var consentRow: some View {
        Button {
            withAnimation(.spring(duration: 0.2)) { hasAgreed.toggle() }
            errorMessage = nil
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: hasAgreed ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(hasAgreed ? JorahColor.success : JorahColor.textSecondary)
                Text("أوافق على استخدام هذه البيانات لرعاية \(invite.patientName) فقط، وعدم مشاركتها مع أي طرف آخر.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .strokeBorder(hasAgreed ? JorahColor.success : Color.primary.opacity(0.2), lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("الموافقة على شروط المشاركة")
        .accessibilityValue(hasAgreed ? "موافق" : "غير موافق")
    }

    private func confirm() {
        guard canConfirm else { return }
        isLinking = true
        errorMessage = nil
        Task {
            let failure = await onConfirm(trimmedName, shareEmail)
            isLinking = false
            if let failure { errorMessage = failure }
        }
    }
}

// MARK: - بنود المشاركة

/// بند في قوائم المشاركة: ما يُشارك مع الشريك، أو ما يبقى خاصاً بالمريض.
private struct SharedDataItem: Identifiable {
    let symbolName: String
    let title: String
    var detail: String? = nil

    var id: String { title }

    /// ما يصل إلى الشريك بعد الربط، بحسب مسارات `users/{uid}/care` و`location` و`health` في قواعد السحاب.
    static let shared: [SharedDataItem] = [
        SharedDataItem(symbolName: "pills.fill", title: "جرعات اليوم وحالتها", detail: "ما أُخذ وما تأخر، دون المرفقات أو التقارير."),
        SharedDataItem(symbolName: "calendar.badge.clock", title: "المواعيد الطبية القادمة", detail: "خلال الأسبوعين القادمين فقط."),
        SharedDataItem(symbolName: "location.fill.viewfinder", title: "موقعه المباشر وتنبيهات النطاق الآمن", detail: "إن فعّل المريض مشاركة موقعه من إعداداته."),
        SharedDataItem(symbolName: "heart.text.square.fill", title: "ملخص مؤشراته من الساعة", detail: "النبض والأكسجين والنوم، إن فعّل المشاركة الصحية.")
    ]

    /// ما لا يُشارك أبداً؛ يبقى في لقطة المالك الخاصة.
    static let `private`: [SharedDataItem] = [
        SharedDataItem(symbolName: "doc.text.fill", title: "الملف الطبي الكامل والمرفقات"),
        SharedDataItem(symbolName: "person.2.slash.fill", title: "قائمة شركائه الآخرين وإعداداته")
    ]
}

/// قائمة بنود بعنوان وأيقونة، بأسلوب بطاقات النماذج في التطبيق.
private struct AuthorizationList: View {
    let title: String
    let symbolName: String
    let tint: Color
    let items: [SharedDataItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: item.symbolName)
                            .font(.body)
                            .foregroundStyle(tint)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textPrimary)
                            if let detail = item.detail {
                                Text(detail)
                                    .font(.footnote)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)
                    if index < items.count - 1 { FormDivider() }
                }
            }
            .padding(.horizontal, 12)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
    }
}

#Preview {
    ShareAuthorizationPage(
        invite: ResolvedInvite(code: "ABC123", patientUID: "patient", patientName: "عبدالله", role: .viewOnly, expiresAt: .now.addingTimeInterval(10 * 60)),
        followerName: "خالد",
        followerEmail: "khalid@example.com",
        onConfirm: { _, _ in nil },
        onBack: {},
        onDismiss: {}
    )
    .environment(\.locale, Locale(identifier: "ar"))
}
