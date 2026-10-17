import SwiftUI

/// نافذة إضافة دواء (تظهر في وسط الشاشة): الاسم والجرعة، ثم الوقت والتكرار، ثم الأهمية.
struct AddMedicationView: View {
    let model: HomeModel
    /// سياق المريض (الروتين، الأمراض، وضع الزهايمر) لمحرك الجدولة الذكية.
    var profile: MedicalProfile? = nil
    var caregiverName: String = "شريك الرعاية"
    var caregiverPhone: String = ""
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    @State private var name = ""
    /// نافذة تجميد الجدولة عند تعارض حرج.
    @State private var isShowingFreeze = false
    @State private var freezeMessage: String?
    @State private var dosage = ""
    /// أوقات الجرعات في اليوم؛ عددها هو عدد مرات الاستخدام.
    @State private var doseTimes: [Date] = ReminderItem.defaultDoseTimes(count: 1)
    @State private var repeatOption: RepeatOption = .daily
    @State private var selectedWeekdays: Set<Int> = []
    @State private var isCritical = false
    @State private var instruction: IntakeInstruction = .none
    @State private var pillShape: PillShape = .round
    @State private var pillColor: PillColor = .white
    @State private var isShowingHelp = false
    /// يرتفع بعد اعتماد تعريف ذكي جديد ليُعاد حساب المطابقة والتحليل من الكتالوج المتعلَّم.
    @State private var catalogVersion = 0
    /// دواء لفترة محددة (كورس قصير) بدل الاستخدام الدائم/المزمن.
    @State private var hasCourseEndDate = false
    @State private var courseEndDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
    /// عدّل المستخدم الأوقات بيده؛ عندها لا تُستبدل تلقائياً بالاقتراح الذكي عند تغيّر الاسم أو طريقة التناول.
    @State private var hasManualTimes = false


    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    /// هل تعرّف الكتالوج (المدمج أو المتعلَّم) على الاسم بثقة؟
    private var isRecognized: Bool { nameMatches.contains { $0.isConfident } }

    private var canSave: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty
        let hasDays = repeatOption != .weekdays || !selectedWeekdays.isEmpty
        // تطابق دوائي غير محسوم يمنع الحفظ المباشر؛ على المستخدم اختيار الاستبدال أو الإبقاء من بطاقته أولاً.
        return hasName && hasDays && !doseTimes.isEmpty && analysis?.duplicate == nil
    }

    /// تحليل الجدولة الذكية للاسم المكتوب: المادة الفعالة، الأوقات المقترحة، والتعارضات مع الأدوية الحالية.
    private var analysis: ScheduleAnalysis? {
        _ = catalogVersion
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else { return nil }
        let existing = model.medicationOverviews().map {
            ScheduleAdvisor.ExistingMedication(name: $0.info.name, dailyMinutes: $0.dailyTimes.map { DailyRoutine.minutes(of: $0) })
        }
        return ScheduleAdvisor.analyze(name: trimmed, instruction: instruction, dosesPerDay: doseTimes.count, profile: profile, existing: existing)
    }

    /// مرشّحو الكتالوج الأقرب للاسم المكتوب، للتعرف التلقائي وللاقتراحات.
    private var nameMatches: [DrugMatch] {
        _ = catalogVersion
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else { return [] }
        return DrugCatalog.matches(for: trimmed, limit: 4)
    }

    /// مفتاح يتغيّر كلما تغيّر ما يبنى عليه الاقتراح الذكي (المادة الفعالة، طريقة التناول، عدد المرات)،
    /// فتُطبَّق الأوقات المقترحة تلقائياً ما لم يكن المستخدم قد عدّلها بيده.
    private var suggestionKey: String {
        "\(analysis?.drug.entry?.latinIngredient ?? "-")|\(instruction.rawValue)|\(doseTimes.count)|\(analysis?.suggestedTimes.map(\.minutes) ?? [])"
    }

    /// هل الأوقات الحالية هي الأوقات المقترحة نفسها؟
    private var isUsingSuggestedTimes: Bool {
        guard let analysis else { return false }
        return Set(doseTimes.map { DailyRoutine.minutes(of: $0) }) == Set(analysis.suggestedTimes.map(\.minutes))
    }

    /// عدد الجرعات التي ستُجدول فعلياً بالإعدادات الحالية.

    private var scheduledCount: Int {
        ReminderItem.medicationOccurrences(
            title: "", detail: "", times: doseTimes,
            rule: repeatOption.rule(weekdays: selectedWeekdays), isCritical: false
        ).count
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إضافة دواء", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "معلومات الدواء", symbolName: "pills.fill", tint: JorahColor.success) {
                        IconTextField(symbolName: "textformat", placeholder: "الاسم التجاري كما على العبوة (مثال: بنادول ٥٠٠)", text: $name)
                            .adaptiveTextDirection(for: name)
                        // التعرف التلقائي أثناء الكتابة: المطابقة المؤكدة تُعرض مباشرة، والمرشّحون الأضعف كاقتراحات تُختار بلمسة.
                        DrugRecognitionRow(name: name, matches: nameMatches) { match in
                            withAnimation(.spring(duration: 0.3)) {
                                name = [match.matchedBrand, DrugCatalog.normalize(name).strength].compactMap { $0 }.joined(separator: " ")
                            }
                        }
                        // اسم خارج الكتالوج: يتعرف عليه التطبيق بنفسه (ذكاء الجهاز أو RxNorm) فلا يُطلب الاسم العلمي من المستخدم.
                        if !isRecognized, trimmedName.count >= 3 {
                            DrugLookupRow(name: trimmedName) {
                                withAnimation(.spring(duration: 0.3)) { catalogVersion += 1 }
                            }
                        }
                        FormDivider()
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
                    }

                    FormCard(title: "شكل الحبة ولونها", symbolName: "circle.hexagongrid.circle", tint: JorahColor.appointment) {
                        PillPicker(shape: $pillShape, color: $pillColor)
                    }

                    FormCard(title: "الوقت والتكرار", symbolName: "clock.fill", tint: JorahColor.warning) {
                        // اختيار عدد المرات يولّد العدد نفسه من أوقات الجرعات (ثم يستبدلها الاقتراح الذكي إن وُجد).
                        TimesPerDayPicker(count: doseTimes.count) { count in
                            withAnimation(.spring(duration: 0.3)) {
                                hasManualTimes = false
                                doseTimes = ReminderItem.defaultDoseTimes(count: count)
                            }
                        }

                        FormDivider()

                        DoseTimesList(times: $doseTimes, drugName: trimmedName, routine: profile?.routine ?? .standard) {
                            hasManualTimes = true
                        }

                        if analysis != nil {
                            SuggestionStatusRow(isUsingSuggested: isUsingSuggestedTimes, hasManualTimes: hasManualTimes) {
                                applySuggestedTimes()
                            }
                        }


                        FormDivider()

                        Picker("التكرار", selection: $repeatOption) {
                            ForEach(RepeatOption.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.vertical, 6)

                        if repeatOption == .weekdays {
                            WeekdayChips(selection: $selectedWeekdays)
                                .padding(.top, 8)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        Text("سيُجدول \(scheduledCount) جرعة خلال الأسبوعين القادمين.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .padding(.top, 10)
                            .contentTransition(.numericText())

                        FormDivider()

                        Toggle(isOn: $hasCourseEndDate) {
                            Label("دواء لفترة محددة (كورس قصير)", systemImage: "calendar.badge.clock")
                                .foregroundStyle(JorahColor.textPrimary)
                        }
                        .tint(JorahColor.warning)
                        .frame(minHeight: JorahMetrics.minTouchTarget)

                        if hasCourseEndDate {
                            DatePicker("تاريخ انتهاء الاستخدام", selection: $courseEndDate, in: Date.now..., displayedComponents: .date)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                            Text("سيصلك تذكير قبل الانتهاء بثلاثة أيام وفي يوم الانتهاء، لمراجعة الطبيب أو إعادة الصرف إن احتجت الاستمرار.")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .animation(.spring(duration: 0.3), value: repeatOption)
                    .animation(.spring(duration: 0.3), value: doseTimes.count)
                    .animation(.spring(duration: 0.3), value: hasCourseEndDate)

                    // تنبيه الازدواجية الدوائية: مستقل عن الجدولة الذكية وله قرار حاسم قبل أي حفظ.
                    if let duplicate = analysis?.duplicate {
                        DuplicateAlertCard(
                            duplicate: duplicate,
                            newDrugName: trimmedName,
                            caregiverName: caregiverPhone.isEmpty ? nil : caregiverName,
                            onReplace: { replaceDuplicateAndSave(duplicate) },
                            onKeepExisting: onDismiss,
                            onKeepBoth: { keepBothAfterConsultation(duplicate) },
                            onAskCaregiver: { notifyCaregiverAboutDuplicate(duplicate) }
                        )

                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    // الجدولة الذكية: تطبيع الاسم، الأوقات المقترحة حسب روتين المريض، وفحص التعارضات.
                    if let analysis {
                        SmartScheduleCard(analysis: analysis, isApplied: isUsingSuggestedTimes) {
                            applySuggestedTimes()
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }


                    FormCard(title: "الأهمية", symbolName: "exclamationmark.circle.fill", tint: JorahColor.alert) {
                        Toggle(isOn: $isCritical) {
                            Label("دواء حرج (قلب، أنسولين…)", systemImage: "heart.text.square")
                                .foregroundStyle(JorahColor.textPrimary)
                        }
                        .tint(JorahColor.alert)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        Text("تظهر الأدوية الحرجة بلون التنبيه وتُرسل تنبيهاتها بأعلى أولوية.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            // زر الحفظ بالأخضر المريمي كما في مواصفات شاشة إضافة الدواء.
            PrimaryButton(title: "حفظ الدواء", symbolName: "checkmark", tint: JorahColor.success) { save() }
                .disabled(!canSave)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("اكتب الاسم التجاري كما يظهر على العبوة بالعربية أو الإنجليزية؛ لا تحتاج معرفة الاسم العلمي، فالتطبيق يتعرف على المادة الفعالة وفئتها بنفسه. ثم اختر عدد المرات في اليوم فتُحدَّد أوقات الجرعات تلقائياً ويمكنك تعديلها.")
        }
        // تعارض حرج: تُجمَّد الجدولة ويُبلَّغ شريك الرعاية؛ الحفظ ممكن فقط بموافقة الطبيب.
        .alert("تجميد الجدولة: تعارض حرج", isPresented: $isShowingFreeze) {
            if !caregiverPhone.isEmpty {
                Button("إبلاغ \(caregiverName) الآن") { notifyCaregiverAboutConflict() }
            }
            Button("حفظ بموافقة الطبيب", role: .destructive) { performSave() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text(freezeMessage ?? "")
        }
        .animation(.spring(duration: 0.3), value: analysis?.verdict)
        .animation(.spring(duration: 0.3), value: analysis?.duplicate)
        // الجدولة الذكية تُطبَّق تلقائياً: ما إن يُتعرف على الدواء أو تتغير طريقة التناول أو عدد المرات
        // تُضبط الأوقات على الاقتراح، إلا إن عدّلها المستخدم بيده.
        .onChange(of: suggestionKey) {
            guard AgentSupervisor.shared.policy.autoApplySuggestedTimes, !hasManualTimes, let analysis, analysis.verdict != .frozen, !isUsingSuggestedTimes else { return }

            withAnimation(.spring(duration: 0.3)) {
                doseTimes = analysis.suggestedTimes.map { $0.date() }
            }
        }
        .tint(JorahColor.tint)
    }

    /// يطبّق الأوقات المقترحة ويعيد الاعتبار للاقتراح التلقائي بعد تعديل يدوي.
    private func applySuggestedTimes() {
        guard let analysis else { return }
        withAnimation(.spring(duration: 0.3)) {
            hasManualTimes = false
            doseTimes = analysis.suggestedTimes.map { $0.date() }
        }
    }


    /// يحذف الدواء القديم المتطابق وكل جرعاته، ثم يتابع الحفظ العادي للدواء الجديد.
    private func replaceDuplicateAndSave(_ duplicate: DuplicateMatch) {
        model.removeMedication(named: duplicate.existingName)
        save()
    }

    /// يُبقي الدواءين معاً بعد تأكيد المستخدم أنه راجع الطبيب، مع تنبيه سلامة يبقى في مركز الإشعارات.
    private func keepBothAfterConsultation(_ duplicate: DuplicateMatch) {
        NotificationService.shared.post(
            id: "duplicate.\(DrugCatalog.normalizedKey(trimmedName))",
            title: "دواءان متشابهان في جدولك",
            body: "\(trimmedName) و\(duplicate.existingName): \(duplicate.shortTitle). أُضيفا معاً بناءً على مراجعة الطبيب؛ راجعه مجدداً إن ظهرت أعراض.",
            thread: "safety"
        )
        save()
    }

    /// يفتح الرسائل برسالة جاهزة لشريك الرعاية تسأله مراجعة الطبيب بشأن التشابه الدوائي.
    private func notifyCaregiverAboutDuplicate(_ duplicate: DuplicateMatch) {
        let digits = PhoneDialer.normalizedDigits(caregiverPhone)
        let message = "تنبيه من تطبيق جرعة: عند إضافة \(trimmedName) تبيّن أنه \(duplicate.shortTitle) مع \(duplicate.existingName) الموجود في الجدول. أرجو مراجعة الطبيب أو الصيدلي للتأكد قبل الاستمرار على الاثنين."
        guard !digits.isEmpty,
              let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "sms:\(digits)&body=\(body)") else { return }
        openURL(url)
    }


    /// الحفظ يمر أولاً على فحص السلامة: التعارض الحرج يوقفه ويعرض نافذة التجميد.
    private func save() {
        if let analysis, analysis.verdict == .frozen {
            let issues = analysis.criticalIssues.map { "• مع \($0.otherName): \($0.note)" }.joined(separator: "\n")
            freezeMessage = "لا يمكن جدولة \(name.trimmingCharacters(in: .whitespaces)) تلقائياً:\n\(issues)\n\nراجع الطبيب أو الصيدلي قبل البدء."
            isShowingFreeze = true
            NotificationService.shared.post(
                id: "conflict.\(DrugCatalog.normalizedKey(name))",
                title: "تعارض دوائي حرج",
                body: "جُمّدت جدولة \(name.trimmingCharacters(in: .whitespaces)) بسبب تعارض مع الأدوية الحالية. راجع الطبيب.",
                level: .timeSensitive,
                thread: "safety"
            )
            return
        }
        performSave()
    }

    /// يفتح الرسائل برسالة جاهزة لشريك الرعاية تشرح التعارض الحرج.
    private func notifyCaregiverAboutConflict() {
        let digits = PhoneDialer.normalizedDigits(caregiverPhone)
        let issues = (analysis?.criticalIssues ?? []).map { "\($0.otherName): \($0.note)" }.joined(separator: " | ")
        let message = "تنبيه من تطبيق جرعة: تعارض دوائي حرج عند إضافة \(name.trimmingCharacters(in: .whitespaces)). \(issues). لم تُجدول حتى مراجعة الطبيب."
        guard !digits.isEmpty,
              let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "sms:\(digits)&body=\(body)") else { return }
        openURL(url)
    }

    private func performSave() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        // المشرف يقيس جودة محرك الجدولة: هل اعتُمدت الأوقات المقترحة كما هي أم عدّلها المستخدم؟
        if let analysis {
            AgentSupervisor.shared.log(.scheduleAdvisor, "اقتراح أوقات لـ\(trimmedName)", outcome: isUsingSuggestedTimes ? .accepted : .overridden,
                                       detail: analysis.suggestedTimes.map(\.reason).joined(separator: " / "), value: Double(analysis.suggestedTimes.count))
            if analysis.duplicate != nil { AgentSupervisor.shared.log(.scheduleAdvisor, "كشف ازدواجية: \(trimmedName)", outcome: .info) }
            if analysis.verdict == .frozen { AgentSupervisor.shared.log(.scheduleAdvisor, "تعارض حرج: \(trimmedName)", outcome: .info) }
        }

        let trimmedDosage = dosage.trimmingCharacters(in: .whitespaces)
        let rule = repeatOption.rule(weekdays: selectedWeekdays)
        let occurrences = ReminderItem.medicationOccurrences(
            title: trimmedName,
            detail: trimmedDosage,
            times: doseTimes,
            rule: rule,
            isCritical: isCritical
        )
        // الجدول يُحفظ مع البطاقة ليُمدَّد تلقائياً ويُعدَّل لاحقاً من تفاصيل الدواء.
        var schedule = MedicationSchedule(times: doseTimes, repeatRule: rule.scheduleRepeat())
        if case .once = rule, let firstDay = occurrences.first?.time {
            schedule.repeatRule = .once(Calendar.current.startOfDay(for: firstDay))
        }
        // البطاقة التعريفية تُحفظ مع الجرعات لتظهر في تبويب الأدوية بمخزونها وشكلها.
        model.registerMedication(MedicationInfo(
            name: trimmedName,
            dosage: trimmedDosage,
            shape: pillShape,
            color: pillColor,
            instruction: instruction,
            isCritical: isCritical,
            courseEndDate: hasCourseEndDate ? courseEndDate : nil,
            schedule: schedule
        ))

        model.add(occurrences)
        onDismiss()
    }
}

/// بطاقة الجدولة الذكية: قرار الخوارزمية (آمن، تعديل آلي، تجميد)، المادة الفعالة،
/// الأوقات المقترحة بأسبابها مع زر تطبيقها، التعارضات، وما سيراه المريض من نصيحة مبسطة.
private struct SmartScheduleCard: View {
    let analysis: ScheduleAnalysis
    /// الأوقات الحالية مطابقة للاقتراح (فيُعرض الزر كحالة لا كإجراء).
    var isApplied = false
    let onApplyTimes: () -> Void


    private var verdict: (title: String, symbolName: String, tint: Color) {
        switch analysis.verdict {
        case .safe: ("متابعة آمنة: لا تعارضات معروفة", "checkmark.shield.fill", JorahColor.success)
        case .adjusted: ("تعارض خفيف أو متوسط: عُدّلت الأوقات المقترحة آلياً", "arrow.triangle.2.circlepath", JorahColor.warning)
        case .frozen: ("تعارض حرج: ستُجمَّد الجدولة حتى مراجعة الطبيب", "hand.raised.fill", JorahColor.alert)
        }
    }

    var body: some View {
        FormCard(title: "الجدولة الذكية", symbolName: "brain.head.profile", tint: verdict.tint) {
            Label(verdict.title, systemImage: verdict.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(verdict.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(verdict.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            FormDivider()

            if let entry = analysis.drug.entry {
                FormRow(symbolName: "atom", title: "المادة الفعالة") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(analysis.drug.displayIngredient ?? entry.ingredient)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(entry.drugClass.title)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            } else {
                Label("لم يُتعرف على الدواء بعد؛ يحاول التطبيق التعرف عليه تلقائياً تحت حقل الاسم. الأوقات مقترحة من طريقة التناول وروتين المريض فقط.", systemImage: "questionmark.circle")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }

            FormDivider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(analysis.suggestedTimes) { suggestion in
                    HStack(alignment: .top, spacing: 10) {
                        Text(suggestion.date(), format: .dateTime.hour().minute())
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                            .frame(width: 72, alignment: .leading)
                        Text(suggestion.reason)
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.vertical, 4)

            Button {
                onApplyTimes()
            } label: {
                Label(isApplied ? "الأوقات المقترحة مطبَّقة" : "تطبيق الأوقات المقترحة", systemImage: isApplied ? "checkmark.circle.fill" : "wand.and.stars")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(verdict.tint)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(verdict.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)
            .disabled(analysis.verdict == .frozen || isApplied)


            FormDivider()

            InteractionsList(interactions: analysis.interactions + analysis.contextWarnings, emptyText: "لا تعارضات معروفة مع الأدوية الحالية أو حالة المريض.")

            FormDivider()

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "person.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ما سيراه المريض")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text(analysis.patientTip)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
        }
    }
}

/// بطاقة حاسمة عند اكتشاف دواء بنفس المادة الفعالة أو نفس الغرض العلاجي لدواء نشط آخر؛
/// توقف الحفظ حتى يختار المستخدم أحد القرارين صراحة.
private struct DuplicateAlertCard: View {
    let duplicate: DuplicateMatch
    let newDrugName: String
    var caregiverName: String? = nil
    let onReplace: () -> Void
    let onKeepExisting: () -> Void
    var onKeepBoth: () -> Void = {}
    var onAskCaregiver: () -> Void = {}

    @State private var isConfirmingKeepBoth = false

    var body: some View {
        FormCard(title: "تنبيه تشابه دوائي", symbolName: "shield.lefthalf.filled", tint: JorahColor.alert) {
            Label(duplicate.shortTitle, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.alert)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(JorahColor.alert.opacity(0.12), in: Capsule())

            Text(duplicate.message)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            Label("لن يُحفظ الدواء حتى تختار أحد الخيارات أدناه. عند الشك، استشر الطبيب أو الاستشاري قبل الإضافة.", systemImage: "stethoscope")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 6)


            Button(action: onReplace) {
                Label("استبدال (\(duplicate.existingName)) بـ(\(newDrugName))", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)

            Button(action: onKeepExisting) {
                Text("الإبقاء على (\(duplicate.existingName)) وإلغاء هذا")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)

            Button {
                isConfirmingKeepBoth = true
            } label: {
                Label("راجعت الطبيب: إضافة الاثنين معاً", systemImage: "checkmark.seal")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(JorahColor.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)

            if let caregiverName {
                Button(action: onAskCaregiver) {
                    Label("إبلاغ \(caregiverName) لمراجعة الطبيب", systemImage: "message")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
        }
        .alert("إضافة الدواءين معاً؟", isPresented: $isConfirmingKeepBoth) {
            Button("نعم، بناءً على رأي الطبيب", role: .destructive, action: onKeepBoth)
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيُحفظ \(newDrugName) إلى جانب \(duplicate.existingName). افعل ذلك فقط إن أكد الطبيب أو الصيدلي أن الاثنين مقصودان معاً.")
        }
    }
}


/// صف التعرف التلقائي تحت حقل الاسم: شارة «تم التعرف» عند المطابقة المؤكدة، وإلا رقائق «هل تقصد؟»
/// بالمرشّحين الأقرب، وتبقى مخفية تماماً قبل الكتابة أو عند غياب أي مرشّح.
private struct DrugRecognitionRow: View {
    let name: String
    let matches: [DrugMatch]
    let onPick: (DrugMatch) -> Void

    private var confident: DrugMatch? { matches.first { $0.isConfident } }

    var body: some View {
        if let confident {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.success)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("تم التعرف تلقائياً")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text("\(confident.entry.ingredient) · \(confident.entry.drugClass.title)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
            .transition(.opacity.combined(with: .move(edge: .top)))
        } else if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("هل تقصد؟", systemImage: "sparkle.magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(matches) { match in
                            Button {
                                onPick(match)
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(match.matchedBrand)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                    Text(match.entry.ingredient)
                                        .font(.caption2)
                                        .foregroundStyle(JorahColor.textSecondary)
                                }
                                .padding(.horizontal, 12)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                                .background(JorahColor.success.opacity(0.1), in: Capsule())
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel("اختيار \(match.matchedBrand)، \(match.entry.ingredient)")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            .padding(.vertical, 6)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

/// خيارات التكرار المعروضة في المنتقي المقسّم.
enum RepeatOption: CaseIterable, Identifiable, Equatable {
    case once
    case daily
    case weekdays

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .once: "مرة واحدة"
        case .daily: "يومياً"
        case .weekdays: "أيام محددة"
        }
    }

    func rule(weekdays: Set<Int>) -> RepeatRule {
        switch self {
        case .once: .once
        case .daily: .daily
        case .weekdays: .weekdays(weekdays)
        }
    }
}

/// عدد مرات الاستخدام في اليوم (١ إلى ٤)؛ أي عدد آخر من الأوقات يُعرض كـ«مخصص».
private struct TimesPerDayPicker: View {
    let count: Int
    let onSelect: (Int) -> Void

    private let options = [1, 2, 3, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "number.circle")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text("عدد المرات في اليوم")
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if !options.contains(count) {
                    Text("مخصص (\(count))")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.warning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(JorahColor.warning.opacity(0.14), in: Capsule())
                }
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let isSelected = option == count
                    Button {
                        onSelect(option)
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(option)")
                                .font(.headline)
                                .monospacedDigit()
                            Text(option == 1 ? "مرة" : (option == 2 ? "مرتان" : "مرات"))
                                .font(.caption2)
                        }
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(option) مرات في اليوم")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// قائمة أوقات الجرعات: منتقي وقت لكل جرعة، حذف أي وقت، وزر إضافة وقت مخصص.
/// يحذّر حياً إن كان الوقت المختار (ولو يدوياً) مساءً أو ليلاً لدواء يُفضَّل تناوله صباحاً.
struct DoseTimesList: View {
    @Binding var times: [Date]
    let drugName: String
    let routine: DailyRoutine
    /// يُستدعى عند أي تعديل يدوي (تغيير وقت، حذف، إضافة) لإيقاف الاستبدال التلقائي بالاقتراح.
    var onManualEdit: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(times.indices), id: \.self) { index in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Image(systemName: DayPeriod(date: times[index]).symbolName)
                            .font(.body)
                            .foregroundStyle(JorahColor.warning)
                            .frame(width: 24)
                            .accessibilityLabel(DayPeriod(date: times[index]).title)
                        Text("الجرعة \(index + 1)")
                            .font(.body)
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer()
                        DatePicker(
                            "وقت الجرعة \(index + 1)",
                            selection: Binding(
                                get: { times[index] },
                                set: { newValue in
                                    guard times.indices.contains(index), times[index] != newValue else { return }
                                    times[index] = newValue
                                    onManualEdit()
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                        if times.count > 1 {
                            IconButton(symbolName: "minus.circle.fill", label: "حذف هذا الوقت", tint: JorahColor.alert) {
                                withAnimation(.spring(duration: 0.25)) {
                                    _ = times.remove(at: index)
                                    onManualEdit()
                                }
                            }
                            .padding(.trailing, -10)
                        }
                    }

                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    if let risk = eveningRisk(at: times[index]) {
                        Label(risk, systemImage: "moon.zzz.fill")
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 34)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Button {
                withAnimation(.spring(duration: 0.25)) {
                    times.append(nextCustomTime())
                    onManualEdit()
                }
            } label: {

                Label("إضافة وقت مخصص", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.success)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .disabled(times.count >= 8)
        }
    }

    /// الوقت الجديد يأتي بعد آخر وقت بأربع ساعات، أو الساعة الثامنة صباحاً إن لم يوجد.
    private func nextCustomTime() -> Date {
        let calendar = Calendar.current
        guard let last = times.max(by: { $0.timeIntervalSinceReferenceDate < $1.timeIntervalSinceReferenceDate }) else {
            return calendar.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
        }
        return calendar.date(byAdding: .hour, value: 4, to: last) ?? last
    }

    private func eveningRisk(at time: Date) -> String? {
        guard drugName.trimmingCharacters(in: .whitespaces).count >= 2 else { return nil }
        return ScheduleAdvisor.eveningRisk(for: drugName, at: DailyRoutine.minutes(of: time), routine: routine)
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            AddMedicationView(model: HomeModel(items: ReminderItem.sampleItems()), onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("الوقت والتكرار") {
    @Previewable @State var times = ReminderItem.defaultDoseTimes(count: 3)
    FormCard(title: "الوقت والتكرار", symbolName: "clock.fill", tint: JorahColor.warning) {
        TimesPerDayPicker(count: times.count) { times = ReminderItem.defaultDoseTimes(count: $0) }
        FormDivider()
        DoseTimesList(times: $times, drugName: "فوروسيميد", routine: .standard)
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
    .preferredColorScheme(.dark)
}

#Preview("تنبيه تشابه دوائي") {
    DuplicateAlertCard(
        duplicate: DuplicateMatch(existingName: "أوميبرازول", reason: .sameClass(.protonPumpInhibitor)),
        newDrugName: "نكسيوم",
        onReplace: {},
        onKeepExisting: {}
    )
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
    .preferredColorScheme(.dark)
}

/// سطر حالة الأوقات تحت القائمة: «مقترحة تلقائياً» أو «عدّلتها بنفسك» مع زر استعادة الاقتراح.
private struct SuggestionStatusRow: View {
    let isUsingSuggested: Bool
    let hasManualTimes: Bool
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if isUsingSuggested {
                Label("الأوقات مقترحة تلقائياً حسب روتينك وطريقة التناول", systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(JorahColor.success)
            } else {
                Label(hasManualTimes ? "أوقات مخصصة من اختيارك" : "أوقات افتراضية", systemImage: "hand.tap")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer(minLength: 4)
                Button("استعادة الاقتراح", action: onRestore)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.tint)
                    .buttonStyle(.pressable)
            }
        }
        .frame(minHeight: 32)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.spring(duration: 0.3), value: isUsingSuggested)
    }
}
