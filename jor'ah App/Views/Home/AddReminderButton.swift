import SwiftUI

/// زر الإضافة العائم (+) بقطر 56 نقطة وتأثير زجاجي بلون أساسي متباين.
struct AddReminderButton: View {
    let action: () -> Void

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                plusButton
                    .glassEffect(.regular.tint(JorahColor.primary).interactive(), in: .circle)
            } else {
                // على الإصدارات الأقدم: دائرة مصمتة باللون الأساسي بدل التأثير الزجاجي.
                plusButton
                    .background(JorahColor.primary, in: Circle())
            }
        }
        .shadow(color: JorahColor.primary.opacity(0.35), radius: 12, x: 0, y: 6)
        .accessibilityLabel("إضافة دواء أو موعد")
    }

    private var plusButton: some View {
        Button {
            action()
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: JorahMetrics.fabSize, height: JorahMetrics.fabSize)
        }
    }
}

#Preview {
    AddReminderButton {}
        .padding()
        .background(JorahColor.background)
}
