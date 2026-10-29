import SwiftUI

/// شاشة «تقرير الطبيب»: تقرير المتابعة الدوائية خلال فترة مختارة لعرضه على الطبيب،
/// مع تصدير PDF من صفحتين (الملخص والأدوية، ثم المؤشرات والرعاية).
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
                    Text("أُنشئ من بيانات سجّلها المريض وعائلته في تطبيق جرعة؛ للمتابعة ولا يغني عن التقييم السريري.")
                        .font(.caption2)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .frame(maxWidth: 600)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.top, 8)
                .padding(.bottom, 16)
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

    /// يحوّل التقرير إلى PDF من صفحتين بقياس A4؛ إن طالت صفحة عن الورقة تُصغَّر لتبقى في صفحة واحدة.
    @MainActor
    private func export(_ report: DoctorReport) {
        isExporting = true
        defer { isExporting = false }
        let fileName = "تقرير-\(report.patient.name.replacingOccurrences(of: " ", with: "-"))-\(report.generatedAt.formatted(.iso8601.year().month().day())).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        var box = CGRect(origin: .zero, size: DoctorReportPage.pageSize)
        guard let consumer = CGDataConsumer(url: url as CFURL),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else {
            exportError = "لم يُنشأ ملف PDF. حاول مرة أخرى."
            return
        }
        for page in [1, 2] {
            let content = DoctorReportPage(report: report, page: page)
                .environment(\.colorScheme, .light)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
            let renderer = ImageRenderer(content: content)
            renderer.proposedSize = ProposedViewSize(width: DoctorReportPage.pageSize.width, height: nil)
            renderer.render { size, draw in
                context.beginPDFPage(nil)
                context.saveGState()
                if size.height > DoctorReportPage.pageSize.height {
                    let scale = DoctorReportPage.pageSize.height / size.height
                    context.translateBy(x: (DoctorReportPage.pageSize.width - size.width * scale) / 2, y: 0)
                    context.scaleBy(x: scale, y: scale)
                }
                draw(context)
                context.restoreGState()
                context.endPDFPage()
            }
        }
        context.closePDF()
        pdfURL = url
        AgentSupervisor.shared.log(.doctorReport, "تصدير PDF", outcome: .accepted, value: Double(report.periodDays))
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

// MARK: - الصفحات المطبوعة

/// صفحة A4 واحدة من تقرير الطبيب: الأولى للملخص والأدوية، والثانية للمؤشرات والرعاية.
struct DoctorReportPage: View {
    static let pageSize = CGSize(width: 595, height: 842)
    static let margin: CGFloat = 26

    let report: DoctorReport
    let page: Int

    var body: some View {
        VStack(spacing: 14) {
            ReportHeaderBlock(report: report, compact: page == 2, forPrint: true)
            if page == 1 {
                PatientBlock(report: report, forPrint: true)
                KPIBlock(report: report, forPrint: true)
                if !report.attention.isEmpty { AttentionBlock(report: report, forPrint: true) }
                MedicationsBlock(report: report, forPrint: true)
            } else {
                HeatmapBlock(report: report, forPrint: true)
                VitalsBlock(report: report, forPrint: true)
                HStack(alignment: .top, spacing: 14) {
                    SymptomsBlock(report: report, forPrint: true)
                    AppointmentsBlock(report: report, forPrint: true)
                }
                ReviewBlock(report: report, forPrint: true)
                EnglishSummaryBlock(report: report)
            }
            Spacer(minLength: 0)
            PrintFooter(page: page)
        }
        .padding(Self.margin)
        .frame(width: Self.pageSize.width)
        .frame(minHeight: Self.pageSize.height, alignment: .top)
        .background(Color(hex: 0xF3F6F5))
    }
}

// MARK: - محتوى الشاشة

/// محتوى التقرير كاملاً على الشاشة، بالأقسام نفسها التي تظهر في الصفحتين المطبوعتين.
struct DoctorReportContent: View {
    let report: DoctorReport
    let forPrint: Bool

    var body: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            ReportHeaderBlock(report: report, compact: false, forPrint: forPrint)
            PatientBlock(report: report, forPrint: forPrint)
            KPIBlock(report: report, forPrint: forPrint)
            if !report.attention.isEmpty { AttentionBlock(report: report, forPrint: forPrint) }
            MedicationsBlock(report: report, forPrint: forPrint)
            HeatmapBlock(report: report, forPrint: forPrint)
            VitalsBlock(report: report, forPrint: forPrint)
            SymptomsBlock(report: report, forPrint: forPrint)
            AppointmentsBlock(report: report, forPrint: forPrint)
            ReviewBlock(report: report, forPrint: forPrint)
        }
    }
}

// MARK: - الأقسام

private let arabicLocale = Locale(identifier: "ar")
private let reportSurface = Color(hex: 0xF3F6F5)

/// ترويسة التقرير: الشعار والعنوان على اليمين، الفترة ورقم التقرير على اليسار.
private struct ReportHeaderBlock: View {
    let report: DoctorReport
    let compact: Bool
    let forPrint: Bool

    private var periodText: String {
        let calendar = Calendar.current
        let sameMonth = calendar.isDate(report.periodStart, equalTo: report.generatedAt, toGranularity: .month)
        let startStyle = Date.FormatStyle(date: .omitted, time: .omitted).locale(arabicLocale).day()
        let start = report.periodStart.formatted(sameMonth ? startStyle : startStyle.month(.wide))
        let end = report.generatedAt.formatted(Date.FormatStyle(date: .omitted, time: .omitted).locale(arabicLocale).day().month(.wide).year())
        return "\(start) – \(end)"
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "pills.fill")
                    .font(.system(size: compact ? 14 : 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: compact ? 32 : 46, height: compact ? 32 : 46)
                    .background(JorahColor.success, in: RoundedRectangle(cornerRadius: compact ? 9 : 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    if compact {
                        Text("تقرير المتابعة الدوائية · \(report.patient.name)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(JorahColor.textPrimary)
                    } else {
                        Text("جرعة · تقرير للطبيب المعالج")
                            .font(forPrint ? .system(size: 9) : .caption)
                            .foregroundStyle(JorahColor.success)
                        Text("تقرير المتابعة الدوائية")
                            .font(forPrint ? .system(size: 22, weight: .bold) : .headline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .lineLimit(forPrint ? 1 : 2)
                            .minimumScaleFactor(0.8)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    if !compact {
                        Text("فترة التقرير")
                            .font(forPrint ? .system(size: 8) : .caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Text(periodText)
                        .font(forPrint ? .system(size: compact ? 10 : 11, weight: .bold) : .footnote.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    if !compact {
                        Text("رقم التقرير \(report.reportNumber)")
                            .font(forPrint ? .system(size: 8) : .caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            }
            Rectangle()
                .fill(JorahColor.textPrimary.opacity(forPrint ? 0.9 : 0.35))
                .frame(height: forPrint ? 1.2 : 1)
        }
    }
}

/// بيانات المريض: شبكة الحقول ثم شرائح الأمراض المزمنة.
private struct PatientBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    private var fields: [(String, String)] {
        var list = [("الاسم", report.patient.name), ("العمر", report.patient.ageText)]
        if let number = report.patient.fileNumber { list.append(("رقم الملف", number)) }
        if let caregiver = report.patient.caregiverName { list.append(("المرافق المتابع", caregiver)) }
        else if let blood = report.patient.bloodType { list.append(("فصيلة الدم", blood)) }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("بيانات المريض")
                .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                .foregroundStyle(JorahColor.textPrimary)
            if forPrint {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(fields, id: \.0) { field in
                        FieldView(title: field.0, value: field.1, forPrint: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)], spacing: 10) {
                    ForEach(fields, id: \.0) { field in
                        FieldView(title: field.0, value: field.1, forPrint: false)
                    }
                }
            }
            ReportDivider()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("الأمراض المزمنة:")
                    .font(forPrint ? .system(size: 9) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
                if report.patient.conditions.isEmpty {
                    Text("لا يوجد مسجّل")
                        .font(forPrint ? .system(size: 9, weight: .semibold) : .caption.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                } else {
                    FlowChips(items: report.patient.conditions, tint: JorahColor.success, forPrint: forPrint)
                }
                Spacer(minLength: 0)
            }
            if !report.patient.healthNotes.isEmpty {
                Text(report.patient.healthNotes)
                    .font(forPrint ? .system(size: 9) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

private struct FieldView: View {
    let title: String
    let value: String
    let forPrint: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(forPrint ? .system(size: 8.5) : .caption2)
                .foregroundStyle(JorahColor.textSecondary)
            Text(value)
                .font(forPrint ? .system(size: 11, weight: .bold) : .subheadline.weight(.bold))
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// بطاقات المؤشرات الأربع: الالتزام، الفائتة، المتأخرة، الموعد القادم.
private struct KPIBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    var body: some View {
        let adherence = report.adherence
        let cards: [AnyView] = [
            AnyView(KPICard(title: "نسبة الالتزام العامة", value: adherence.due == 0 ? "—" : "\(adherence.percent)%", tint: JorahColor.success,
                            note: adherence.due == 0 ? "لا جرعات في الفترة" : "\(adherence.taken) من \(adherence.due) جرعة", progress: adherence.due == 0 ? nil : Double(adherence.percent) / 100, forPrint: forPrint)),
            AnyView(KPICard(title: "جرعات فائتة", value: "\(adherence.missed + adherence.skipped)", tint: JorahColor.alert,
                            note: adherence.mostMissed.map { "\($0.count) منها \($0.name)" } ?? "لا جرعات فائتة", progress: nil, forPrint: forPrint)),
            AnyView(KPICard(title: "جرعات متأخرة", value: "\(adherence.late)", tint: Color(hex: 0xB8651B),
                            note: "تأخير أكثر من 60 دقيقة", progress: nil, forPrint: forPrint)),
            AnyView(nextAppointmentCard),
        ]
        Group {
            if forPrint {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { $0.element.frame(maxWidth: .infinity) }
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { $0.element }
                }
            }
        }
    }

    private var nextAppointmentCard: some View {
        let next = report.upcomingAppointments.first
        let day = next?.time.formatted(Date.FormatStyle(date: .omitted, time: .omitted).locale(arabicLocale).day().month(.wide)) ?? "—"
        let note = next.map { "\($0.title) · \($0.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabicLocale)))" } ?? "لا مواعيد قادمة"
        return KPICard(title: "الموعد القادم", value: day, tint: JorahColor.textPrimary, note: note, progress: nil, forPrint: forPrint, smallValue: true)
    }
}

private struct KPICard: View {
    let title: String
    let value: String
    let tint: Color
    let note: String
    let progress: Double?
    let forPrint: Bool
    var smallValue = false

    var body: some View {
        VStack(alignment: .leading, spacing: forPrint ? 6 : 6) {
            Text(title)
                .font(forPrint ? .system(size: 9) : .caption)
                .foregroundStyle(JorahColor.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(forPrint ? .system(size: smallValue ? 16 : 24, weight: .bold, design: .rounded) : .system(size: smallValue ? 18 : 28, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let progress {
                ProgressLine(progress: progress, tint: tint, height: forPrint ? 5 : 6)
            }
            Text(note)
                .font(forPrint ? .system(size: 8.5) : .caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(forPrint ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

/// «يحتاج انتباهك»: النقاط ذات الأولوية العالية ثم المتابعة.
private struct AttentionBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(forPrint ? .system(size: 12) : .subheadline)
                    .foregroundStyle(JorahColor.alert)
                Text("يحتاج انتباهك")
                    .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text("\(report.attention.count)")
                    .font(forPrint ? .system(size: 9, weight: .bold) : .caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: forPrint ? 18 : 22, height: forPrint ? 18 : 22)
                    .background(JorahColor.textPrimary, in: Circle())
                Spacer()
            }
            ForEach(report.attention) { item in
                let isHigh = item.priority == .high
                let tint = isHigh ? JorahColor.alert : JorahColor.warning
                HStack(alignment: .top, spacing: 8) {
                    Text(isHigh ? "أولوية عالية" : "متابعة")
                        .font(forPrint ? .system(size: 8, weight: .bold) : .caption2.weight(.bold))
                        .foregroundStyle(isHigh ? .white : JorahColor.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(isHigh ? Color(hex: 0xB3261E) : JorahColor.warning.opacity(0.85), in: Capsule())
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(forPrint ? .system(size: 10.5, weight: .bold) : .subheadline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(item.detail)
                            .font(forPrint ? .system(size: 9) : .caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(forPrint ? 10 : 12)
                .background(tint.opacity(forPrint ? 0.1 : 0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

/// جدول الأدوية والالتزام بها.
private struct MedicationsBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "pills.fill")
                    .font(forPrint ? .system(size: 12) : .subheadline)
                    .foregroundStyle(JorahColor.success)
                Text("الأدوية الحالية والالتزام بها")
                    .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
            }
            if report.medications.isEmpty {
                Text("لا توجد أدوية مسجّلة.")
                    .font(forPrint ? .system(size: 10) : .subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.vertical, 6)
            } else if forPrint {
                tableHeader
                ForEach(report.medications) { medication in
                    tableRow(medication)
                    ReportDivider()
                }
                totalRow
            } else {
                ForEach(Array(report.medications.enumerated()), id: \.element.id) { index, medication in
                    compactRow(medication)
                    if index < report.medications.count - 1 { ReportDivider() }
                }
            }
            if !report.duplicates.isEmpty {
                ForEach(report.duplicates) { pair in
                    Label("\(pair.first) + \(pair.second): \(pair.message)", systemImage: "shield.lefthalf.filled")
                        .font(forPrint ? .system(size: 9) : .caption)
                        .foregroundStyle(JorahColor.alert)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }

    private let nameWidth: CGFloat = 130
    private let scheduleWidth: CGFloat = 130
    private let countWidth: CGFloat = 46

    private var tableHeader: some View {
        HStack(spacing: 8) {
            headerCell("الدواء").frame(width: nameWidth, alignment: .leading)
            headerCell("الجرعة والتوقيت").frame(width: scheduleWidth, alignment: .leading)
            headerCell("الالتزام").frame(maxWidth: .infinity, alignment: .leading)
            headerCell("فائتة").frame(width: countWidth, alignment: .center)
            headerCell("متأخرة").frame(width: countWidth, alignment: .center)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(JorahColor.textPrimary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func headerCell(_ text: String) -> some View {
        Text(text).font(.system(size: 9, weight: .bold)).foregroundStyle(JorahColor.textSecondary)
    }

    private func tableRow(_ medication: DoctorReport.MedicationRow) -> some View {
        let missed = medication.missed + medication.skipped
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(medication.dosage.isEmpty ? medication.name : "\(medication.name) \(medication.dosage)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    if medication.isCritical {
                        Text("حرج").font(.system(size: 7, weight: .bold)).foregroundStyle(JorahColor.alert)
                            .padding(.horizontal, 4).padding(.vertical, 1).background(JorahColor.alert.opacity(0.14), in: Capsule())
                    }
                }
                if let ingredient = medication.ingredient {
                    Text(ingredient).font(.system(size: 8.5)).foregroundStyle(JorahColor.textSecondary)
                }
            }
            .frame(width: nameWidth, alignment: .leading)
            Text(scheduleText(medication))
                .font(.system(size: 9))
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: scheduleWidth, alignment: .leading)
            adherenceCell(medication, printed: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(missed)")
                .font(.system(size: 10, weight: missed > 0 ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(missed > 0 ? JorahColor.alert : JorahColor.textPrimary)
                .frame(width: countWidth, alignment: .center)
            Text("\(medication.late)")
                .font(.system(size: 10)).monospacedDigit()
                .foregroundStyle(JorahColor.textPrimary)
                .frame(width: countWidth, alignment: .center)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private var totalRow: some View {
        let adherence = report.adherence
        return HStack(spacing: 8) {
            Text("الإجمالي · \(adherence.due) جرعة مجدولة")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(JorahColor.textPrimary)
                .frame(width: nameWidth + scheduleWidth + 8, alignment: .leading)
            Text(adherence.due == 0 ? "—" : "\(adherence.percent)%")
                .font(.system(size: 10, weight: .bold)).monospacedDigit()
                .foregroundStyle(JorahColor.success)
                .frame(maxWidth: .infinity, alignment: .center)
            Text("\(adherence.missed + adherence.skipped)")
                .font(.system(size: 10, weight: .bold)).monospacedDigit()
                .foregroundStyle(JorahColor.alert)
                .frame(width: countWidth, alignment: .center)
            Text("\(adherence.late)")
                .font(.system(size: 10, weight: .bold)).monospacedDigit()
                .foregroundStyle(JorahColor.textPrimary)
                .frame(width: countWidth, alignment: .center)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private func compactRow(_ medication: DoctorReport.MedicationRow) -> some View {
        let missed = medication.missed + medication.skipped
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(medication.dosage.isEmpty ? medication.name : "\(medication.name) \(medication.dosage)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                if medication.isCritical {
                    Text("حرج").font(.caption2.weight(.bold)).foregroundStyle(JorahColor.alert)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(JorahColor.alert.opacity(0.14), in: Capsule())
                }
                Spacer()
                if let ingredient = medication.ingredient {
                    Text(ingredient).font(.caption).foregroundStyle(JorahColor.textSecondary)
                }
            }
            Text(scheduleText(medication))
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            adherenceCell(medication, printed: false)
            if medication.due > 0 {
                Text("فائتة \(missed) · متأخرة \(medication.late)"
                     + (medication.averageDelayMinutes > 0 ? " · متوسط التأخر \(medication.averageDelayMinutes) د" : ""))
                    .font(.caption)
                    .foregroundStyle(missed > 0 ? JorahColor.alert : JorahColor.textSecondary)
            }
            if !medication.negativeFeelings.isEmpty {
                Text("بعد الجرعة: " + medication.negativeFeelings.map { "\($0.feeling.title) ×\($0.count)" }.joined(separator: "، "))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
            }
        }
        .padding(.vertical, 6)
    }

    private func scheduleText(_ medication: DoctorReport.MedicationRow) -> String {
        var parts: [String] = []
        if medication.scheduleSummary != "—" && !medication.scheduleSummary.isEmpty { parts.append(medication.scheduleSummary) }
        if !medication.dailyTimes.isEmpty {
            parts.append(medication.dailyTimes.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabicLocale)) }.joined(separator: " و"))
        }
        if !medication.instruction.isEmpty && medication.instruction != "—" { parts.append(medication.instruction) }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    private func adherenceCell(_ medication: DoctorReport.MedicationRow, printed: Bool) -> some View {
        let percent = medication.adherencePercent
        let tint = medication.due == 0 ? JorahColor.textSecondary : (percent >= 85 ? JorahColor.success : (percent >= 70 ? JorahColor.warning : JorahColor.alert))
        return HStack(spacing: 8) {
            Text(medication.due == 0 ? "—" : "\(percent)%")
                .font(printed ? .system(size: 10, weight: .bold) : .subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .frame(width: printed ? 34 : 44, alignment: .leading)
            ProgressLine(progress: medication.due == 0 ? 0 : Double(percent) / 100, tint: tint, height: printed ? 5 : 6)
        }
    }
}

/// خريطة الالتزام اليومية: مربع لكل يوم بلون حسب عدد الجرعات الفائتة.
private struct HeatmapBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    private let gold = Color(hex: 0xE8B04B)
    private let red = Color(hex: 0xB3261E)

    var body: some View {
        let cells = report.adherence.dailyCells
        let perRow = forPrint ? 15 : 10
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("خريطة الالتزام اليومية")
                    .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if forPrint {
                    legend
                }
            }
            if !forPrint { legend }
            if cells.isEmpty {
                Text("لا جرعات مجدولة في الفترة.")
                    .font(forPrint ? .system(size: 10) : .subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
            } else {
                let spacing: CGFloat = forPrint ? 4.5 : 6
                let rowCount = Int((Double(cells.count) / Double(perRow)).rounded(.up))
                GeometryReader { proxy in
                    let side = (proxy.size.width - spacing * CGFloat(perRow - 1)) / CGFloat(perRow)
                    VStack(alignment: .leading, spacing: spacing) {
                        ForEach(Array(stride(from: 0, to: cells.count, by: perRow)), id: \.self) { startIndex in
                            HStack(spacing: spacing) {
                                ForEach(cells[startIndex..<min(startIndex + perRow, cells.count)]) { cell in
                                    dayCell(cell, side: side)
                                }
                            }
                        }
                    }
                }
                .frame(height: CGFloat(rowCount) * heatCellSide(perRow: perRow, spacing: spacing) + CGFloat(max(0, rowCount - 1)) * spacing)
            }
            if let pattern = report.adherence.missedPattern {
                (Text("نمط ملحوظ: ").bold() + Text(pattern))
                    .font(forPrint ? .system(size: 9.5) : .caption)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(forPrint ? 9 : 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(JorahColor.textPrimary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }

    private var legend: some View {
        HStack(spacing: 10) {
            legendItem("كل الجرعات", JorahColor.success)
            legendItem("فوات 1–2", gold)
            legendItem("فوات 3 أو أكثر", red)
        }
    }

    private func legendItem(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: forPrint ? 9 : 11, height: forPrint ? 9 : 11)
            Text(title).font(forPrint ? .system(size: 8) : .caption2).foregroundStyle(JorahColor.textSecondary)
        }
    }

    /// تقدير ضلع الخلية قبل معرفة العرض الفعلي، لحجز ارتفاع الشبكة (عرض الصفحة المطبوعة أو عرض هاتف شائع).
    private func heatCellSide(perRow: Int, spacing: CGFloat) -> CGFloat {
        let width: CGFloat = forPrint ? (DoctorReportPage.pageSize.width - DoctorReportPage.margin * 2 - 28) : 330
        return (width - spacing * CGFloat(perRow - 1)) / CGFloat(perRow)
    }

    private func dayCell(_ cell: DoctorReport.DayCell, side: CGFloat) -> some View {
        let color: Color = cell.due == 0 ? JorahColor.textPrimary.opacity(0.08) : (cell.missed == 0 ? JorahColor.success : (cell.missed < 3 ? gold : red))
        let foreground: Color = cell.due == 0 ? JorahColor.textSecondary : (cell.missed > 0 && cell.missed < 3 ? JorahColor.textPrimary : .white)
        let day = Calendar.current.component(.day, from: cell.date)
        return VStack(spacing: 0) {
            Text("\(day)")
                .font(forPrint ? .system(size: cell.missed > 0 ? 8.5 : 10, weight: .bold) : .system(size: cell.missed > 0 ? 10 : 12, weight: .bold))
            if cell.missed > 0 {
                Text("−\(cell.missed)")
                    .font(forPrint ? .system(size: 7.5, weight: .semibold) : .system(size: 9, weight: .semibold))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(foreground)
        .frame(width: side, height: side)
        .background(color, in: RoundedRectangle(cornerRadius: forPrint ? 5 : 7, style: .continuous))
    }
}

/// بطاقات القياسات: ضغط الدم، سكر الدم، الوزن (من القياسات اليدوية ثم بيانات الساعة).
private struct VitalsBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    private struct Card: Identifiable {
        let id: String
        let title: String
        let value: String
        let unit: String
        let badge: String
        let badgeTint: Color
        let note: String
    }

    private var cards: [Card] {
        var list: [Card] = report.vitals.map { stat in
            let abnormal = stat.abnormalCount > 0
            let fmt: (Double) -> String = { stat.kind == .weight ? $0.formatted(.number.precision(.fractionLength(1))) : "\(Int($0.rounded()))" }
            let value = stat.kind == .bloodPressure ? "\(fmt(stat.average))/\(fmt(stat.averageSecondary ?? 0))" : fmt(stat.average)
            let unit = stat.kind == .bloodPressure ? "mmHg" : (stat.kind == .glucose ? "mg/dL" : "كغ")
            let latestDate = stat.latest.date.formatted(Date.FormatStyle(date: .omitted, time: .omitted).locale(arabicLocale).day().month(.wide))
            let note: String = switch stat.kind {
            case .bloodPressure: "الأعلى \(stat.latest.kind == .bloodPressure ? "\(Int(stat.maximum.rounded()))" : "") · \(stat.count) قراءة · آخرها \(latestDate)"
            case .glucose: "المدى \(fmt(stat.minimum)) – \(fmt(stat.maximum)) · \(stat.count) قراءة"
            case .weight: "آخر قياس \(stat.latest.formattedValue) كغ في \(latestDate)"
            }
            return Card(id: stat.kind.rawValue, title: "\(stat.kind.title) · متوسط", value: value, unit: unit,
                        badge: abnormal ? "أعلى من الهدف" : "مستقر", badgeTint: abnormal ? JorahColor.warning : JorahColor.success, note: note)
        }
        if let watch = report.watch {
            if !list.contains(where: { $0.id == VitalKind.bloodPressure.rawValue }), let bp = watch.bloodPressure {
                list.append(Card(id: "watch-bp", title: "ضغط الدم · جهاز", value: "\(Int(bp.systolic))/\(Int(bp.diastolic))", unit: "mmHg", badge: "من صحتي", badgeTint: JorahColor.appointment, note: "آخر قراءة من الأجهزة المتصلة"))
            }
            if !list.contains(where: { $0.id == VitalKind.glucose.rawValue }), let glucose = watch.glucose {
                list.append(Card(id: "watch-glucose", title: "سكر الدم · جهاز", value: "\(Int(glucose.rounded()))", unit: "mg/dL", badge: "من صحتي", badgeTint: JorahColor.appointment, note: "آخر قراءة من الأجهزة المتصلة"))
            }
            if !list.contains(where: { $0.id == VitalKind.weight.rawValue }), let weight = watch.weight {
                list.append(Card(id: "watch-weight", title: "الوزن · ميزان", value: weight.formatted(.number.precision(.fractionLength(1))), unit: "كغ", badge: "من صحتي", badgeTint: JorahColor.appointment, note: "آخر قراءة من الأجهزة المتصلة"))
            }
            if let resting = watch.restingHeartRate, list.count < 3 {
                list.append(Card(id: "watch-hr", title: "نبض الراحة · متوسط", value: "\(Int(resting.rounded()))", unit: "ن/د", badge: "من الساعة", badgeTint: JorahColor.appointment, note: watch.averageSleepHours.map { "متوسط النوم \($0.formatted(.number.precision(.fractionLength(1)))) ساعة" } ?? "من Apple Watch"))
            }
        }
        return Array(list.prefix(3))
    }

    var body: some View {
        let cards = cards
        Group {
            if cards.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("المؤشرات الحيوية")
                        .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("لا قياسات مسجّلة في الفترة. تُسجَّل من «صحتي وApple Watch» أو يدوياً.")
                        .font(forPrint ? .system(size: 9.5) : .caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(forPrint ? 14 : JorahMetrics.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .reportCard(forPrint: forPrint)
            } else if forPrint {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(cards) { vitalCard($0).frame(maxWidth: .infinity) }
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(cards) { vitalCard($0) }
                }
            }
        }
    }

    private func vitalCard(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top) {
                Text(card.title)
                    .font(forPrint ? .system(size: 9) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer()
                Text(card.badge)
                    .font(forPrint ? .system(size: 8, weight: .bold) : .caption2.weight(.bold))
                    .foregroundStyle(card.badgeTint)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(card.badgeTint.opacity(0.14), in: Capsule())
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(card.value)
                    .font(forPrint ? .system(size: 20, weight: .bold, design: .rounded) : .system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textPrimary)
                Text(card.unit)
                    .font(forPrint ? .system(size: 9) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            Text(card.note)
                .font(forPrint ? .system(size: 8.5) : .caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(forPrint ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

/// الأعراض والملاحظات المُبلّغ عنها من المريض والمرافق.
private struct SymptomsBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    private struct Row: Identifiable {
        let id: String
        let title: String
        let source: String
        let count: String
    }

    private var rows: [Row] {
        var list: [Row] = []
        var feelings: [String: Int] = [:]
        for medication in report.medications {
            for feeling in medication.negativeFeelings { feelings[feeling.feeling.title, default: 0] += feeling.count }
        }
        for (title, count) in feelings.sorted(by: { $0.value > $1.value }) {
            list.append(Row(id: "f-\(title)", title: title, source: "سجّلها المريض بعد الجرعة", count: timesText(count)))
        }
        if let wellbeing = report.wellbeing {
            for symptom in wellbeing.symptoms where !feelings.keys.contains(symptom.symptom.title) {
                list.append(Row(id: "s-\(symptom.symptom.title)", title: symptom.symptom.title, source: "سجّلها المريض", count: timesText(symptom.count)))
            }
            if wellbeing.painDays > 0 {
                list.append(Row(id: "pain", title: "ألم" + (wellbeing.commonPainZone.map { " في \($0.title)" } ?? ""), source: wellbeing.severePainDays > 0 ? "شديد في \(daysText(wellbeing.severePainDays))" : "سجّلها المريض", count: daysText(wellbeing.painDays)))
            }
        }
        let tags = Dictionary(grouping: report.behaviorNotes.compactMap(\.tag), by: { $0 }).mapValues(\.count)
        for (tag, count) in tags.sorted(by: { $0.value > $1.value }) where tag != .improvement {
            list.append(Row(id: "t-\(tag.rawValue)", title: tag.title, source: "سجّلها المرافق", count: timesText(count)))
        }
        return Array(list.prefix(forPrint ? 4 : 8))
    }

    private var caregiverNote: CareFeedEvent? {
        report.behaviorNotes.first { !($0.text ?? "").isEmpty }
    }

    private func daysText(_ count: Int) -> String {
        switch count {
        case 1: "يوم واحد"
        case 2: "يومان"
        case 3...10: "\(count) أيام"
        default: "\(count) يوماً"
        }
    }

    private func timesText(_ count: Int) -> String {
        switch count {
        case 1: "مرة"
        case 2: "مرتان"
        case 3...10: "\(count) مرات"
        default: "\(count) مرة"
        }
    }

    var body: some View {
        let rows = rows
        VStack(alignment: .leading, spacing: 8) {
            Text("الأعراض والملاحظات المُبلّغ عنها")
                .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                .foregroundStyle(JorahColor.textPrimary)
            if rows.isEmpty {
                Text("لم تُسجَّل أعراض في الفترة.")
                    .font(forPrint ? .system(size: 9.5) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.vertical, 4)
            }
            ForEach(rows) { row in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.title)
                            .font(forPrint ? .system(size: 10, weight: .bold) : .subheadline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(row.source)
                            .font(forPrint ? .system(size: 8.5) : .caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                    Text(row.count)
                        .font(forPrint ? .system(size: 10, weight: .bold) : .subheadline.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                }
                .padding(.vertical, 4)
                ReportDivider()
            }
            if let note = caregiverNote, let text = note.text {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ملاحظة المرافق" + (note.authorName.isEmpty ? "" : " · \(note.authorName)"))
                        .font(forPrint ? .system(size: 8.5) : .caption2)
                        .foregroundStyle(JorahColor.textSecondary)
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "quote.opening")
                            .font(forPrint ? .system(size: 8) : .caption2)
                            .foregroundStyle(JorahColor.success)
                            .padding(.top, 2)
                        Text(text)
                            .font(forPrint ? .system(size: 9.5) : .caption)
                            .italic()
                            .foregroundStyle(JorahColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let context = report.noteContexts[note.id] {
                        Text("السياق: \(context)")
                            .font(forPrint ? .system(size: 8) : .caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: forPrint ? .infinity : nil, alignment: .topLeading)
        .reportCard(forPrint: forPrint)
    }
}

/// المواعيد والتحاليل في الفترة والقادمة، مع حالة كل موعد.
private struct AppointmentsBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    private var items: [ReminderItem] {
        Array((report.recentAppointments.suffix(forPrint ? 2 : 5) + report.upcomingAppointments.prefix(forPrint ? 2 : 5)))
    }

    private func status(_ item: ReminderItem) -> (String, Color) {
        if item.time > report.generatedAt { return ("قادم", JorahColor.textSecondary) }
        switch item.status {
        case .taken: return ("حضر", JorahColor.success)
        case .skipped: return ("لم يحضر", JorahColor.alert)
        case .pending: return ("غير مؤكد", JorahColor.warning)
        }
    }

    var body: some View {
        let items = items
        VStack(alignment: .leading, spacing: 8) {
            Text("المواعيد والتحاليل")
                .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                .foregroundStyle(JorahColor.textPrimary)
            if items.isEmpty {
                Text("لا مواعيد في الفترة.")
                    .font(forPrint ? .system(size: 9.5) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.vertical, 4)
            }
            ForEach(items) { item in
                let state = status(item)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .font(forPrint ? .system(size: 10, weight: .bold) : .subheadline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text([item.detail, item.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabicLocale).day().month(.wide))].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(forPrint ? .system(size: 8.5) : .caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Text(state.0)
                        .font(forPrint ? .system(size: 8, weight: .bold) : .caption2.weight(.bold))
                        .foregroundStyle(state.1)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(state.1.opacity(0.14), in: Capsule())
                }
                .padding(.vertical, 4)
                ReportDivider()
            }
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: forPrint ? .infinity : nil, alignment: .topLeading)
        .reportCard(forPrint: forPrint)
    }
}

/// نقاط مقترحة للمراجعة مع مربعات اختيار للطبيب.
private struct ReviewBlock: View {
    let report: DoctorReport
    let forPrint: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("نقاط مقترحة للمراجعة")
                .font(forPrint ? .system(size: 12, weight: .bold) : .headline)
                .foregroundStyle(JorahColor.textPrimary)
            if report.reviewPoints.isEmpty {
                Text("لا نقاط مقترحة؛ الالتزام والمؤشرات ضمن المتوقع في هذه الفترة.")
                    .font(forPrint ? .system(size: 9.5) : .caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            ForEach(Array(report.reviewPoints.enumerated()), id: \.offset) { _, point in
                HStack(alignment: .top, spacing: 8) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(JorahColor.textSecondary, lineWidth: 1.2)
                        .frame(width: forPrint ? 11 : 16, height: forPrint ? 11 : 16)
                        .padding(.top, 2)
                    Text(point)
                        .font(forPrint ? .system(size: 10) : .subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
            }
            Text("هذه النقاط مولّدة آلياً من بيانات التطبيق لتسهيل المراجعة، والقرار العلاجي للطبيب المعالج.")
                .font(forPrint ? .system(size: 8.5) : .caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 2)
        }
        .padding(forPrint ? 14 : JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .reportCard(forPrint: forPrint)
    }
}

/// ملخص إنجليزي مختصر للطبيب غير الناطق بالعربية (في ملف PDF فقط).
private struct EnglishSummaryBlock: View {
    let report: DoctorReport

    var body: some View {
        let adherence = report.adherence
        let english = Locale(identifier: "en")
        VStack(alignment: .leading, spacing: 3) {
            Text("Summary (English)")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(JorahColor.textPrimary)
            Text("Patient: \(report.patient.name) · Age: \(report.patient.ageText)\(report.patient.bloodType.map { " · Blood type: \($0)" } ?? "") · Period: \(report.periodStart.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(english))) – \(report.generatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(english)))")
            Text("Adherence: \(adherence.due == 0 ? "no doses scheduled" : "\(adherence.percent)% (\(adherence.taken)/\(adherence.due) taken, \(adherence.missed + adherence.skipped) missed, \(adherence.late) late >60 min)")"
                 + (report.medications.isEmpty ? "" : " · Medications: " + report.medications.map { medication in
                    (medication.ingredient ?? medication.name) + (medication.due > 0 ? " \(medication.adherencePercent)%" : "")
                 }.joined(separator: ", ")))
            if !report.attention.isEmpty {
                Text("Flagged: \(report.attention.count) item(s) — \(report.attention.filter { $0.priority == .high }.count) high priority (see Arabic sections).")
            }
        }
        .font(.system(size: 8.5))
        .foregroundStyle(JorahColor.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, .leftToRight)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .reportCard(forPrint: true)
    }
}

private struct PrintFooter: View {
    let page: Int

    var body: some View {
        VStack(spacing: 6) {
            Rectangle().fill(Color(hex: 0xD6DEE5)).frame(height: 1)
            HStack {
                Text("صفحة \(page) من 2")
                Spacer()
                Text("لا يغني هذا التقرير عن التقييم السريري")
                Spacer()
                Text("أُنشئ بتطبيق جرعة")
            }
            .font(.system(size: 8))
            .foregroundStyle(JorahColor.textSecondary)
        }
    }
}

// MARK: - عناصر مساعدة

private struct ProgressLine: View {
    let progress: Double
    let tint: Color
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(JorahColor.textPrimary.opacity(0.08))
                Capsule().fill(tint).frame(width: max(0, min(1, progress)) * proxy.size.width)
            }
        }
        .frame(height: height)
    }
}

private struct FlowChips: View {
    let items: [String]
    let tint: Color
    let forPrint: Bool

    var body: some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(forPrint ? .system(size: 9, weight: .semibold) : .caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, forPrint ? 3 : 4)
                    .background(tint.opacity(0.12), in: Capsule())
                    .lineLimit(1)
            }
        }
    }
}

private struct ReportDivider: View {
    var body: some View {
        Rectangle().fill(Color(hex: 0xE2E8F0)).frame(height: 1)
    }
}

private extension View {
    /// بطاقة زجاجية في الشاشة، أو بطاقة بيضاء بإطار رمادي عند الطباعة.
    @ViewBuilder
    func reportCard(forPrint: Bool) -> some View {
        if forPrint {
            self
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color(hex: 0xDCE3E8), lineWidth: 1))
        } else {
            glassCard()
        }
    }
}

#Preview("الشاشة") {
    NavigationStack {
        DoctorReportView(home: HomeModel(items: ReminderItem.sampleItems()), profile: nil, fallbackName: "عبدالله", assessmentStore: AssessmentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
