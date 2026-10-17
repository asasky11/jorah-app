import SwiftUI

/// جدول اليوم: حاوية للأدوية مجمّعة بفترات اليوم (صباح، ظهر، مساء، ليل) ومرتبة بوقت التناول،
/// وحاوية للمواعيد تعرض بطاقاتها بتمرير أفقي.
struct TodayTimelineView: View {
    let model: HomeModel
    /// يُستدعى عند النقر على بطاقة موعد لفتح تفاصيله.
    let onOpenAppointment: (ReminderItem.ID) -> Void

    var body: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            MedicationsByPeriodContainer(model: model)

            ReminderSectionContainer(
                title: "المواعيد الطبية",
                symbolName: "stethoscope",
                tint: JorahColor.appointment,
                count: model.dayAppointments.count,
                emptyMessage: "لا توجد مواعيد طبية في هذا اليوم"
            ) {
                ForEach(model.dayAppointments) { item in
                    AppointmentCard(item: item) { onOpenAppointment(item.id) }
                }
            }
        }
    }
}

/// أدوية اليوم المختار مجمّعة بفترات اليوم، مع عدّاد «تم X من Y» في الترويسة.
private struct MedicationsByPeriodContainer: View {
    let model: HomeModel

    private var groups: [(period: DayPeriod, items: [ReminderItem])] { model.dayMedicationsByPeriod() }
    private var takenCount: Int { model.dayMedications.filter { $0.status == .taken }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "أدوية اليوم",
                symbolName: "pills.fill",
                tint: JorahColor.success,
                count: model.dayMedications.count,
                detail: model.dayMedications.isEmpty ? nil : "\(takenCount) من \(model.dayMedications.count)"
            )

            if groups.isEmpty {
                Text("لا توجد أدوية مجدولة في هذا اليوم")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ForEach(groups, id: \.period) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        PeriodHeader(period: group.period, items: group.items)
                        ForEach(group.items) { item in
                            MedicationCard(item: item, model: model)
                        }
                    }
                }
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
        .animation(.spring(duration: 0.3), value: model.dayMedications.map(\.status))
    }
}

/// ترويسة فترة اليوم: الأيقونة والاسم وعدد ما تم من جرعاتها.
private struct PeriodHeader: View {
    let period: DayPeriod
    let items: [ReminderItem]

    private var done: Int { items.filter { $0.status != .pending }.count }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: period.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.warning)
            Text(period.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.textSecondary)
            Spacer()
            Text("\(done)/\(items.count)")
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(done == items.count ? JorahColor.success : JorahColor.textSecondary)
        }
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(period.title): تم \(done) من \(items.count)")
    }
}

/// حاوية قسم: ترويسة بأيقونة وعدّاد، وبداخلها شريط بطاقات أفقي قابل للسحب.
struct ReminderSectionContainer<Content: View>: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let count: Int
    let emptyMessage: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, symbolName: symbolName, tint: tint, count: count)

            if count == 0 {
                Text(emptyMessage)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        content
                            .frame(width: JorahMetrics.timelineCardWidth)
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                // يمتد شريط التمرير إلى حافتي الحاوية فتُقص البطاقات عند حدودها لا داخلها،
                // مع إبقاء أول بطاقة محاذية لترويسة القسم.
                .contentMargins(.horizontal, JorahMetrics.cardPadding, for: .scrollContent)
                .padding(.horizontal, -JorahMetrics.cardPadding)
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

private struct SectionHeader: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let count: Int
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.14), in: Circle())
            Text(title)
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.14), in: Capsule())
            } else if count > 0 {
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.14), in: Capsule())
            }
        }
    }
}

#Preview {
    ScrollView {
        TodayTimelineView(model: HomeModel(items: ReminderItem.sampleItems()), onOpenAppointment: { _ in })
            .padding()
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
}
