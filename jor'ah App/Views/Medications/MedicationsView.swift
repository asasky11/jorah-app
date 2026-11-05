import SwiftUI

/// ترتيب قائمة الأدوية.
enum MedicationSortOrder: String, CaseIterable, Identifiable {
    /// الأقرب جرعةً أولاً (الافتراضي).
    case nextDose
    /// بفترة اليوم: الصباح، ثم الظهر، ثم المساء، ثم الليل بحسب أول وقت في الجدول.
    case period
    /// الأقل مخزوناً أولاً.
    case stock
    case name

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .nextDose: "الجرعة الأقرب"
        case .period: "فترة اليوم"
        case .stock: "المخزون"
        case .name: "الاسم"
        }
    }

    var symbolName: String {
        switch self {
        case .nextDose: "clock"
        case .period: "sun.horizon"
        case .stock: "shippingbox"
        case .name: "textformat"
        }
    }
}

/// تبويب «الأدوية»: ملخص المخزون وقائمة الأدوية النشطة مرتبة بوقت الاستخدام، وكل بطاقة تفتح تفاصيل الدواء.
struct MedicationsView: View {
    let model: HomeModel
    var profile: MedicalProfile? = nil
    var caregiverNames: [String] = []
    @Binding var isDetailPresented: Bool
    /// تسجيل عرض يُفتح من جذر الشاشة (MainTabView) ليظهر فوق الشريط السفلي لا تحته.
    var onLogSymptom: () -> Void = {}
    /// إضافة دواء من الكتالوج بالاسم المختار؛ يُفتح النموذج من الجذر ليظهر فوق الشريط السفلي.
    var onAddMedication: (String) -> Void = { _ in }


    @State private var openedMedicationName: String?
    @State private var isShowingSymptomLog = false
    @State private var isShowingCatalog = false
    @AppStorage("jorah.medications.sort") private var sortOrder: MedicationSortOrder = .nextDose

    private func sorted(_ overviews: [MedicationOverview]) -> [MedicationOverview] {
        switch sortOrder {
        case .nextDose:
            return overviews
        case .period:
            return overviews.sorted {
                let first = $0.dailyTimes.first.map { DailyRoutine.minutes(of: $0) } ?? Int.max
                let second = $1.dailyTimes.first.map { DailyRoutine.minutes(of: $0) } ?? Int.max
                return first == second ? $0.info.name < $1.info.name : first < second
            }
        case .stock:
            return overviews.sorted { $0.info.stockFraction < $1.info.stockFraction }
        case .name:
            // ترتيب أبجدي عربي صريح: لا يتأثر بلغة الجهاز، ويعامل «أ إ آ ا» والتشكيل كحرف واحد.
            let arabic = Locale(identifier: "ar")
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive, .numeric]
            return overviews.sorted {
                let result = $0.info.name.compare($1.info.name, options: options, range: nil, locale: arabic)
                return result == .orderedSame ? $0.info.name < $1.info.name : result == .orderedAscending
            }
        }
    }

    var body: some View {
        let overviews = sorted(model.medicationOverviews())
        let lowStock = overviews.filter { $0.info.isLowStock }


        NavigationStack {
            ZStack {
                AmbientBackground()

                ScrollView(.vertical) {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        MedicationsSummaryCard(activeCount: overviews.count, lowStockCount: lowStock.count)

                        ForEach(model.duplicateMedicationPairs()) { pair in
                            DuplicateWarningCard(pair: pair)
                        }

                        SymptomLogButton(onLog: onLogSymptom, onShowLog: { isShowingSymptomLog = true })

                        DrugCatalogEntryCard { isShowingCatalog = true }

                        WasfatyRefillCard()


                        PrescriptionImportCard(model: model)

                        if overviews.isEmpty {
                            EmptyMedicationsCard()
                        } else {
                            VStack(spacing: 10) {
                                SortBar(sortOrder: $sortOrder)
                                ForEach(overviews) { overview in

                                    MedicationOverviewCard(overview: overview) {
                                        openedMedicationName = overview.info.name
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    // يثبّت العرض على عرض الشاشة فلا تنزاح البطاقات أفقياً مع السحب.
                    .containerRelativeFrame(.horizontal)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .tabBarInset()
            }
            .navigationTitle("الأدوية")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $isShowingSymptomLog) {
                SymptomLogListView()
            }
            .navigationDestination(isPresented: $isShowingCatalog) {
                DrugCatalogView(model: model, profile: profile, onAddToMedications: onAddMedication)
            }
            .navigationDestination(item: $openedMedicationName) { name in
                MedicationDetailsView(model: model, medicationName: name, profile: profile, caregiverNames: caregiverNames)

            }

        }
        .onChange(of: openedMedicationName) {
            isDetailPresented = openedMedicationName != nil || isShowingCatalog
        }
        .onChange(of: isShowingCatalog) {
            isDetailPresented = openedMedicationName != nil || isShowingCatalog
        }
        .tint(JorahColor.tint)
    }
}

/// بطاقة تدخل كتالوج الأدوية الذكي.
private struct DrugCatalogEntryCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "books.vertical.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(JorahColor.primary, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("كتالوج الأدوية الذكي")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("ابحث عن أي دواء: فئته، وقت تناوله، وتعارضه مع أدويتك")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.leading)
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
}

/// زر تسجيل عرض يشعر به المريض، يفتح نافذة الاختيار.
private struct SymptomLogButton: View {
    let onLog: () -> Void
    let onShowLog: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            logButton
            Button(action: onShowLog) {
                Label("سجل أعراضي", systemImage: "list.bullet.rectangle")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)
        }
    }

    private var logButton: some View {
        Button(action: onLog) {
            HStack(spacing: 12) {
                Image(systemName: "waveform.path.ecg.rectangle.fill")
                    .font(.title3)
                    .foregroundStyle(JorahColor.warning)
                    .frame(width: 40, height: 40)
                    .background(JorahColor.warning.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("أشعر بعرض")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("سجّل أثراً جانبياً أو تحسساً ليظهر للطبيب")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(JorahColor.warning)
            }
            .padding(JorahMetrics.cardPadding)
            .frame(maxWidth: .infinity)
            .glassCard()
        }
        .buttonStyle(.pressable)
    }
}

/// ملخص علوي: عدد الأدوية النشطة وكم منها يحتاج إعادة تعبئة.
private struct MedicationsSummaryCard: View {
    let activeCount: Int
    let lowStockCount: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "pills.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(JorahColor.success, in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("\(activeCount) أدوية نشطة")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(lowStockCount == 0
                     ? "المخزون كافٍ لجميع الأدوية."
                     : "\(lowStockCount) بحاجة إلى إعادة تعبئة قريباً.")
                    .font(.footnote)
                    .foregroundStyle(lowStockCount == 0 ? JorahColor.textSecondary : JorahColor.alert)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

private struct EmptyMedicationsCard: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "pills")
                .font(.system(size: 36))
                .foregroundStyle(JorahColor.textSecondary)
            Text("لا توجد أدوية بعد")
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)
            Text("اضغط زر (+) في الأسفل لإضافة أول دواء وجدولة جرعاته.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .glassCard()
    }
}

/// بطاقة دواء في القائمة: الحبة، الاسم والجرعة، الأوقات والتكرار، وشريط المخزون.
private struct MedicationOverviewCard: View {
    let overview: MedicationOverview
    let action: () -> Void

    private var info: MedicationInfo { overview.info }

    var body: some View {
        Button {
            action()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PillVisual(shape: info.shape, color: info.color, size: 44)
                        .frame(width: 52, height: 52)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(info.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                                .lineLimit(1)
                            if info.isCritical {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.alert)
                                    .accessibilityLabel("دواء حرج")
                            }
                        }
                        Text(info.dosage.isEmpty ? info.instruction.title : info.dosage)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Image(systemName: "repeat")
                            Text(overview.repeatSummary)
                            if !overview.dailyTimes.isEmpty {
                                Text("•")
                                ForEach(Array(overview.dailyTimes.prefix(3).enumerated()), id: \.offset) { index, time in
                                    if index > 0 { Text("،") }
                                    Text(time, format: .dateTime.hour().minute())
                                }
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(JorahColor.warning)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 4) {
                        if let nextDose = overview.nextDose {
                            HStack(spacing: 3) {
                                Image(systemName: DayPeriod(date: nextDose).symbolName)
                                    .font(.caption2)
                                    .foregroundStyle(JorahColor.warning)
                                Text(Calendar.current.isDateInToday(nextDose) ? "التالية" : (Calendar.current.isDateInTomorrow(nextDose) ? "غداً" : nextDose.formatted(.dateTime.weekday(.abbreviated))))
                                    .font(.caption2)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            Text(nextDose, format: .dateTime.hour().minute())
                                .font(.callout.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(nextDose <= .now ? JorahColor.alert : JorahColor.textPrimary)
                        } else {

                            Text("مكتمل")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.success)
                        }
                    }
                }

                StockBar(info: info)
            }
            .padding(14)
            .glassCard(cornerRadius: 16)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يفتح تفاصيل الدواء")
    }
}

/// شريط المخزون المتبقي مع العدد ولون يتغير عند اقتراب النفاد.
struct StockBar: View {
    let info: MedicationInfo

    private var tint: Color {
        if info.isOutOfStock { return JorahColor.alert }
        if info.isLowStock { return JorahColor.warning }
        return JorahColor.success
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(
                    info.isOutOfStock ? "نفدت العلبة" : (info.isLowStock ? "المخزون منخفض" : "المخزون"),
                    systemImage: info.isLowStock ? "exclamationmark.triangle.fill" : "shippingbox"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                Spacer()
                Text("\(info.remainingCount) / \(info.packageSize)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textPrimary)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(6, proxy.size.width * info.stockFraction))
                        .animation(.spring(duration: 0.4), value: info.remainingCount)
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("المخزون \(info.remainingCount) من \(info.packageSize)")
    }
}

#Preview("الوضع الداكن") {
    MedicationsView(model: HomeModel(items: ReminderItem.sampleItems()), isDetailPresented: .constant(false))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    MedicationsView(model: HomeModel(items: ReminderItem.sampleItems()), isDetailPresented: .constant(false))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}

/// شريط اختيار ترتيب القائمة: رقائق تلتفّ على سطرين عند ضيق العرض بدل تمرير أفقي متداخل
/// مع التمرير الرأسي (كان يسبب اهتزاز البطاقات وانزياحها أفقياً عند السحب).
private struct SortBar: View {
    @Binding var sortOrder: MedicationSortOrder

    var body: some View {
        WrappingLayout(spacing: 8) {
            Label("ترتيب", systemImage: "arrow.up.arrow.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)
                .frame(height: 34)
            ForEach(MedicationSortOrder.allCases) { option in
                let isSelected = option == sortOrder
                Button {
                    withAnimation(.spring(duration: 0.3)) { sortOrder = option }
                } label: {
                    Label(option.title, systemImage: option.symbolName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: Capsule()
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// تنبيه دائم في قائمة الأدوية عند وجود دواءين نشطين بنفس المادة الفعالة أو الفئة، مع دعوة لمراجعة الطبيب.
private struct DuplicateWarningCard: View {
    let pair: DoctorReport.DuplicatePair

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(JorahColor.alert, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("تشابه دوائي: \(pair.first) و\(pair.second)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(pair.message)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
        .overlay(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous).strokeBorder(JorahColor.alert.opacity(0.4), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
