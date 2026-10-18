import SwiftUI

// MARK: - لوحة الاتصال بالوجوه

/// دوائر كبيرة بصور أقرب ثلاثة أشخاص وصفتهم؛ لمسة واحدة على الصورة تبدأ الاتصال مباشرة.
struct FamilyFacesRow: View {
    let caregivers: [Caregiver]
    let onCall: (Caregiver) -> Void

    /// النشطون وأصحاب الأرقام أولاً، بحد أقصى ثلاثة.
    private var faces: [Caregiver] {
        let withPhone = caregivers.filter { !$0.phone.isEmpty }
        let ordered = withPhone.filter { $0.status == .active } + withPhone.filter { $0.status != .active }
        return Array(ordered.prefix(3))
    }

    var body: some View {
        if !faces.isEmpty {
            VStack(spacing: 10) {
                Text("عائلتي: المس الصورة للاتصال")
                    .font(.headline)
                    .foregroundStyle(Color(hex: 0x5B6B78))
                HStack(alignment: .top, spacing: 14) {
                    ForEach(faces) { person in
                        Button {
                            onCall(person)
                        } label: {
                            VStack(spacing: 8) {
                                FamilyFace(photoData: person.photoData, initial: person.initial, size: 92)
                                    .overlay(alignment: .bottomTrailing) {
                                        Image(systemName: "phone.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 30, height: 30)
                                            .background(Color(hex: 0x2F6FA8), in: Circle())
                                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                                    }
                                Text(person.name)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(Color(hex: 0x0E3A5A))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text(person.relation.title)
                                    .font(.subheadline)
                                    .foregroundStyle(Color(hex: 0x5B6B78))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel("اتصال بـ\(person.name)، \(person.relation.title)")
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}

/// وجه القريب: صورته إن وُجدت وإلا الحرف الأول في دائرة ملونة.
struct FamilyFace: View {
    let photoData: Data?
    let initial: String
    let size: CGFloat

    var body: some View {
        Group {
            if let photoData, let image = PlatformImage.make(from: photoData) {
                image.resizable().scaledToFill()
            } else {
                Text(initial)
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: 0x2F6FA8))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
    }
}

// MARK: - الدرع الذكي لمنع الجرعة المزدوجة

/// بطاقة طمأنة كبيرة بعد تناول الدواء: «أنت بخير.. تناولت دواء الصباح الساعة ٨:٠٠ بنجاح»،
/// تبقى على الشاشة حتى يقترب موعد الجرعة التالية، فلا يكرر المريض الجرعة إن شكّ.
struct ReassuranceCard: View {
    let lastTaken: ReminderItem
    let nextDose: ReminderItem?
    let confirmedBy: String?

    private let green = Color(hex: 0x3E9A5C)
    private let arabic = Locale(identifier: "ar")

    private var takenTime: String {
        (lastTaken.completedAt ?? lastTaken.time).formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic))
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(green)
                .symbolEffect(.bounce, value: lastTaken.id)
            Text("أنت بخير 🌿")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
            Text("تناولت دواء \(lastTaken.period.title) الساعة \(takenTime) بنجاح")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let confirmedBy {
                Label("أكّدها \(confirmedBy)", systemImage: "person.fill.checkmark")
                    .font(.title3)
                    .foregroundStyle(Color(hex: 0x5B6B78))
            }
            Text("لا تأخذ حبة أخرى الآن.")
                .font(.title3.weight(.medium))
                .foregroundStyle(green)
            if let nextDose {
                FormDivider()
                Label(
                    "الجرعة القادمة \(nextDose.period.adverb) الساعة \(nextDose.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))",
                    systemImage: nextDose.period.symbolName
                )
                .font(.title3)
                .foregroundStyle(Color(hex: 0x5B6B78))
                .multilineTextAlignment(.center)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(green.opacity(0.6), lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

/// جرعة قادمة لم يقترب وقتها بعد: معلومة هادئة بلا زر تناول (الزر يظهر قبل الموعد بساعة).
struct UpcomingDoseInfoCard: View {
    let dose: ReminderItem
    let info: MedicationInfo?

    private let arabic = Locale(identifier: "ar")

    var body: some View {
        HStack(spacing: 16) {
            PillVisual(shape: info?.shape ?? .round, color: info?.color ?? .white, size: 56)
                .frame(width: 72, height: 72)
                .background(Color(hex: 0xF4F6F8), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text("دواؤك القادم \(dose.period.adverb)")
                    .font(.headline)
                    .foregroundStyle(Color(hex: 0x5B6B78))
                Text("الساعة \(dose.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color(hex: 0x0E3A5A))
                Text("سنذكّرك عندما يحين وقته. لا تأخذه الآن.")
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: 0x5B6B78))
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - رسالة الطمأنة الصوتية

/// بطاقة كبيرة عليها صورة القريب؛ لمسة في أي مكان تُسمع رسالته الصوتية بوضوح.
struct VoiceDropCard: View {
    let event: CareFeedEvent
    let photoData: Data?
    let isPlaying: Bool
    let onPlay: () -> Void
    let onDismiss: () -> Void

    private let arabic = Locale(identifier: "ar")

    var body: some View {
        Button(action: onPlay) {
            VStack(spacing: 14) {
                HStack {
                    Label(event.kind == .textCard ? "رسالة من \(event.authorName)" : "رسالة طمأنة من \(event.authorName)", systemImage: event.kind == .textCard ? "text.bubble.fill" : "waveform.circle.fill")

                        .font(.headline)
                        .foregroundStyle(Color(hex: 0x2F6FA8))
                    Spacer()
                    Text(event.date, format: .relative(presentation: .named).locale(arabic))
                        .font(.caption)
                        .foregroundStyle(Color(hex: 0x5B6B78))
                }
                FamilyFace(photoData: photoData, initial: String(event.authorName.prefix(1)), size: event.kind == .textCard ? 84 : 120)
                if event.kind == .textCard, let text = event.text {
                    Text(text)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Color(hex: 0x0E3A5A))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Label(isPlaying ? "جارٍ التشغيل…" : (event.kind == .textCard ? "المس لتسمع الرسالة" : "المس هنا لتسمع \(event.authorName)"), systemImage: isPlaying ? "speaker.wave.3.fill" : "play.circle.fill")

                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 70)
                    .background(Color(hex: 0x2F6FA8), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color(hex: 0x2F6FA8).opacity(0.6), lineWidth: 2))
        }
        .buttonStyle(.pressable)
        .overlay(alignment: .topLeading) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color(hex: 0x5B6B78))
                    .frame(width: 36, height: 36)
                    .background(Color.white, in: Circle())
            }
            .buttonStyle(.pressable)
            .padding(8)
            .accessibilityLabel("إخفاء الرسالة")
        }
        .accessibilityHint("يشغّل الرسالة الصوتية")
    }
}

// MARK: - زر احتياج العون الهادئ

/// زر مطمئن باسم «أحتاج للتحدث مع عائلتي» بدل زر طوارئ أحمر صاخب.
struct CalmHelpButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "hand.raised.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.2), in: Circle())
                Text("أحتاج للتحدث مع عائلتي 🤝")
                    .font(.system(size: 24, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(Color(hex: 0x6B4E9E), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يبلغ عائلتك بأنك تحتاج إليهم مع موقعك")
    }
}

/// رسالة مهدئة بعد الضغط على زر العون: من أُبلغ، وماذا يفعل المريض الآن.
struct CalmHelpSentWindow: View {
    let names: [String]
    let sentViaCloud: Bool
    let onDismiss: () -> Void

    private var namesText: String {
        switch names.count {
        case 0: return "عائلتك"
        case 1: return names[0]
        case 2: return "\(names[0]) و\(names[1])"
        default: return names.dropLast().joined(separator: "، ") + " و" + names[names.count - 1]
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.message.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color(hex: 0x6B4E9E))
            Text("تم إبلاغ \(namesText)")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color(hex: 0x0E3A5A))
                .multilineTextAlignment(.center)
            Text(sentViaCloud
                 ? "سيتصلون بك خلال لحظات. ابقَ في مكانك بأمان، وتنفّس بهدوء."
                 : "أُرسلت رسالة بموقعك. ابقَ في مكانك بأمان، وتنفّس بهدوء.")
                .font(.title3)
                .foregroundStyle(Color(hex: 0x5B6B78))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onDismiss) {
                Text("حسناً")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .background(Color(hex: 0x6B4E9E), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.pressable)
        }
        .padding(24)
    }
}

// MARK: - بوصلة الوعي بالزمان والمكان

/// الشريط العلوي الدائم بثلاث معلومات بلغة إنسانية: الآن (اليوم والفترة)، أين أنت، وموعدك القادم؛
/// لونه يتغير مع ساعات النهار والليل.
struct OrientationCompassBar: View {
    let zoneState: PatientZoneState
    let isMonitoring: Bool
    let homeLabel: String
    let nextAppointment: ReminderItem?
    let nextDose: ReminderItem?

    private let arabic = Locale(identifier: "ar")

    private func palette(for period: DayPeriod) -> (background: Color, text: Color, emoji: String) {
        switch period {
        case .morning: (Color(hex: 0xFFF3C4), Color(hex: 0x7A5A00), "☀️")
        case .afternoon: (Color(hex: 0xFFE6B3), Color(hex: 0x8A4B00), "🌤️")
        case .evening: (Color(hex: 0xFFD1B0), Color(hex: 0x7A3A1A), "🌇")
        case .night: (Color(hex: 0x1E2A44), Color(hex: 0xEAF0FF), "🌙")
        }
    }

    private var whereText: String {
        switch zoneState {
        case .home: isMonitoring ? "أنت في: \(homeLabel) 🏠" : "أنت في: \(homeLabel)"
        case .accompanied(let name): "أنت برفقة \(name) 🤝"
        case .caution: "أنت قريب من \(homeLabel) 🚶"
        case .emergency: "أنت بعيد عن \(homeLabel)، اطلب العون 🧭"
        }
    }

    private func nextText(now: Date) -> String {
        let calendar = Calendar.current
        if let appointment = nextAppointment {
            let day = calendar.isDateInToday(appointment.time) ? "اليوم" : "غداً"
            return "موعدك القادم: \(day) \(appointment.period.adverb) 🩺"
        }
        if let dose = nextDose, calendar.isDateInToday(dose.time) {
            return "دواؤك القادم: \(dose.period.adverb) 💊"
        }
        return "لا مواعيد اليوم، استرح 🌿"
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let period = DayPeriod(date: context.date)
            let colors = palette(for: period)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("الآن:")
                        .font(.headline)
                        .foregroundStyle(colors.text.opacity(0.8))
                    Text("\(period.title) \(context.date.formatted(Date.FormatStyle().weekday(.wide).locale(arabic))) \(colors.emoji)")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(colors.text)
                    Spacer()
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(colors.text)
                }
                Text(whereText)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(colors.text)
                Text(nextText(now: context.date))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(colors.text)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .animation(.easeInOut(duration: 0.6), value: period)
            .accessibilityElement(children: .combine)
        }
    }
}
