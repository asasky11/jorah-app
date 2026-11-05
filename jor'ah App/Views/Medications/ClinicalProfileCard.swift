import SwiftUI

/// الملف السريري الصامت لدواء واحد، يُعرض لمقدم الرعاية في تفاصيل الدواء:
/// المادة الفعالة وفئتها، التوقيت الحيوي، الملاحظة السريرية، والتداخلات مع الأدوية الحالية.
struct ClinicalProfileCard: View {
    let info: MedicationInfo
    let otherMedicationNames: [String]

    /// يرتفع بعد اعتماد تعريف ذكي ليُعاد التحليل من الكتالوج المتعلَّم.
    @State private var catalogVersion = 0

    private var drug: NormalizedDrug {
        _ = catalogVersion
        return DrugCatalog.normalize(info.name)
    }

    private var interactions: [DrugInteraction] {
        _ = catalogVersion
        return DrugCatalog.interactions(of: info.name, with: otherMedicationNames)
    }

    var body: some View {
        FormCard(title: "التحليل الدوائي", symbolName: "waveform.path.ecg.rectangle", tint: JorahColor.primary) {
            if let entry = drug.entry {
                FormRow(symbolName: "atom", title: "المادة الفعالة") {
                    Text(drug.displayIngredient ?? entry.ingredient)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                }
                FormDivider()
                FormRow(symbolName: "square.stack.3d.up", title: "الفئة") {
                    Text(entry.drugClass.title)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                FormDivider()
                FormRow(symbolName: "clock.badge.checkmark", title: "التوقيت الأنسب") {
                    Text(entry.timing.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.success)
                }
                if let manufacturer = DrugManufacturers.manufacturer(for: info.name) {
                    FormDivider()
                    FormRow(symbolName: "building.2", title: "الشركة المصنّعة") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(manufacturer.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text("\(manufacturer.scope.title) · \(manufacturer.country)")
                                .font(.caption2)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                    }
                }
                if entry.isLearned {
                    FormDivider()
                    LearnedSourceRow(entry: entry)
                }
                FormDivider()
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "stethoscope")
                        .font(.body)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: 24)
                    Text(entry.caregiverNote)
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
            } else {
                Text("هذا الدواء ليس في الكتالوج المدمج. يحاول التطبيق التعرف على مادته الفعالة وفئته تلقائياً:")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                DrugLookupRow(name: info.name) {
                    withAnimation(.spring(duration: 0.3)) { catalogVersion += 1 }
                }
            }

            FormDivider()

            SideEffectsSection(medicationName: info.name)

            FormDivider()

            InteractionsList(interactions: interactions, emptyText: "لا تعارضات معروفة مع الأدوية الحالية.")
        }
    }
}

/// قائمة تعارضات ملوّنة حسب الشدة، مشتركة بين نافذة الإضافة وتفاصيل الدواء.
struct InteractionsList: View {
    let interactions: [DrugInteraction]
    var emptyText: LocalizedStringKey = "لا تعارضات معروفة."

    var body: some View {
        if interactions.isEmpty {
            Label(emptyText, systemImage: "checkmark.shield.fill")
                .font(.footnote)
                .foregroundStyle(JorahColor.success)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        } else {
            VStack(spacing: 8) {
                ForEach(Array(interactions.enumerated()), id: \.offset) { _, interaction in
                    InteractionRow(interaction: interaction)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct InteractionRow: View {
    let interaction: DrugInteraction

    private var tint: Color {
        switch interaction.severity {
        case .critical: JorahColor.alert
        case .moderate: JorahColor.warning
        case .mild: JorahColor.appointment
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(tint)
                .frame(width: 12, height: 12)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("مع \(interaction.otherName)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(interaction.severity.title)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(tint.opacity(0.14), in: Capsule())
                }
                Text(interaction.note)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(tint.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// مصدر التعريف المتعلَّم: رسمي موثّق برابط وتاريخ، أو اقتراح غير موثّق يحتاج تحققاً.
private struct LearnedSourceRow: View {
    let entry: DrugEntry

    @Environment(\.openURL) private var openURL

    var body: some View {
        let isOfficial = entry.source != nil
        Button {
            if let url = entry.sourceURL { openURL(url) }
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isOfficial ? "checkmark.shield.fill" : "sparkles")
                    .font(.caption)
                    .foregroundStyle(isOfficial ? JorahColor.success : JorahColor.warning)
                VStack(alignment: .leading, spacing: 2) {
                    if let source = entry.source {
                        Text("تعريف موثّق من \(source)" + (entry.verifiedAt.map { " (" + $0.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))) + ")" } ?? "") + "؛ تحقق منه مع الصيدلي.")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textPrimary)
                    } else {
                        Text("تعريف معتمد من التعرف الذكي وليس من الكتالوج المدمج؛ تحقق منه مع الصيدلي.")
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                    }
                    if entry.sourceURL != nil {
                        Text("فتح المصدر الرسمي")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                    }
                    if entry.isClassVerified == false {
                        Text("الفئة غير محددة؛ لا تُحسب التعارضات.")
                            .font(.caption2)
                            .foregroundStyle(JorahColor.warning)
                    }
                }
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 32)
        }
        .buttonStyle(.pressable)
        .disabled(entry.sourceURL == nil)
    }
}
