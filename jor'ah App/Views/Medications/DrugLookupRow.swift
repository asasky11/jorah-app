import SwiftUI

/// التعرف الذكي على اسم تجاري لم يجده الكتالوج المحلي: يبحث تلقائياً بعد توقف الكتابة،
/// ويعرض المادة الفعالة والفئة ومصدر التعرف ودرجة الثقة، ويحفظ التعريف في الكتالوج بلمسة تأكيد واحدة.
struct DrugLookupRow: View {
    /// الاسم كما كتبه المستخدم (قد يحوي التركيز).
    let name: String
    /// يُستدعى بعد حفظ التعريف ليعيد المضيف بناء تحليله.
    let onLearned: () -> Void

    private enum Phase: Equatable {
        case idle
        case searching
        case found(DrugLookupResult)
        case failed(String)
        /// رفض المستخدم النتيجة أو اعتمدها؛ لا يُعاد البحث حتى يتغير الاسم.
        case dismissed
    }

    @State private var phase: Phase = .idle

    var body: some View {
        VStack(spacing: 0) {
            // مرساة شفافة دائمة تحمل المهمة: الحالة الخاملة تعرض EmptyView والمهام لا تعمل على محتوى فارغ.
            Color.clear
                .frame(height: 0)
                .task(id: name) {
                    try? await Task.sleep(for: .milliseconds(900))
                    guard !Task.isCancelled else { return }
                    await lookup()
                }
            Group {
            switch phase {
            case .idle, .dismissed:
                EmptyView()
            case .searching:
                HStack(spacing: 10) {
                    ProgressView()
                        .frame(width: 24)
                    Text("جارٍ التعرف على الدواء…")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                    Spacer()
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
            case .found(let result):
                ResultCard(result: result, onAccept: { accept(result) }, onReject: {
                    AgentSupervisor.shared.log(.drugLookup, "تعرف: \(name)", outcome: .overridden, detail: "\(result.latinIngredient) · \(result.source.title)", value: Double(result.confidence))
                    phase = .dismissed
                })

            case .failed(let message):
                FailureRow(message: message, name: name) {
                    Task { await lookup() }
                }
            }
            }
        }
        .animation(.spring(duration: 0.3), value: phase)
    }

    private func lookup() async {
        phase = .searching
        do {
            let result = try await DrugLookupService.lookup(name)
            guard !Task.isCancelled else { return }
            phase = .found(result)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            AgentSupervisor.shared.log(.drugLookup, "تعرف: \(name)", outcome: .failed, detail: error.localizedDescription)
            phase = .failed(error.localizedDescription)
        }
    }

    private func accept(_ result: DrugLookupResult) {
        AgentSupervisor.shared.log(.drugLookup, "تعرف: \(name)", outcome: .accepted, detail: "\(result.latinIngredient) · \(result.source.title)", value: Double(result.confidence))
        DrugCatalog.learn(result.makeEntry())

        phase = .dismissed
        onLearned()
    }
}

// MARK: - النتيجة

private struct ResultCard: View {
    let result: DrugLookupResult
    let onAccept: () -> Void
    let onReject: () -> Void

    private var confidenceTint: Color {
        result.confidence >= 80 ? JorahColor.success : (result.confidence >= 60 ? JorahColor.warning : JorahColor.alert)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Label("تعرّف ذكي عبر \(result.source.title)", systemImage: result.source.symbolName)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer()
                Text("ثقة \(result.confidence)٪")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(confidenceTint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(confidenceTint.opacity(0.14), in: Capsule())
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "atom")
                    .font(.body)
                    .foregroundStyle(JorahColor.primary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.arabicIngredient)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    if result.arabicIngredient.lowercased() != result.latinIngredient {
                        Text(result.latinIngredient)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Text(result.drugClass.title)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer(minLength: 0)
            }

            if result.arabicBrand != nil || result.strength != nil {
                Text([result.arabicBrand.map { "مسجل باسم «\($0)»" }, result.strength.flatMap { $0.isEmpty ? nil : "التركيز \($0)" }, result.dosageForm.flatMap { $0.isEmpty ? nil : $0 }].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            if !result.isClassVerified {
                Text("الفئة الدوائية غير محددة في المصادر الرسمية؛ لن تُحسب التعارضات لهذا الدواء.")
                    .font(.caption)
                    .foregroundStyle(JorahColor.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("تحقق من مطابقة الاسم العلمي مع ما على العبوة أو اسأل الصيدلي قبل الاعتماد. بعد الاعتماد تعمل التعارضات والجدولة الذكية لهذا الدواء.")
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    onAccept()
                } label: {
                    Label("اعتماد هذا التعريف", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                        .background(JorahColor.success, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.pressable)

                Button {
                    onReject()
                } label: {
                    Text("ليس هذا الدواء")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(height: JorahMetrics.minTouchTarget)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(12)
        .background(JorahColor.success.opacity(0.07), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                .strokeBorder(JorahColor.success.opacity(0.35), lineWidth: 1)
        )
        .padding(.vertical, 6)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

// MARK: - الفشل

private struct FailureRow: View {
    let message: String
    let name: String
    let onRetry: () -> Void

    /// إن كُتب الاسم بالعربية ولا يتوفر ذكاء الجهاز، فالحل العملي كتابة الاسم الإنجليزي من العبوة.
    private var hint: String {
        let hasLatin = name.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
        if !hasLatin && !DrugLookupService.isOnDeviceIntelligenceAvailable {
            return "اكتب الاسم بالإنجليزية كما هو مطبوع على العبوة ليتعرف عليه التطبيق، أو تابع الحفظ بالاسم الحالي."
        }
        return "تأكد من الإملاء كما على العبوة، أو تابع الحفظ بالاسم الحالي وسيعمل التذكير دون التحليل الدوائي."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "questionmark.circle")
                    .font(.body)
                    .foregroundStyle(JorahColor.warning)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(message)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(hint)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            Button {
                onRetry()
            } label: {
                Label("إعادة المحاولة", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(minHeight: 32)
            }
            .buttonStyle(.pressable)
            .padding(.leading, 34)
        }
        .padding(.vertical, 6)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

#Preview {
    VStack(spacing: 16) {
        DrugLookupRow(name: "Concor Cor 2.5 mg", onLearned: {})
        DrugLookupRow(name: "دواء غير معروف", onLearned: {})
    }
    .padding()
    .background(JorahColor.background)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
