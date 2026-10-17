import SwiftUI

// MARK: - الترحيب

/// نافذة شكر وترحيب تظهر مرة واحدة بعد إنشاء حساب جديد.
struct WelcomeWindow: View {
    let name: String
    let onDismiss: () -> Void

    private var greeting: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "شكراً لاستخدامك جرعة" : "شكراً لاستخدامك جرعة يا \(trimmed)"
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "أهلاً بك", onCancel: onDismiss)
            VStack(spacing: 16) {
                AppLogoView(size: 72)
                    .padding(.top, 4)
                Text(greeting)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("رفيقك اليومي لتذكّر الدواء والمواعيد، ومتابعة من تحب عن بُعد.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 10) {
                    FeedbackLine(symbolName: "pills.fill", tint: JorahColor.success, text: "أضف أدويتك وسيتعرف التطبيق على كل دواء من اسمه التجاري.")
                    FeedbackLine(symbolName: "person.2.fill", tint: JorahColor.appointment, text: "اربط قريباً برمز الربط ليتابع جرعاتك وموقعك.")
                    FeedbackLine(symbolName: "brain.head.profile", tint: JorahColor.warning, text: "الوضع المبسّط يبسّط الشاشة لثلاثة أزرار كبيرة، ويناسب الزهايمر وكبار السن والأمراض المزمنة.")
                }
                .padding(.top, 4)

                PrimaryButton(title: "ابدأ", symbolName: "arrow.left", tint: JorahColor.success, height: 50) {
                    onDismiss()
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

// MARK: - ما الجديد

/// نافذة «ما الجديد» بعد كل تحديث، ويمكن فتحها من الإعدادات.
struct WhatsNewWindow: View {
    let note: ReleaseNote
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "ما الجديد", onCancel: onDismiss)
            FitOrScroll {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        AppLogoView(size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.headline)
                                .font(.headline)
                                .foregroundStyle(JorahColor.textPrimary)
                            Text("الإصدار \(ReleaseNotes.currentBuildKey)")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer()
                    }

                    ForEach(note.items) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.symbolName)
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text(item.detail)
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    PrimaryButton(title: "رائع", symbolName: "checkmark", tint: JorahColor.primary, height: 50) {
                        onDismiss()
                    }
                    .padding(.top, 4)
                }
                .padding(JorahMetrics.screenMargin)
            }
        }
    }
}

// MARK: - شركاء الرعاية

/// تأكيد إضافة شريك: ما الذي حدث، ورمز الربط، وإرساله برسالة نصية أو مشاركته.
struct PartnerAddedWindow: View {
    let caregiver: Caregiver
    /// رمز الربط المُنشأ مع الدعوة (مع حساب سحابي فقط).
    let invite: InviteCode?
    let patientName: String
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    private var contactIsEmail: Bool { LocationShareService.partnerInviteKey(for: caregiver.phone) != nil }
    private var phoneDigits: String { contactIsEmail ? "" : PhoneDialer.normalizedDigits(caregiver.phone) }

    private var inviteMessage: String {
        guard let invite else { return "" }
        return "\(patientName.isEmpty ? "قريبك" : patientName) يدعوك لمشاركة رعايته في تطبيق جرعة.\nرمز الربط: \(invite.code)\nافتح جرعة ← ملفي ← شركاء الرعاية ← الانضمام برمز الربط، أو امسح الرابط: \(invite.link)"
    }

    private var explanation: String {
        if invite == nil {
            return "لتصل الدعوة فعلاً إلى \(caregiver.name)، سجّل الدخول بحساب سحابي ثم أرسل له رمز الربط من زر «رمز الربط». سيصلك إشعار فور قبوله."
        }
        if contactIsEmail {
            return "سيرى \(caregiver.name) دعوتك داخل تطبيق جرعة فور دخوله بالبريد \(caregiver.phone)، ثم يراجع بيانات المشاركة ويوافق قبل الربط. ويمكنك أيضاً إرسال الرابط له الآن."
        }
        return "أرسل رمز الربط إلى \(caregiver.name) برسالة نصية أو شاركه، وسيصلك إشعار فور قبوله الدعوة."
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تمت الإضافة", onCancel: onDismiss)
            FitOrScroll {
            VStack(spacing: 14) {
                CaregiverAvatar(initial: caregiver.initial, isActive: false, size: 64)
                Text("أُضيف \(caregiver.name) كشريك رعاية")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                CaregiverStatusChip(status: caregiver.status)

                if let invite {
                    InviteShareTabs(invite: invite)
                }

                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if invite != nil {
                    HStack(spacing: 10) {
                        if !phoneDigits.isEmpty,
                           let body = inviteMessage.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                           let url = URL(string: "sms:\(phoneDigits)&body=\(body)") {
                            Button {
                                openURL(url)
                            } label: {
                                Label("إرسال برسالة", systemImage: "message.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(JorahColor.success, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                            }
                            .buttonStyle(.pressable)
                        }
                        ShareLink(item: inviteMessage) {
                            Label("مشاركة", systemImage: "square.and.arrow.up")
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
                }

                PrimaryButton(title: "حسناً", symbolName: "checkmark", tint: JorahColor.primary, height: 50) {
                    onDismiss()
                }
            }
            .padding(JorahMetrics.screenMargin)
            }
        }
    }
}

/// دعوة واردة: مريض يريد مشاركة رعايته مع المستخدم الحالي (وصلت ببريده)، تُراجع قبل الموافقة أو تؤجّل.
struct IncomingInviteWindow: View {
    let invite: PartnerInvite
    /// يتحقق من الدعوة وينقل المستخدم إلى صفحة الموافقة؛ يعيد رسالة خطأ عند الفشل.
    let onReview: () async -> String?
    let onLater: () -> Void

    @State private var isReviewing = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "مراجعة دعوة رعاية", onCancel: onLater)
            VStack(spacing: 14) {
                CaregiverAvatar(initial: String(invite.patientName.prefix(1)), isActive: true, size: 72)
                Text("\(invite.patientName) يريد مشاركة رعايته معك")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                if !invite.relation.isEmpty {
                    Text("سجّلك بصفة: \(invite.relation)")
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Text("راجع البيانات التي ستتم مشاركتها والصلاحية الممنوحة لك. لن يُربط الحساب قبل موافقتك في الصفحة التالية.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.alert)
                        .multilineTextAlignment(.center)
                }
                PrimaryButton(title: isReviewing ? "جارٍ التحقق من الدعوة…" : "مراجعة المشاركة", symbolName: "checkmark.shield", tint: JorahColor.success, height: 52) {
                    isReviewing = true
                    Task {
                        errorMessage = await onReview()
                        isReviewing = false
                    }
                }
                .disabled(isReviewing)
                Button("لاحقاً") { onLater() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: JorahMetrics.minTouchTarget)
                    .disabled(isReviewing)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

/// إعلام المريض بأن شريكاً قبل الدعوة وربط حسابه.
struct FollowerJoinedWindow: View {
    let follower: FollowerRecord
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "قبول الدعوة", onCancel: onDismiss)
            VStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    CaregiverAvatar(initial: String(follower.name.prefix(1)), isActive: true, size: 72)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(JorahColor.success)
                        .background(Circle().fill(.white).padding(2))
                }
                Text("\(follower.name) وافق على متابعتك")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("أصبح يرى جرعاتك ومواعيدك وموقعك (حسب إعدادات الخصوصية لديك) في تطبيق جرعة على هاتفه.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(follower.joinedAt, format: .dateTime.weekday(.wide).hour().minute())
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                PrimaryButton(title: "رائع", symbolName: "hand.thumbsup.fill", tint: JorahColor.success, height: 50) {
                    onDismiss()
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

// MARK: - عناصر مشتركة

private struct FeedbackLine: View {
    let symbolName: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

#Preview("ترحيب") {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            WelcomeWindow(name: "عبدالله", onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("ما الجديد") {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            WhatsNewWindow(note: ReleaseNotes.current, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
