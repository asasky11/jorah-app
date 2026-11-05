import SwiftUI

/// بطاقة شرب الماء: حلقة تقدّم بالمليلتر مقابل الهدف اليومي، مع قائمة سريعة لتسجيل كوب أو قارورة أو كمية مخصّصة.
struct HydrationCard: View {
    @Bindable var hydration: HydrationLogModel

    /// النوافذ تُعرض من جذر الشاشة (`MainTabView`) لتغطي شريط التنقل وبقية البطاقات.
    @Environment(\.presentHydrationWindow) private var presentWindow

    var body: some View {
        HStack(spacing: 14) {
            Button {
                presentWindow(.stats)
            } label: {
                HStack(spacing: 14) {
                    HydrationRing(ml: hydration.mlToday, goalML: HydrationLogModel.dailyGoalML)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("شرب الماء")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("\(hydration.mlToday) من \(HydrationLogModel.dailyGoalML) مل اليوم")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .monospacedDigit()
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("يفتح إحصائية شرب الماء اليوم")

            Spacer(minLength: 4)

            if hydration.lastLoggedAmount != nil {
                IconButton(symbolName: "minus.circle", label: "التراجع عن آخر كمية", tint: JorahColor.textSecondary) {
                    withAnimation(.spring(duration: 0.25)) { hydration.undoLast() }
                }
            }

            Menu {
                ForEach(HydrationLogModel.presetAmounts, id: \.ml) { preset in
                    Button {
                        withAnimation(.spring(duration: 0.25)) { hydration.logAmount(preset.ml) }
                    } label: {
                        Label("\(preset.title) · \(preset.ml) مل", systemImage: "drop.fill")
                    }
                }
                Button {
                    presentWindow(.customAmount)
                } label: {
                    Label("كمية أخرى…", systemImage: "pencil")
                }
            } label: {
                Label("إضافة ماء", systemImage: "drop.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(JorahColor.appointment, in: Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityHint("يفتح قائمة لتسجيل كوب أو قارورة ماء أو كمية مخصّصة")
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// نوافذ بطاقة الماء التي يعرضها جذر الشاشة.
enum HydrationWindow: Identifiable {
    case customAmount
    case stats

    var id: Self { self }
}

private struct PresentHydrationWindowKey: EnvironmentKey {
    static let defaultValue: (HydrationWindow) -> Void = { _ in }
}

extension EnvironmentValues {
    var presentHydrationWindow: (HydrationWindow) -> Void {
        get { self[PresentHydrationWindowKey.self] }
        set { self[PresentHydrationWindowKey.self] = newValue }
    }
}

/// محتوى نافذة الماء المعروضة من الجذر.
struct HydrationWindowContent: View {
    let window: HydrationWindow
    let onDismiss: () -> Void

    @Environment(HydrationLogModel.self) private var hydration: HydrationLogModel?

    var body: some View {
        if let hydration {
            switch window {
            case .customAmount:
                CustomWaterAmountWindow(
                    onAdd: { ml in withAnimation(.spring(duration: 0.25)) { hydration.logAmount(ml) } },
                    onDismiss: onDismiss
                )
            case .stats:
                HydrationStatsWindow(hydration: hydration, onDismiss: onDismiss)
            }
        }
    }
}

/// نافذة مركزية بإحصائية شرب الماء اليوم: المجموع مقابل الهدف، وسجل كل كمية سُجّلت بوقتها.
private struct HydrationStatsWindow: View {
    @Bindable var hydration: HydrationLogModel
    let onDismiss: () -> Void

    private enum Period: Int, CaseIterable, Identifiable {
        case today = 1, week = 7, month = 30
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .today: "اليوم"
            case .week: "٧ أيام"
            case .month: "٣٠ يوماً"
            }
        }
    }

    @State private var period: Period = .today

    private var progress: Double {
        min(1, Double(hydration.mlToday) / Double(HydrationLogModel.dailyGoalML))
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إحصائية شرب الماء", onCancel: onDismiss)
            Picker("الفترة", selection: $period) {
                ForEach(Period.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.top, 8)
            FitOrScroll {
                VStack(spacing: 16) {
                    if period != .today {
                        HydrationPeriodView(
                            summary: hydration.summary(days: period.rawValue),
                            suggestedTarget: hydration.suggestedTargetML(),
                            showsDayLabels: period == .week
                        )
                    } else {
                    VStack(spacing: 8) {
                        Text("\(hydration.mlToday) مل")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .monospacedDigit()
                        Text("من هدف \(HydrationLogModel.dailyGoalML) مل اليوم · \(Int(progress * 100))٪")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                        ProgressView(value: progress)
                            .tint(JorahColor.appointment)
                    }
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()

                    if hydration.entriesToday.isEmpty {
                        Text("لم تُسجَّل أي كمية اليوم بعد.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 80)
                    } else {
                        let sorted = hydration.entriesToday.sorted { $0.loggedAt > $1.loggedAt }
                        VStack(spacing: 0) {
                            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, entry in
                                HydrationEntryRow(entry: entry) {
                                    withAnimation(.spring(duration: 0.25)) { hydration.removeEntry(entry.id) }
                                }
                                if index < sorted.count - 1 { FormDivider() }
                            }
                        }
                        .padding(.horizontal, 12)
                        .glassCard()
                    }
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }
        }
    }
}

/// إحصاء فترة سابقة: ملخص (المتوسط، أيام بلوغ الهدف، أفضل يوم)، أعمدة يومية مقابل الهدف، واقتراح كمية.
private struct HydrationPeriodView: View {
    let summary: HydrationLogModel.Summary
    let suggestedTarget: Int?
    let showsDayLabels: Bool

    private let arabic = Locale(identifier: "ar")

    private var chartMax: Int { max(HydrationLogModel.dailyGoalML, summary.days.map(\.totalML).max() ?? 0) }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                tile(title: "متوسط يومي", value: summary.loggedDays == 0 ? "—" : "\(summary.averageML)", unit: "مل")
                tile(title: "بلغتَ الهدف", value: "\(summary.daysMetGoal)", unit: "يوماً")
                tile(title: "أفضل يوم", value: summary.best.map { "\($0.totalML)" } ?? "—", unit: "مل")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("ما شربته كل يوم")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                HStack(alignment: .bottom, spacing: showsDayLabels ? 8 : 2) {
                    ForEach(summary.days) { day in
                        VStack(spacing: 4) {
                            Capsule()
                                .fill(day.totalML >= HydrationLogModel.dailyGoalML ? JorahColor.success : JorahColor.appointment)
                                .frame(height: max(4, 110 * CGFloat(day.totalML) / CGFloat(chartMax)))
                                .opacity(day.totalML == 0 ? 0.25 : 1)
                            if showsDayLabels {
                                Text(day.day, format: .dateTime.weekday(.narrow).locale(arabic))
                                    .font(.caption2)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .bottom)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(day.day.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic)))، \(day.totalML) مل")
                    }
                }
                .frame(height: showsDayLabels ? 134 : 114, alignment: .bottom)
                .overlay(alignment: .top) {
                    // خط الهدف اليومي.
                    Rectangle()
                        .fill(JorahColor.success.opacity(0.5))
                        .frame(height: 1)
                        .offset(y: 110 * (1 - CGFloat(HydrationLogModel.dailyGoalML) / CGFloat(chartMax)))
                }
                Label("الأخضر: بلغتَ هدف \(HydrationLogModel.dailyGoalML) مل", systemImage: "circle.fill")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
                    .labelStyle(.titleAndIcon)
            }
            .padding(JorahMetrics.cardPadding)
            .glassCard()

            if summary.loggedDays == 0 {
                Text("لا توجد كميات مسجَّلة في هذه الفترة بعد. سجّل ما تشربه ليظهر إحصاؤك هنا.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
            } else if let suggestedTarget {
                Label {
                    Text(suggestedTarget >= HydrationLogModel.dailyGoalML
                         ? "أنت قريب من الهدف؛ حافظ على \(suggestedTarget) مل يومياً."
                         : "بناءً على متوسطك الأخير، اجعل هدفك القادم \(suggestedTarget) مل ثم ارفعه تدريجياً نحو \(HydrationLogModel.dailyGoalML) مل.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lightbulb.fill").foregroundStyle(JorahColor.warning)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(JorahMetrics.cardPadding)
                .glassCard()
            }
        }
    }

    private func tile(title: String, value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(JorahColor.textPrimary)
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard()
    }
}

/// صف كمية واحدة في سجل اليوم: المقدار والوقت، مع زر حذف.
private struct HydrationEntryRow: View {
    let entry: HydrationEntry
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "drop.fill")
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(JorahColor.appointment, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.amountML) مل")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text(entry.loggedAt, format: .dateTime.hour().minute())
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .monospacedDigit()
            }
            Spacer()
            IconButton(symbolName: "trash", label: "حذف هذه الكمية", tint: JorahColor.alert, action: onDelete)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

/// نافذة مركزية لإدخال مقدار ماء مخصّص بالمليلتر، بحقل رقمي مُركَّز فعلياً (بديل أكثر موثوقية من TextField داخل alert).
private struct CustomWaterAmountWindow: View {
    let onAdd: (Int) -> Void
    let onDismiss: () -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var amount: Int? { Int(text) }
    private var canAdd: Bool { (amount ?? 0) > 0 }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "كمية أخرى", onCancel: onDismiss)
            VStack(spacing: 16) {
                Text("اكتب مقدار الماء الذي شربته بالمليلتر، مثل قارورة ٣٣٠ مل.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 8) {
                    TextField("٣٣٠", text: $text)
                        .keyboardType(.numberPad)
                        .focused($isFocused)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .onChange(of: text) { _, newValue in
                            let digitsOnly = newValue.filter(\.isNumber)
                            if digitsOnly != newValue { text = digitsOnly }
                        }
                    Text("مل")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 56)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

                PrimaryButton(title: "إضافة", symbolName: "drop.fill", tint: JorahColor.appointment, height: 50) {
                    if let amount { onAdd(amount) }
                    onDismiss()
                }
                .disabled(!canAdd)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .task {
            // تأخير بسيط حتى تكتمل حركة ظهور النافذة قبل رفع لوحة المفاتيح.
            try? await Task.sleep(for: .milliseconds(150))
            isFocused = true
        }
    }
}

/// حلقة تقدّم شرب الماء اليومي بالمليلتر.
private struct HydrationRing: View {
    let ml: Int
    let goalML: Int

    private var progress: Double {
        guard goalML > 0 else { return 0 }
        return min(1, Double(ml) / Double(goalML))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(JorahColor.appointment.opacity(0.18), lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(JorahColor.appointment, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
            Image(systemName: "drop.fill")
                .font(.callout)
                .foregroundStyle(JorahColor.appointment)
        }
        .frame(width: 52, height: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("شربت \(ml) من \(goalML) مل اليوم")
    }
}

#Preview {
    VStack {
        HydrationCard(hydration: HydrationLogModel(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
}
