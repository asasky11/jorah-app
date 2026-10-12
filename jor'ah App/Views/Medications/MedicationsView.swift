import SwiftUI

/// تبويب «الأدوية»: ملخص المخزون وقائمة الأدوية النشطة، وكل بطاقة تفتح تفاصيل الدواء.
struct MedicationsView: View {
    let model: HomeModel
    @Binding var isDetailPresented: Bool

    @State private var openedMedicationName: String?

    var body: some View {
        let overviews = model.medicationOverviews()
        let lowStock = overviews.filter { $0.info.isLowStock }

        NavigationStack {
            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        MedicationsSummaryCard(activeCount: overviews.count, lowStockCount: lowStock.count)

                        if overviews.isEmpty {
                            EmptyMedicationsCard()
                        } else {
                            VStack(spacing: 10) {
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
                }
                .scrollIndicators(.hidden)
                .tabBarInset()
            }
            .navigationTitle("الأدوية")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(item: $openedMedicationName) { name in
                MedicationDetailsView(model: model, medicationName: name)
            }
        }
        .onChange(of: openedMedicationName) {
            isDetailPresented = openedMedicationName != nil
        }
        .tint(JorahColor.tint)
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
                            Text("التالية")
                                .font(.caption2)
                                .foregroundStyle(JorahColor.textSecondary)
                            Text(nextDose, format: .dateTime.hour().minute())
                                .font(.callout.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(JorahColor.textPrimary)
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
