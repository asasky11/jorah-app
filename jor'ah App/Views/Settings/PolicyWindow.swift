import SwiftUI

/// نافذة وسطية تعرض نص سياسة الخصوصية أو الشروط والأحكام داخل التطبيق.
struct PolicyWindow: View {
    let policy: LegalPolicy
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: LocalizedStringKey(policy.title), onCancel: onDismiss)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(policy.sections) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.heading)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text(section.body)
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }
            .frame(maxHeight: 460)
        }
    }
}
