import SwiftUI
import PhotosUI

/// بطاقة استيراد الأدوية من وصفة: الصق نص الوصفة أو ارفع صورة شاشة لها، فيتعرّف جرعة على الأدوية
/// المعروفة في الكتالوج ويعرضها لتُضاف دفعة واحدة بدل إدخال كل دواء يدوياً.
struct PrescriptionImportCard: View {
    let model: HomeModel
    @State private var isShowingImport = false

    var body: some View {
        FormCard(title: "استيراد من وصفة", symbolName: "doc.text.viewfinder", tint: JorahColor.primary) {
            Text("الصق نص الوصفة أو ارفع صورة شاشة لها، ويفرز جرعة الأدوية المعروفة منها تلقائياً.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)

            Button {
                isShowingImport = true
            } label: {
                Label("استيراد الآن", systemImage: "sparkle.magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: JorahMetrics.innerCornerRadius))
            .tint(JorahColor.primary)
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity)
        }
        .centeredModal(isPresented: $isShowingImport) {
            PrescriptionImportWindow(model: model, onDismiss: { isShowingImport = false })
        }
    }
}

/// نافذة الاستيراد: حقل لصق النص، زر رفع صورة الوصفة (تُحلَّل نصاً عبر OCR)، ثم قائمة الأدوية
/// المكتشفة بثقة ليختار المستخدم ما يريد إضافته.
struct PrescriptionImportWindow: View {
    let model: HomeModel
    let onDismiss: () -> Void

    @State private var text = ""
    @State private var photoSelection: PhotosPickerItem?
    @State private var isRecognizingImage = false
    @State private var hasAnalyzed = false
    @State private var extracted: [PrescriptionImportParser.ExtractedMedication] = []
    @State private var selectedIDs: Set<PrescriptionImportParser.ExtractedMedication.ID> = []
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "استيراد من وصفة", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "نص الوصفة", symbolName: "doc.text", tint: JorahColor.appointment) {
                        ZStack(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("الصق نص الوصفة هنا، أو ارفع صورة شاشة لها")
                                    .font(.body)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                            }
                            TextEditor(text: $text)
                                .font(.body)
                                .foregroundStyle(JorahColor.textPrimary)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 120)
                        }
                        .adaptiveTextDirection(for: text)

                        FormDivider()

                        PhotosPicker(selection: $photoSelection, matching: .images) {
                            Label(isRecognizingImage ? "جارٍ تحليل الصورة…" : "رفع صورة شاشة الوصفة", systemImage: "photo.on.rectangle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.roundedRectangle(radius: JorahMetrics.innerCornerRadius))
                        .tint(JorahColor.appointment)
                        .labelStyle(.titleAndIcon)
                        .frame(maxWidth: .infinity)
                        .disabled(isRecognizingImage)
                    }

                    Button {
                        analyze()
                    } label: {
                        Label("تحليل النص وفرز الأدوية", systemImage: "checklist")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .background(JorahColor.success, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRecognizingImage)

                    if hasAnalyzed {
                        FormCard(title: "الأدوية المكتشفة (\(extracted.count))", symbolName: "pills.fill", tint: JorahColor.success) {
                            if extracted.isEmpty {
                                Text("لم يتعرف التطبيق على أي دواء معروف في هذا النص. تأكد من وضوحه، أو أضف الدواء يدوياً من شاشة الأدوية.")
                                    .font(.footnote)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.vertical, 6)
                            } else {
                                ForEach(Array(extracted.enumerated()), id: \.element.id) { index, item in
                                    ExtractedMedicationRow(
                                        item: item,
                                        isSelected: selectedIDs.contains(item.id),
                                        isAlreadyAdded: isAlreadyAdded(item),
                                        onToggle: { toggle(item.id) }
                                    )
                                    if index < extracted.count - 1 { FormDivider() }
                                }
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(
                title: selectedIDs.isEmpty ? "إضافة الأدوية المحددة" : "إضافة \(selectedIDs.count) دواء محدد",
                symbolName: "checkmark",
                tint: JorahColor.success
            ) {
                addSelected()
            }
            .disabled(selectedIDs.isEmpty)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .onChange(of: photoSelection) {
            guard let photoSelection else { return }
            recognizeText(from: photoSelection)
        }
        .alert("تعذّر تحليل الصورة", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .animation(.spring(duration: 0.3), value: extracted)
        .tint(JorahColor.tint)
    }

    private func toggle(_ id: PrescriptionImportParser.ExtractedMedication.ID) {
        if selectedIDs.contains(id) { selectedIDs.remove(id) } else { selectedIDs.insert(id) }
    }

    private func analyze() {
        extracted = PrescriptionImportParser.extractMedications(from: text)
        // الأدوية المضافة مسبقاً تُعرض للعلم لكن لا تُحدَّد ولا تُكرَّر.
        selectedIDs = Set(extracted.filter { !isAlreadyAdded($0) }.map(\.id))
        hasAnalyzed = true
    }

    /// هل الدواء مضاف فعلاً؟ بالاسم نفسه، أو بنفس المادة الفعالة في الكتالوج (اسم تجاري آخر لنفس الدواء).
    private func isAlreadyAdded(_ item: PrescriptionImportParser.ExtractedMedication) -> Bool {
        let key = DrugCatalog.normalizedKey(item.name)
        return model.medications.contains { existing in
            if DrugCatalog.normalizedKey(existing.name) == key { return true }
            guard let ingredientID = item.match?.entry.id else { return false }
            return DrugCatalog.matches(for: existing.name, limit: 1).first(where: { $0.isConfident })?.entry.id == ingredientID
        }
    }

    /// يحمّل بيانات الصورة المختارة ويستخرج نصها عبر Vision، ثم يضيفه إلى حقل النص القابل للتعديل.
    private func recognizeText(from item: PhotosPickerItem) {
        isRecognizingImage = true
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            var recognized: String?
            if let data {
                recognized = await PrescriptionTextRecognizer.recognizeText(in: data)
            }
            await MainActor.run {
                if let recognized {
                    text = text.isEmpty ? recognized : text + "\n" + recognized
                } else {
                    errorMessage = "تعذّر قراءة أي نص من هذه الصورة. جرّب صورة أوضح، أو الصق النص يدوياً."
                }
                isRecognizingImage = false
                photoSelection = nil
            }
        }
    }

    /// يسجّل كل دواء محدد ببطاقته الافتراضية، ويجدول جرعاته اليومية بعدد المرات المستخرج من النص.
    private func addSelected() {
        for item in extracted where selectedIDs.contains(item.id) && !isAlreadyAdded(item) {
            let doseTimes = ReminderItem.defaultDoseTimes(count: item.dosesPerDay)
            let occurrences = ReminderItem.medicationOccurrences(
                title: item.name,
                detail: "",
                times: doseTimes,
                rule: .daily,
                isCritical: false
            )
            model.registerMedication(MedicationInfo(name: item.name))
            model.add(occurrences)
        }
        onDismiss()
    }
}

/// صف دواء مكتشف واحد: شارة اختيار، الاسم ومادته الفعالة، وعدد مرات الاستخدام في اليوم.
private struct ExtractedMedicationRow: View {
    let item: PrescriptionImportParser.ExtractedMedication
    let isSelected: Bool
    var isAlreadyAdded = false
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: isAlreadyAdded ? "checkmark.seal.fill" : (isSelected ? "checkmark.circle.fill" : "circle"))
                    .font(.title3)
                    .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(item.match?.entry.ingredient ?? item.rawLine)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isAlreadyAdded {
                    Text("مضاف مسبقاً")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(JorahColor.textSecondary)
                } else {
                    Text(item.dosesPerDay == 1 ? "مرة/يوم" : "\(item.dosesPerDay) مرات/يوم")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(JorahColor.warning)
                }
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .disabled(isAlreadyAdded)
        .opacity(isAlreadyAdded ? 0.55 : 1)
        .accessibilityLabel(isAlreadyAdded ? "\(item.name)، مضاف مسبقاً" : "\(item.name)، \(item.dosesPerDay) مرات في اليوم")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        VStack { PrescriptionImportCard(model: HomeModel(items: ReminderItem.sampleItems())) }
            .padding()
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
