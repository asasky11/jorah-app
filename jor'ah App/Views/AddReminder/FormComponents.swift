import SwiftUI

/// بطاقة زجاجية تجمع حقول إدخال مترابطة تحت ترويسة بأيقونة.
struct FormCard<Content: View>: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    /// المسافة الرأسية بين عناصر البطاقة؛ صفر افتراضياً، وتُرفع في النماذج المزدحمة كجدولة الدواء.
    var contentSpacing: CGFloat = 0
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.14), in: Circle())
                Text(title)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
            }
            VStack(spacing: contentSpacing) {
                content
            }
        }
        // عرض كامل دائماً: الإطار داخل الخلفية الزجاجية، فلا تنكمش البطاقة القصيرة المحتوى.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// حقل نصي بأيقونة دلالية ومساحة لمس لا تقل عن 44 نقطة.
struct IconTextField: View {
    let symbolName: String
    let placeholder: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            TextField(placeholder, text: $text)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

/// صف بعنوان على جهة وعنصر تحكم (منتقي وقت، مفتاح…) على الجهة الأخرى.
struct FormRow<Control: View>: View {
    let symbolName: String
    let title: LocalizedStringKey
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            control
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

/// فاصل رفيع بين صفوف البطاقة.
struct FormDivider: View {
    var body: some View {
        Rectangle()
            .fill(JorahColor.separator)
            .frame(height: 1)
            .padding(.vertical, 4)
    }
}

/// الزر الرئيسي العريض لحفظ النموذج أو تنفيذ الإجراء الأساسي. الافتراضي: أزرق بحري بارتفاع 52 نقطة.
struct PrimaryButton: View {
    let title: LocalizedStringKey
    let symbolName: String
    var tint: Color = JorahColor.primary
    var height: CGFloat = 52
    var cornerRadius: CGFloat = JorahMetrics.innerCornerRadius
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: symbolName)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    tint.opacity(isEnabled ? 1 : 0.4),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        }
        .buttonStyle(.pressable)
    }
}

/// شريط اختيار أيام الأسبوع (السبت إلى الجمعة) على شكل كبسولات.
struct WeekdayChips: View {
    /// أرقام الأيام كما في `Calendar`: الأحد = 1 … السبت = 7.
    @Binding var selection: Set<Int>

    @Environment(\.locale) private var locale

    /// ترتيب العرض يبدأ بالسبت.
    private let orderedWeekdays = [7, 1, 2, 3, 4, 5, 6]

    var body: some View {
        var calendar = Calendar.current
        calendar.locale = locale
        let symbols = calendar.veryShortWeekdaySymbols

        return HStack(spacing: 6) {
            ForEach(orderedWeekdays, id: \.self) { weekday in
                let isSelected = selection.contains(weekday)
                Button {
                    if isSelected {
                        selection.remove(weekday)
                    } else {
                        selection.insert(weekday)
                    }
                } label: {
                    Text(symbols[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: Capsule()
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(calendar.weekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
