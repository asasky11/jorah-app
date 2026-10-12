import SwiftUI

/// شاشة المريض في وضع رعاية الزهايمر الميسّر: واجهة فاتحة دافئة بثلاثة عناصر ضخمة فقط،
/// شريط تطميني باليوم والفترة بالكلمات، بطاقة الجرعة الحالية بصورة الحبة ولونها،
/// وأزرار عملاقة للتناول والاتصال بالقريب والعودة إلى البيت.
struct AlzheimerHomeView: View {
    let home: HomeModel
    let caregivers: CaregiverModel
    let profile: MedicalProfile
    let homeAddress: String
    /// مراقب النطاق الآمن: يحدد نص الشريط العلوي ويطلق تنبيه مقدم الرعاية عند الخروج.
    let monitor: SafeZoneMonitor
    /// فتح التطبيق الكامل مؤقتاً لمقدم الرعاية.
    let onOpenFullApp: () -> Void
    /// إيقاف وضع الزهايمر والعودة إلى الواجهة العادية.
    let onDisableMode: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var justTookDose = false
    @State private var isShowingMemoryBank = false
    @State private var isShowingCaregiverOptions = false
    /// رسالة تظهر عندما يتعذّر الاتصال أو فتح الخرائط.
    @State private var actionErrorMessage: String?

    /// الخلفية العاجية الدافئة المخصصة لكبار السن.
    private let background = Color(hex: 0xF9EFE6)

    private var caregiverName: String {
        if let active = caregivers.caregivers.first(where: { $0.status == .active }) { return active.name }
        return caregivers.caregivers.first?.name ?? "القريب"
    }

    private var caregiverPhone: String {
        if !profile.caregiverPhone.isEmpty { return profile.caregiverPhone }
        return caregivers.caregivers.first(where: { !$0.phone.isEmpty })?.phone ?? ""
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()

            VStack(spacing: 18) {
                OrientationBanner(isOutside: monitor.isOutside, isMonitoring: monitor.isMonitoring)

                if let dose = home.nextDue {
                    CurrentDoseCard(
                        dose: dose,
                        info: home.medicationInfo(named: dose.title),
                        justTookDose: justTookDose
                    ) {
                        takeDose(dose)
                    }
                } else {
                    NoDoseCard()
                }

                GiantButton(
                    title: "اتصال بـ\(caregiverName)",
                    symbolName: "phone.fill",
                    tint: Color(hex: 0x2F6FA8),
                    leading: { CaregiverAvatar(initial: String(caregiverName.prefix(1)), isActive: true, size: 44) }
                ) {
                    call(caregiverPhone)
                }
                .disabled(caregiverPhone.isEmpty)
                .opacity(caregiverPhone.isEmpty ? 0.5 : 1)

                GiantButton(
                    title: "طريقي إلى البيت",
                    symbolName: "house.fill",
                    tint: Color(hex: 0xC98A1E),
                    leading: { Image(systemName: "location.fill").font(.title2) }
                ) {
                    takeMeHome()
                }

                Spacer(minLength: 0)

                HStack(spacing: 10) {
                    Button {
                        isShowingMemoryBank = true
                    } label: {
                        Label("من هذا؟", systemImage: "person.crop.rectangle.stack")
                            .font(.headline)
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.85), in: Capsule())
                    }
                    .buttonStyle(.pressable)

                    // زر مقدم الرعاية: نقرة عادية تفتح نافذة خيارات (فتح التطبيق الكامل أو إيقاف الوضع).
                    Button {
                        isShowingCaregiverOptions = true
                    } label: {
                        Label("لمقدم الرعاية", systemImage: "gearshape.fill")
                            .font(.headline)
                            .foregroundStyle(Color(hex: 0x5B6B78))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.85), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityHint("يفتح خيارات مقدم الرعاية")
                }
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.vertical, 12)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .preferredColorScheme(.light)
        .environment(\.colorScheme, .light)
        .centeredModal(isPresented: $isShowingMemoryBank) {
            MemoryBankWindow(caregivers: caregivers.caregivers, onCall: call, onDismiss: { isShowingMemoryBank = false })
        }
        .centeredModal(isPresented: $isShowingCaregiverOptions) {
            CaregiverOptionsWindow(
                onOpenFullApp: {
                    isShowingCaregiverOptions = false
                    onOpenFullApp()
                },
                onDisableMode: {
                    isShowingCaregiverOptions = false
                    onDisableMode()
                },
                onDismiss: { isShowingCaregiverOptions = false }
            )
        }
        .alert("تعذّر الإجراء", isPresented: Binding(get: { actionErrorMessage != nil }, set: { if !$0 { actionErrorMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(actionErrorMessage ?? "")
        }
        // عند رصد خروج من النطاق تُفتح رسالة جاهزة بموقع المريض إلى المراقب الصحي.
        .onChange(of: monitor.pendingAlert?.id, initial: true) {
            sendPendingAlert()
        }
    }

    private func sendPendingAlert() {
        guard let alert = monitor.pendingAlert else { return }
        guard let url = alert.smsURL else {
            monitor.acknowledgeAlert(sent: false)
            actionErrorMessage = "خرجت من النطاق الآمن، لكن لا يوجد رقم للمراقب الصحي لإرسال موقعك."
            return
        }
        openURL(url) { accepted in
            monitor.acknowledgeAlert(sent: accepted)
            if !accepted {
                actionErrorMessage = "تعذّر فتح الرسائل لإرسال الموقع. الرقم: \(PhoneDialer.normalizedDigits(alert.caregiverPhone))"
            }
        }
    }

    private func takeDose(_ dose: ReminderItem) {
        home.markTaken(dose.id)
        withAnimation(.spring(duration: 0.4)) { justTookDose = true }
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.spring(duration: 0.4)) { justTookDose = false }
        }
    }

    /// يتصل بالرقم بعد تطبيعه (الأرقام العربية تُحوَّل إلى غربية)، ويعرض رسالة إن تعذّر الاتصال.
    private func call(_ phone: String) {
        PhoneDialer.call(phone, using: openURL) { message in
            actionErrorMessage = message
        }
    }

    /// يفتح الخرائط بوضع التوجيه إلى عنوان المنزل، أو إلى موقع «المنزل» المحفوظ في الخرائط.
    private func takeMeHome() {
        let destination = homeAddress.isEmpty ? "Home" : homeAddress
        guard let query = destination.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "maps://?daddr=\(query)&dirflg=w") else { return }
        openURL(url) { accepted in
            if !accepted { actionErrorMessage = "تعذّر فتح الخرائط على هذا الجهاز." }
        }
    }
}

// MARK: - الأقسام

/// شريط تطميني كبير: «أنت في المنزل بأمان» واليوم والفترة بالكلمات دون أرقام،
/// ويتحول إلى تحذير أحمر عند الخروج من النطاق الآمن.
private struct OrientationBanner: View {
    let isOutside: Bool
    let isMonitoring: Bool

    private var statusTitle: LocalizedStringKey {
        if isOutside { return "أنت خارج النطاق الآمن، اضغط «طريقي إلى البيت»" }
        return isMonitoring ? "أنت في المنزل بأمان" : "يومك بخير"
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 8) {
                Label(statusTitle, systemImage: isOutside ? "exclamationmark.triangle.fill" : "house.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isOutside ? Color(hex: 0xD9534F) : Color(hex: 0x2D8A6B))
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    Text(context.date, format: .dateTime.weekday(.wide))
                    Text(DayPeriod(date: context.date).adverb)
                }
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .padding(.horizontal, 12)
            .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(isOutside ? Color(hex: 0xD9534F) : .clear, lineWidth: 2)
            )
            .animation(.spring(duration: 0.3), value: isOutside)
            .accessibilityElement(children: .combine)
        }
    }
}

/// بطاقة الجرعة الحالية: صورة الحبة بحجم 100 نقطة، وصفها بالفترة واللون، والوقت، وزر «أخذت الدواء» العملاق.
private struct CurrentDoseCard: View {
    let dose: ReminderItem
    let info: MedicationInfo?
    let justTookDose: Bool
    let onTake: () -> Void

    private var description: String {
        let color = info?.color.feminineTitle ?? "البيضاء"
        return "حبة \(dose.period.title) (\(color))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Text("دواؤك الآن")
                .font(.headline)
                .foregroundStyle(Color(hex: 0x5B6B78))

            PillVisual(shape: info?.shape ?? .round, color: info?.color ?? .white, size: 100)
                .frame(width: 120, height: 120)
                .background(Color(hex: 0xF4F6F8), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(spacing: 4) {
                Text(description)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color(hex: 0x0E3A5A))
                    .multilineTextAlignment(.center)
                Text("\(dose.title) • \(Text(dose.time, format: .dateTime.hour().minute()))")
                    .font(.title3)
                    .foregroundStyle(Color(hex: 0x5B6B78))
            }

            Button {
                onTake()
            } label: {
                Label(justTookDose ? "أحسنت! تم تسجيل الدواء" : "أخذت الدواء", systemImage: "checkmark")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 70)
                    .background(Color(hex: 0x3E9A5C), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.pressable)
            .disabled(justTookDose)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color(hex: 0x3E9A5C).opacity(0.5), lineWidth: 2)
        )
    }
}

/// عندما لا توجد جرعة معلّقة اليوم.
private struct NoDoseCard: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color(hex: 0x3E9A5C))
            Text("أخذت كل أدوية اليوم")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
            Text("لا يوجد دواء الآن. استرح.")
                .font(.title3)
                .foregroundStyle(Color(hex: 0x5B6B78))
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// زر عملاق بارتفاع 70 نقطة بأيقونة ونص كبير.
private struct GiantButton<Leading: View>: View {
    let title: String
    let symbolName: String
    let tint: Color
    @ViewBuilder let leading: () -> Leading
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 14) {
                leading()
                    .foregroundStyle(.white)
                Text(title)
                    .font(.system(size: 24, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                Image(systemName: symbolName)
                    .font(.title2.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .background(tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}

/// نافذة خيارات مقدم الرعاية: فتح التطبيق الكامل مؤقتاً، أو إيقاف وضع الزهايمر.
private struct CaregiverOptionsWindow: View {
    let onOpenFullApp: () -> Void
    let onDisableMode: () -> Void
    let onDismiss: () -> Void

    @State private var isConfirmingDisable = false

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "خيارات مقدم الرعاية", onCancel: onDismiss)

            VStack(spacing: 12) {
                Text("هذه الخيارات لمقدم الرعاية فقط. شاشة المريض تبقى كما هي حتى تختار غير ذلك.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 4)

                OptionButton(
                    title: "فتح التطبيق الكامل",
                    subtitle: "إدارة الأدوية والمواعيد والشركاء، ثم العودة إلى شاشة المريض",
                    symbolName: "square.grid.2x2.fill",
                    tint: JorahColor.primary,
                    action: onOpenFullApp
                )

                OptionButton(
                    title: "إيقاف وضع الزهايمر",
                    subtitle: "العودة إلى الواجهة العادية بشكل دائم",
                    symbolName: "brain.head.profile",
                    tint: JorahColor.alert
                ) {
                    isConfirmingDisable = true
                }

                Button("تراجع") { onDismiss() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: JorahMetrics.minTouchTarget)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .alert("إيقاف وضع الزهايمر؟", isPresented: $isConfirmingDisable) {
            Button("إيقاف", role: .destructive) { onDisableMode() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("ستعود الواجهة إلى وضعها العادي بكل تفاصيلها. يمكن إعادة التفعيل من الإعدادات أو الملف الطبي.")
        }
    }
}

private struct OptionButton: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(tint, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

/// بنك الذاكرة البصرية «من هذا؟»: صور الأقارب وأسماؤهم وصلة قرابتهم مع زر اتصال.
private struct MemoryBankWindow: View {
    let caregivers: [Caregiver]
    let onCall: (String) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "من هذا؟", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: 12) {
                    if caregivers.isEmpty {
                        Text("لم يُضَف أقارب بعد. يضيفهم مقدم الرعاية من شاشة شركاء الرعاية.")
                            .font(.body)
                            .foregroundStyle(JorahColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 24)
                    }
                    ForEach(caregivers) { person in
                        HStack(spacing: 14) {
                            CaregiverAvatar(initial: person.initial, isActive: person.status == .active, size: 64)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(person.name)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text(person.relation.title)
                                    .font(.title3)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            Spacer()
                            if !person.phone.isEmpty {
                                Button {
                                    onCall(person.phone)
                                } label: {
                                    Image(systemName: "phone.fill")
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .frame(width: 54, height: 54)
                                        .background(Color(hex: 0x2F6FA8), in: Circle())
                                }
                                .buttonStyle(.pressable)
                                .accessibilityLabel("اتصال بـ\(person.name)")
                            }
                        }
                        .padding(14)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }
        }
    }
}

#Preview {
    AlzheimerHomeView(
        home: HomeModel(items: ReminderItem.sampleItems()),
        caregivers: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        profile: MedicalProfile(name: "أحمد", ageGroup: .over60, isAlzheimerModeEnabled: true, caregiverPhone: "0551234567", prefersLightInterface: true),
        homeAddress: "",
        monitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        onOpenFullApp: {},
        onDisableMode: {}
    )
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
