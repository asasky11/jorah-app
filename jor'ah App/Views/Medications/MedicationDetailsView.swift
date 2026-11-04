import SwiftUI

/// شاشة تفاصيل الدواء: الحبة والجرعة، مخزون العلبة مع إعادة التعبئة، التكرار والتعليمات،
/// سجل الالتزام للأيام السابقة، وسجل الجرعات التفاعلي.
struct MedicationDetailsView: View {
    let model: HomeModel
    let medicationName: String
    /// سياق المريض (الروتين والأمراض) للاقتراح الذكي عند تعديل الجدولة.
    var profile: MedicalProfile? = nil
    /// أسماء شركاء الرعاية لاختيار صاحب الصوت في المنبه العاطفي.
    var caregiverNames: [String] = []

    @Environment(\.dismiss) private var dismiss
    @Environment(FamiliarVoiceStore.self) private var familiarVoice: FamiliarVoiceStore?


    @State private var isEditing = false
    @State private var isRefilling = false
    @State private var isRescheduling = false
    @State private var isConfirmingDelete = false
    /// الدواء الحالي عندما ينتظر تأكيد «انتهى العلاج».
    @State private var medicationToFinish: String?
    /// جرعة معلّقة يُغيَّر وقتها وحدها من سجل الجرعات.
    @State private var doseBeingMoved: ReminderItem?

    private var isShowingWindow: Bool { isEditing || isRefilling || isRescheduling || doseBeingMoved != nil }


    var body: some View {
        ZStack {
            AmbientBackground()

            if let info = model.medicationInfo(named: medicationName) {
                let doses = model.doses(of: medicationName)
                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        MedicationHeroCard(info: info, nextDose: doses.first { $0.status == .pending }?.time)

                        StockCard(
                            info: info,
                            onRefill: { isRefilling = true },
                            onFinish: { medicationToFinish = medicationName },
                            onResume: { model.resumeCourse(named: medicationName) }
                        )

                        ScheduleCard(info: info, schedule: model.schedule(of: medicationName), doses: doses) { isRescheduling = true }


                        if let familiarVoice {
                            FamiliarVoiceCard(medicationName: medicationName, caregiverNames: caregiverNames, store: familiarVoice)
                        }

                        ClinicalProfileCard(info: info, otherMedicationNames: model.medications.map(\.name).filter { $0 != info.name })


                        AdherenceHistoryCard(history: model.adherenceHistory(of: medicationName))

                        DoseLogCard(doses: doses, model: model) { doseBeingMoved = $0 }

                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom) {
                    MedicationActionBar(
                        isCourseFinished: info.isCourseFinished,
                        onEdit: { isEditing = true },
                        onRefill: { isRefilling = true },
                        onFinish: { medicationToFinish = medicationName },
                        onResume: { model.resumeCourse(named: medicationName) },
                        onDelete: { isConfirmingDelete = true }
                    )
                }
            } else {
                ContentUnavailableView("تم حذف هذا الدواء", systemImage: "pills")
            }
        }
        .navigationTitle("تفاصيل الدواء")
        .toolbarTitleDisplayMode(.inline)
        .toolbar(isShowingWindow ? .hidden : .visible, for: .navigationBar)
        .centeredModal(isPresented: $isEditing) {
            if let info = model.medicationInfo(named: medicationName) {
                MedicationEditorWindow(info: info, onSave: { updated in
                    model.updateMedication(updated)
                    isEditing = false
                }, onDismiss: { isEditing = false })
            }
        }
        .centeredModal(isPresented: $isRescheduling) {
            if let info = model.medicationInfo(named: medicationName) {
                RescheduleWindow(model: model, info: info, profile: profile, onSave: { schedule in
                    model.reschedule(medicationNamed: medicationName, to: schedule)
                    isRescheduling = false
                }, onDismiss: { isRescheduling = false })
            }
        }
        .centeredModal(item: $doseBeingMoved) { dose in
            MoveDoseWindow(dose: dose, onSave: { newTime in
                model.updateDoseTime(dose.id, to: newTime)
                doseBeingMoved = nil
            }, onDismiss: { doseBeingMoved = nil })
        }
        .centeredModal(isPresented: $isRefilling) {

            if let info = model.medicationInfo(named: medicationName) {
                RefillWindow(info: info, onSave: { updated in
                    model.updateMedication(updated)
                    isRefilling = false
                }, onDismiss: { isRefilling = false })
            }
        }
        .finishCourseConfirmation(for: $medicationToFinish, model: model)
        .alert("حذف الدواء؟", isPresented: $isConfirmingDelete) {
            Button("حذف الدواء", role: .destructive) {
                model.removeMedication(named: medicationName)
                dismiss()
            }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيُحذف الدواء وكل جرعاته المجدولة وسجل التزامه.")
        }
        .tint(JorahColor.tint)
    }
}

// MARK: - البطاقات

/// البطاقة العلوية: الحبة بحجم كبير، الاسم والجرعة، شارة الحرج، والجرعة التالية.
private struct MedicationHeroCard: View {
    let info: MedicationInfo
    let nextDose: Date?

    var body: some View {
        HStack(spacing: 14) {
            PillVisual(shape: info.shape, color: info.color, size: 64)
                .frame(width: 80, height: 80)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Text(info.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)
                if !info.dosage.isEmpty {
                    Text(info.dosage)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                HStack(spacing: 6) {
                    if info.isCritical {
                        Text("دواء حرج")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(JorahColor.alert)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(JorahColor.alert.opacity(0.14), in: Capsule())
                    }
                    if info.isCourseFinished {
                        Label(info.courseEndTitle, systemImage: info.courseEndSymbolName)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(info.isStoppedByDoctor ? JorahColor.alert : JorahColor.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    if let nextDose {
                        Label {
                            Text("التالية \(Text(nextDose, format: .dateTime.hour().minute()))")
                        } icon: {
                            Image(systemName: "clock")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(JorahColor.warning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(JorahColor.warning.opacity(0.14), in: Capsule())
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// مخزون العلبة: العدد المتبقي، شريط النسبة، وخياران: «إعادة الصرف» أو «انتهى العلاج».
/// للدواء المنتهي علاجه تعرض تاريخ الانتهاء وزر الاستئناف بدلاً من ذلك.
private struct StockCard: View {
    let info: MedicationInfo
    let onRefill: () -> Void
    let onFinish: () -> Void
    let onResume: () -> Void

    private static let arabicDate = Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))

    /// وصف نهاية العلاج بحسب سببه: إكمال، إيقاف بأمر الطبيب (مع ملاحظته)، أو نفاد المخزون.
    private func courseEndSummary(endedAt: Date) -> String {
        let date = endedAt.formatted(Self.arabicDate)
        switch info.courseEndReason ?? .finished {
        case .stoppedByDoctor:
            let note = info.courseEndNote.map { " (\($0))" } ?? ""
            return "أُوقف بأمر الطبيب \(date)\(note). لا جرعات قادمة ولا تذكير بإعادة الصرف؛ يبقى الدواء وسجله هنا، ولا تستأنفه إلا بتوجيه الطبيب."
        case .outOfStock:
            return "توقف بسبب نفاد المخزون \(date). أعد الصرف ليعود إلى الجدول."
        case .finished:
            return "انتهى العلاج \(date). لا جرعات قادمة ولا تذكير بإعادة الصرف؛ يبقى الدواء وسجله هنا."
        }
    }

    var body: some View {
        FormCard(title: "مخزون العلبة", symbolName: "shippingbox.fill", tint: info.isCourseFinished ? JorahColor.textSecondary : (info.isLowStock ? JorahColor.alert : JorahColor.success)) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(info.remainingCount)")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(info.isLowStock ? JorahColor.alert : JorahColor.textPrimary)
                Text("\(info.dosageForm.packageUnit) متبقية من \(info.packageSize)")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer()
            }
            StockBar(info: info)
                .padding(.top, 6)
            if let endedAt = info.courseEndedAt {
                Label(courseEndSummary(endedAt: endedAt), systemImage: info.courseEndSymbolName)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            } else {
                Text(info.dosageForm.tracksQuantity
                     ? (info.isLowStock ? "اقترب نفاد العلبة. أعد الصرف الآن فتُجدول الجرعات التالية تلقائياً، أو اختر «انتهى العلاج» إن انتهت فترة الاستخدام المخططة." : "العبوة تغطي \(Int((Double(info.remainingCount) / max(0.25, info.doseAmount)).rounded(.down))) جرعة قادمة. يُخصم \(info.dosageForm.doseText(amount: info.doseAmount)) مع كل جرعة، وسنذكّرك بإعادة الصرف قبل النفاد بيومين.")
                     : "المرهم يُتابَع بعدد أيام الاستخدام التي حددها الطبيب لا بالكمية.")

                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 8)
            }
            if let discard = info.discardDate {
                Label(discard > .now
                      ? "تُتلف العبوة \(discard.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar")))) (٢٨ يوماً من الفتح)."
                      : "انتهت صلاحية العبوة بعد الفتح؛ أتلفها واستخدم عبوة جديدة.",
                      systemImage: "calendar.badge.exclamationmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(discard > .now ? JorahColor.warning : JorahColor.alert)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            Label(info.dosageForm.usageGuidance, systemImage: "lightbulb.fill")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            if info.isCourseFinished {
                PrimaryButton(title: "استئناف العلاج", symbolName: "play.fill", tint: JorahColor.success, height: 48) {
                    onResume()
                }
                .padding(.top, 12)
            } else {
                PrimaryButton(title: "إعادة الصرف", symbolName: "arrow.clockwise", tint: JorahColor.success, height: 48) {
                    onRefill()
                }
                .padding(.top, 12)
                Button {
                    onFinish()
                } label: {
                    Label("انتهى العلاج، لا حاجة لجرعات أخرى", systemImage: "checkmark.seal")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .padding(.top, 4)
            }
        }
    }
}

/// التكرار والأوقات وتعليمات التناول، مع زر تعديل الجدولة.
private struct ScheduleCard: View {
    let info: MedicationInfo
    let schedule: MedicationSchedule?
    let doses: [ReminderItem]
    let onReschedule: () -> Void

    private var displayTimes: [Date] {
        if let schedule { return schedule.displayTimes() }
        var seen: Set<String> = []
        return doses.filter { dose in
            let components = Calendar.current.dateComponents([.hour, .minute], from: dose.time)
            return seen.insert("\(components.hour ?? 0):\(components.minute ?? 0)").inserted
        }.map(\.time)
    }

    private var upcomingCount: Int { doses.filter { $0.status == .pending && $0.time > .now }.count }

    var body: some View {
        FormCard(title: "الجدول والتعليمات", symbolName: "repeat", tint: JorahColor.warning) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "clock")
                        .font(.body)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: 24)
                    Text("أوقات الجرعات")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                    Text(schedule?.summary ?? "—")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.warning)
                }
                // كل وقت مع أيقونة فترته (صباح، ظهر، مساء، ليل) ليُقرأ الجدول بلمحة.
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(displayTimes.enumerated()), id: \.offset) { _, time in
                            HStack(spacing: 4) {
                                Image(systemName: DayPeriod(date: time).symbolName)
                                    .font(.caption2)
                                    .foregroundStyle(JorahColor.warning)
                                Text(time, format: .dateTime.hour().minute())
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(JorahColor.textPrimary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                            .accessibilityLabel("\(DayPeriod(date: time).title) \(time.formatted(date: .omitted, time: .shortened))")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            FormDivider()
            FormRow(symbolName: "calendar", title: "الجرعات القادمة") {
                Text("\(upcomingCount) جرعة")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textSecondary)
            }
            FormDivider()
            FormRow(symbolName: info.instruction.symbolName, title: "طريقة التناول") {
                Text(info.instruction.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
            }
            if let endDate = info.courseEndDate {
                FormDivider()
                FormRow(symbolName: "calendar.badge.clock", title: "نهاية الكورس") {
                    Text(endDate, format: .dateTime.day().month())
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
            Button(action: onReschedule) {
                Label("تعديل الأوقات والتكرار", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(JorahColor.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)
            .padding(.top, 10)
        }
    }
}


/// سجل الالتزام لآخر سبعة أيام: مربع لكل يوم بلون حالته.
private struct AdherenceHistoryCard: View {
    let history: [DayAdherence]

    private var totals: (taken: Int, total: Int) {
        (history.reduce(0) { $0 + $1.taken }, history.reduce(0) { $0 + $1.total })
    }

    var body: some View {
        FormCard(title: "الالتزام في آخر ٧ أيام", symbolName: "chart.bar.fill", tint: JorahColor.appointment) {
            HStack(spacing: 8) {
                ForEach(history) { day in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(color(for: day))
                            .frame(height: 34)
                            .overlay(
                                Group {
                                    if day.total > 0 {
                                        Text("\(day.taken)/\(day.total)")
                                            .font(.caption2.weight(.bold))
                                            .monospacedDigit()
                                            .foregroundStyle(.white)
                                    }
                                }
                            )
                        Text(day.day, format: .dateTime.weekday(.narrow))
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 4)

            HStack(spacing: 12) {
                LegendDot(color: JorahColor.success, title: "تم")
                LegendDot(color: JorahColor.warning, title: "جزئي")
                LegendDot(color: JorahColor.alert, title: "فائت")
                Spacer()
                if totals.total > 0 {
                    Text("\(totals.taken) من \(totals.total)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textPrimary)
                }
            }
            .padding(.top, 10)
        }
    }

    private func color(for day: DayAdherence) -> Color {
        guard day.total > 0 else { return Color.primary.opacity(0.06) }
        if day.taken == day.total { return JorahColor.success }
        if day.taken == 0 { return JorahColor.alert }
        return JorahColor.warning
    }
}

private struct LegendDot: View {
    let color: Color
    let title: LocalizedStringKey

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
    }
}

/// سجل الجرعات: الأحدث أولاً، مع إجراءات سريعة للجرعات المعلّقة التي حان وقتها أو فاتت،
/// أما القادمة فللعلم فقط، ولا يُتاح فيها إلا تغيير وقتها وحدها من قائمتها.
private struct DoseLogCard: View {
    let doses: [ReminderItem]
    let model: HomeModel
    let onMove: (ReminderItem) -> Void


    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).weekday(.abbreviated).day().month(.abbreviated)

    var body: some View {
        FormCard(title: "سجل الجرعات", symbolName: "list.clipboard.fill", tint: JorahColor.tint) {
            let recent = Array(doses.sorted { $0.time > $1.time }.prefix(14))
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, dose in
                HStack(spacing: 12) {
                    StatusBadge(status: dose.status, isCritical: dose.isCritical, skipReason: dose.skipReason)
                        .scaleEffect(0.8)
                        .frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dose.time, format: Self.dayStyle)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(dose.time, format: .dateTime.hour().minute())
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                    if dose.isActionable(at: .now) {
                        IconButton(symbolName: "checkmark.circle.fill", label: "تم التناول", tint: JorahColor.success) {
                            model.markTaken(dose.id)
                        }
                        Menu {
                            ForEach(SnoozeOption.allCases) { option in
                                Button("تأجيل \(option.title)", systemImage: "clock.arrow.circlepath") {
                                    model.snooze(dose.id, minutes: option.minutes)
                                }
                            }
                            Divider()
                            Button("تخطي", systemImage: "xmark.circle", role: .destructive) {
                                model.skip(dose.id)
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(JorahColor.textSecondary)
                                .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("خيارات الجرعة")
                    } else if dose.status == .pending {
                        Menu {
                            Button("تغيير وقت هذه الجرعة", systemImage: "clock.badge") { onMove(dose) }
                        } label: {
                            DoseStatusText(status: dose.status, isUpcoming: true)
                        }
                        .accessibilityHint("يعرض خيارات الجرعة القادمة")
                    } else {
                        DoseStatusText(status: dose.status, isUpcoming: dose.time > .now, skipReason: dose.skipReason)
                            .contextMenu {
                                Button("إعادة إلى الانتظار", systemImage: "arrow.uturn.backward") { model.markPending(dose.id) }
                            }
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)

                if index < recent.count - 1 { FormDivider() }
            }
        }
    }
}

private struct DoseStatusText: View {
    let status: DoseStatus
    let isUpcoming: Bool
    var skipReason: SkipReason? = nil

    var body: some View {
        let (title, tint): (LocalizedStringKey, Color) = switch status {
        case .taken: ("تم التناول", JorahColor.success)
        case .skipped:
            skipReason?.replacesStatusTitle == true
                ? (LocalizedStringKey(skipReason?.title ?? "تم التخطي"), skipReason == .stoppedByDoctor ? JorahColor.alert : JorahColor.textSecondary)
                : ("تم التخطي", JorahColor.textSecondary)
        case .pending: (isUpcoming ? "قادمة" : "فائتة", isUpcoming ? JorahColor.warning : JorahColor.alert)
        }
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

/// شريط الإجراءات السفلي: تعديل، إعادة الصرف، انتهى العلاج (أو استئناف)، حذف.
private struct MedicationActionBar: View {
    var isCourseFinished = false
    let onEdit: () -> Void
    let onRefill: () -> Void
    let onFinish: () -> Void
    let onResume: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            BarButton(symbolName: "pencil", title: "تعديل", tint: JorahColor.tint, action: onEdit)
            BarButton(symbolName: "arrow.clockwise", title: "إعادة الصرف", tint: JorahColor.success, action: onRefill)
            if isCourseFinished {
                BarButton(symbolName: "play.fill", title: "استئناف", tint: JorahColor.warning, action: onResume)
            } else {
                BarButton(symbolName: "checkmark.seal", title: "انتهى العلاج", tint: JorahColor.textSecondary, action: onFinish)
            }
            BarButton(symbolName: "trash", title: "حذف", tint: JorahColor.alert, action: onDelete)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .glassCard(cornerRadius: 24)
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.bottom, 8)
    }
}

private struct BarButton: View {
    let symbolName: String
    let title: LocalizedStringKey
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbolName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(JorahColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - النوافذ

/// نافذة تعديل بيانات الدواء: الجرعة، التعليمات، الأهمية، وشكل الحبة ولونها.
private struct MedicationEditorWindow: View {
    let info: MedicationInfo
    let onSave: (MedicationInfo) -> Void
    let onDismiss: () -> Void

    @State private var dosage: String
    @State private var instruction: IntakeInstruction
    @State private var isCritical: Bool
    @State private var shape: PillShape
    @State private var color: PillColor
    @State private var doseAmount: Double
    @State private var remaining: Int

    init(info: MedicationInfo, onSave: @escaping (MedicationInfo) -> Void, onDismiss: @escaping () -> Void) {
        self.info = info
        self.onSave = onSave
        self.onDismiss = onDismiss
        _dosage = State(initialValue: info.dosage)
        _instruction = State(initialValue: info.instruction)
        _isCritical = State(initialValue: info.isCritical)
        _shape = State(initialValue: info.shape)
        _color = State(initialValue: info.color)
        _doseAmount = State(initialValue: info.doseAmount)
        _remaining = State(initialValue: info.remainingCount)
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تعديل الدواء", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: LocalizedStringKey(info.name), symbolName: "pills.fill", tint: JorahColor.success) {
                        IconTextField(symbolName: "scalemass", placeholder: "الجرعة (مثال: قرص واحد بعد الأكل)", text: $dosage)
                            .adaptiveTextDirection(for: dosage)
                        FormDivider()
                        FormRow(symbolName: "fork.knife", title: "طريقة التناول") {
                            Picker("طريقة التناول", selection: $instruction) {
                                ForEach(IntakeInstruction.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .labelsHidden()
                        }
                        FormDivider()
                        Toggle(isOn: $isCritical) {
                            Label("دواء حرج", systemImage: "exclamationmark.circle")
                                .foregroundStyle(JorahColor.textPrimary)
                        }
                        .tint(JorahColor.alert)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                    }

                    FormCard(title: "شكل الحبة ولونها", symbolName: "circle.hexagongrid.circle", tint: JorahColor.warning) {
                        PillPicker(shape: $shape, color: $color)
                    }

                    if info.dosageForm.tracksQuantity {
                        FormCard(title: "الكمية المتبقية", symbolName: "shippingbox.fill", tint: JorahColor.success) {
                            Stepper(value: $remaining, in: 0...info.packageSize) {
                                FormLabel(symbolName: "number", title: "المتبقي الآن من \(info.packageSize)", value: remaining)
                            }
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            Text("صحّح العدد المتبقي إن لم يطابق ما في العلبة فعلياً، دون الحاجة لإعادة التعبئة.")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .padding(.top, 6)
                        }

                        FormCard(title: "مقدار الجرعة الواحدة", symbolName: "number.circle", tint: JorahColor.warning) {
                            HStack(spacing: 8) {
                                ForEach(info.dosageForm.doseAmountOptions, id: \.self) { option in
                                    let isSelected = option == doseAmount
                                    Button {
                                        doseAmount = option
                                    } label: {
                                        Text(info.dosageForm.doseText(amount: option))
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.7)
                                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 40)
                                            .background(isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                                    }
                                    .buttonStyle(.pressable)
                                }
                            }
                            Text("يُخصم هذا المقدار من مخزون العلبة مع كل جرعة.")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .padding(.top, 8)
                        }
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: "حفظ التعديلات", symbolName: "checkmark") {
                var updated = info
                updated.dosage = dosage.trimmingCharacters(in: .whitespaces)
                updated.instruction = instruction
                updated.isCritical = isCritical
                updated.shape = shape
                updated.color = color
                if doseAmount != info.doseAmount {
                    updated.doseAmount = doseAmount
                    updated.consumedHalves = 0
                }
                updated.remainingCount = min(remaining, updated.packageSize)
                onSave(updated)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
    }
}

/// نافذة إعادة التعبئة: حجم العلبة والمتبقي بعدّادات، أو تعبئة كاملة بضغطة.
private struct RefillWindow: View {
    let info: MedicationInfo
    let onSave: (MedicationInfo) -> Void
    let onDismiss: () -> Void

    @State private var packageSize: Int
    @State private var remaining: Int

    init(info: MedicationInfo, onSave: @escaping (MedicationInfo) -> Void, onDismiss: @escaping () -> Void) {
        self.info = info
        self.onSave = onSave
        self.onDismiss = onDismiss
        _packageSize = State(initialValue: info.packageSize)
        _remaining = State(initialValue: info.remainingCount)
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إعادة التعبئة", onCancel: onDismiss)

            VStack(spacing: JorahMetrics.cardSpacing) {
                FormCard(title: LocalizedStringKey(info.name), symbolName: "shippingbox.fill", tint: JorahColor.success) {
                    Stepper(value: $packageSize, in: 1...365) {
                        FormLabel(symbolName: "cube.box", title: "سعة العبوة الكاملة (\(info.dosageForm.packageUnit))", value: packageSize)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    FormDivider()
                    Stepper(value: $remaining, in: 0...packageSize) {
                        FormLabel(symbolName: "number", title: "المتبقي الآن", value: remaining)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .onChange(of: packageSize) { remaining = min(remaining, packageSize) }

                PrimaryButton(title: "تعبئة كاملة (\(packageSize))", symbolName: "arrow.clockwise", tint: JorahColor.success, height: 48) {
                    remaining = packageSize
                    save()
                }

                Button {
                    save()
                } label: {
                    Text("حفظ الكمية المدخلة")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
            .padding(JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func save() {
        var updated = info
        updated.packageSize = packageSize
        updated.remainingCount = min(remaining, packageSize)
        // إعادة الصرف تستأنف علاجاً كان المستخدم قد أعلن انتهاءه.
        updated.resumeCourse()
        // عبوة جديدة ممتلئة تعني فتحاً جديداً للقطرة؛ يبدأ عدّاد الـ٢٨ يوماً من جديد.
        if updated.dosageForm.expiryAfterOpeningDays != nil, remaining >= packageSize { updated.openedAt = .now }
        onSave(updated)
    }

}

private struct FormLabel: View {
    let symbolName: String
    let title: LocalizedStringKey
    let value: Int

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Text("\(value)")
                .font(.body.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.success)
        }
    }
}

#Preview {
    let model = HomeModel(items: ReminderItem.sampleItems())
    NavigationStack {
        MedicationDetailsView(model: model, medicationName: "كونكور ٥ ملغ")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}

/// نافذة تغيير وقت جرعة قادمة واحدة (لا تمسّ بقية الجدول).
private struct MoveDoseWindow: View {
    let dose: ReminderItem
    let onSave: (Date) -> Void
    let onDismiss: () -> Void

    @State private var time: Date

    init(dose: ReminderItem, onSave: @escaping (Date) -> Void, onDismiss: @escaping () -> Void) {
        self.dose = dose
        self.onSave = onSave
        self.onDismiss = onDismiss
        _time = State(initialValue: dose.time)
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تغيير وقت الجرعة", onCancel: onDismiss)

            VStack(spacing: JorahMetrics.cardSpacing) {
                FormCard(title: LocalizedStringKey(dose.title), symbolName: "clock.badge", tint: JorahColor.warning) {
                    DatePicker("الوقت الجديد", selection: $time, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                    Text("يغيّر هذه الجرعة فقط. لتعديل كل الأوقات استخدم «تعديل الأوقات والتكرار».")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }

                PrimaryButton(title: "حفظ الوقت", symbolName: "checkmark", tint: JorahColor.success, height: 48) {
                    onSave(time)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }
}
