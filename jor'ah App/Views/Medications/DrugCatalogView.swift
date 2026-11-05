import SwiftUI

/// كتالوج الأدوية الذكي: بحث متسامح مع الأخطاء الإملائية بالاسم التجاري أو العلمي بالعربية والإنجليزية، وتصفية بالفئة،
/// ثم بطاقة لكل دواء تشرح فئته وتوقيته المناسب وتعارضه مع أدوية المريض وتنبيهاته الخاصة بملفه الصحي.
/// إن لم يجد البحث شيئاً يبحث تلقائياً في المصادر الرسمية ويضيف الدواء إلى الكتالوج بتأكيد واحد.
struct DrugCatalogView: View {
    let model: HomeModel
    let profile: MedicalProfile?
    /// يفتح نموذج إضافة دواء بالاسم المختار؛ يملكه الجذر ليظهر النموذج فوق الشريط السفلي.
    let onAddToMedications: (String) -> Void

    @State private var query = ""
    @State private var selectedClass: DrugClass?
    /// معرّف الدواء المفتوح (الاسم العلمي)؛ `DrugEntry` نفسه ليس Hashable للتنقل.
    @State private var openedID: String?
    /// يزداد بعد تعلّم دواء جديد ليُعاد حساب القائمة.
    @State private var catalogVersion = 0

    private var myIngredients: Set<String> {
        Set(model.medications.compactMap { DrugCatalog.entry(for: $0.name)?.latinIngredient })
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// الدواء المطابق للبحث والفئة المختارة؛ بلا بحث تُعرض كل الأدوية مرتبة بالاسم.
    private var results: [DrugEntry] {
        _ = catalogVersion
        var entries: [DrugEntry]
        if trimmedQuery.isEmpty {
            // ترتيب أبجدي عربي صريح: لا يتأثر بلغة الجهاز، ويعامل «أ إ آ ا» والتشكيل كحرف واحد (كما في قائمة الأدوية).
            let arabic = Locale(identifier: "ar")
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive, .numeric]
            entries = DrugCatalog.allEntries.sorted {
                let result = $0.ingredient.compare($1.ingredient, options: options, range: nil, locale: arabic)
                return result == .orderedSame ? $0.latinIngredient < $1.latinIngredient : result == .orderedAscending
            }
        } else {
            let key = DrugCatalog.normalizedKey(trimmedQuery)
            var found = DrugCatalog.matches(for: trimmedQuery, limit: 60).map(\.entry)
            // يضاف ما يطابق اسم الفئة أو المادة الفعالة ولو لم تتطابق أسماؤه التجارية.
            for entry in DrugCatalog.allEntries where !found.contains(entry) {
                let haystack = [entry.ingredient, entry.latinIngredient, entry.drugClass.title].map(DrugCatalog.normalizedKey)
                if haystack.contains(where: { $0.contains(key) }) { found.append(entry) }
            }
            entries = found
        }
        if let selectedClass { entries = entries.filter { $0.drugClass == selectedClass } }
        return entries
    }

    /// الفئات الموجودة فعلاً في الكتالوج مع عدد أدويتها، الأكثر أولاً.
    private var classCounts: [(drugClass: DrugClass, count: Int)] {
        _ = catalogVersion
        return Dictionary(grouping: DrugCatalog.allEntries, by: \.drugClass)
            .map { (drugClass: $0.key, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.drugClass.title < $1.drugClass.title }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                LazyVStack(spacing: 10) {
                    searchField

                    classFilter

                    // تُحسب مرة واحدة لكل رسم: `results` و`myIngredients` يجريان بحثاً تقريبياً في الكتالوج.
                    let all = results
                    let owned = myIngredients
                    let mine = all.filter { owned.contains($0.latinIngredient) }
                    let others = all.filter { !owned.contains($0.latinIngredient) }

                    if all.isEmpty {
                        emptyState
                    }
                    if !mine.isEmpty {
                        sectionHeader("في أدويتي", symbolName: "pills.fill", tint: JorahColor.success)
                        ForEach(mine) { entry in row(entry, isMine: true) }
                    }
                    if !others.isEmpty {
                        sectionHeader(trimmedQuery.isEmpty ? "كل الأدوية (\(others.count))" : "نتائج البحث (\(others.count))", symbolName: "books.vertical.fill", tint: JorahColor.primary)
                        ForEach(others) { entry in row(entry, isMine: false) }
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.horizontal)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("كتالوج الأدوية")
        .toolbarTitleDisplayMode(.inline)
        .navigationDestination(item: $openedID) { id in
            if let entry = DrugCatalog.allEntries.first(where: { $0.latinIngredient == id }) {
                DrugCatalogDetailView(entry: entry, model: model, profile: profile, isMine: myIngredients.contains(entry.latinIngredient), onAdd: onAddToMedications)
            }
        }
        .tint(JorahColor.tint)
    }

    // MARK: - الأقسام

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(JorahColor.textSecondary)
            TextField("اسم الدواء أو مادته الفعالة أو فئته", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .adaptiveTextDirection(for: query)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(JorahColor.textSecondary)
                }
                .accessibilityLabel("مسح البحث")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: JorahMetrics.minTouchTarget + 4)
        .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
    }

    private var classFilter: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                filterChip("الكل", count: nil, isSelected: selectedClass == nil) { selectedClass = nil }
                ForEach(classCounts, id: \.drugClass) { item in
                    filterChip(item.drugClass.title, count: item.count, isSelected: selectedClass == item.drugClass) {
                        selectedClass = selectedClass == item.drugClass ? nil : item.drugClass
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func filterChip(_ title: String, count: Int?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(count.map { "\(title) · \($0)" } ?? title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func sectionHeader(_ title: String, symbolName: String, tint: Color) -> some View {
        Label(title, systemImage: symbolName)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }

    private func row(_ entry: DrugEntry, isMine: Bool) -> some View {
        Button { openedID = entry.latinIngredient } label: {
            HStack(spacing: 12) {
                Image(systemName: isMine ? "checkmark.circle.fill" : "pills")
                    .font(.title3)
                    .foregroundStyle(isMine ? JorahColor.success : JorahColor.primary)
                    .frame(width: 40, height: 40)
                    .background((isMine ? JorahColor.success : JorahColor.primary).opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.ingredient)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(entry.drugClass.title + (entry.isLearned ? " · أُضيف بالتعرف الذكي" : ""))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    if let brands = brandsLine(entry) {
                        Text(brands)
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.backward")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
        }
        .buttonStyle(.pressable)
    }

    /// أول ثلاثة أسماء تجارية لاتينية أو عربية للعرض المختصر.
    private func brandsLine(_ entry: DrugEntry) -> String? {
        let shown = entry.brands.filter { DrugCatalog.normalizedKey($0) != DrugCatalog.normalizedKey(entry.ingredient) }.prefix(3)
        return shown.isEmpty ? nil : shown.joined(separator: " · ")
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass.circle")
                .font(.system(size: 36))
                .foregroundStyle(JorahColor.textSecondary)
            Text(trimmedQuery.isEmpty ? "لا أدوية في هذه الفئة." : "لم نجد «\(trimmedQuery)» في الكتالوج")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            if !trimmedQuery.isEmpty {
                // البحث الذكي في المصادر الرسمية؛ التأكيد يحفظ الدواء في الكتالوج ثم تُعاد القائمة.
                DrugLookupRow(name: trimmedQuery) { catalogVersion += 1 }
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - تفاصيل الدواء

/// بطاقات دواء واحد: التعريف، التوقيت وطريقة التناول، التعارضات مع أدوية المريض، تنبيهات ملفه، الحر، والأعراض الجانبية.
struct DrugCatalogDetailView: View {
    let entry: DrugEntry
    let model: HomeModel
    let profile: MedicalProfile?
    let isMine: Bool
    let onAdd: (String) -> Void

    private var otherMedications: [String] {
        model.medications.map(\.name).filter { DrugCatalog.entry(for: $0)?.latinIngredient != entry.latinIngredient }
    }
    private var interactions: [DrugInteraction] { DrugCatalog.interactions(of: entry.latinIngredient, with: otherMedications) }
    private var profileWarnings: [DrugInteraction] { DrugCatalog.contextWarnings(for: entry.latinIngredient, profile: profile) }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    Group {
                        identityCard
                        usageCard
                        warningsCard
                        if HeatAlertAgent.isHeatSensitive(entry.drugClass) { heatCard }
                        FormCard(title: "الأعراض الجانبية", symbolName: "cross.case.fill", tint: JorahColor.warning) {
                            SideEffectsSection(medicationName: entry.latinIngredient)
                        }
                    }
                    // البطاقات بعرض واحد مهما قصر محتواها.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    sourceFooter

                    if !isMine {
                        PrimaryButton(title: "إضافة إلى أدويتي", symbolName: "plus", tint: JorahColor.success) {
                            onAdd(entry.ingredient)
                        }
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.horizontal)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(entry.ingredient)
        .toolbarTitleDisplayMode(.inline)
        .tint(JorahColor.tint)
    }

    private var identityCard: some View {
        FormCard(title: "الدواء", symbolName: "pills.fill", tint: JorahColor.primary) {
            VStack(alignment: .leading, spacing: 6) {
                line("المادة الفعالة", entry.ingredient)
                line("الاسم العلمي", entry.latinIngredient.capitalized)
                line("الفئة", entry.drugClass.title)
                if isMine {
                    Label("ضمن أدويتك الحالية", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.success)
                        .padding(.top, 2)
                }
                let brands = entry.brands.filter { DrugCatalog.normalizedKey($0) != DrugCatalog.normalizedKey(entry.ingredient) }
                if !brands.isEmpty {
                    Text("أسماء تجارية: " + brands.prefix(10).joined(separator: "، "))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
            }
        }
    }

    private var usageCard: some View {
        FormCard(title: "كيف يُؤخذ؟", symbolName: "clock.fill", tint: JorahColor.success) {
            VStack(alignment: .leading, spacing: 6) {
                line("الوقت المناسب", entry.timing.title)
                if entry.defaultInstruction != .none { line("طريقة التناول", entry.defaultInstruction.title) }
                if !entry.patientTip.isEmpty {
                    Text(entry.patientTip)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                if !entry.caregiverNote.isEmpty {
                    Label(entry.caregiverNote, systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
            }
        }
    }

    /// تعارضات هذا الدواء مع أدوية المريض الحالية وتنبيهات ملفه الصحي (أمراض مزمنة، حمل…).
    private var warningsCard: some View {
        let all = (interactions + profileWarnings).sorted { $0.severity > $1.severity }
        return FormCard(title: "تنبيهات تخصّك", symbolName: "shield.lefthalf.filled", tint: all.isEmpty ? JorahColor.success : JorahColor.alert) {
            if all.isEmpty {
                Label(model.medications.isEmpty ? "أضف أدويتك ليُفحص التعارض معها." : "لا تعارض معروفاً مع أدويتك الحالية في الكتالوج.", systemImage: "checkmark.shield")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(all.enumerated()), id: \.offset) { _, warning in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(warning.severity.title)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(color(for: warning.severity))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(color(for: warning.severity).opacity(0.14), in: Capsule())
                                Text(warning.otherName)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(JorahColor.textPrimary)
                            }
                            Text(warning.note)
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("راجع الطبيب أو الصيدلي قبل الجمع بينهما.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
        }
    }

    private var heatCard: some View {
        FormCard(title: "الحر والجفاف", symbolName: "thermometer.sun.fill", tint: JorahColor.warning) {
            Text("هذا الدواء قد يزيد خطر الجفاف والدوار عند الحر الشديد. فعّل «تنبيه الحر قبل الجرعة» من الإعدادات ليصلك تنبيه قبل الجرعة بنصف ساعة عند بلوغ الحرارة ٤٠°م.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var sourceFooter: some View {
        if let source = entry.source {
            Label("المصدر: \(source)", systemImage: "checkmark.seal")
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        } else if entry.isLearned {
            Label("أُضيف بالتعرف الذكي؛ تحقق من الصيدلي.", systemImage: "sparkles")
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
        Text("المعلومات للتوعية ولا تغني عن الطبيب أو الصيدلي.")
            .font(.caption2)
            .foregroundStyle(JorahColor.textSecondary)
            .multilineTextAlignment(.center)
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(minWidth: 96, alignment: .leading)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func color(for severity: InteractionSeverity) -> Color {
        switch severity {
        case .critical: JorahColor.alert
        case .moderate: JorahColor.warning
        case .mild: JorahColor.textSecondary
        }
    }
}

#Preview {
    NavigationStack {
        DrugCatalogView(model: HomeModel(items: ReminderItem.sampleItems()), profile: nil, onAddToMedications: { _ in })
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
