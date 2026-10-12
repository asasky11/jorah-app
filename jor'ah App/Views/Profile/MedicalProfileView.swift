import SwiftUI

/// شاشة «ملفي الطبي»: عرض الهوية الصحية المحفوظة (الصورة، الاسم، الفئة العمرية، الأمراض المزمنة،
/// نمط الرعاية) مع زر تعديل يفتح معالج الإعداد نفسه بوضع التعديل.
struct MedicalProfileView: View {
    let model: ProfileModel
    let fallbackName: String

    @State private var isEditing = false

    private var profile: MedicalProfile { model.profile ?? MedicalProfile(name: fallbackName) }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    IdentityCard(profile: profile, fallbackName: fallbackName)
                    ConditionsCard(conditions: profile.conditions, notes: profile.healthNotes)
                    CareModeCard(profile: profile, model: model)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: "تعديل الملف الطبي", symbolName: "pencil", height: 54, cornerRadius: 16) {
                    isEditing = true
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
        }
        .navigationTitle("ملفي الطبي")
        .toolbarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $isEditing) {
            ProfileSetupView(model: model, initialName: fallbackName, existing: profile)
        }
        .tint(JorahColor.tint)
    }
}

/// الصورة والاسم والفئة العمرية.
private struct IdentityCard: View {
    let profile: MedicalProfile
    let fallbackName: String

    var body: some View {
        HStack(spacing: 14) {
            ProfileAvatar(photoData: profile.photoData, size: 72)
            VStack(alignment: .leading, spacing: 6) {
                Text(profile.name.isEmpty ? fallbackName : profile.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                Label(profile.ageGroup.title, systemImage: "birthday.cake")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// الأمراض المزمنة كرقائق، والملاحظات الصحية.
private struct ConditionsCard: View {
    let conditions: Set<ChronicCondition>
    let notes: String

    private var ordered: [ChronicCondition] {
        ChronicCondition.allCases.filter { conditions.contains($0) }
    }

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        FormCard(title: "الحالة الصحية", symbolName: "heart.text.square.fill", tint: JorahColor.alert) {
            if ordered.isEmpty {
                Text("لم تُسجَّل أمراض مزمنة.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(ordered) { condition in
                        Label(condition.title, systemImage: condition.symbolName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(JorahColor.alert)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(JorahColor.alert.opacity(0.12), in: Capsule())
                    }
                }
                .padding(.vertical, 4)
            }

            FormDivider()

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "note.text")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text(notes.isEmpty ? "لا توجد ملاحظات صحية." : notes)
                    .font(.body)
                    .foregroundStyle(notes.isEmpty ? JorahColor.textSecondary : JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
        }
    }
}

/// نمط الرعاية: مفتاحا وضع الزهايمر والواجهة الفاتحة يُحفظان فوراً، ورقم مقدم الرعاية.
private struct CareModeCard: View {
    let profile: MedicalProfile
    let model: ProfileModel

    @State private var isConfirmingAlzheimer = false

    var body: some View {
        FormCard(title: "نمط الرعاية", symbolName: "hand.raised.fill", tint: JorahColor.tint) {
            Toggle(isOn: Binding(
                get: { profile.isAlzheimerModeEnabled },
                set: { isOn in
                    if isOn {
                        isConfirmingAlzheimer = true
                    } else {
                        model.update { $0.isAlzheimerModeEnabled = false }
                    }
                }
            )) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "brain.head.profile")
                        .font(.body)
                        .foregroundStyle(JorahColor.success)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("وضع رعاية الزهايمر")
                            .font(.body)
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(profile.isAlzheimerModeEnabled ? "مفعّل: تظهر شاشة المريض المبسّطة" : "واجهة بثلاثة عناصر كبيرة وربط بمقدم الرعاية")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)

            if profile.isAlzheimerModeEnabled {
                FormDivider()
                FormRow(symbolName: "phone", title: "مقدم الرعاية") {
                    Text(profile.caregiverPhone.isEmpty ? "لم يُحدد، عدّل الملف لإضافته" : profile.caregiverPhone)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(profile.caregiverPhone.isEmpty ? JorahColor.warning : JorahColor.textPrimary)
                }
            }

            FormDivider()

            Toggle(isOn: Binding(
                get: { profile.prefersLightInterface },
                set: { isOn in model.update { $0.prefersLightInterface = isOn } }
            )) {
                HStack(spacing: 10) {
                    Image(systemName: "sun.max.fill")
                        .font(.body)
                        .foregroundStyle(JorahColor.warning)
                        .frame(width: 24)
                    Text("واجهة فاتحة لكبار السن")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                }
            }
            .tint(JorahColor.warning)
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .disabled(profile.isAlzheimerModeEnabled)

            if profile.isAlzheimerModeEnabled {
                Text("وضع الزهايمر يستخدم الواجهة الفاتحة تلقائياً.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
        .animation(.spring(duration: 0.3), value: profile.isAlzheimerModeEnabled)
        .alert("تفعيل وضع الزهايمر؟", isPresented: $isConfirmingAlzheimer) {
            Button("تفعيل") {
                model.update {
                    $0.isAlzheimerModeEnabled = true
                    $0.prefersLightInterface = true
                }
            }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("ستتحول الواجهة فوراً إلى شاشة المريض المبسّطة. يمكن لمقدم الرعاية فتح التطبيق الكامل أو إيقاف الوضع من زر «لمقدم الرعاية».")
        }
    }
}

#Preview {
    let model = ProfileModel(defaults: UserDefaults(suiteName: "preview-profile") ?? .standard)
    let _ = model.save(MedicalProfile(name: "عبدالله", ageGroup: .over60, conditions: [.diabetes, .hypertension], healthNotes: "حساسية من البنسلين", isAlzheimerModeEnabled: true, caregiverPhone: "0551234567", prefersLightInterface: true))
    NavigationStack {
        MedicalProfileView(model: model, fallbackName: "عبدالله")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
