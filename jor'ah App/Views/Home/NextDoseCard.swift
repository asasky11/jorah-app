import SwiftUI

/// بطاقة الجرعة التالية: أبرز عنصر في الشاشة، تحمل الإطار المتدرج المتحرك فقط عند حلول وقتها.
struct NextDoseCard: View {
    let item: ReminderItem
    let model: HomeModel

    var body: some View {
        // يُعاد تقييم حالة "مستحقة الآن" كل دقيقة دون الحاجة لمؤقت يدوي.
        TimelineView(.everyMinute) { context in
            NextDoseCardContent(
                item: item,
                isDue: item.time <= context.date,
                onTaken: { model.markTaken(item.id) },
                onSnooze: { model.snooze(item.id) }
            )
        }
    }
}

private struct NextDoseCardContent: View {
    let item: ReminderItem
    let isDue: Bool
    let onTaken: () -> Void
    let onSnooze: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: item.type.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(item.isCritical ? JorahColor.alert : JorahColor.primary, in: Circle())

                Text(isDue ? "حان وقت الجرعة" : "الجرعة التالية")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isDue ? JorahColor.alert : JorahColor.textSecondary)

                Spacer()

                TimePill(time: item.time)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text(item.detail)
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
            }

            DueStatusText(time: item.time, isDue: isDue)

            HStack(spacing: 10) {
                ActionButton(
                    title: "تم التناول",
                    symbolName: "checkmark",
                    style: isDue ? .prominentGradient : .prominent,
                    action: onTaken
                )
                ActionButton(
                    title: "تأجيل ١٥ د",
                    symbolName: "clock.arrow.circlepath",
                    style: .subtle,
                    action: onSnooze
                )
            }
        }
        .padding(JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
        .overlay {
            if isDue {
                AnimatedGradientBorder(cornerRadius: JorahMetrics.cardCornerRadius)
            }
        }
        .animation(.spring(duration: 0.4), value: isDue)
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

/// سؤال التوجيه المباشر عند الاستحقاق، أو الوقت المتبقي قبل الموعد.
private struct DueStatusText: View {
    let time: Date
    let isDue: Bool

    var body: some View {
        if isDue {
            Text("حان وقت الجرعة الآن، ماذا تريد أن تفعل؟")
                .font(.footnote.weight(.medium))
                .foregroundStyle(JorahColor.textPrimary.opacity(0.85))
        } else {
            Text("خلال \(Text(time, style: .relative))")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
        }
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotation = 0.0

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                AngularGradient(
                    colors: [JorahColor.success, JorahColor.warning, JorahColor.success.opacity(0.2), JorahColor.success],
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
