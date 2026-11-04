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


    @State private var openedMedicationName: String?
    /// دواء ينتظر تأكيد «انتهى العلاج» من بطاقته في القائمة.
    @State private var medicationToFinish: String?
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
            return overviews.sorted { $0.info.name.localizedStandardCompare($1.info.name) == .orderedAscending }
        }
    }

    var body: some View {
        let overviews = sorted(model.medicationOverviews())
        let lowStock = overviews.filter { $0.info.isLowStock }
        let active = overviews.filter { !$0.info.isCourseFinished }


        NavigationStack {
            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        MedicationsSummaryCard(activeCount: active.count, finishedCount: overviews.count - active.count, lowStockCount: lowStock.count)

                        ForEach(model.duplicateMedicationPairs()) { pair in
                            DuplicateWarningCard(pair: pair)
                        }

                        WasfatyRefillCard()


                        PrescriptionImportCard(model: model)

                        if overviews.isEmpty {
                            EmptyMedicationsCard()
                        } else {
                            VStack(spacing: 10) {
                                SortBar(sortOrder: $sortOrder)
                                ForEach(overviews) { overview in

                                    MedicationOverviewCard(
                                        overview: overview,
                                        action: { openedMedicationName = overview.info.name },
                                        onRefill: { model.refillMedication(named: overview.info.name) },
                                        onFinish: { medicationToFinish = overview.info.name }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .tabBarInset()
            }
            .navigationTitle("الأدوية")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(item: $openedMedicationName) { name in
                MedicationDetailsView(model: model, medicationName: name, profile: profile, caregiverNames: caregiverNames)

            }

        }
        .onChange(of: openedMedicationName) {
            isDetailPresented = openedMedicationName != nil
        }
        .finishCourseConfirmation(for: $medicationToFinish, model: model)
        .tint(JorahColor.tint)
    }
}

/// ملخص علوي: عدد الأدوية النشطة وكم منها يحتاج إعادة تعبئة.
private struct MedicationsSummaryCard: View {
    let activeCount: Int
    /// أدوية أعلن المستخدم انتهاء علاجها؛ تبقى في القائمة بسجلها دون جرعات.
    var finishedCount: Int = 0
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
                if finishedCount > 0 {
                    Text("\(finishedCount) انتهى علاجها.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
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
/// عند انخفاض المخزون تعرض خيارَي «إعادة الصرف» و«انتهى العلاج» تحت الشريط.
private struct MedicationOverviewCard: View {
    let overview: MedicationOverview
    let action: () -> Void
    let onRefill: () -> Void
    let onFinish: () -> Void

    private var info: MedicationInfo { overview.info }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                action()
            } label: {
                cardContent
                    .padding(14)
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.pressable)
            .accessibilityHint("يفتح تفاصيل الدواء")

            if info.isLowStock {
                StockChoiceRow(onRefill: onRefill, onFinish: onFinish)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
            }
        }
        .glassCard(cornerRadius: 16)
        .opacity(info.isCourseFinished ? 0.7 : 1)
    }

    private var cardContent: some View {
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
                        } else if info.isCourseFinished {
                            Label(info.courseEndTitle, systemImage: info.courseEndSymbolName)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(info.isStoppedByDoctor ? JorahColor.alert : JorahColor.textSecondary)
                        } else {

                            Text("مكتمل")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.success)
                        }
                    }
                }

                StockBar(info: info)
            }
    }
}

/// شريط المخزون المتبقي مع العدد ولون يتغير عند اقتراب النفاد.
struct StockBar: View {
    let info: MedicationInfo

    private var tint: Color {
        if info.isCourseFinished { return JorahColor.textSecondary }
        if info.isOutOfStock { return JorahColor.alert }
        if info.isLowStock { return JorahColor.warning }
        return JorahColor.success
    }

    private var title: LocalizedStringKey {
        if info.isCourseFinished { return LocalizedStringKey(info.courseEndTitle) }
        if info.isOutOfStock { return "نفدت العلبة" }
        return info.isLowStock ? "المخزون منخفض" : "المخزون"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(
                    title,
                    systemImage: info.isCourseFinished ? info.courseEndSymbolName : (info.isLowStock ? "exclamationmark.triangle.fill" : "shippingbox")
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
        .accessibilityLabel(info.isCourseFinished ? "\(info.courseEndTitle)، المتبقي \(info.remainingCount) من \(info.packageSize)" : "المخزون \(info.remainingCount) من \(info.packageSize)")
    }
}

/// خياران جنباً إلى جنب عند نفاد العلبة أو قربه: «إعادة الصرف» (تعبئة كاملة) أو «انتهى العلاج».
/// يُستخدم في قائمة الأدوية وشاشة التنبيهات وتفاصيل الدواء.
struct StockChoiceRow: View {
    let onRefill: () -> Void
    let onFinish: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            choice(title: "إعادة الصرف", symbolName: "arrow.clockwise", tint: JorahColor.success, filled: true, action: onRefill)
            choice(title: "انتهى العلاج", symbolName: "checkmark.seal", tint: JorahColor.textPrimary, filled: false, action: onFinish)
        }
    }

    private func choice(title: LocalizedStringKey, symbolName: String, tint: Color, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(filled ? Color.white : tint)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(filled ? AnyShapeStyle(tint) : AnyShapeStyle(Color.primary.opacity(0.06)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

extension View {
    /// تأكيد «انتهى العلاج» لدواء بالاسم؛ عند التأكيد تُحذف جرعاته المعلّقة ويتوقف تذكير إعادة الصرف ويبقى سجله.
    func finishCourseConfirmation(for medicationName: Binding<String?>, model: HomeModel, onFinished: @escaping (String) -> Void = { _ in }) -> some View {
        alert(
            "انتهى العلاج؟",
            isPresented: Binding(get: { medicationName.wrappedValue != nil }, set: { if !$0 { medicationName.wrappedValue = nil } }),
            presenting: medicationName.wrappedValue
        ) { name in
            Button("انتهى العلاج") {
                model.finishCourse(named: name)
                onFinished(name)
            }
            Button("تراجع", role: .cancel) {}
        } message: { name in
            Text("لن تُجدول جرعات جديدة لـ\(name) ولن نذكّرك بإعادة صرفه، وتُحذف جرعاته المعلّقة. يبقى الدواء وسجله في القائمة، ويمكنك استئنافه أو إعادة صرفه لاحقاً.")
        }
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

/// شريط اختيار ترتيب القائمة (رقائق أفقية).
private struct SortBar: View {
    @Binding var sortOrder: MedicationSortOrder

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Label("ترتيب", systemImage: "arrow.up.arrow.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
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
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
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
