import SwiftUI

/// جدول اليوم: حاوية للأدوية وحاوية للمواعيد، وكل حاوية تعرض بطاقاتها بتمرير أفقي.
struct TodayTimelineView: View {
    let model: HomeModel
    /// يُستدعى عند النقر على بطاقة موعد لفتح تفاصيله.
    let onOpenAppointment: (ReminderItem.ID) -> Void

    var body: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            ReminderSectionContainer(
                title: "أدوية اليوم",
                symbolName: "pills.fill",
                tint: JorahColor.success,
                count: model.dayMedications.count,
                emptyMessage: "لا توجد أدوية مجدولة في هذا اليوم"
            ) {
                ForEach(model.dayMedications) { item in
                    MedicationCard(item: item, model: model)
                }
            }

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
            if count > 0 {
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
