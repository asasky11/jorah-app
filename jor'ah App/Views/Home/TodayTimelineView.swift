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

/// أدوية اليوم المختار مع عدّاد «تم X من Y» في الترويسة.
///
/// اليوم الحالي يُعرض بمنطق تجربة المريض: ما يجب أخذه الآن ظاهرٌ بأزراره، وما لم يحن وقته بعد مطويٌّ
/// حتى موعده (يُفتح للاطّلاع فقط)، وما حُسم مطويٌّ أيضاً. الأيام الأخرى تُعرض مجمّعة بفترات اليوم كما كانت.
private struct MedicationsByPeriodContainer: View {
    let model: HomeModel

    @State private var showsUpcoming = false
    @State private var showsDone = false

    private var groups: [(period: DayPeriod, items: [ReminderItem])] { model.dayMedicationsByPeriod() }
    private var takenCount: Int { model.dayMedications.filter { $0.status == .taken }.count }
    private var isToday: Bool { Calendar.current.isDateInToday(model.selectedDate) }

    var body: some View {
        TimelineView(.everyMinute) { context in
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
                } else if isToday {
                    todayGroups(now: context.date)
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
            .animation(.spring(duration: 0.3), value: showsUpcoming)
            .animation(.spring(duration: 0.3), value: showsDone)
        }
    }

    @ViewBuilder
    private func todayGroups(now: Date) -> some View {
        let doseGroups = model.dayDoseGroups(now: now)

        if doseGroups.dueNow.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(JorahColor.success)
                Text(doseGroups.upcoming.first.map { "لا جرعات مستحقة الآن. القادمة الساعة \($0.time.formatted(date: .omitted, time: .shortened))." } ?? "أنجزت جرعات اليوم كلها، أحسنت!")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(JorahColor.success.opacity(0.08), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 8) {
                GroupHeader(title: "الآن", symbolName: "bell.fill", tint: JorahColor.alert, count: doseGroups.dueNow.count)
                ForEach(doseGroups.dueNow) { item in
                    MedicationCard(item: item, model: model)
                }
            }
        }

        if !doseGroups.upcoming.isEmpty {
            CollapsibleGroup(
                title: "لاحقاً اليوم",
                symbolName: "clock",
                tint: JorahColor.warning,
                count: doseGroups.upcoming.count,
                hint: doseGroups.upcoming.first.map { "أول جرعة الساعة \($0.time.formatted(date: .omitted, time: .shortened))" },
                isExpanded: $showsUpcoming
            ) {
                ForEach(doseGroups.upcoming) { item in
                    MedicationCard(item: item, model: model)
                }
                Text("تظهر أزرار كل جرعة عند حلول موعدها.")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }

        if !doseGroups.done.isEmpty {
            CollapsibleGroup(title: "المنجزة", symbolName: "checkmark.circle", tint: JorahColor.success, count: doseGroups.done.count, hint: nil, isExpanded: $showsDone) {
                ForEach(doseGroups.done) { item in
                    MedicationCard(item: item, model: model)
                }
            }
        }
    }
}

private struct GroupHeader: View {
    let title: String
    let symbolName: String
    let tint: Color
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.caption.weight(.semibold))
            Text(title)
                .font(.caption.weight(.bold))
            Text("(\(count))")
                .font(.caption2.weight(.bold))
                .monospacedDigit()
        }
        .foregroundStyle(tint)
        .accessibilityElement(children: .combine)
    }
}

/// مجموعة مطوية بعنوان وعدّاد؛ تُفتح بلمسة للاطّلاع.
private struct CollapsibleGroup<Content: View>: View {
    let title: String
    let symbolName: String
    let tint: Color
    let count: Int
    let hint: String?
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(tint.opacity(0.14), in: Capsule())
                    if let hint, !isExpanded {
                        Text(hint)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: JorahMetrics.minTouchTarget, alignment: .leading)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("\(title)، \(count)\(hint.map { "، \($0)" } ?? "")")
            .accessibilityAddTraits(isExpanded ? .isSelected : [])

            if isExpanded {
                content
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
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
