import SwiftUI

/// نافذة «حان وقت موعدك»: تظهر عند حلول وقت موعد طبي معلّق، وتعرض زر بدء التوجيه على الخريطة إن كان للموعد موقع.
struct AppointmentDueWindow: View {
    let appointment: ReminderItem
    let onStartNavigation: () -> Void
    let onDismiss: () -> Void

    private let arabic = Locale(identifier: "ar")

    private var hasLocation: Bool {
        appointment.hasDestination || appointment.location?.isEmpty == false
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "حان وقت موعدك", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    VStack(spacing: 10) {
                        Image(systemName: "stethoscope.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(JorahColor.appointment)
                            .symbolEffect(.pulse)
                        Text(appointment.title)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.warning)
                        if let location = appointment.location, !location.isEmpty {
                            Label(location, systemImage: "mappin.and.ellipse")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()

                    if hasLocation {
                        PrimaryButton(title: "ابدأ التوجه إلى الموقع", symbolName: "location.fill", tint: JorahColor.success, height: 50) {
                            onStartNavigation()
                        }
                        Text("عند وصولك إلى الموقع سنسألك للتأكد من وصولك.")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    Button(action: onDismiss) {
                        Text("لاحقاً")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: JorahMetrics.minTouchTarget)
                    }
                    .buttonStyle(.pressable)
                }
                .padding(JorahMetrics.screenMargin)
            }
        }
        .tint(JorahColor.tint)
    }
}

/// نافذة «هل وصلت إلى الموقع؟»: تظهر عند دخول المريض نطاق موقع الموعد؛ «نعم» تفتح بطاقة الوصول،
/// و«لم أصل بعد» تؤجل السؤال عشر دقائق.
struct ArrivalConfirmationWindow: View {
    let appointment: ReminderItem
    let onArrived: () -> Void
    let onNotYet: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "هل وصلت إلى الموقع؟", onCancel: onNotYet)

            VStack(spacing: JorahMetrics.cardSpacing) {
                VStack(spacing: 10) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(JorahColor.success)
                        .symbolEffect(.bounce, value: appointment.id)
                    Text("يبدو أنك وصلت إلى موقع موعدك")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(appointment.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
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

                PrimaryButton(title: "نعم، وصلت", symbolName: "checkmark.circle.fill", tint: JorahColor.success, height: 50, action: onArrived)

                Button(action: onNotYet) {
                    Text("لم أصل بعد")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }
}
