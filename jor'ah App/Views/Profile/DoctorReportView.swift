import SwiftUI

/// شاشة «تقرير الطبيب»: ملخص حالة المريض خلال فترة مختارة لعرضه على الطبيب أو الاستشاري،
/// مع تصدير PDF للمشاركة أو الطباعة.
struct DoctorReportView: View {
    let home: HomeModel
    let profile: MedicalProfile?
    let fallbackName: String
    let assessmentStore: AssessmentStore
    var caregiverName: String? = nil
    /// معرّف حساب المريض السحابي، لجلب ملاحظات العائلة السلوكية من سجل الرعاية.
    var cloudUID: String? = nil

    @Environment(HealthKitService.self) private var health: HealthKitService?
    @Environment(CareFeedStore.self) private var careFeed: CareFeedStore?

    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(DailyCheckInStore.self) private var dailyCheckIns: DailyCheckInStore?
    @Environment(DoseCheckInStore.self) private var doseCheckIns: DoseCheckInStore?

    @State private var periodDays = 30
    @State private var pdfURL: URL?
    @State private var isExporting = false
    @State private var exportError: String?

    private let periods = [14, 30, 90]

    private var report: DoctorReport {
        DoctorReport.build(
            profile: profile,
            fallbackName: fallbackName,
            home: home,
            doseCheckIns: doseCheckIns?.entries ?? [],
            dailyCheckIns: dailyCheckIns?.entries ?? [],
            vitals: vitals?.entries ?? [],
            healthSnapshot: health?.snapshot,
            healthHistory: health?.history ?? [],
            lastHealthSync: health?.lastSyncDate,
            assessments: assessmentStore.results,
            caregiverName: caregiverName,
            behaviorNotes: cloudUID.flatMap { uid in careFeed?.events(for: uid).filter { $0.kind == .note } } ?? [],
            periodDays: periodDays
        )
    }


    var body: some View {
        let report = report
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    PeriodPicker(selection: $periodDays, options: periods)

                    DoctorReportContent(report: report, forPrint: false)

                    Text("التقرير مبني على ما سجّله المريض في التطبيق وبيانات الأجهزة المتصلة؛ هو أداة متابعة تساعد الطبيب ولا تغني عن الفحص السريري.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                ExportBar(isExporting: isExporting, pdfURL: pdfURL, patientName: report.patient.name) {
                    export(report)
                }
            }
        }
        .navigationTitle("تقرير الطبيب")
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: periodDays) { pdfURL = nil }
        .onAppear { AgentSupervisor.shared.log(.doctorReport, "عرض التقرير", outcome: .info, value: Double(periodDays)) }

        .alert("تعذّر إنشاء الملف", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
        .tint(JorahColor.tint)
    }

    /// يحوّل التقرير إلى PDF بصفحة واحدة طويلة بعرض A4، جاهزة للمشاركة أو الطباعة.
    @MainActor
    private func export(_ report: DoctorReport) {
        isExporting = true
        defer { isExporting = false }
        let content = DoctorReportContent(report: report, forPrint: true)
            .padding(28)
            .frame(width: 595)
            .background(Color.white)
            .environment(\.colorScheme, .light)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
        let renderer = ImageRenderer(content: content)
        renderer.proposedSize = ProposedViewSize(width: 595, height: nil)
        let fileName = "تقرير-\(report.patient.name.replacingOccurrences(of: " ", with: "-"))-\(report.generatedAt.formatted(.iso8601.year().month().day())).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        var succeeded = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: CGSize(width: 595, height: max(size.height, 842)))
            guard let consumer = CGDataConsumer(url: url as CFURL),
                  let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            succeeded = true
        }
        if succeeded {
            pdfURL = url
            AgentSupervisor.shared.log(.doctorReport, "تصدير PDF", outcome: .accepted, value: Double(report.periodDays))
        } else {

            exportError = "لم يُنشأ ملف PDF. حاول مرة أخرى."
        }
    }
}

/// اختيار فترة التقرير.
private struct PeriodPicker: View {
    @Binding var selection: Int
    let options: [Int]

    var body: some View {
        HStack(spacing: 8) {
            Label("الفترة", systemImage: "calendar")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)
            ForEach(options, id: \.self) { days in
                let isSelected = days == selection
                Button {
                    withAnimation(.spring(duration: 0.3)) { selection = days }
                } label: {
                    Text(days == 14 ? "أسبوعان" : (days == 30 ? "شهر" : "٣ أشهر"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: Capsule()
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(10)
        .glassCard(cornerRadius: 16)
    }
}

/// شريط التصدير السفلي: إنشاء PDF ثم مشاركته أو طباعته.
private struct ExportBar: View {
    let isExporting: Bool
    let pdfURL: URL?
    let patientName: String
    let onExport: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let pdfURL {
                ShareLink(item: pdfURL, preview: SharePreview("تقرير \(patientName)", image: Image(systemName: "doc.text.fill"))) {
                    Label("مشاركة أو طباعة PDF", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(JorahColor.success, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                }
                .buttonStyle(.pressable)
            } else {
                PrimaryButton(title: isExporting ? "جارٍ الإنشاء…" : "إنشاء ملف PDF للطبيب", symbolName: "doc.text.fill", tint: JorahColor.primary) {
                    onExport()
                }
                .disabled(isExporting)
            }
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }
}

// MARK: - محتوى التقرير (مشترك بين الشاشة وملف PDF)

/// محتوى التقرير كاملاً؛ `forPrint` يبدّل البطاقات الزجاجية بإطارات بسيطة مناسبة للطباعة.
struct DoctorReportContent: View {
    let report: DoctorReport
    let forPrint: Bool

    private let arabic = Locale(identifier: "ar")

    var body: some View {
        VStack(spacing: forPrint ? 16 : JorahMetrics.cardSpacing) {
            header
            patientCard
            if !report.highlights.isEmpty { highlightsCard }
            adherenceCard
            medicationsCard
            if !report.duplicates.isEmpty { duplicatesCard }
            if let wellbeing = report.wellbeing { wellbeingCard(wellbeing) }
            if !report.behaviorNotes.isEmpty { behaviorNotesCard }

            if !report.vitals.isEmpty { vitalsCard }
            if let watch = report.watch { watchCard(watch) }
            if !report.assessments.isEmpty { assessmentsCard }
            if !report.upcomingAppointments.isEmpty || !report.recentAppointments.isEmpty { appointmentsCard }
            if forPrint { englishSummary }
            if forPrint { footer }
        }
    }

    /// ملخص إنجليزي من صفحة واحدة للطبيب غير الناطق بالعربية (في ملف PDF فقط).
    private var englishSummary: some View {
        let english = Locale(identifier: "en")
        let adherence = report.adherence
        return VStack(alignment: .leading, spacing: 8) {
            Text("Patient Summary (English)")
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)
            Group {
                Text("Patient: \(report.patient.name) · Age: \(report.patient.ageText)\(report.patient.bloodType.map { " · Blood type: \($0)" } ?? "")")
                Text("Period: last \(report.periodDays) days · Generated \(report.generatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(english)))")
                Text("Adherence: \(adherence.due == 0 ? "no doses scheduled" : "\(adherence.percent)% (\(adherence.taken) taken / \(adherence.skipped) skipped / \(adherence.missed) missed of \(adherence.due))") · Streak: \(adherence.streakDays) days")
                if !report.medications.isEmpty {
                    Text("Medications: " + report.medications.map { medication in
                        var line = medication.ingredient.map { "\(medication.name) (\($0))" } ?? medication.name
                        if medication.due > 0 { line += " \(medication.adherencePercent)%" }
                        if !medication.negativeFeelings.isEmpty { line += " – post-dose: " + medication.negativeFeelings.map { "\(englishFeeling($0.feeling)) ×\($0.count)" }.joined(separator: ", ") }
                        return line
                    }.joined(separator: "; "))
                }
                if !report.duplicates.isEmpty {
                    Text("Possible duplication: " + report.duplicates.map { "\($0.first) + \($0.second)" }.joined(separator: "; "))
                }
                if let wellbeing = report.wellbeing {
                    Text("Daily check-ins: \(wellbeing.days) days · symptoms: " + (wellbeing.symptoms.isEmpty ? "none" : wellbeing.symptoms.map { "\(englishSymptom($0.symptom)) ×\($0.count)" }.joined(separator: ", ")) + " · pain days: \(wellbeing.painDays) (severe: \(wellbeing.severePainDays))")
                }
                if !report.vitals.isEmpty {
                    Text("Manual vitals: " + report.vitals.map { stat in
                        let unit = stat.kind == .bloodPressure ? "mmHg" : (stat.kind == .glucose ? "mg/dL" : "kg")
                        return "\(englishVital(stat.kind)) latest \(stat.latest.formattedValue) \(unit), \(stat.count) readings, \(stat.abnormalCount) abnormal"
                    }.joined(separator: "; "))
                }
                if !report.behaviorNotes.isEmpty {
                    Text("Family behaviour notes (\(report.behaviorNotes.count)): " + Dictionary(grouping: report.behaviorNotes.compactMap(\.tag), by: { $0 }).map { "\(englishTag($0.key)) ×\($0.value.count)" }.sorted().joined(separator: ", "))
                }
                if !report.highlights.isEmpty {
                    Text("Highlights: \(report.highlights.count) items flagged (see Arabic section above).")
                }
            }
            .font(.caption)
            .foregroundStyle(JorahColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .environment(\.layoutDirection, .leftToRight)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(JorahMetrics.cardPadding)
        .reportCard(forPrint: true)
    }

    private func englishFeeling(_ feeling: CheckInFeeling) -> String {
        switch feeling {
        case .comfortable: "comfortable"
        case .dizzy: "dizziness"
        case .stomach: "stomach upset"
        case .tired: "fatigue"
        }
    }

    private func englishSymptom(_ symptom: Symptom) -> String {
        switch symptom {
        case .dizziness: "dizziness"
        case .stomach: "stomach upset"
        case .drowsiness: "drowsiness"
        case .palpitations: "palpitations"
        }
    }

    private func englishVital(_ kind: VitalKind) -> String {
        switch kind {
        case .bloodPressure: "Blood pressure"
        case .glucose: "Blood glucose"
        case .weight: "Weight"
        }
    }

    private func englishTag(_ tag: BehaviorTag) -> String {
        switch tag {
        case .insomnia: "insomnia"
        case .forgetfulness: "severe forgetfulness"
        case .appetite: "appetite change"
        case .agitation: "agitation"
        case .improvement: "improvement"
        case .wandering: "wandering/confusion"
        case .other: "other"
        }
    }


    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(JorahColor.primary, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("تقرير حالة المريض")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text("آخر \(report.periodDays) يوماً · أُنشئ \(report.generatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .reportCard(forPrint: forPrint)
    }

    private var patientCard: some View {
        ReportSection(title: "المريض", symbolName: "person.fill", tint: JorahColor.primary, forPrint: forPrint) {
            ReportRow(title: "الاسم", value: report.patient.name)
            ReportRow(title: "العمر", value: report.patient.ageText)
            if let bloodType = report.patient.bloodType { ReportRow(title: "فصيلة الدم", value: bloodType) }
            ReportRow(title: "الأمراض المزمنة", value: report.patient.conditions.isEmpty ? "لا يوجد مسجّل" : report.patient.conditions.joined(separator: "، "))
            if !report.patient.healthNotes.isEmpty { ReportRow(title: "ملاحظات صحية", value: report.patient.healthNotes) }
            ForEach(report.patient.hospitalRecords) { record in
                ReportRow(title: record.hospitalName.isEmpty ? "ملف طبي" : record.hospitalName, value: record.fileNumber.isEmpty ? "—" : "رقم الملف \(record.fileNumber)")
            }
            if let caregiver = report.patient.caregiverName { ReportRow(title: "شريك الرعاية", value: caregiver) }
        }
    }

    private var highlightsCard: some View {
        ReportSection(title: "نقاط تستحق الانتباه", symbolName: "exclamationmark.bubble.fill", tint: JorahColor.alert, forPrint: forPrint) {
            ForEach(Array(report.highlights.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(JorahColor.alert).frame(width: 6, height: 6).padding(.top, 7)
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 3)
            }
        }
    }

    private var adherenceCard: some View {
        let adherence = report.adherence
        return ReportSection(title: "الالتزام بالدواء", symbolName: "chart.bar.fill", tint: JorahColor.success, forPrint: forPrint) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(adherence.due == 0 ? "—" : "\(adherence.percent)٪")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(adherenceTint(adherence.percent, due: adherence.due))
                Text(adherence.due == 0 ? "لا جرعات في الفترة" : "من \(adherence.due) جرعة مستحقة")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer()
            }
            HStack(spacing: 10) {
                StatPill(title: "أُخذت", value: adherence.taken, tint: JorahColor.success)
                StatPill(title: "تُخطّيت", value: adherence.skipped, tint: JorahColor.textSecondary)
                StatPill(title: "فائتة", value: adherence.missed, tint: JorahColor.alert)
                StatPill(title: "سلسلة أيام", value: adherence.streakDays, tint: JorahColor.warning)
            }
            .padding(.top, 6)
            if adherence.weeklyPercents.contains(where: { $0 != nil }) {
                WeeklyBars(percents: adherence.weeklyPercents)
                    .padding(.top, 10)
            }
            if let weakest = adherence.weakestPeriod {
                Label("أكثر الجرعات تفويتاً في فترة \(weakest.title)", systemImage: weakest.symbolName)
                    .font(.caption)
                    .foregroundStyle(JorahColor.warning)
                    .padding(.top, 8)
            }
        }
    }

    private var medicationsCard: some View {
        ReportSection(title: "الأدوية الحالية (\(report.medications.count))", symbolName: "pills.fill", tint: JorahColor.success, forPrint: forPrint) {
            if report.medications.isEmpty {
                Text("لا توجد أدوية مسجّلة.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            ForEach(Array(report.medications.enumerated()), id: \.element.id) { index, medication in
                MedicationReportRow(medication: medication)
                if index < report.medications.count - 1 { FormDivider() }
            }
        }
    }

    private var duplicatesCard: some View {
        ReportSection(title: "تنبيه ازدواجية دوائية", symbolName: "shield.lefthalf.filled", tint: JorahColor.alert, forPrint: forPrint) {
            ForEach(report.duplicates) { pair in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(pair.first) + \(pair.second)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(pair.message)
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func wellbeingCard(_ wellbeing: DoctorReport.Wellbeing) -> some View {
        ReportSection(title: "المزاج والأعراض (\(wellbeing.days) يوماً مسجّلاً)", symbolName: "face.smiling", tint: JorahColor.warning, forPrint: forPrint) {
            HStack(spacing: 8) {
                ForEach(wellbeing.moods, id: \.mood) { entry in
                    VStack(spacing: 2) {
                        Text(entry.mood.emoji).font(.title3)
                        Text("\(entry.count)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(entry.mood.title)
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 4)
            if !wellbeing.symptoms.isEmpty {
                FormDivider()
                ForEach(wellbeing.symptoms, id: \.symptom) { entry in
                    ReportRow(title: entry.symptom.title, value: entry.count == 1 ? "مرة واحدة" : "\(entry.count) مرات")
                }
            }
            if wellbeing.painDays > 0 {
                FormDivider()
                ReportRow(title: "أيام فيها ألم", value: "\(wellbeing.painDays)" + (wellbeing.commonPainZone.map { " · غالباً في \($0.title)" } ?? ""))
                if wellbeing.severePainDays > 0 {
                    ReportRow(title: "ألم شديد (٧ فأكثر)", value: "\(wellbeing.severePainDays) أيام", valueTint: JorahColor.alert)
                }
            }
        }
    }

    private var behaviorNotesCard: some View {
        ReportSection(title: "ملاحظات العائلة السلوكية (\(report.behaviorNotes.count))", symbolName: "note.text", tint: JorahColor.warning, forPrint: forPrint) {
            ForEach(Array(report.behaviorNotes.prefix(40))) { note in
                ReportRow(
                    title: note.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)),
                    value: "\(note.tag?.title ?? "ملاحظة")\(note.text.map { ": \($0)" } ?? "") · \(note.authorName)"
                        + (report.noteContexts[note.id].map { "\nالسياق: \($0)" } ?? "")
                )
            }

        }
    }

    private var vitalsCard: some View {
        ReportSection(title: "القياسات اليدوية", symbolName: "drop.fill", tint: JorahColor.appointment, forPrint: forPrint) {

            ForEach(Array(report.vitals.enumerated()), id: \.element.id) { index, stat in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label(stat.kind.title, systemImage: stat.kind.symbolName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer()
                        Text("آخر قراءة \(stat.latest.formattedValue) \(stat.kind.unit)")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(stat.latest.level == .normal ? JorahColor.textPrimary : JorahColor.alert)
                    }
                    Text(vitalSummary(stat))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                if index < report.vitals.count - 1 { FormDivider() }
            }
        }
    }

    private func vitalSummary(_ stat: DoctorReport.VitalStat) -> String {
        let fmt: (Double) -> String = { stat.kind == .weight ? $0.formatted(.number.precision(.fractionLength(1))) : "\(Int($0.rounded()))" }
        var parts = ["\(stat.count) قياس"]
        if stat.kind == .bloodPressure, let diastolic = stat.averageSecondary {
            parts.append("المتوسط \(fmt(stat.average))/\(fmt(diastolic))")
        } else {
            parts.append("المتوسط \(fmt(stat.average))")
        }
        parts.append("المدى \(fmt(stat.minimum)) – \(fmt(stat.maximum))")
        if stat.abnormalCount > 0 { parts.append("\(stat.abnormalCount) خارج النطاق") }
        return parts.joined(separator: " · ")
    }

    private func watchCard(_ watch: DoctorReport.WatchSummary) -> some View {
        ReportSection(title: "بيانات الساعة والأجهزة المتصلة", symbolName: "applewatch", tint: Color(hex: 0xC2185B), forPrint: forPrint) {
            if let value = watch.restingHeartRate { ReportRow(title: "متوسط نبض الراحة", value: "\(Int(value.rounded())) نبضة/دقيقة") }
            if let value = watch.averageHeartRate { ReportRow(title: "متوسط النبض", value: "\(Int(value.rounded())) نبضة/دقيقة") }
            if let value = watch.bloodOxygen { ReportRow(title: "أكسجين الدم", value: "\(Int(value.rounded()))٪") }
            if let bp = watch.bloodPressure { ReportRow(title: "ضغط الدم (جهاز)", value: "\(Int(bp.systolic))/\(Int(bp.diastolic)) ملم زئبق") }
            if let value = watch.averageSleepHours { ReportRow(title: "متوسط النوم", value: "\(value.formatted(.number.precision(.fractionLength(1)))) ساعة") }
            if let value = watch.glucose { ReportRow(title: "سكر الدم (جهاز)", value: "\(Int(value.rounded())) ملغ/دل") }
            if let value = watch.weight { ReportRow(title: "الوزن (ميزان)", value: "\(value.formatted(.number.precision(.fractionLength(1)))) كغ") }
            if let ecg = watch.ecg { ReportRow(title: "آخر تخطيط قلب", value: ecg) }
            if let sync = watch.lastSync {
                Text("آخر مزامنة مع صحتي: \(sync.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 4)
            }
        }
    }

    private var assessmentsCard: some View {
        ReportSection(title: "التقييمات الصحية", symbolName: "checklist.checked", tint: JorahColor.primary, forPrint: forPrint) {
            ForEach(report.assessments) { row in
                ReportRow(
                    title: row.title,
                    value: "\(row.result.bandTitle) · \(row.result.score)/\(row.result.maxScore) · \(row.result.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic)))",
                    valueTint: row.result.level == .low ? JorahColor.success : (row.result.level == .elevated ? JorahColor.warning : JorahColor.alert)
                )
            }
        }
    }

    private var appointmentsCard: some View {
        ReportSection(title: "المواعيد الطبية", symbolName: "stethoscope", tint: JorahColor.appointment, forPrint: forPrint) {
            if !report.recentAppointments.isEmpty {
                Text("سابقة في الفترة")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                ForEach(report.recentAppointments) { item in
                    ReportRow(title: item.title, value: "\(item.detail) · \(item.time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))")
                }
            }
            if !report.upcomingAppointments.isEmpty {
                if !report.recentAppointments.isEmpty { FormDivider() }
                Text("قادمة")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                ForEach(report.upcomingAppointments) { item in
                    ReportRow(title: item.title, value: "\(item.detail) · \(item.time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))")
                }
            }
        }
    }

    private var footer: some View {
        Text("أُنشئ بتطبيق جرعة من بيانات سجّلها المريض؛ للمتابعة ولا يغني عن الفحص السريري.")
            .font(.caption2)
            .foregroundStyle(JorahColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 8)
    }

    private func adherenceTint(_ percent: Int, due: Int) -> Color {
        guard due > 0 else { return JorahColor.textSecondary }
        if percent >= 85 { return JorahColor.success }
        if percent >= 70 { return JorahColor.warning }
        return JorahColor.alert
    }
}

// MARK: - عناصر التقرير

private struct ReportSection<Content: View>: View {
    let title: String
    let symbolName: String
    let tint: Color
    let forPrint: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.14), in: Circle())
                Text(title)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
        }
        .padding(JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

private struct ReportRow: View {
    let title: String
    let value: String
    var valueTint: Color = JorahColor.textPrimary

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(minWidth: 96, alignment: .leading)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(valueTint)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
    }
}

private struct StatPill: View {
    let title: String
    let value: Int
    let tint: Color

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// أعمدة الالتزام أسبوعاً بأسبوع.
private struct WeeklyBars: View {
    let percents: [Int?]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("أسبوعاً بأسبوع")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(percents.enumerated()), id: \.offset) { index, percent in
                    VStack(spacing: 4) {
                        Text(percent.map { "\($0)٪" } ?? "—")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(color(for: percent))
                            .frame(height: max(6, CGFloat(percent ?? 0) * 0.5))
                        Text("أ\(index + 1)")
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 80, alignment: .bottom)
        }
    }

    private func color(for percent: Int?) -> Color {
        guard let percent else { return Color.primary.opacity(0.08) }
        if percent >= 85 { return JorahColor.success }
        if percent >= 70 { return JorahColor.warning }
        return JorahColor.alert
    }
}

private struct MedicationReportRow: View {
    let medication: DoctorReport.MedicationRow

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(medication.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                if medication.isCritical {
                    Text("حرج")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(JorahColor.alert)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(JorahColor.alert.opacity(0.14), in: Capsule())
                }
                Spacer()
                if medication.due > 0 {
                    Text("\(medication.adherencePercent)٪")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(medication.adherencePercent >= 85 ? JorahColor.success : (medication.adherencePercent >= 70 ? JorahColor.warning : JorahColor.alert))
                }
            }
            if let ingredient = medication.ingredient {
                Text(ingredient)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            Text([medication.dosage, medication.instruction, medication.scheduleSummary].filter { !$0.isEmpty && $0 != "—" }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !medication.dailyTimes.isEmpty {
                Text("الأوقات: " + medication.dailyTimes.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar"))) }.joined(separator: "، "))
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            if medication.due > 0 {
                Text("أُخذت \(medication.taken) من \(medication.due) · تُخطّيت \(medication.skipped) · فائتة \(medication.missed)"
                     + (medication.averageDelayMinutes > 0 ? " · متوسط التأخر \(medication.averageDelayMinutes) د" : "")
                     + (medication.snoozes > 0 ? " · تأجيلات \(medication.snoozes)" : ""))
                    .font(.caption)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("لا جرعات مستحقة في الفترة.")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            if !medication.negativeFeelings.isEmpty {
                Text("بعد الجرعة: " + medication.negativeFeelings.map { "\($0.feeling.title) ×\($0.count)" }.joined(separator: "، "))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let end = medication.courseEndDate {
                Text("كورس ينتهي \(end.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))))")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
        .padding(.vertical, 6)
    }
}

private extension View {
    /// بطاقة زجاجية في الشاشة، أو إطار رمادي بسيط عند الطباعة.
    @ViewBuilder
    func reportCard(forPrint: Bool) -> some View {
        if forPrint {
            self
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color(hex: 0xE2E8F0), lineWidth: 1))
        } else {
            glassCard()
        }
    }
}

#Preview {
    NavigationStack {
        DoctorReportView(home: HomeModel(items: ReminderItem.sampleItems()), profile: nil, fallbackName: "عبدالله", assessmentStore: AssessmentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
