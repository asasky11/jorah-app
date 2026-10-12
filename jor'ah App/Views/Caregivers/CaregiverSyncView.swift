import SwiftUI

/// شاشة إدارة المشاركة وشريك الرعاية: ربط حساب المريض بعائلته،
/// دعوة الأقارب برمز QR أو رابط، وتحديد صلاحيات وتنبيهات كل شريك.
struct CaregiverSyncView: View {
    let model: CaregiverModel
    let patientName: String

    @State private var isShowingInvite = false
    @State private var editingCaregiver: Caregiver?
    @State private var isAddingCaregiver = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    SyncStatusCard(activeCount: model.activeCount, totalCount: model.caregivers.count)

                    InviteCard(
                        onShowCode: {
                            model.createInvite()
                            isShowingInvite = true
                        },
                        onAddManually: { isAddingCaregiver = true }
                    )

                    PartnersSection(caregivers: model.caregivers) { caregiver in
                        editingCaregiver = caregiver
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
        .centeredModal(isPresented: $isShowingInvite) {
            if let invite = model.currentInvite {
                InviteWindow(invite: invite, patientName: patientName, onDismiss: { isShowingInvite = false })
            }
        }
        // إضافة شخص شاشة كاملة بالدفع الجانبي (البحث وجهات الاتصال والاقتراحات).
        .navigationDestination(isPresented: $isAddingCaregiver) {
            AddPartnerView(model: model)
        }
        .centeredModal(item: $editingCaregiver) { caregiver in
            CaregiverEditorWindow(
                existing: caregiver,
                onSave: { updated in
                    model.update(updated)
                    editingCaregiver = nil
                },
                onRemove: {
                    model.remove(caregiver.id)
                    editingCaregiver = nil
                },
                onDismiss: { editingCaregiver = nil }
            )
        }
        .tint(JorahColor.tint)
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

    var body: some View {
        FormCard(title: "دعوة قريب", symbolName: "link.badge.plus", tint: JorahColor.tint) {
            Text("يمسح قريبك رمز QR من تطبيق جرعة على هاتفه، أو ترسل له رابط الدعوة. الرمز صالح لمدة ٢٤ ساعة.")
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
        CaregiverSyncView(model: CaregiverModel(defaults: UserDefaults(suiteName: "preview-empty") ?? .standard, seedSamples: false), patientName: "عبدالله")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.light)
}
