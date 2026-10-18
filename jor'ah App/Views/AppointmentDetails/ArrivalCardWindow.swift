import SwiftUI

/// بطاقة تأكيد الوصول: تظهر تلقائياً عند دخول المريض نطاق المستشفى. تأكيد الحضور، اسم الطبيب والعيادة،
/// تعليمات الوصول (المبنى والعيادة)، وبطاقة الأدوية الشاملة لعرضها على الطبيب فور دخول الغرفة.
struct ArrivalCardWindow: View {
    let appointment: ReminderItem
    let hospitalRecord: HospitalRecord?
    let medicalID: MedicalIDData
    let onConfirm: () -> Void
    let onDismiss: () -> Void

    @State private var isShowingMedicalID = false
    @State private var voice = VoiceGuide()

    private let arabic = Locale(identifier: "ar")

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تأكيد الوصول", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    VStack(spacing: 10) {
                        Image(systemName: "building.2.crop.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(JorahColor.success)
                            .symbolEffect(.bounce, value: appointment.id)
                        Text("لقد وصلت إلى موقع المستشفى بنجاح")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .multilineTextAlignment(.center)
                        if let location = appointment.location, !location.isEmpty {
                            Text(location)
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()

                    FormCard(title: "بيانات الموعد", symbolName: "stethoscope", tint: JorahColor.appointment) {
                        FormRow(symbolName: "clock", title: "الوقت") {
                            Text(appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(JorahColor.textPrimary)
                        }
                        FormDivider()
                        FormRow(symbolName: "cross.case", title: "العيادة") {
                            Text(appointment.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                                .multilineTextAlignment(.trailing)
                        }
                        if !appointment.detail.isEmpty {
                            FormDivider()
                            FormRow(symbolName: "person.text.rectangle", title: "الطبيب") {
                                Text(appointment.detail)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                        if let record = hospitalRecord, !record.fileNumber.isEmpty {
                            FormDivider()
                            FormRow(symbolName: "number", title: "رقم الملف") {
                                Text(record.fileNumber)
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(JorahColor.textPrimary)
                            }
                        }
                        if let notes = appointment.notes, !notes.isEmpty {
                            FormDivider()
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "signpost.right.fill")
                                    .foregroundStyle(JorahColor.warning)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("تعليمات الوصول")
                                        .font(.caption)
                                        .foregroundStyle(JorahColor.textSecondary)
                                    Text(notes)
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 6)
                        }
                    }

                    Button {
                        isShowingMedicalID = true
                    } label: {
                        Label("بطاقة الأدوية الشاملة لعرضها على الطبيب", systemImage: "person.text.rectangle.fill")
                            .font(.headline)
                            .foregroundStyle(JorahColor.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(JorahColor.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)

                    Button {
                        if voice.isSpeaking { voice.stop() } else { voice.speak(spokenText) }
                    } label: {
                        Label(voice.isSpeaking ? "إيقاف" : "اسمع بيانات الموعد", systemImage: voice.isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                    }
                    .buttonStyle(.pressable)
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: "تأكيد الحضور", symbolName: "checkmark.seal.fill", tint: JorahColor.success) { onConfirm() }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .centeredModal(isPresented: $isShowingMedicalID) {
            MedicalIDCardWindow(data: medicalID, onDismiss: { isShowingMedicalID = false })
        }
        .onDisappear { voice.stop() }
        .tint(JorahColor.tint)
    }

    private var spokenText: String {
        var text = "وصلت إلى المستشفى. موعدك \(appointment.title)"
        if !appointment.detail.isEmpty { text += " مع \(appointment.detail)" }
        text += " الساعة \(appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))."
        if let notes = appointment.notes, !notes.isEmpty { text += " \(notes)." }
        if let record = hospitalRecord, !record.fileNumber.isEmpty { text += " رقم ملفك \(record.fileNumber)." }
        return text
    }
}
