import SwiftUI
import UserNotifications

/// ملخص حالة المريض اليومية كما تُحسب من ملخص الرعاية الذي ينشره هاتفه للشركاء.
struct PatientDailyStatus: Equatable {
    struct OverdueDose: Equatable, Identifiable {
        var id: UUID { item.id }
        let item: ReminderItem
        let minutesLate: Int
    }

    let totalDoses: Int
    let takenDoses: Int
    let overdue: [OverdueDose]
    let nextDose: ReminderItem?
    let lastConfirmation: Date?
    let upcomingAppointments: [ReminderItem]
    let endingCourses: [EndingMedicationCourse]
    let isAlzheimerModeEnabled: Bool
    let snapshotUpdatedAt: Date
    let lastMood: String?
    let lastPainLevel: Int?
    let lastPainZone: String?
    let lastCheckInAt: Date?
    let refillAlerts: [String]


    /// بعد هذه المدة من وقت الجرعة دون تأكيد تُعدّ متأخرة ويُنبَّه شريك الرعاية.
    static let lateThresholdMinutes = 30

    init(summary: SharedCareSummary, now: Date = .now, calendar: Calendar = .current) {
        let sorted = summary.items.sorted { $0.time < $1.time }
        let today = sorted.filter { $0.type == .medication && calendar.isDate($0.time, inSameDayAs: now) }
        totalDoses = today.count
        takenDoses = today.filter { $0.status == .taken }.count
        overdue = today.compactMap { item in
            guard item.status == .pending else { return nil }
            let minutes = Int(now.timeIntervalSince(item.time) / 60)
            return minutes >= Self.lateThresholdMinutes ? OverdueDose(item: item, minutesLate: minutes) : nil
        }
        nextDose = today.first { $0.status == .pending && $0.time > now.addingTimeInterval(-Double(Self.lateThresholdMinutes) * 60) }
        lastConfirmation = summary.lastConfirmation ?? summary.items.compactMap { $0.status == .taken ? $0.completedAt : nil }.max()
        upcomingAppointments = sorted.filter { $0.type == .appointment && $0.status == .pending && $0.time > now }
        endingCourses = summary.endingCourses
        isAlzheimerModeEnabled = summary.isAlzheimerModeEnabled
        snapshotUpdatedAt = summary.updatedAt
        lastMood = summary.lastMood
        lastPainLevel = summary.lastPainLevel
        lastPainZone = summary.lastPainZone
        lastCheckInAt = summary.lastCheckInAt
        refillAlerts = summary.refillAlerts ?? []
    }


    /// توافق مع الاستدعاءات القديمة التي تملك اللقطة الكاملة (المعاينات والفحوص).
    init(snapshot: CloudSnapshot, now: Date = .now, calendar: Calendar = .current) {
        self.init(
            summary: SharedCareSummary(items: snapshot.items, profile: snapshot.profile, patientName: snapshot.profile?.name ?? "المريض", now: now, calendar: calendar),
            now: now,
            calendar: calendar
        )
    }
}

/// بطاقة متابعة المريض لشريك الرعاية: جرعات اليوم، الجرعات المتأخرة بدقائق التأخر، الجرعة التالية،
/// آخر تأكيد، ومواعيد الأسبوعين القادمين. تتحدث لحظياً من ملخص الرعاية الذي ينشره هاتف المريض.
struct PatientCareStatusCard: View {
    let patient: LinkedPatient
    /// معرّف حساب هذا الشريك نفسه؛ لازم لقراءة تفضيلات التنبيه التي ضبطها المريض له تحديداً.
    var cloudUID: String? = nil
    /// من أعلن مرافقة المريض في كل موعد (من سجل العائلة).
    var claims: [UUID: CareFeedEvent] = [:]
    /// «سأرافقه في هذا الموعد».
    var onClaimAppointment: ((ReminderItem) -> Void)? = nil
    /// التوثيق بالصورة لجرعة متأخرة أو حالية.
    var onPhotoProof: ((ReminderItem) -> Void)? = nil
    /// تسجيل تذكير بصوت الشريك لدواء معيّن.
    var onVoiceReminder: ((String) -> Void)? = nil
    /// أقرب شريك إلى المريض الآن (من موقعه المنشور)؛ يُنبَّه أولاً بتأخر الجرعة ويُمهَل الآخرون عشر دقائق.
    var nearestFollowerUID: String? = nil
    /// المواعيد التي أُعلنت مرافقتها، فلا يُسأل عنها «من يرافقه؟».
    var claimedAppointmentIDs: Set<UUID> = []



    @Environment(CareShareService.self) private var careShare: CareShareService?
    @Environment(HealthShareService.self) private var healthShare: HealthShareService?
    @Environment(LocationShareService.self) private var locationShare: LocationShareService?
    @Environment(\.openInMaps) private var openInMaps

    @State private var status: PatientDailyStatus?
    /// ملخص مؤشرات Apple Watch إن كان المريض يشاركها.
    @State private var vitals: SharedHealthSummary?
    @State private var isWaiting = true
    /// الجرعات المتأخرة التي أُشعر بها الشريك محلياً، حتى لا يتكرر الإشعار كل مرة.
    @State private var notifiedOverdueIDs: Set<UUID> = []
    /// مواعيد اليوم التي أُشعر بها الشريك محلياً، حتى لا يتكرر الإشعار كل مرة.
    @State private var notifiedAppointmentIDs: Set<UUID> = []
    /// المواعيد المعروفة من اللقطة السابقة؛ `nil` حتى اللقطة الأولى لتأسيس خط الأساس دون تنبيه.
    @State private var knownAppointmentIDs: Set<UUID>?

    /// أسماء الأدوية محددة المدة التي أُشعر الشريك بقرب انتهائها، حتى لا يتكرر الإشعار كل مرة.
    @State private var notifiedCourseNames: Set<String> = []
    /// آخر تأكيد جرعة أُشعر به الشريك؛ `nil` حتى اللقطة الأولى فقط لتأسيس خط أساس دون تنبيه عن تأكيد قديم.
    @State private var notifiedConfirmationAt: Date?
    /// مؤقّت إعادة الحساب كل دقيقة حتى تتحدث دقائق التأخر دون انتظار نشر جديد.
    @State private var latestSummary: SharedCareSummary?
    /// تفضيلات التنبيه التي ضبطها المريض لهذا الشريك تحديداً؛ تُقرأ مرة واحدة لكل مريض متابَع.
    @State private var notificationPrefs = CaregiverNotifications()

    private let arabic = Locale(identifier: "ar")

    var body: some View {
        FormCard(title: "متابعة العلاج", symbolName: "heart.text.clipboard.fill", tint: JorahColor.success) {
            if let status {
                content(status)
            } else if isWaiting {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("جارٍ تحميل جدول \(patient.name)…")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                Text("لم يصل جدول \(patient.name) بعد. يظهر هنا تلقائياً بعد أن يفتح تطبيق جرعة على هاتفه وهو مسجّل الدخول.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
        // تدفق لحظي لملخص الجدول الذي ينشره هاتف المريض.
        .task(id: patient.uid) {
            guard let careShare else {
                isWaiting = false
                return
            }
            // بعد ٨ ثوانٍ دون بيانات نعرض إرشاداً بدل مؤشر التحميل.
            Task {
                try? await Task.sleep(for: .seconds(8))
                if status == nil { withAnimation { isWaiting = false } }
            }
            for await summary in careShare.summaryUpdates(patientUID: patient.uid) {
                latestSummary = summary
                apply(summary)
            }
        }
        // إعادة حساب دقائق التأخر كل دقيقة.
        .task(id: patient.uid) {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if let latestSummary { apply(latestSummary) }
            }
        }
        // تدفق لحظي لمؤشرات الساعة؛ يبقى فارغاً إن لم يفعّل المريض مشاركتها.
        .task(id: patient.uid) {
            guard let healthShare else { return }
            for await summary in healthShare.summaryUpdates(patientUID: patient.uid) {
                withAnimation(.spring(duration: 0.3)) { vitals = summary }
            }
        }
        // تفضيلات التنبيه التي ضبطها المريض لهذا الشريك تحديداً؛ القيم الافتراضية حتى تصل.
        .task(id: patient.uid) {
            guard let locationShare, let cloudUID else { return }
            notificationPrefs = await locationShare.followerNotifications(patientUID: patient.uid, followerUID: cloudUID)
        }
    }

    private func apply(_ summary: SharedCareSummary?) {
        guard let summary else {
            withAnimation { status = nil }
            return
        }
        let updated = PatientDailyStatus(summary: summary)
        withAnimation(.spring(duration: 0.3)) { status = updated }
        notifyNewOverdue(updated)
        notifyDoseConfirmation(updated)
        notifyUpcomingAppointmentsToday(updated)
        notifyNewAppointments(updated)
        notifyEndingCourses(updated)
    }


    @ViewBuilder
    private func content(_ status: PatientDailyStatus) -> some View {
        if status.isAlzheimerModeEnabled {
            Label("الوضع المبسّط مفعّل لدى \(patient.name)؛ تابع موقعه وتنبيهات النطاق الآمن في هذه الشاشة.", systemImage: "brain.head.profile")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 6)
        }

        HStack(spacing: 10) {
            StatTile(value: "\(status.takenDoses)/\(status.totalDoses)", title: "جرعات اليوم", tint: JorahColor.success)
            StatTile(value: "\(status.overdue.count)", title: "متأخرة", tint: status.overdue.isEmpty ? JorahColor.textSecondary : JorahColor.alert)
            StatTile(value: status.nextDose.map { $0.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic)) } ?? "—", title: "الجرعة التالية", tint: JorahColor.appointment)
        }
        .padding(.vertical, 4)

        // المزاج ومستوى الألم من البطاقة اليومية على هاتف المريض.
        HStack(spacing: 10) {
            StatTile(value: status.lastMood ?? "—", title: "المزاج اليوم", tint: JorahColor.warning)
            StatTile(
                value: status.lastPainLevel.map { "\($0)/١٠" } ?? "٠/١٠",
                title: status.lastPainZone.map { "ألم: \($0)" } ?? "مستوى الألم",
                tint: (status.lastPainLevel ?? 0) >= 7 ? JorahColor.alert : ((status.lastPainLevel ?? 0) >= 4 ? JorahColor.warning : JorahColor.success)
            )
        }
        .padding(.bottom, 4)

        // تنبيه كهرماني استباقي عند قرب نفاد أي دواء، مع زر طلب إعادة الصرف.
        if !status.refillAlerts.isEmpty {
            FormDivider()
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "shippingbox.fill")
                    .foregroundStyle(JorahColor.warning)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 4) {
                    Text("يقترب نفاد: \(status.refillAlerts.joined(separator: "، "))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("اطلب إعادة الصرف قبل أن تنفد الجرعات.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    if let url = URL(string: "https://ul.wasfaty.sa") {
                        Link(destination: url) {
                            Label("طلب إعادة الصرف عبر وصفتي", systemImage: "arrow.up.forward.app")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .frame(height: 34)
                                .background(JorahColor.warning, in: Capsule())
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .background(JorahColor.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }


        if !status.overdue.isEmpty {
            FormDivider()
            ForEach(status.overdue) { overdue in
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(JorahColor.alert)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(overdue.item.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("لم تُؤكَّد منذ \(overdue.minutesLate) دقيقة (موعدها \(overdue.item.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic))))")
                            .font(.caption)
                            .foregroundStyle(JorahColor.alert)
                    }
                    Spacer(minLength: 0)
                    if let onPhotoProof {
                        Button {
                            onPhotoProof(overdue.item)
                        } label: {
                            Label("وثّق", systemImage: "camera.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .frame(height: 34)
                                .background(JorahColor.success, in: Capsule())
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel("توثيق إعطاء \(overdue.item.title) بالصورة")
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
            }
        }

        if let next = status.nextDose, let onPhotoProof, !status.overdue.contains(where: { $0.item.id == next.id }) {
            FormDivider()
            HStack(spacing: 10) {
                Image(systemName: "pills.fill")
                    .foregroundStyle(JorahColor.appointment)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("هل أعطيته \(next.title) الآن؟")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("التقط صورة للعلبة فتُسجَّل الجرعة باسمك ويطمئن الجميع.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer(minLength: 0)
                Button {
                    onPhotoProof(next)
                } label: {
                    Label("وثّق", systemImage: "camera.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.success)
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .background(JorahColor.success.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
        }

        if let onVoiceReminder, status.isAlzheimerModeEnabled {
            let names = Array(Set(latestSummary?.items.filter { $0.type == .medication }.map(\.title) ?? [])).sorted()
            if !names.isEmpty {
                FormDivider()
                Menu {
                    ForEach(names, id: \.self) { name in
                        Button(name, systemImage: "mic.fill") { onVoiceReminder(name) }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "person.wave.2.fill")
                            .foregroundStyle(JorahColor.appointment)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("سجّل تذكير الدواء بصوتك")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text("يسمع صوتك وصورتك على هاتفه عند وقت الجرعة بدل الرنة.")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down.circle")
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
        }


        FormDivider()
        FormRow(symbolName: "checkmark.circle", title: "آخر تأكيد جرعة") {
            Text(status.lastConfirmation.map { $0.formatted(.relative(presentation: .named).locale(arabic)) } ?? "لا يوجد")
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
        }

        FormDivider()
        HStack {
            Label("المواعيد القادمة", systemImage: "calendar.badge.clock")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.appointment)
            Spacer()
            Text("\(status.upcomingAppointments.count)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.appointment)
        }
        .padding(.top, 4)

        if status.upcomingAppointments.isEmpty {
            Text("لا توجد مواعيد خلال الأسبوعين القادمين.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        } else {
            ForEach(status.upcomingAppointments) { appointment in
                AppointmentRow(
                    appointment: appointment,
                    claimedBy: claims[appointment.id].map { $0.authorUID == cloudUID ? "أنت" : $0.authorName },
                    onClaim: onClaimAppointment.map { claim in { claim(appointment) } }
                ) {
                    if let location = appointment.location, !location.isEmpty {
                        openInMaps(.show(location))
                    }
                }
            }

        }

        if !status.endingCourses.isEmpty {
            FormDivider()
            Label("أدوية تقترب من نهايتها", systemImage: "hourglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.warning)
                .padding(.top, 4)
            ForEach(status.endingCourses) { course in
                HStack(spacing: 10) {
                    Image(systemName: course.endDate < .now ? "exclamationmark.triangle.fill" : "hourglass")
                        .foregroundStyle(course.endDate < .now ? JorahColor.alert : JorahColor.warning)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(course.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(course.endDate < .now
                             ? "انتهت مدته \(course.endDate.formatted(.relative(presentation: .named).locale(arabic)))"
                             : "ينتهي \(course.endDate.formatted(.relative(presentation: .named).locale(arabic)))")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
            }
        }

        if let vitals {
            FormDivider()
            vitalsSection(vitals)
        }

        Text("آخر مزامنة من هاتف المريض \(status.snapshotUpdatedAt.formatted(.relative(presentation: .named).locale(arabic))).")
            .font(.caption2)
            .foregroundStyle(JorahColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
    }

    /// المؤشرات الحيوية من Apple Watch كما شاركها المريض: نبض، أكسجين، نوم، وتخطيط القلب إن وُجد.
    @ViewBuilder
    private func vitalsSection(_ vitals: SharedHealthSummary) -> some View {
        HStack {
            Label("مؤشرات Apple Watch", systemImage: "applewatch")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.alert)
            Spacer()
            Text(vitals.updatedAt.formatted(.relative(presentation: .named).locale(arabic)))
                .font(.caption2)
                .foregroundStyle(vitals.isStale ? JorahColor.warning : JorahColor.textSecondary)
        }
        HStack(spacing: 10) {
            StatTile(value: vitals.heartRate.map { "\(Int($0))" } ?? "—", title: "نبض/د", tint: JorahColor.alert)
            StatTile(value: vitals.bloodOxygen.map { "\(Int($0))٪" } ?? "—", title: "أكسجين", tint: (vitals.bloodOxygen ?? 100) < 90 ? JorahColor.alert : JorahColor.appointment)
            StatTile(value: vitals.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—", title: "ساعات نوم", tint: JorahColor.appointment)
        }
        .padding(.vertical, 4)
        if let verdict = vitals.ecgVerdict, verdict != .normal {
            Label(verdict == .atrialFibrillation ? "آخر تخطيط قلب: رجفان أذيني، يستدعي مراجعة الطبيب" : "آخر تخطيط قلب غير حاسم", systemImage: "waveform.path.ecg")
                .font(.caption.weight(.semibold))
                .foregroundStyle(verdict == .atrialFibrillation ? JorahColor.alert : JorahColor.warning)
        }
        if let systolic = vitals.systolic, let diastolic = vitals.diastolic {
            FormRow(symbolName: "drop.fill", title: "ضغط الدم") {
                Text("\(Int(systolic))/\(Int(diastolic))")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textPrimary)
            }
        }
    }

    /// توزيع ذكي للتنبيه: الأقرب جغرافياً للمريض يُنبَّه فوراً، والباقون بعد عشر دقائق إن لم تُؤكَّد الجرعة.
    private func notifyNewOverdue(_ status: PatientDailyStatus) {
        guard notificationPrefs.doseLate else { return }
        // الجرعات التي حُلّت قبل انتهاء المهلة تُلغى تنبيهاتها المؤجلة.
        let resolved = notifiedOverdueIDs.filter { id in !status.overdue.contains { $0.id == id } }
        if !resolved.isEmpty {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: resolved.map { "patientOverdue.\($0.uuidString)" })
        }
        for overdue in status.overdue where !notifiedOverdueIDs.contains(overdue.id) {
            notifiedOverdueIDs.insert(overdue.id)
            let isNearest = nearestFollowerUID == nil || nearestFollowerUID == cloudUID
            let content = UNMutableNotificationContent()
            content.title = "\(patient.name) لم يؤكد جرعته"
            content.body = isNearest
                ? "\(overdue.item.title) متأخرة \(overdue.minutesLate) دقيقة عن موعدها. أنت الأقرب إليه، اطمئن عليه."
                : "\(overdue.item.title) لم تُؤكَّد بعد. نُبّه الأقرب إليه أولاً ولم تُحلّ خلال عشر دقائق."
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            content.threadIdentifier = "patientDose"
            content.attachAppLogo()
            let trigger: UNNotificationTrigger? = isNearest ? nil : UNTimeIntervalNotificationTrigger(timeInterval: Double(AgentSupervisor.shared.policy.nearestFirstDelayMinutes) * 60, repeats: false)

            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientOverdue.\(overdue.id.uuidString)", content: content, trigger: trigger))
        }
    }

    /// موعد جديد ظهر في جدول المريض (من رسالة «صحتي» مثلاً): بطاقة «من منكم متفرغ لمرافقته؟» لكل الأبناء.
    private func notifyNewAppointments(_ status: PatientDailyStatus) {
        scheduleDayBeforeCoordination(status)
        let ids = Set(status.upcomingAppointments.map(\.id))
        defer { knownAppointmentIDs = ids }

        guard notificationPrefs.appointments, let known = knownAppointmentIDs else { return }
        for appointment in status.upcomingAppointments where !known.contains(appointment.id) && !claimedAppointmentIDs.contains(appointment.id) {
            let content = UNMutableNotificationContent()
            content.title = "موعد جديد لـ\(patient.name): من يرافقه؟"
            content.body = "\(appointment.title) \(appointment.time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).weekday(.wide).locale(Locale(identifier: "ar")))). افتح جرعة واضغط «سأرافقه» ليعرف الباقون."
            content.sound = .default
            content.threadIdentifier = "patientAppointment"
            content.attachAppLogo()
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientNewAppointment.\(appointment.id.uuidString)", content: content, trigger: nil))
        }
    }


    /// إشعار فور تأكيد المريض تناول جرعته؛ اللقطة الأولى تؤسّس خط الأساس دون تنبيه عن تأكيد قديم.
    private func notifyDoseConfirmation(_ status: PatientDailyStatus) {
        guard let confirmation = status.lastConfirmation else { return }
        defer { notifiedConfirmationAt = confirmation }
        guard notificationPrefs.doseTaken, let last = notifiedConfirmationAt, confirmation > last else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(patient.name) تناول جرعته"
        content.body = "أكّد \(patient.name) تناول جرعته قبل قليل."
        content.sound = .default
        content.threadIdentifier = "patientDose"
        content.attachAppLogo()
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientDoseTaken.\(Int(confirmation.timeIntervalSince1970))", content: content, trigger: nil))
    }

    /// إشعار بموعد طبي مجدول اليوم؛ يُرسل مرة واحدة لكل موعد.
    private func notifyUpcomingAppointmentsToday(_ status: PatientDailyStatus) {
        guard notificationPrefs.appointments else { return }
        let today = status.upcomingAppointments.filter { Calendar.current.isDateInToday($0.time) }
        for appointment in today where !notifiedAppointmentIDs.contains(appointment.id) {
            notifiedAppointmentIDs.insert(appointment.id)
            let content = UNMutableNotificationContent()
            content.title = "موعد \(patient.name) اليوم"
            content.body = "\(appointment.title) الساعة \(appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar"))))."
            content.sound = .default
            content.threadIdentifier = "patientAppointment"
            content.attachAppLogo()
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientAppointment.\(appointment.id.uuidString)", content: content, trigger: nil))
        }
    }

    /// قبل الموعد بيوم: تذكير جماعي للشركاء بتنسيق المرافق إن لم يُعلن أحد مرافقته؛ يُلغى عند الإعلان.
    private func scheduleDayBeforeCoordination(_ status: PatientDailyStatus) {
        guard notificationPrefs.appointments else { return }
        let center = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        for appointment in status.upcomingAppointments {
            let identifier = "patientAppointmentDayBefore.\(appointment.id.uuidString)"
            guard !claimedAppointmentIDs.contains(appointment.id) else {
                center.removePendingNotificationRequests(withIdentifiers: [identifier])
                continue
            }
            // تذكير الانطلاق قبل الموعد بساعتين للمرافق (مع رابط التوجيه داخل التطبيق).
            let departIdentifier = "patientAppointmentDepart.\(appointment.id.uuidString)"
            let departDate = appointment.time.addingTimeInterval(-2 * 3600)
            if departDate > .now, claimedAppointmentIDs.contains(appointment.id) || status.upcomingAppointments.count == 1 {
                let depart = UNMutableNotificationContent()
                depart.title = "انطلاق موعد \(patient.name) بعد ساعتين"
                depart.body = "\(appointment.title)" + (appointment.location.map { " · \($0)" } ?? "") + ". افتح جرعة لبدء التوجيه إلى المستشفى."
                depart.sound = .default
                depart.threadIdentifier = "patientAppointment"
                depart.attachAppLogo()
                let departComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: departDate)
                center.add(UNNotificationRequest(identifier: departIdentifier, content: depart, trigger: UNCalendarNotificationTrigger(dateMatching: departComponents, repeats: false)))
            }
            let fireDate = appointment.time.addingTimeInterval(-24 * 3600)
            guard fireDate > .now else { continue }

            let content = UNMutableNotificationContent()
            content.title = "موعد \(patient.name) غداً: من يرافقه؟"
            content.body = "\(appointment.title) الساعة \(appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar")))). لم يُعلن أحد مرافقته بعد؛ اضغط «سأرافقه» ليعرف الباقون."
            content.sound = .default
            content.threadIdentifier = "patientAppointment"
            content.attachAppLogo()
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))
        }
    }

    /// إشعار بقرب انتهاء دواء محدد المدة أو حاجته لإعادة الصرف؛ مرة واحدة لكل دواء.

    private func notifyEndingCourses(_ status: PatientDailyStatus) {
        guard notificationPrefs.courseEnding else { return }
        for course in status.endingCourses where !notifiedCourseNames.contains(course.name) {
            notifiedCourseNames.insert(course.name)
            let content = UNMutableNotificationContent()
            content.title = course.endDate < .now ? "دواء \(patient.name) يحتاج إعادة صرف" : "دواء \(patient.name) يقترب من نهايته"
            content.body = course.endDate < .now
                ? "انتهت مدة \(course.name)؛ تحقق إن كان ما زال بحاجته."
                : "\(course.name) ينتهي \(course.endDate.formatted(.relative(presentation: .named).locale(arabic)))."
            content.sound = .default
            content.threadIdentifier = "patientCourseEnding"
            content.attachAppLogo()
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "patientCourseEnding.\(course.name)", content: content, trigger: nil))
        }
    }
}

/// صف موعد في بطاقة الشريك: النوع، الطبيب، الوقت، والمكان مع فتحه في الخرائط.
private struct AppointmentRow: View {
    let appointment: ReminderItem
    /// من سيرافق المريض («أنت» أو اسم القريب)، إن أُعلن.
    var claimedBy: String? = nil
    var onClaim: (() -> Void)? = nil
    let onOpenLocation: () -> Void


    private let arabic = Locale(identifier: "ar")

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "stethoscope")
                .foregroundStyle(JorahColor.appointment)
                .frame(width: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(appointment.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                if !appointment.detail.isEmpty {
                    Text(appointment.detail)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Text(appointment.time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).weekday(.wide).locale(arabic)))
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                if let location = appointment.location, !location.isEmpty {
                    Button(action: onOpenLocation) {
                        Label(location, systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(JorahColor.success)
                            .lineLimit(1)
                    }
                    .buttonStyle(.pressable)
                }
                if let claimedBy {
                    Label("يرافقه: \(claimedBy)", systemImage: "figure.2")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.tint)
                        .padding(.top, 2)
                } else if let onClaim {
                    Button(action: onClaim) {
                        Label("سأرافقه في هذا الموعد 🙋", systemImage: "hand.raised.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(JorahColor.tint)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(JorahColor.tint.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }

        .frame(minHeight: JorahMetrics.minTouchTarget)
        .padding(.vertical, 2)
    }
}

private struct StatTile: View {
    let value: String
    let title: LocalizedStringKey
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
