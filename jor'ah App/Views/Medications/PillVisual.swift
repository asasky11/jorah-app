import SwiftUI

extension PillColor {
    var color: Color { Color(hex: hex) }
}

/// رسم حبة الدواء بشكلها ولونها ليتعرف عليها المستخدم بصرياً.
struct PillVisual: View {
    let shape: PillShape
    let color: PillColor
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            switch shape {
            case .round:
                Circle()
                    .fill(color.color)
                    .frame(width: size, height: size)
                    .overlay(
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(width: size * 0.7, height: 1.5)
                    )
            case .oval:
                Capsule()
                    .fill(color.color)
                    .frame(width: size, height: size * 0.55)
            case .tablet:
                RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                    .fill(color.color)
                    .frame(width: size * 0.9, height: size * 0.9)
                    .overlay(
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(width: size * 0.65, height: 1.5)
                    )
            case .capsule:
                HStack(spacing: 0) {
                    color.color
                    Color(hex: 0xF2F2F2)
                }
                .frame(width: size, height: size * 0.5)
                .clipShape(Capsule())
            }
        }
        .frame(width: size, height: size)
        .overlay(
            Group {
                switch shape {
                case .round: Circle().strokeBorder(Color.black.opacity(0.15), lineWidth: 1)
                case .oval: Capsule().strokeBorder(Color.black.opacity(0.15), lineWidth: 1).frame(width: size, height: size * 0.55)
                case .tablet: RoundedRectangle(cornerRadius: size * 0.2, style: .continuous).strokeBorder(Color.black.opacity(0.15), lineWidth: 1).frame(width: size * 0.9, height: size * 0.9)
                case .capsule: Capsule().strokeBorder(Color.black.opacity(0.15), lineWidth: 1).frame(width: size, height: size * 0.5)
                }
            }
        )
        .shadow(color: Color.black.opacity(0.15), radius: 3, x: 0, y: 2)
        .accessibilityHidden(true)
    }
}

/// منتقي شكل ولون الحبة: صف أشكال ثم صف ألوان، مع معاينة كبيرة.
struct PillPicker: View {
    @Binding var shape: PillShape
    @Binding var color: PillColor

    var body: some View {
        VStack(spacing: 14) {
            PillVisual(shape: shape, color: color, size: 64)
                .padding(.top, 4)

            HStack(spacing: 8) {
                ForEach(PillShape.allCases) { option in
                    let isSelected = option == shape
                    Button {
                        withAnimation(.spring(duration: 0.25)) { shape = option }
                    } label: {
                        VStack(spacing: 4) {
                            PillVisual(shape: option, color: color, size: 26)
                            Text(option.title)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(isSelected ? .white : JorahColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(option.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            HStack(spacing: 10) {
                ForEach(PillColor.allCases) { option in
                    let isSelected = option == color
                    Button {
                        withAnimation(.spring(duration: 0.25)) { color = option }
                    } label: {
                        Circle()
                            .fill(option.color)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(Color.black.opacity(0.15), lineWidth: 1))
                            .overlay(
                                Circle()
                                    .strokeBorder(JorahColor.primary, lineWidth: isSelected ? 3 : 0)
                                    .padding(-4)
                            )
                            .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(option.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

#Preview {
    @Previewable @State var shape: PillShape = .capsule
    @Previewable @State var color: PillColor = .yellow
    PillPicker(shape: $shape, color: $color)
        .padding()
        .environment(\.layoutDirection, .rightToLeft)
}
