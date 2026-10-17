import SwiftUI

/// لوحة «صحتي وApple Watch»: تربط التطبيق بتطبيق صحتي وتعرض آخر بيانات الساعة
/// (نبض القلب، أكسجين الدم، تخطيط القلب، العلامات الحيوية، النوم، الانتباه الذهني، تتبع الدورة).
struct HealthDashboardView: View {
    let health: HealthKitService
    /// لمفتاح مشاركة المؤشرات مع شركاء الرعاية.
    var settingsModel: SettingsModel? = nil

    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @State private var didLoad = false

    private let arabic = Locale(identifier: "ar")


    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    switch health.authorizationState {
                    case .unavailable:
                        UnavailableCard()
                    case .notRequested:
                        ConnectCard(isBusy: health.isSyncing) {
                            Task { await health.requestAuthorization() }
                        }
                    case .requested:
                        SyncHeaderCard(lastSync: health.lastSyncDate, isSyncing: health.isSyncing) {
                            Task { await health.sync() }
                        }

                        if let settingsModel {
                            ShareWithCaregiversCard(settingsModel: settingsModel)
                        }

                        if health.snapshot.isEmpty && !health.isSyncing {
                            EmptyDataCard {
                                Task { await health.requestAuthorization() }
                            }
                        } else {
                            if health.history.count > 1 {
                                HistoryCard(history: health.history)
                            }
                            HeartCard(snapshot: health.snapshot)
                            BloodOxygenCard(reading: health.snapshot.bloodOxygen, range: health.snapshot.bloodOxygenToday)
                            ECGCard(ecg: health.snapshot.ecg)
                            VitalsCard(snapshot: health.snapshot, manualBloodPressure: vitals?.latestBloodPressure)

                            SleepCard(sleep: health.snapshot.sleep)
                            MindfulnessCard(minutes: health.snapshot.mindfulMinutesToday, sessions: health.snapshot.mindfulSessionsToday)
                            CycleCard(cycle: health.snapshot.cycle)
                        }
                    }

                    // القياسات اليدوية متاحة دائماً، سواء رُبط صحتي أم لا.
                    if let vitals {
                        VitalsSection(store: vitals)
                    }

                    if let error = health.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle.fill")

                            .font(.footnote)
                            .foregroundStyle(JorahColor.alert)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(JorahMetrics.cardPadding)
                            .glassCard()
                    }

                    Text("البيانات تُقرأ من تطبيق صحتي على هذا الجهاز فقط ولا تُرسل إلى أي خادم. القراءات للمتابعة وليست تشخيصاً طبياً.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .refreshable { await health.sync() }
        }
        .navigationTitle("صحتي وApple Watch")
        .toolbarTitleDisplayMode(.inline)
        .task {
            guard !didLoad else { return }
            didLoad = true
            await health.refreshAuthorizationState()
            if health.authorizationState == .requested { await health.sync() }
        }
        .tint(JorahColor.tint)
    }
}

// MARK: - الربط والمزامنة

/// الجهاز لا يدعم تطبيق صحتي.
private struct UnavailableCard: View {
    var body: some View {
        FormCard(title: "صحتي غير متاح", symbolName: "heart.slash", tint: JorahColor.textSecondary) {
            Text("تطبيق صحتي غير متوفر على هذا الجهاز. افتح جرعة على iPhone المقترن بـ Apple Watch لعرض بيانات القلب والنوم والعلامات الحيوية.")
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// بطاقة الربط الأولى: ما الذي سيُقرأ وزر طلب الإذن.
private struct ConnectCard: View {
    let isBusy: Bool
    let onConnect: () -> Void

    private let items: [(symbol: String, title: String)] = [
        ("heart.fill", "نبض القلب ونبض الراحة وتغيّره"),
        ("lungs.fill", "أكسجين الدم ومعدل التنفس"),
        ("waveform.path.ecg", "تخطيط القلب"),
        ("thermometer.medium", "الحرارة وضغط الدم"),
        ("testtube.2", "سكر الدم والوزن من الأجهزة المتصلة"),

        ("bed.double.fill", "النوم ومراحله"),
        ("brain.head.profile", "الانتباه الذهني"),
        ("calendar.badge.clock", "تتبع الدورة")
    ]

    var body: some View {
        FormCard(title: "ربط تطبيق صحتي", symbolName: "applewatch", tint: JorahColor.alert) {
            Text("اسمح لجرعة بقراءة بيانات Apple Watch من صحتي لتظهر هنا إلى جانب أدويتك ومواعيدك. القراءة فقط، ولا يكتب التطبيق شيئاً في صحتي.")
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)

            ForEach(items, id: \.title) { item in
                HStack(spacing: 10) {
                    Image(systemName: item.symbol)
                        .font(.body)
                        .foregroundStyle(JorahColor.alert)
                        .frame(width: 24)
                    Text(item.title)
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                }
                .frame(minHeight: 36)
            }

            PrimaryButton(title: isBusy ? "جارٍ الربط…" : "السماح بالقراءة من صحتي", symbolName: "heart.text.square.fill", tint: JorahColor.alert, height: 50) {
                onConnect()
            }
            .disabled(isBusy)
            .padding(.top, 12)
        }
    }
}

/// شريط آخر مزامنة وزر «مزامنة الآن».
private struct SyncHeaderCard: View {
    let lastSync: Date?
    let isSyncing: Bool
    let onSync: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "applewatch.radiowaves.left.and.right")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("مزامنة مع صحتي")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                TimelineView(.everyMinute) { _ in
                    Text(lastSync.map { "آخر مزامنة \($0.formatted(.relative(presentation: .named).locale(Locale(identifier: "ar"))))" } ?? "لم تتم مزامنة بعد")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
            Spacer()
            Button {
                onSync()
            } label: {
                Group {
                    if isSyncing {
                        ProgressView().tint(JorahColor.tint)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.headline)
                            .foregroundStyle(JorahColor.tint)
                    }
                }
                .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                .background(JorahColor.tint.opacity(0.12), in: Circle())
            }
            .buttonStyle(.pressable)
            .disabled(isSyncing)
            .accessibilityLabel("مزامنة الآن")
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// الإذن طُلب لكن لم تصل أي قراءة: إما رُفض الإذن أو لا توجد ساعة.
private struct EmptyDataCard: View {
    let onReauthorize: () -> Void

    var body: some View {
        FormCard(title: "لا توجد قراءات بعد", symbolName: "applewatch.slash", tint: JorahColor.warning) {
            Text("لم تصل أي بيانات من صحتي. تأكد من ارتداء Apple Watch المقترنة، ومن السماح لجرعة بالقراءة في: الإعدادات ← الخصوصية والأمان ← الصحة ← جرعة.")
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            if let url = URL(string: "x-apple-health://") {
                Link(destination: url) {
                    Label("فتح تطبيق صحتي", systemImage: "heart.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                }
                .buttonStyle(.pressable)
            }
            Button("إعادة طلب الإذن") { onReauthorize() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.tint)
                .frame(maxWidth: .infinity)
                .frame(minHeight: JorahMetrics.minTouchTarget)
        }
    }
}

/// مفتاح مشاركة ملخص المؤشرات مع شركاء الرعاية المرتبطين.
private struct ShareWithCaregiversCard: View {
    let settingsModel: SettingsModel

    var body: some View {
        @Bindable var settings = settingsModel
        FormCard(title: "المشاركة مع شركاء الرعاية", symbolName: "person.2.wave.2.fill", tint: JorahColor.success) {
            Toggle(isOn: $settings.settings.shareHealthWithCaregivers) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.body)
                        .foregroundStyle(JorahColor.success)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("إرسال ملخص المؤشرات")
                            .font(.body)
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("النبض والأكسجين والتنفس والضغط والنوم ونتيجة تخطيط القلب فقط؛ تتبع الدورة لا يُشارك أبداً.")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)
            Text(settings.settings.shareHealthWithCaregivers
                 ? "يصل الملخص بعد كل مزامنة إلى الشركاء الذين ربطوا حسابهم برمزك، ويظهر في شاشة «موقع المريض» لديهم."
                 : "معطّل. تبقى المؤشرات على هذا الجهاز فقط.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 6)
        }
    }
}

/// اتجاه آخر ٧ أيام من السجل المحفوظ: نبض الراحة، أدنى أكسجين، ساعات النوم.
private struct HistoryCard: View {
    let history: [HealthDailyRecord]

    private var recent: [HealthDailyRecord] { Array(history.prefix(7)) }

    var body: some View {
        FormCard(title: "آخر ٧ أيام", symbolName: "chart.line.uptrend.xyaxis", tint: JorahColor.appointment) {
            HStack(spacing: 8) {
                Text("اليوم").frame(maxWidth: .infinity, alignment: .leading)
                Text("نبض الراحة").frame(width: 72)
                Text("أكسجين").frame(width: 60)
                Text("نوم").frame(width: 56)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(JorahColor.textSecondary)
            .padding(.bottom, 4)
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, record in
                HStack(spacing: 8) {
                    Text(record.day, format: .dateTime.weekday(.abbreviated).day())
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(record.restingHeartRate.map { "\(Int($0))" } ?? "—")
                        .frame(width: 72)
                    Text(record.minimumBloodOxygen.map { "\(Int($0))٪" } ?? "—")
                        .foregroundStyle((record.minimumBloodOxygen ?? 100) < 90 ? JorahColor.alert : JorahColor.textPrimary)
                        .frame(width: 60)
                    Text(record.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + " س" } ?? "—")
                        .frame(width: 56)
                }
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.textPrimary)
                .frame(minHeight: 36)
                .accessibilityElement(children: .combine)
                if index < recent.count - 1 { FormDivider() }
            }
            Text("يُحفظ سجل ٩٠ يوماً على الجهاز لمتابعة التغيّر مع الوقت.")
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 6)
        }
    }
}

// MARK: - بطاقات البيانات

/// نبض القلب: القيمة الحالية كبيرة، ومدى اليوم، ونبض الراحة، وتغيّر النبض.
private struct HeartCard: View {
    let snapshot: HealthSnapshot

    var body: some View {
        FormCard(title: "نبض القلب", symbolName: "heart.fill", tint: JorahColor.alert) {
            if let reading = snapshot.heartRate {
                HeroValue(value: reading.value.formatted(.number.precision(.fractionLength(0))), unit: "نبضة/دقيقة", date: reading.date, tint: JorahColor.alert)
                FormDivider()
                if let range = snapshot.heartRateToday {
                    MetricRow(symbolName: "arrow.up.arrow.down", title: "مدى اليوم", value: "\(Int(range.minimum)) – \(Int(range.maximum))", unit: "نبضة/دقيقة")
                    FormDivider()
                }
                MetricRow(symbolName: "bed.double", title: "نبض الراحة", value: snapshot.restingHeartRate.map { "\(Int($0.value))" }, unit: "نبضة/دقيقة", date: snapshot.restingHeartRate?.date)
                FormDivider()
                MetricRow(symbolName: "waveform", title: "تغيّر النبض (HRV)", value: snapshot.heartRateVariability.map { "\(Int($0.value))" }, unit: "م.ث", date: snapshot.heartRateVariability?.date)
            } else {
                NoReadingText()
            }
        }
    }
}

/// أكسجين الدم: آخر قراءة ومدى اليوم.
private struct BloodOxygenCard: View {
    let reading: HealthReading?
    let range: HealthRange?

    /// أقل من ٩٠٪ تحذير، وأقل من ٩٥٪ تنبيه خفيف.
    private var tint: Color {
        guard let reading else { return JorahColor.appointment }
        if reading.value < 90 { return JorahColor.alert }
        if reading.value < 95 { return JorahColor.warning }
        return JorahColor.appointment
    }

    var body: some View {
        FormCard(title: "أكسجين الدم", symbolName: "lungs.fill", tint: tint) {
            if let reading {
                HeroValue(value: reading.value.formatted(.number.precision(.fractionLength(0))), unit: "٪", date: reading.date, tint: tint)
                if let range {
                    FormDivider()
                    MetricRow(symbolName: "arrow.up.arrow.down", title: "مدى اليوم", value: "\(Int(range.minimum)) – \(Int(range.maximum))", unit: "٪")
                }
                if reading.value < 90 {
                    Label("القراءة منخفضة. إن تكررت أو صاحبها ضيق نفس تواصل مع الطبيب.", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.alert)
                        .padding(.top, 8)
                }
            } else {
                NoReadingText()
            }
        }
    }
}

/// تخطيط القلب: التصنيف ومتوسط النبض والأعراض.
private struct ECGCard: View {
    let ecg: ECGSummary?

    private var tint: Color {
        switch ecg?.verdict {
        case .normal: JorahColor.success
        case .atrialFibrillation: JorahColor.alert
        case .inconclusive, .unknown: JorahColor.warning
        case nil: JorahColor.appointment
        }
    }

    var body: some View {
        FormCard(title: "تخطيط القلب", symbolName: "waveform.path.ecg", tint: tint) {
            if let ecg {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: ecg.verdict == .normal ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(tint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ecg.classificationText)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(ecg.date, format: .dateTime.weekday(.wide).day().month().hour().minute())
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                FormDivider()
                MetricRow(symbolName: "heart", title: "متوسط النبض أثناء التخطيط", value: ecg.averageHeartRate.map { "\(Int($0))" }, unit: "نبضة/دقيقة")
                FormDivider()
                MetricRow(symbolName: "stethoscope", title: "أعراض مسجّلة", value: ecg.hadSymptoms.map { $0 ? "نعم" : "لا" }, unit: nil)
            } else {
                NoReadingText(message: "لا يوجد تخطيط قلب بعد. سجّل تخطيطاً من تطبيق ECG على Apple Watch وسيظهر هنا.")
            }
        }
    }
}

/// العلامات الحيوية: التنفس، الحرارة، حرارة المعصم أثناء النوم، ضغط الدم (الأحدث بين الجهاز والإدخال اليدوي)،
/// وسكر الدم والوزن من الأجهزة المتصلة بصحتي.
private struct VitalsCard: View {
    let snapshot: HealthSnapshot
    var manualBloodPressure: BloodPressureReading? = nil

    private var bloodPressure: BloodPressureReading? { BloodPressureReading.newest(snapshot.bloodPressure, manualBloodPressure) }

    var body: some View {

        FormCard(title: "العلامات الحيوية", symbolName: "stethoscope", tint: JorahColor.success) {
            MetricRow(symbolName: "wind", title: "معدل التنفس", value: snapshot.respiratoryRate.map { $0.value.formatted(.number.precision(.fractionLength(0...1))) }, unit: "نفس/دقيقة", date: snapshot.respiratoryRate?.date)
            FormDivider()
            MetricRow(symbolName: "thermometer.medium", title: "درجة الحرارة", value: snapshot.bodyTemperature.map { $0.value.formatted(.number.precision(.fractionLength(1))) }, unit: "°م", date: snapshot.bodyTemperature?.date)
            FormDivider()
            MetricRow(symbolName: "applewatch", title: "حرارة المعصم أثناء النوم", value: snapshot.wristTemperature.map { $0.value.formatted(.number.precision(.fractionLength(1))) }, unit: "°م", date: snapshot.wristTemperature?.date)
            FormDivider()
            MetricRow(symbolName: "drop.fill", title: "ضغط الدم", value: bloodPressure.map { "\(Int($0.systolic))/\(Int($0.diastolic))" }, unit: "ملم زئبق", date: bloodPressure?.date)
            FormDivider()
            MetricRow(symbolName: "testtube.2", title: "سكر الدم (جهاز متصل)", value: snapshot.glucose.map { "\(Int($0.value.rounded()))" }, unit: "ملغ/دل", date: snapshot.glucose?.date)
            FormDivider()
            MetricRow(symbolName: "scalemass.fill", title: "الوزن (ميزان متصل)", value: snapshot.weight.map { $0.value.formatted(.number.precision(.fractionLength(1))) }, unit: "كغ", date: snapshot.weight?.date)
        }

    }
}

/// النوم: مدة النوم الكلية وشريط المراحل.
private struct SleepCard: View {
    let sleep: SleepSummary?

    private let deepColor = Color(hex: 0x3B4F9E)
    private let remColor = Color(hex: 0x6FA8DC)
    private let coreColor = Color(hex: 0x3B6E9E)
    private let awakeColor = Color(hex: 0xD99B26)

    var body: some View {
        FormCard(title: "النوم", symbolName: "bed.double.fill", tint: JorahColor.appointment) {
            if let sleep {
                HeroValue(value: durationText(sleep.asleepSeconds), unit: "نوم", date: nil, tint: JorahColor.appointment)
                HStack(spacing: 6) {
                    Text(sleep.start, format: .dateTime.hour().minute())
                    Image(systemName: "arrow.left")
                        .font(.caption2)
                    Text(sleep.end, format: .dateTime.hour().minute())
                }
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.bottom, 8)

                if sleep.hasStages {
                    StageBar(segments: [
                        (sleep.deepSeconds, deepColor),
                        (sleep.coreSeconds, coreColor),
                        (sleep.remSeconds, remColor),
                        (sleep.awakeSeconds, awakeColor)
                    ])
                    .padding(.bottom, 8)
                    FormDivider()
                    MetricRow(symbolName: "circle.fill", title: "عميق", value: durationText(sleep.deepSeconds), unit: nil, symbolTint: deepColor)
                    FormDivider()
                    MetricRow(symbolName: "circle.fill", title: "أساسي", value: durationText(sleep.coreSeconds), unit: nil, symbolTint: coreColor)
                    FormDivider()
                    MetricRow(symbolName: "circle.fill", title: "حركة العين السريعة (REM)", value: durationText(sleep.remSeconds), unit: nil, symbolTint: remColor)
                    FormDivider()
                    MetricRow(symbolName: "circle.fill", title: "استيقاظ", value: durationText(sleep.awakeSeconds), unit: nil, symbolTint: awakeColor)
                } else {
                    Text("مراحل النوم تظهر عند النوم مرتدياً Apple Watch.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            } else {
                NoReadingText(message: "لا توجد بيانات نوم لآخر ٢٤ ساعة. فعّل تتبع النوم في الساعة ونم مرتدياً إياها.")
            }
        }
    }

    private func durationText(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return hours > 0 ? "\(hours) س \(minutes) د" : "\(minutes) د"
    }
}

/// شريط أفقي بنسب مراحل النوم.
private struct StageBar: View {
    let segments: [(TimeInterval, Color)]

    var body: some View {
        let total = max(segments.reduce(0) { $0 + $1.0 }, 1)
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    if segment.0 > 0 {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(segment.1)
                            .frame(width: max(proxy.size.width * segment.0 / total - 2, 4))
                    }
                }
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

/// الانتباه الذهني: دقائق اليوم وعدد الجلسات.
private struct MindfulnessCard: View {
    let minutes: Double
    let sessions: Int

    var body: some View {
        FormCard(title: "الانتباه الذهني", symbolName: "brain.head.profile", tint: JorahColor.warning) {
            if sessions > 0 {
                HeroValue(value: minutes.formatted(.number.precision(.fractionLength(0))), unit: "دقيقة اليوم", date: nil, tint: JorahColor.warning)
                FormDivider()
                MetricRow(symbolName: "number", title: "عدد الجلسات اليوم", value: "\(sessions)", unit: nil)
            } else {
                NoReadingText(message: "لا جلسات اليوم. دقيقة تنفّس من تطبيق الانتباه الذهني على الساعة تهدّئ القلق قبل الدواء.")
            }
        }
    }
}

/// تتبع الدورة: اليوم الحالي منذ بداية الدورة وآخر تدفق مسجّل.
private struct CycleCard: View {
    let cycle: CycleSummary?

    private let tint = Color(hex: 0xC2185B)

    var body: some View {
        FormCard(title: "تتبع الدورة", symbolName: "calendar.badge.clock", tint: tint) {
            if let cycle {
                if let days = cycle.daysSinceStart, let start = cycle.lastPeriodStart {
                    HeroValue(value: "\(days + 1)", unit: "اليوم من الدورة", date: nil, tint: tint)
                    Text("بدأت آخر دورة \(Text(start, format: .dateTime.weekday(.wide).day().month()))")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .padding(.bottom, 4)
                }
                if let flow = cycle.latestFlow {
                    FormDivider()
                    MetricRow(symbolName: "drop.fill", title: "آخر تدفق مسجّل", value: flow, unit: nil, date: cycle.latestFlowDate, symbolTint: tint)
                }
            } else {
                NoReadingText(message: "لا توجد تسجيلات دورة في آخر ١٢٠ يوماً. تُسجَّل من تطبيق صحتي أو تتبع الدورة على الساعة.")
            }
        }
    }
}

// MARK: - عناصر مشتركة

/// القيمة الرئيسية الكبيرة في أعلى البطاقة مع وحدتها وتاريخها.
private struct HeroValue: View {
    let value: String
    let unit: String
    let date: Date?
    let tint: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(unit)
                .font(.headline)
                .foregroundStyle(JorahColor.textSecondary)
            Spacer()
            if let date {
                TimelineView(.everyMinute) { _ in
                    Text(date, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
        .accessibilityElement(children: .combine)
    }
}

/// صف قياس: أيقونة وعنوان، ثم القيمة والوحدة والتاريخ على الجهة الأخرى.
private struct MetricRow: View {
    let symbolName: String
    let title: LocalizedStringKey
    let value: String?
    let unit: String?
    var date: Date? = nil
    var symbolTint: Color = JorahColor.textSecondary

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(symbolTint)
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let value {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value)
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                        if let unit {
                            Text(unit)
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                    }
                    if let date {
                        Text(date, format: .relative(presentation: .named))
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                } else {
                    Text("—")
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
        .accessibilityElement(children: .combine)
    }
}

/// نص الحالة الفارغة داخل البطاقة.
private struct NoReadingText: View {
    var message: String = "لا توجد قراءة بعد. ارتدِ Apple Watch وستظهر القراءات عند المزامنة."

    var body: some View {
        Text(message)
            .font(.footnote)
            .foregroundStyle(JorahColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

#Preview {
    NavigationStack {
        HealthDashboardView(health: HealthKitService(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
