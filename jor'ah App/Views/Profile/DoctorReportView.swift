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
            ReportPalette.page.ignoresSafeArea()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    PeriodPicker(selection: $periodDays, options: periods)

                    DoctorReportContent(report: report, forPrint: false)

                    Text("التقرير مبني على ما سجّله المريض في التطبيق وبيانات الأجهزة المتصلة؛ هو أداة متابعة تساعد الطبيب ولا تغني عن الفحص السريري.")
                        .font(.caption)
                        .foregroundStyle(ReportPalette.muted)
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
        .tint(ReportPalette.accent)
    }

    /// يحوّل التقرير إلى PDF بصفحة واحدة طويلة بعرض A4، جاهزة للمشاركة أو الطباعة.
    @MainActor
    private func export(_ report: DoctorReport) {
        isExporting = true
        defer { isExporting = false }
        let content = DoctorReportContent(report: report, forPrint: true)
            .padding(28)
            .frame(width: 595)
            .background(Color(hex: 0xF5F8F8))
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
                .foregroundStyle(ReportPalette.muted)
            ForEach(options, id: \.self) { days in
                let isSelected = days == selection
                Button {
                    withAnimation(.spring(duration: 0.3)) { selection = days }
                } label: {
                    Text(days == 14 ? "أسبوعان" : (days == 30 ? "شهر" : "٣ أشهر"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : ReportPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(
                            isSelected ? AnyShapeStyle(ReportPalette.accent) : AnyShapeStyle(ReportPalette.surfaceMuted),
                            in: Capsule()
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(10)
        .background(ReportPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ReportPalette.border, lineWidth: 1))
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
                        .background(ReportPalette.accent, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                }
                .buttonStyle(.pressable)
            } else {
                PrimaryButton(title: isExporting ? "جارٍ الإنشاء…" : "إنشاء ملف PDF للطبيب", symbolName: "doc.text.fill", tint: ReportPalette.accent) {
                    onExport()
                }
                .disabled(isExporting)
            }
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

// MARK: - لوحة ألوان التقرير

/// ألوان تقرير الطبيب: تصميم ورقي هادئ بلمسة خضراء مزرقّة، مع نسخة داكنة مقروءة على الشاشة.
/// عند الطباعة تُفرض السمة الفاتحة فتُحلّ القيم الفاتحة تلقائياً.
enum ReportPalette {
    static let accent = Color(light: Color(hex: 0x0F766E), dark: Color(hex: 0x5EEAD4))
    static let accentSoft = Color(light: Color(hex: 0xEAF3F2), dark: Color(hex: 0x14332F))
    static let accentText = Color(light: Color(hex: 0x134E4A), dark: Color(hex: 0x99F6E4))
    static let page = Color(light: Color(hex: 0xF5F8F8), dark: Color(hex: 0x0F1A1C))
    static let surface = Color(light: Color(hex: 0xFFFFFF), dark: Color(hex: 0x18242A))
    static let surfaceMuted = Color(light: Color(hex: 0xF1F5F5), dark: Color(hex: 0x1F2D33))
    static let border = Color(light: Color(hex: 0xD5DEE0), dark: Color(hex: 0x2B3A41))
    static let hairline = Color(light: Color(hex: 0xE6ECED), dark: Color(hex: 0x24323A))
    static let ink = Color(light: Color(hex: 0x17262B), dark: Color(hex: 0xF1F5F5))
    static let inkSoft = Color(light: Color(hex: 0x3D4F54), dark: Color(hex: 0xCBD5DB))
    static let muted = Color(light: Color(hex: 0x55666B), dark: Color(hex: 0x94A3B8))
    static let red = Color(light: Color(hex: 0xB42318), dark: Color(hex: 0xF87171))
    static let redSoft = Color(light: Color(hex: 0xFDF1EF), dark: Color(hex: 0x3B1D1A))
    static let redChipText = Color(light: Color(hex: 0x9B1C14), dark: Color(hex: 0xFCA5A5))
    static let redChipBorder = Color(light: Color(hex: 0xF3B8B1), dark: Color(hex: 0x7F1D1D))
    static let amber = Color(light: Color(hex: 0x92400E), dark: Color(hex: 0xFBBF24))
    static let amberFill = Color(hex: 0xF5C26B)
    static let amberFillText = Color(hex: 0x4A2A05)
    static let amberSoft = Color(light: Color(hex: 0xFEF6E7), dark: Color(hex: 0x3A2E12))
    static let barAmber = Color(hex: 0xD98A1C)
}

// MARK: - محتوى التقرير (مشترك بين الشاشة وملف PDF)

/// محتوى التقرير كاملاً بتصميم «الورقة الطبية»: ترويسة، بيانات المريض، مؤشرات، نقاط انتباه،
/// جدول الأدوية، خريطة الالتزام اليومية، القياسات، الأعراض، المواعيد، ونقاط للمراجعة.
/// `forPrint` يضيف الملخص الإنجليزي والتذييل لملف PDF.
struct DoctorReportContent: View {
    let report: DoctorReport
    let forPrint: Bool

    /// عربية بأرقام غربية (0-9) كما في تصميم التقرير، لتوحيد الأرقام في النصوص والتواريخ.
    private let arabic = Locale(identifier: "ar@numbers=latn")

    var body: some View {
        VStack(spacing: 14) {
            header
            patientCard
            statsGrid
            if !report.highlights.isEmpty { highlightsCard }
            medicationsCard
            if report.adherence.due > 0 { dailyMapCard }
            if !report.vitals.isEmpty || report.watch != nil { metricsGrid }
            if report.wellbeing != nil || !report.behaviorNotes.isEmpty { symptomsCard }
            if !report.upcomingAppointments.isEmpty || !report.recentAppointments.isEmpty { appointmentsCard }
            if !report.assessments.isEmpty { assessmentsCard }
            if !report.reviewPoints.isEmpty { ReviewPointsCard(points: report.reviewPoints, forPrint: forPrint) }
            if forPrint { englishSummary }
            if forPrint { footer }
        }
        .environment(\.locale, arabic)
    }

    // MARK: الترويسة

    private var periodText: String {
        let style = Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic)
        return "\(report.periodStart.formatted(style)) – \(report.generatedAt.formatted(style))"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "pill.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(ReportPalette.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("جرعة · تقرير للطبيب المعالج")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ReportPalette.accent)
                    Text("تقرير المتابعة الدوائية")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(ReportPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("فترة التقرير")
                        .font(.caption)
                        .foregroundStyle(ReportPalette.muted)
                    Text(periodText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ReportPalette.ink)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("رقم التقرير")
                        .font(.caption)
                        .foregroundStyle(ReportPalette.muted)
                    Text(report.reportNumber)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(ReportPalette.ink)
                }
            }
        }
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(ReportPalette.ink).frame(height: 2)
        }
    }

    // MARK: بيانات المريض

    private var patientFields: [(id: String, label: String, value: String)] {
        var fields: [(id: String, label: String, value: String)] = [
            ("name", "الاسم", report.patient.name),
            ("age", "العمر", report.patient.ageText),
        ]
        if let bloodType = report.patient.bloodType { fields.append(("blood", "فصيلة الدم", bloodType)) }
        if let record = report.patient.hospitalRecords.first(where: { !$0.fileNumber.isEmpty }) {
            fields.append(("file", record.hospitalName.isEmpty ? "رقم الملف" : "رقم الملف · \(record.hospitalName)", record.fileNumber))
        }
        if let caregiver = report.patient.caregiverName { fields.append(("caregiver", "المرافق المتابع", caregiver)) }
        return fields
    }

    private var patientCard: some View {
        ReportCard {
            ReportHeading(title: "بيانات المريض")
            ColumnGrid(items: patientFields, id: \.id, columns: 2, spacing: 12) { field in
                FieldValue(label: field.label, value: field.value)
            }
            Rectangle().fill(ReportPalette.hairline).frame(height: 1).padding(.top, 2)
            FlowRow(spacing: 8) {
                Text("الأمراض المزمنة:")
                    .font(.caption)
                    .foregroundStyle(ReportPalette.muted)
                if report.patient.conditions.isEmpty {
                    Text("لا يوجد مسجّل")
                        .font(.caption)
                        .foregroundStyle(ReportPalette.muted)
                }
                ForEach(report.patient.conditions, id: \.self) { condition in
                    ReportChip(text: condition, background: ReportPalette.accentSoft, foreground: ReportPalette.accentText)
                }
            }
            if !report.patient.healthNotes.isEmpty {
                FieldValue(label: "ملاحظات صحية", value: report.patient.healthNotes)
            }
        }
    }

    // MARK: المؤشرات الأربعة

    private var statsGrid: some View {
        let adherence = report.adherence
        let nextAppointment = report.upcomingAppointments.first
        let tiles: [StatTile] = [
            StatTile(title: "نسبة الالتزام العامة", value: adherence.due == 0 ? "—" : "\(adherence.percent)%", valueColor: ReportPalette.accent, progress: adherence.due == 0 ? nil : Double(adherence.percent) / 100, progressColor: adherenceTint(adherence.percent, due: adherence.due), footnote: adherence.due == 0 ? "لا جرعات في الفترة" : "\(adherence.taken) من \(adherence.due) جرعة"),
            StatTile(title: "جرعات فائتة", value: "\(adherence.missed + adherence.skipped)", valueColor: ReportPalette.red, footnote: missedFootnote),
            StatTile(title: "جرعات متأخرة", value: "\(adherence.late)", valueColor: ReportPalette.amber, footnote: "تأخير أكثر من 60 دقيقة"),
            StatTile(
                title: "الموعد القادم",
                value: nextAppointment.map { $0.time.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic)) } ?? "—",
                valueColor: ReportPalette.ink,
                valueFont: .system(size: 20, weight: .bold, design: .rounded),
                footnote: nextAppointment.map { "\($0.title) · \($0.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)))" } ?? "لا مواعيد قادمة"
            ),
        ]
        return ColumnGrid(items: Array(tiles.enumerated()).map { (id: $0.offset, tile: $0.element) }, id: \.id, columns: 2, spacing: 12) { $0.tile }
    }

    private var missedFootnote: String {
        let worst = report.medications.filter { $0.missed + $0.skipped > 0 }.max { ($0.missed + $0.skipped) < ($1.missed + $1.skipped) }
        guard let worst else { return "لا جرعات فائتة" }
        return "\(worst.missed + worst.skipped) منها \(worst.name)"
    }

    // MARK: يحتاج انتباهك

    private var highlightsCard: some View {
        ReportCard {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ReportPalette.red)
                Text("يحتاج انتباهك")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ReportPalette.ink)
                Text("\(report.highlights.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(ReportPalette.surface)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 1)
                    .background(ReportPalette.ink, in: Capsule())
                Spacer(minLength: 0)
            }
            VStack(spacing: 10) {
                ForEach(report.highlights) { highlight in
                    HStack(alignment: .top, spacing: 12) {
                        PriorityBadge(priority: highlight.priority)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(highlight.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(ReportPalette.ink)
                            Text(highlight.detail)
                                .font(.footnote)
                                .foregroundStyle(ReportPalette.inkSoft)
                                .lineSpacing(2)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(highlight.priority == .high ? ReportPalette.redSoft : ReportPalette.amberSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    // MARK: الأدوية

    private var medicationsCard: some View {
        let adherence = report.adherence
        return ReportCard {
            ReportHeading(title: "الأدوية الحالية والالتزام بها", symbolName: "pill.fill", tint: ReportPalette.accent)
            if report.medications.isEmpty {
                Text("لا توجد أدوية مسجّلة.")
                    .font(.subheadline)
                    .foregroundStyle(ReportPalette.muted)
            }
            VStack(spacing: 0) {
                ForEach(report.medications) { medication in
                    MedicationReportRow(medication: medication)
                    Rectangle().fill(ReportPalette.hairline).frame(height: 1)
                }
                if adherence.due > 0 {
                    HStack(spacing: 12) {
                        Text("الإجمالي · \(adherence.due) جرعة مجدولة")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(ReportPalette.ink)
                        Spacer(minLength: 0)
                        Text("\(adherence.percent)%")
                            .font(.footnote.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ReportPalette.accent)
                        CountLabel(title: "فائتة", value: adherence.missed + adherence.skipped, tint: ReportPalette.red)
                        CountLabel(title: "متأخرة", value: adherence.late, tint: ReportPalette.ink)
                    }
                    .padding(.top, 10)
                }
            }
        }
    }

    // MARK: خريطة الالتزام اليومية

    private var dailyMapCard: some View {
        ReportCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("خريطة الالتزام اليومية")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ReportPalette.ink)
                HStack(spacing: 14) {
                    LegendDot(color: ReportPalette.accent, text: "كل الجرعات")
                    LegendDot(color: ReportPalette.amberFill, text: "فوات 1–2")
                    LegendDot(color: ReportPalette.red, text: "فوات 3 أو أكثر")
                }
            }
            ColumnGrid(items: report.dailyCells, id: \.id, columns: 7, spacing: 5) { cell in
                DayCellView(cell: cell)
            }
            if let pattern = report.missedPattern {
                (Text("نمط ملحوظ: ").fontWeight(.bold).foregroundColor(ReportPalette.ink) + Text(pattern).foregroundColor(ReportPalette.inkSoft))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ReportPalette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else if let weakest = report.adherence.weakestPeriod {
                (Text("نمط ملحوظ: ").fontWeight(.bold).foregroundColor(ReportPalette.ink) + Text("أكثر الجرعات تفويتاً في فترة \(weakest.title).").foregroundColor(ReportPalette.inkSoft))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ReportPalette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    // MARK: القياسات والأجهزة

    private var metricsGrid: some View {
        VStack(spacing: 12) {
            if !report.vitals.isEmpty {
                ColumnGrid(items: report.vitals, id: \.id, columns: 2, spacing: 12) { stat in vitalTile(stat) }
            }
            if let watch = report.watch { watchCard(watch) }
        }
    }

    private func vitalTile(_ stat: DoctorReport.VitalStat) -> some View {
        let fmt: (Double) -> String = { stat.kind == .weight ? $0.formatted(.number.precision(.fractionLength(1))) : "\(Int($0.rounded()))" }
        let unit = stat.kind == .bloodPressure ? "mmHg" : (stat.kind == .glucose ? "mg/dL" : "كغ")
        let value: String
        let detail: String
        let badge: (text: String, ok: Bool)
        switch stat.kind {
        case .bloodPressure:
            value = "\(fmt(stat.average))/\(fmt(stat.averageSecondary ?? 0))"
            detail = "الأعلى \(fmt(stat.maximum)) · \(stat.count) قراءة"
            badge = stat.abnormalCount > 0 ? ("أعلى من الهدف", false) : ("ضمن النطاق", true)
        case .glucose:
            value = fmt(stat.average)
            detail = "المدى \(fmt(stat.minimum)) – \(fmt(stat.maximum)) · \(stat.count) قراءة"
            badge = stat.abnormalCount > 0 ? ("أعلى من الهدف", false) : ("ضمن النطاق", true)
        case .weight:
            value = fmt(stat.latest.value)
            let delta = stat.latest.value - stat.minimum
            detail = stat.count > 1 ? "المدى \(fmt(stat.minimum)) – \(fmt(stat.maximum)) · \(stat.count) قياس" : "قياس واحد"
            badge = abs(stat.maximum - stat.minimum) <= 2 ? ("مستقر", true) : (delta >= 0 ? "في ازدياد" : "في نقصان", false)
        }
        return MetricTile(
            title: stat.kind == .weight ? "الوزن" : "\(stat.kind.title) · متوسط",
            badge: badge.text,
            badgeOK: badge.ok,
            value: value,
            unit: unit,
            detail: detail
        )
    }

    private func watchCard(_ watch: DoctorReport.WatchSummary) -> some View {
        ReportCard {
            ReportHeading(title: "بيانات الساعة والأجهزة المتصلة", symbolName: "applewatch", tint: ReportPalette.accent)
            VStack(spacing: 0) {
                if let value = watch.restingHeartRate { DetailRow(title: "متوسط نبض الراحة", value: "\(Int(value.rounded())) نبضة/دقيقة") }
                if let value = watch.averageHeartRate { DetailRow(title: "متوسط النبض", value: "\(Int(value.rounded())) نبضة/دقيقة") }
                if let value = watch.bloodOxygen { DetailRow(title: "أكسجين الدم", value: "\(Int(value.rounded()))٪") }
                if let bp = watch.bloodPressure { DetailRow(title: "ضغط الدم (جهاز)", value: "\(Int(bp.systolic))/\(Int(bp.diastolic)) ملم زئبق") }
                if let value = watch.averageSleepHours { DetailRow(title: "متوسط النوم", value: "\(value.formatted(.number.precision(.fractionLength(1)))) ساعة") }
                if let value = watch.glucose { DetailRow(title: "سكر الدم (جهاز)", value: "\(Int(value.rounded())) ملغ/دل") }
                if let value = watch.weight { DetailRow(title: "الوزن (ميزان)", value: "\(value.formatted(.number.precision(.fractionLength(1)))) كغ") }
                if let ecg = watch.ecg { DetailRow(title: "آخر تخطيط قلب", value: ecg, isLast: true) }
            }
            if let sync = watch.lastSync {
                Text("آخر مزامنة مع صحتي: \(sync.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))")
                    .font(.caption2)
                    .foregroundStyle(ReportPalette.muted)
            }
        }
    }

    // MARK: الأعراض والملاحظات

    private var symptomsCard: some View {
        ReportCard {
            ReportHeading(title: "الأعراض والملاحظات المُبلّغ عنها")
            VStack(spacing: 0) {
                if let wellbeing = report.wellbeing {
                    ForEach(wellbeing.symptoms, id: \.symptom) { entry in
                        DetailRow(title: entry.symptom.title, subtitle: "سجّلها المريض", value: entry.count == 1 ? "مرة واحدة" : (entry.count == 2 ? "مرتان" : "\(entry.count) مرات"))
                    }
                    if wellbeing.painDays > 0 {
                        DetailRow(title: "أيام فيها ألم", subtitle: wellbeing.commonPainZone.map { "غالباً في \($0.title)" } ?? "سجّلها المريض", value: "\(wellbeing.painDays)" + (wellbeing.severePainDays > 0 ? " · شديد \(wellbeing.severePainDays)" : ""), valueTint: wellbeing.severePainDays > 0 ? ReportPalette.red : ReportPalette.ink)
                    }
                    if !wellbeing.moods.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(wellbeing.moods, id: \.mood) { entry in
                                VStack(spacing: 2) {
                                    Text(entry.mood.emoji).font(.title3)
                                    Text("\(entry.count)")
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(ReportPalette.ink)
                                    Text(entry.mood.title)
                                        .font(.caption2)
                                        .foregroundStyle(ReportPalette.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                ForEach(Array(report.behaviorNotes.prefix(12))) { note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ملاحظة المرافق · \(note.authorName) · \(note.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic)))")
                            .font(.caption)
                            .foregroundStyle(ReportPalette.muted)
                        Text("«\(note.tag?.title ?? "ملاحظة")\(note.text.map { ": \($0)" } ?? "")»")
                            .font(.footnote)
                            .foregroundStyle(ReportPalette.ink)
                            .lineSpacing(2)
                        if let context = report.noteContexts[note.id] {
                            Text("السياق: \(context)")
                                .font(.caption2)
                                .foregroundStyle(ReportPalette.inkSoft)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                }
            }
        }
    }

    // MARK: المواعيد

    private var appointmentsCard: some View {
        ReportCard {
            ReportHeading(title: "المواعيد والتحاليل")
            VStack(spacing: 0) {
                ForEach(report.recentAppointments) { item in
                    AppointmentRow(item: item, isUpcoming: false, arabic: arabic)
                }
                ForEach(report.upcomingAppointments) { item in
                    AppointmentRow(item: item, isUpcoming: true, arabic: arabic)
                }
            }
        }
    }

    // MARK: التقييمات

    private var assessmentsCard: some View {
        ReportCard {
            ReportHeading(title: "التقييمات الصحية", symbolName: "checklist.checked", tint: ReportPalette.accent)
            VStack(spacing: 0) {
                ForEach(report.assessments) { row in
                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(ReportPalette.ink)
                            Text("\(row.result.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic))) · \(row.result.score)/\(row.result.maxScore)")
                                .font(.caption)
                                .foregroundStyle(ReportPalette.muted)
                        }
                        Spacer(minLength: 0)
                        ReportBadge(text: row.result.bandTitle, style: row.result.level == .low ? .ok : (row.result.level == .elevated ? .warning : .alert))
                    }
                    .padding(.vertical, 6)
                    .overlay(alignment: .bottom) { Rectangle().fill(ReportPalette.hairline).frame(height: 1) }
                }
            }
        }
    }

    // MARK: ملخص إنجليزي وتذييل (PDF)

    /// ملخص إنجليزي من صفحة واحدة للطبيب غير الناطق بالعربية (في ملف PDF فقط).
    private var englishSummary: some View {
        let english = Locale(identifier: "en")
        let adherence = report.adherence
        return ReportCard {
            Text("Patient Summary (English)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(ReportPalette.ink)
            Group {
                Text("Patient: \(report.patient.name) · Age: \(report.patient.ageText)\(report.patient.bloodType.map { " · Blood type: \($0)" } ?? "")")
                Text("Period: last \(report.periodDays) days · Generated \(report.generatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(english))) · Ref \(report.reportNumber)")
                Text("Adherence: \(adherence.due == 0 ? "no doses scheduled" : "\(adherence.percent)% (\(adherence.taken) taken / \(adherence.skipped) skipped / \(adherence.missed) missed of \(adherence.due); \(adherence.late) taken >60 min late)") · Streak: \(adherence.streakDays) days")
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
            .foregroundStyle(ReportPalette.ink)
            .fixedSize(horizontal: false, vertical: true)
        }
        .environment(\.layoutDirection, .leftToRight)
        .multilineTextAlignment(.leading)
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

    private var footer: some View {
        HStack {
            Text("البيانات مصدرها ما سجّله المريض والمرافق في تطبيق جرعة")
            Spacer(minLength: 8)
            Text("لا يغني هذا التقرير عن التقييم السريري")
        }
        .font(.caption2)
        .foregroundStyle(ReportPalette.muted)
        .padding(.top, 10)
        .overlay(alignment: .top) { Rectangle().fill(ReportPalette.border).frame(height: 1) }
    }

    private func adherenceTint(_ percent: Int, due: Int) -> Color {
        guard due > 0 else { return ReportPalette.muted }
        if percent >= 85 { return ReportPalette.accent }
        if percent >= 70 { return ReportPalette.barAmber }
        return ReportPalette.red
    }
}

// MARK: - عناصر التقرير

/// بطاقة بيضاء بإطار رفيع وزوايا 12 نقطة، الحاوية الأساسية في التقرير.
private struct ReportCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ReportPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ReportPalette.border, lineWidth: 1))
    }
}

private struct ReportHeading: View {
    let title: String
    var symbolName: String? = nil
    var tint: Color = ReportPalette.accent

    var body: some View {
        HStack(spacing: 10) {
            if let symbolName {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(ReportPalette.ink)
            Spacer(minLength: 0)
        }
    }
}

private struct FieldValue: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ReportPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ReportChip: View {
    let text: String
    let background: Color
    let foreground: Color
    var border: Color? = nil

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(background, in: Capsule())
            .overlay(Capsule().strokeBorder(border ?? .clear, lineWidth: 1))
    }
}

/// بطاقة مؤشر: عنوان صغير، رقم كبير، شريط تقدم اختياري، وسطر توضيحي.
private struct StatTile: View {
    let title: String
    let value: String
    let valueColor: Color
    var valueFont: Font = .system(size: 30, weight: .bold, design: .rounded)
    var progress: Double? = nil
    var progressColor: Color = ReportPalette.accent
    let footnote: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
            Text(value)
                .font(valueFont)
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let progress {
                ProgressBar(fraction: progress, tint: progressColor)
            }
            Text(footnote)
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(ReportPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ReportPalette.border, lineWidth: 1))
    }
}

/// بطاقة قياس: عنوان مع شارة حالة، قيمة بوحدتها، وسطر تفصيلي.
private struct MetricTile: View {
    let title: String
    let badge: String
    let badgeOK: Bool
    let value: String
    let unit: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(ReportPalette.muted)
                Spacer(minLength: 4)
                ReportBadge(text: badge, style: badgeOK ? .ok : .warning)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(ReportPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(unit)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ReportPalette.muted)
            }
            Text(detail)
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(ReportPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ReportPalette.border, lineWidth: 1))
    }
}

private struct ProgressBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(ReportPalette.hairline)
                Capsule().fill(tint).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 6)
    }
}

private struct PriorityBadge: View {
    let priority: DoctorReport.Highlight.Priority

    var body: some View {
        Text(priority == .high ? "أولوية عالية" : "متابعة")
            .font(.caption.weight(.bold))
            .foregroundStyle(priority == .high ? Color.white : ReportPalette.amberFillText)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
            .background(priority == .high ? ReportPalette.red : ReportPalette.amberFill, in: Capsule())
            .fixedSize()
    }
}

private struct ReportBadge: View {
    enum Style { case ok, warning, alert, neutral }
    let text: String
    let style: Style

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 1)
            .background(background, in: Capsule())
            .fixedSize()
    }

    private var foreground: Color {
        switch style {
        case .ok: ReportPalette.accentText
        case .warning: ReportPalette.amber
        case .alert: ReportPalette.redChipText
        case .neutral: ReportPalette.inkSoft
        }
    }

    private var background: Color {
        switch style {
        case .ok: ReportPalette.accentSoft
        case .warning: ReportPalette.amberSoft
        case .alert: ReportPalette.redSoft
        case .neutral: ReportPalette.surfaceMuted
        }
    }
}

private struct CountLabel: View {
    let title: String
    let value: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
            Text("\(value)")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
    }
}

private struct LegendDot: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 12, height: 12)
            Text(text)
                .font(.caption)
                .foregroundStyle(ReportPalette.inkSoft)
        }
    }
}

/// خلية يوم في خريطة الالتزام: رقم اليوم، وعدد الفوات إن وُجد.
private struct DayCellView: View {
    let cell: DoctorReport.DayCell

    private var fill: Color {
        if cell.due == 0 { return ReportPalette.surfaceMuted }
        if cell.missed == 0 { return ReportPalette.accent }
        if cell.missed <= 2 { return ReportPalette.amberFill }
        return ReportPalette.red
    }

    private var foreground: Color {
        if cell.due == 0 { return ReportPalette.muted }
        if cell.missed == 0 || cell.missed >= 3 { return .white }
        return ReportPalette.amberFillText
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("\(Calendar.current.component(.day, from: cell.day))")
                .font(.footnote.weight(.semibold))
            if cell.missed > 0 {
                Text("−\(cell.missed)")
                    .font(.caption2.weight(.bold))
            }
        }
        .monospacedDigit()
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .background(fill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityLabel(cell.due == 0 ? "لا جرعات" : (cell.missed == 0 ? "كل الجرعات أُخذت" : "\(cell.missed) جرعة فائتة"))
    }
}

private struct DetailRow: View {
    let title: String
    var subtitle: String? = nil
    let value: String
    var valueTint: Color = ReportPalette.ink
    var isLast: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ReportPalette.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(ReportPalette.muted)
                }
            }
            Spacer(minLength: 8)
            Text(value)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(valueTint)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) {
            if !isLast { Rectangle().fill(ReportPalette.hairline).frame(height: 1) }
        }
    }
}

private struct AppointmentRow: View {
    let item: ReminderItem
    let isUpcoming: Bool
    let arabic: Locale

    private var status: (text: String, style: ReportBadge.Style) {
        if isUpcoming { return ("قادم", .neutral) }
        switch item.status {
        case .taken: return ("حضر", .ok)
        case .skipped: return ("لم يحضر", .alert)
        case .pending: return ("غير مؤكّد", .warning)
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.detail.isEmpty ? item.title : "\(item.title) · \(item.detail)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ReportPalette.ink)
                    .lineLimit(2)
                Text(item.time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(arabic)))
                    .font(.caption)
                    .foregroundStyle(ReportPalette.muted)
            }
            Spacer(minLength: 8)
            ReportBadge(text: status.text, style: status.style)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(ReportPalette.hairline).frame(height: 1) }
    }
}

/// صف دواء: الاسم والمادة الفعالة، الجرعة والتوقيت، شريط الالتزام ونسبته، وعدّادا الفوات والتأخر.
private struct MedicationReportRow: View {
    let medication: DoctorReport.MedicationRow

    private var tint: Color {
        if medication.adherencePercent >= 85 { return ReportPalette.accent }
        if medication.adherencePercent >= 70 { return ReportPalette.barAmber }
        return ReportPalette.red
    }

    private var scheduleText: String {
        var parts = [medication.dosage, medication.scheduleSummary].filter { !$0.isEmpty && $0 != "—" }
        if !medication.dailyTimes.isEmpty {
            parts.append(medication.dailyTimes.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar@numbers=latn"))) }.joined(separator: " و "))
        }
        if !medication.instruction.isEmpty && medication.instruction != "—" { parts.append(medication.instruction) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(medication.name)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ReportPalette.ink)
                if medication.isCritical {
                    ReportChip(text: "حرج", background: ReportPalette.redSoft, foreground: ReportPalette.redChipText, border: ReportPalette.redChipBorder)
                }
                Spacer(minLength: 0)
                if medication.due > 0 {
                    Text("\(medication.adherencePercent)%")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(medication.adherencePercent >= 85 ? ReportPalette.ink : (medication.adherencePercent >= 70 ? ReportPalette.amber : ReportPalette.red))
                }
            }
            if let ingredient = medication.ingredient {
                Text(ingredient)
                    .font(.caption)
                    .foregroundStyle(ReportPalette.muted)
            }
            if !scheduleText.isEmpty {
                Text(scheduleText)
                    .font(.caption)
                    .foregroundStyle(ReportPalette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if medication.due > 0 {
                HStack(spacing: 12) {
                    ProgressBar(fraction: Double(medication.adherencePercent) / 100, tint: tint)
                    CountLabel(title: "فائتة", value: medication.missed + medication.skipped, tint: medication.missed + medication.skipped > 0 ? ReportPalette.red : ReportPalette.ink)
                    CountLabel(title: "متأخرة", value: medication.late, tint: ReportPalette.ink)
                }
                let extras = [
                    medication.averageDelayMinutes > 0 ? "متوسط التأخر \(medication.averageDelayMinutes) د" : nil,
                    medication.snoozes > 0 ? "تأجيلات \(medication.snoozes)" : nil,
                ].compactMap { $0 }
                if !extras.isEmpty {
                    Text(extras.joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(ReportPalette.muted)
                }
            } else {
                Text("لا جرعات مستحقة في الفترة.")
                    .font(.caption)
                    .foregroundStyle(ReportPalette.muted)
            }
            if !medication.negativeFeelings.isEmpty {
                Text("بعد الجرعة: " + medication.negativeFeelings.map { "\($0.feeling.title) ×\($0.count)" }.joined(separator: "، "))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ReportPalette.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let end = medication.courseEndDate {
                Text("كورس ينتهي \(end.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar@numbers=latn"))))")
                    .font(.caption2)
                    .foregroundStyle(ReportPalette.muted)
            }
        }
        .padding(.vertical, 9)
    }
}

/// نقاط مقترحة للمراجعة مع مربعات تأشير يستخدمها الطبيب أثناء الموعد (لا تُحفظ).
private struct ReviewPointsCard: View {
    let points: [String]
    let forPrint: Bool

    @State private var checked: Set<Int> = []

    var body: some View {
        ReportCard {
            ReportHeading(title: "نقاط مقترحة للمراجعة")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    let isChecked = checked.contains(index)
                    Button {
                        if isChecked { checked.remove(index) } else { checked.insert(index) }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(isChecked ? ReportPalette.accent : ReportPalette.muted, lineWidth: 1.5)
                                .background(RoundedRectangle(cornerRadius: 3, style: .continuous).fill(isChecked ? ReportPalette.accent : .clear))
                                .overlay {
                                    if isChecked {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .frame(width: 16, height: 16)
                                .padding(.top, 2)
                            Text(point)
                                .font(.footnote)
                                .foregroundStyle(ReportPalette.ink)
                                .lineSpacing(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(forPrint)
                    .accessibilityAddTraits(isChecked ? .isSelected : [])
                }
            }
            Text("هذه النقاط مولّدة آلياً من بيانات التطبيق لتسهيل المراجعة، والقرار العلاجي للطبيب المعالج.")
                .font(.caption)
                .foregroundStyle(ReportPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// شبكة ثابتة الأعمدة من صفوف HStack (لا تعتمد على الحاويات الكسولة كي تُرسم كاملة في ملف PDF).
private struct ColumnGrid<Item, ID: Hashable, Cell: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    let columns: Int
    let spacing: CGFloat
    @ViewBuilder let cell: (Item) -> Cell

    var body: some View {
        VStack(spacing: spacing) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                HStack(alignment: .top, spacing: spacing) {
                    ForEach(Array(items[start..<min(start + columns, items.count)]), id: id) { item in
                        cell(item)
                    }
                    ForEach(0..<max(0, start + columns - items.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity).frame(height: 0)
                    }
                }
            }
        }
    }
}

/// صف يلتفّ عناصره على أسطر جديدة عند الحاجة (للشرائح).
private struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y + (rowHeight > 0 ? (rowHeight - size.height) / 2 : 0)), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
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
