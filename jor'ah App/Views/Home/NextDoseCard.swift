import SwiftUI

/// بطاقة الجرعة التالية: أبرز عنصر في الشاشة، تحمل الإطار المتدرج المتحرك فقط عند حلول وقتها.
///
/// تميّز ثلاث حالات: لم يحن الوقت بعد (قادمة للعلم فقط بلا أزرار)، حان الآن (سؤال مباشر)، ومتأخرة (منذ كم،
/// وزر تخطٍ مع تنبيه عدم مضاعفة الجرعة). الجرعات المتزامنة التي حان وقتها تُؤكَّد كلها بلمسة واحدة، والتأجيل بخيارات.
struct NextDoseCard: View {
    let item: ReminderItem
    let model: HomeModel

    /// الخطوة التي تُفتح بها ورقة الإجراءات (الخيارات كلها، أو التأجيل مباشرة).
    @State private var sheetStep: DoseActionsSheet.Step?

    var body: some View {
        // يُعاد تقييم حالة "مستحقة الآن" كل دقيقة دون الحاجة لمؤقت يدوي.
        TimelineView(.everyMinute) { context in
            NextDoseCardContent(
                item: item,
                companions: model.nextDueCompanions,
                now: context.date,
                onTaken: { model.markTaken(item.id) },
                onTakenAll: {
                    let due = model.nextDueCompanions.filter { $0.isActionable(at: .now) }
                    model.markTakenAll([item.id] + due.map(\.id))
                },
                onSnooze: { sheetStep = .snooze },
                onMore: { sheetStep = .main }
            )
        }
        .sheet(item: $sheetStep) { step in
            DoseActionsSheet(item: item, model: model, initialStep: step)
        }
    }
}

extension DoseActionsSheet.Step: Identifiable {
    var id: Self { self }
}

private struct NextDoseCardContent: View {
    let item: ReminderItem
    let companions: [ReminderItem]
    let now: Date
    let onTaken: () -> Void
    let onTakenAll: () -> Void
    let onSnooze: () -> Void
    let onMore: () -> Void

    /// بعد ربع ساعة من الموعد تُعدّ الجرعة متأخرة.
    private static let overdueGrace: TimeInterval = 15 * 60

    private var isDue: Bool { item.isActionable(at: now) }
    private var isOverdue: Bool { item.time.addingTimeInterval(Self.overdueGrace) < now }
    private var lateMinutes: Int { max(0, Int(now.timeIntervalSince(item.time) / 60)) }
    /// الجرعات المتزامنة التي حان وقتها أيضاً؛ القادمة منها تُعرض للعلم ولا تدخل في «تناول الكل».
    private var dueCompanions: [ReminderItem] { companions.filter { $0.isActionable(at: now) } }

    private var headline: (text: String, tint: Color) {
        if isOverdue { return ("جرعة متأخرة", JorahColor.alert) }
        if isDue { return ("حان وقت الجرعة", JorahColor.alert) }
        return ("الجرعة القادمة", JorahColor.textSecondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: isOverdue ? "exclamationmark.circle.fill" : item.type.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(item.isCritical || isOverdue ? JorahColor.alert : JorahColor.primary, in: Circle())
                    .contentTransition(.symbolEffect(.replace))

                Text(headline.text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(headline.tint)

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: item.period.symbolName)
                        .font(.caption)
                        .foregroundStyle(JorahColor.warning)
                        .accessibilityLabel(item.period.title)
                    TimePill(time: item.time)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                if !item.detail.isEmpty {
                    Text(item.detail)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }

            DueStatusText(time: item.time, isDue: isDue, isOverdue: isOverdue, lateMinutes: lateMinutes, snoozeCount: item.snoozeCount)

            if !companions.isEmpty {
                CompanionDosesRow(companions: companions)
            }

            if isDue {
                HStack(spacing: 10) {
                    ActionButton(
                        title: dueCompanions.isEmpty ? "أخذت الدواء" : "أخذت هذه فقط",
                        symbolName: "checkmark",
                        style: .prominentGradient,
                        action: onTaken
                    )
                    ActionButton(title: "تأجيل", symbolName: "clock.arrow.circlepath", style: .subtle, action: onSnooze)
                        .frame(maxWidth: 130)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                UpcomingDoseNotice(time: item.time)
                    .transition(.opacity)
            }

            if isDue && !dueCompanions.isEmpty {
                ActionButton(
                    title: "تم تناول الكل (\(dueCompanions.count + 1))",
                    symbolName: "checkmark.circle.fill",
                    style: .prominentGradient,
                    action: onTakenAll
                )
            }

            if isDue {
                MoreOptionsButton(action: onMore)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
        .overlay {
            if isDue {
                AnimatedGradientBorder(cornerRadius: JorahMetrics.cardCornerRadius, tint: isOverdue ? JorahColor.alert : JorahColor.success)
            }
        }
        .animation(.spring(duration: 0.4), value: isDue)
        .animation(.spring(duration: 0.4), value: isOverdue)
        .animation(.spring(duration: 0.3), value: dueCompanions.count)
    }
}

/// الجرعات الأخرى التي يحين وقتها مع هذه الجرعة (ضمن نصف ساعة).
private struct CompanionDosesRow: View {
    let companions: [ReminderItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("تُؤخذ معها في الوقت نفسه", systemImage: "pills.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)
            ForEach(companions) { dose in
                HStack(spacing: 8) {
                    Circle()
                        .fill(dose.isCritical ? JorahColor.alert : JorahColor.primary)
                        .frame(width: 8, height: 8)
                    Text(dose.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .lineLimit(1)
                    if !dose.detail.isEmpty {
                        Text("· \(dose.detail)")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text(dose.time, format: .dateTime.hour().minute())
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// تنويه الجرعة القادمة مكان الأزرار: للعلم فقط، والأزرار تظهر عند حلول موعدها.
struct UpcomingDoseNotice: View {
    let time: Date
    var title: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock.badge")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.primary)
            VStack(alignment: .leading, spacing: 2) {
                Text("القادمة\(title.map { ": \($0)" } ?? "") • \(Text(time, format: .dateTime.hour().minute()))")
                    .lineLimit(1)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text("يمكنك تأكيدها عند حلول موعدها.")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: JorahMetrics.buttonHeight)
        .background(JorahColor.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// زر «خيارات أخرى» يفتح ورقة الإجراءات الكاملة: تخطّي، نفد المخزون، أوقفه الطبيب.
struct MoreOptionsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("خيارات أخرى: تخطّي • نفد المخزون • أوقفه الطبيب", systemImage: "ellipsis.circle")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(JorahColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: JorahMetrics.minTouchTarget)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("خيارات أخرى")
        .accessibilityHint("تخطّي هذه الجرعة، نفد المخزون، أوقفت الدواء بأمر الطبيب")
    }
}

/// بطاقة مختصرة حين لا جرعة مستحقة الآن: طمأنة وموعد الجرعة القادمة (تبقى مطوية حتى حينه).
struct NoDoseNowCard: View {
    let next: ReminderItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(JorahColor.success, in: Circle())
                Text(next == nil ? "أنجزت جرعات اليوم كلها" : "لا جرعات مستحقة الآن")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer(minLength: 0)
            }
            if let next {
                UpcomingDoseNotice(time: next.time, title: next.title)
            }
        }
        .padding(JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

/// زر التأجيل يفتح قائمة بمدد مختلفة بدل ربع الساعة الثابت.
struct SnoozeMenuButton: View {
    let onSnooze: (Int) -> Void

    var body: some View {
        Menu {
            ForEach(SnoozeOption.allCases) { option in
                Button {
                    onSnooze(option.minutes)
                } label: {
                    Label(option.title, systemImage: "clock.arrow.circlepath")
                }
            }
        } label: {
            Label("تأجيل", systemImage: "clock.arrow.circlepath")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: JorahMetrics.buttonHeight)
                .foregroundStyle(JorahColor.warning)
                .background(JorahColor.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يعرض خيارات مدة التأجيل")
    }
}

/// كبسولة الوقت بجانب أيقونة الساعة.
struct TimePill: View {
    let time: Date

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock")
                .font(.caption)
            Text(time, format: .dateTime.hour().minute())
                .font(.callout.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(JorahColor.textPrimary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

/// سؤال التوجيه المباشر عند الاستحقاق، أو الوقت المتبقي قبل الموعد، أو مقدار التأخر.
private struct DueStatusText: View {
    let time: Date
    let isDue: Bool
    let isOverdue: Bool
    let lateMinutes: Int
    let snoozeCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isOverdue {
                Text("تأخرت \(lateText) عن موعدها. خذها الآن إن لم تكن قد أخذتها.")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(JorahColor.alert)
            } else if isDue {
                Text("حان وقت الجرعة الآن، ماذا تريد أن تفعل؟")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(JorahColor.textPrimary.opacity(0.85))
            } else {
                Text("خلال \(Text(time, style: .relative))")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            if snoozeCount > 0 {
                Text(snoozeCount == 1 ? "أُجِّلت مرة" : "أُجِّلت \(snoozeCount) مرات")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.warning)
            }
        }
    }

    private var lateText: String {
        if lateMinutes < 60 { return "\(lateMinutes) دقيقة" }
        let hours = lateMinutes / 60
        let minutes = lateMinutes % 60
        let hoursText = hours == 1 ? "ساعة" : (hours == 2 ? "ساعتين" : "\(hours) ساعات")
        return minutes == 0 ? hoursText : "\(hoursText) و\(minutes) دقيقة"
    }
}

/// زر إجراء بأيقونة ونص قصير، بارتفاع 48pt ومساحة لمس كاملة.
struct ActionButton: View {
    enum Style {
        case prominent
        case prominentGradient
        case subtle
    }

    let title: LocalizedStringKey
    let symbolName: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: symbolName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .frame(height: JorahMetrics.buttonHeight)
                .foregroundStyle(foreground)
                .background(background, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
        .buttonStyle(.pressable)
    }

    private var foreground: Color {
        switch style {
        case .prominent, .prominentGradient: .white
        case .subtle: JorahColor.warning
        }
    }

    private var background: AnyShapeStyle {
        switch style {
        case .prominent:
            AnyShapeStyle(JorahColor.success)
        case .prominentGradient:
            // التدرج اللوني مسموح فقط في أزرار البطاقة المستحقة الآن.
            AnyShapeStyle(LinearGradient(
                colors: [JorahColor.success, Color(hex: 0x3FA886)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
        case .subtle:
            AnyShapeStyle(JorahColor.warning.opacity(0.14))
        }
    }
}

/// إطار متدرج يدور ببطء حول البطاقة المستحقة لجذب الانتباه دون إرباك بقية العناصر.
struct AnimatedGradientBorder: View {
    let cornerRadius: CGFloat
    var tint: Color = JorahColor.success

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotation = 0.0

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                AngularGradient(
                    colors: [tint, JorahColor.warning, tint.opacity(0.2), tint],
                    center: .center,
                    angle: .degrees(rotation)
                ),
                lineWidth: 2
            )
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }
    }
}

/// شريط تأكيد قصير بعد أي إجراء على جرعة، مع زر «تراجع» يعمل لثوانٍ.
struct DoseActionToast: View {
    let action: DoseAction
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: action.symbolName)
                .font(.headline)
                .foregroundStyle(tint)
            Text(action.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(JorahColor.textPrimary)
                .lineLimit(2)
            Spacer(minLength: 4)
            Button(action: onUndo) {
                Text("تراجع")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(JorahColor.tint)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(JorahColor.tint.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.pressable)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard(cornerRadius: 18)
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .accessibilityElement(children: .combine)
    }

    private var tint: Color {
        switch action.kind {
        case .taken: JorahColor.success
        case .skipped: JorahColor.textSecondary
        case .snoozed: JorahColor.warning
        case .outOfStock: JorahColor.warning
        case .stopped: JorahColor.alert
        }
    }
}

#Preview("مستحقة الآن") {
    let model = HomeModel(items: ReminderItem.sampleItems())
    if let next = model.nextDue {
        NextDoseCard(item: next, model: model)
            .padding()
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
            .background(JorahColor.background)
    }
}
