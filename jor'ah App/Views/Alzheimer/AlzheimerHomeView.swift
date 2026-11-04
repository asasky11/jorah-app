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
    /// صورة المنزل ورسالة العودة الصوتية لشاشة الطوارئ.
    let returnHomeMedia: ReturnHomeMediaStore
    /// فتح التطبيق الكامل مؤقتاً لمقدم الرعاية.
    let onOpenFullApp: () -> Void
    /// إيقاف وضع الزهايمر والعودة إلى الواجهة العادية.
    let onDisableMode: () -> Void
    /// معرّف حساب المريض السحابي، لنشر طلب العون وقراءة رسائل الطمأنة.
    var cloudUID: String? = nil

    @Environment(\.openURL) private var openURL
    /// المنبه العاطفي: صوت القريب وصورته وصورة الحبة.
    @Environment(FamiliarVoiceStore.self) private var familiarVoice: FamiliarVoiceStore?
    /// سجل العائلة: رسائل الطمأنة الواردة ومن أكّد الجرعة.
    @Environment(CareFeedStore.self) private var careFeed: CareFeedStore?
    @Environment(CareFeedService.self) private var careFeedService: CareFeedService?
    @State private var voiceDropPlayer = VoiceClipPlayer()
    /// الجرعة التي شُغّل لها صوت القريب تلقائياً، حتى لا يتكرر مع كل تحديث.
    @State private var autoPlayedDoseID: ReminderItem.ID?
    /// نافذة الطمأنة بعد طلب العون.
    @State private var helpSentNames: [String]?
    @State private var helpSentViaCloud = false
    /// رسالة طمأنة أخفاها المريض دون الاستماع.
    @State private var dismissedVoiceDropID: String?
    /// قبل هذه المدة من موعد الجرعة تظهر بطاقة «دواؤك القادم» للعلم؛ قبلها تبقى بطاقة الطمأنة.
    /// زر التناول نفسه لا يظهر إلا عند حلول الموعد.
    private let takeWindow: TimeInterval = 60 * 60
    /// نافذة «تحدث إلى عائلتك» (وكيل الرعاية).
    @State private var isShowingVoice = false
    /// عدّاد الأسئلة المتكررة عن الشخص نفسه، لتنبيه القريب بلطف.
    @State private var repeatTracker = RepeatQuestionTracker()

    /// سياق اليوم الذي يجيب منه الوكيل ويحلل به كلام المريض.
    private var agentContext: CareAgent.Context {
        CareAgent.Context(
            patientName: profile.name,
            caregivers: caregivers.caregivers,
            lastTakenToday: home.lastTakenToday(),
            nextDose: home.nextDue,
            todayDoses: home.items.filter { $0.type == .medication && Calendar.current.isDateInToday($0.time) },
            nextAppointment: home.upcomingAppointment(),
            medications: home.medications,
            familyPlans: cloudUID.flatMap { careFeed?.familyPlansToday(for: $0) } ?? [],
            homeLabel: homeAddress.isEmpty ? "منزلك" : "منزلك، \(homeAddress)"
        )
    }


    @Environment(\.openInMaps) private var openInMaps
    /// مؤشرات الساعة (نبض، أكسجين) لبطاقة «حالتي اليوم».
    @Environment(HealthKitService.self) private var health
    /// آخر تسجيل مزاج/أعراض يومي لنفس البطاقة.
    @Environment(DailyCheckInStore.self) private var checkIns
    @State private var justTookDose = false
    @State private var isShowingMemoryBank = false
    @State private var isShowingCaregiverOptions = false
    /// تعديل النطاق الآمن من داخل خيارات مقدم الرعاية مباشرة، دون المرور بالإعدادات.
    @State private var isShowingSafeZone = false
    @State private var isShowingDailyCheckIn = false
    /// بطاقة التعريف الطبية ليُظهرها المريض لمن يساعده.
    @State private var isShowingMedicalID = false
    /// رسالة تظهر عندما يتعذّر الاتصال أو فتح الخرائط.
    @State private var actionErrorMessage: String?
    /// قراءة التذكير بصوت مسموع عند الضغط على زر السماعة.
    @State private var voice = VoiceGuide()
    /// رسالة تأكيد بعد فتح الرسائل لإبلاغ القريب بتأخر الجرعة.
    @State private var didNotifyCaregiverForDose: ReminderItem.ID?
    /// أغلق المريض شاشة الطوارئ يدوياً؛ تُعاد تلقائياً عند بدء طارئ جديد.
    @State private var isReturnHomeDismissed = false

    /// الخلفية العاجية الدافئة المخصصة لكبار السن.
    private let background = Color(hex: 0xF9EFE6)
    /// بعد هذه المدة من وقت الجرعة دون تأكيد تتحول البطاقة إلى تنبيه ويُعرض زر إبلاغ القريب.
    private let lateThreshold: TimeInterval = 30 * 60
    private let arabic = Locale(identifier: "ar")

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

            ScrollView {
            VStack(spacing: 18) {
                // بوصلة الوعي: الآن، أين أنت، وموعدك القادم؛ لونها يتبع ساعات النهار والليل.
                OrientationCompassBar(
                    zoneState: monitor.zoneState,
                    isMonitoring: monitor.isMonitoring,
                    homeLabel: homeAddress.isEmpty ? "منزلك" : "منزلك، \(homeAddress)",
                    nextAppointment: home.upcomingAppointment(),
                    nextDose: home.nextDue
                )

                // شريط النطاق الآمن بالمسافة يظهر فقط عند الابتعاد عن المنزل.
                if monitor.zoneState != .home {
                    OrientationBanner(
                        zoneState: monitor.zoneState,
                        isMonitoring: monitor.isMonitoring,
                        distanceFromHome: monitor.distanceFromHome
                    )
                }

                // رسالة طمأنة صوتية جديدة من القريب: بطاقة كبيرة تُسمع بلمسة.
                if let uid = cloudUID, let drop = careFeed?.pendingVoiceDrop(for: uid), drop.id != dismissedVoiceDropID {
                    VoiceDropCard(
                        event: drop,
                        photoData: photo(forAuthor: drop),
                        isPlaying: voiceDropPlayer.playingID == drop.id,
                        onPlay: { playVoiceDrop(drop) },
                        onDismiss: { dismissedVoiceDropID = drop.id }
                    )
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                }

                HealthStatusCard(
                    latestCheckIn: checkIns.latest,
                    snapshot: health.snapshot,
                    onCheckIn: { isShowingDailyCheckIn = true }
                )

                // تتحدث البطاقة كل دقيقة حتى يظهر تنبيه التأخر في وقته دون تغيير في البيانات.
                // الدرع الذكي: بعد التناول تبقى بطاقة «أنت بخير» حتى يقترب موعد الجرعة التالية بساعة،
                // فتظهر معلومة «دواؤك القادم» بلا زر، ثم بطاقة التناول عند حلول الموعد.
                TimelineView(.everyMinute) { context in
                    let next = home.nextDue
                    let isWithinWindow = next.map { $0.time.timeIntervalSince(context.date) <= takeWindow } ?? false
                    if let dose = next, dose.isActionable(at: context.date) {
                        let isLate = context.date.timeIntervalSince(dose.time) > lateThreshold
                        CurrentDoseCard(
                            dose: dose,
                            info: home.medicationInfo(named: dose.title),
                            pillPhotoData: familiarVoice?.pillPhotoData(for: dose.title),
                            facePhotoData: familiarVoice?.facePhotoData(for: dose.title),
                            familiarCaregiverName: familiarVoice?.asset(for: dose.title).caregiverName,
                            justTookDose: justTookDose,
                            isLate: isLate,
                            isSpeaking: voice.isSpeaking || (familiarVoice?.isPlaying ?? false),
                            caregiverName: caregiverName,
                            canNotifyCaregiver: isLate && !caregiverPhone.isEmpty && didNotifyCaregiverForDose != dose.id,
                            onTake: { takeDose(dose) },
                            onSpeak: { speakReminder(for: dose, isLate: isLate) },
                            onNotifyCaregiver: { notifyCaregiverAboutLateDose(dose) }
                        )
                        .onChange(of: dose.time <= context.date, initial: true) { _, isDue in
                            autoPlayFamiliarVoiceIfNeeded(for: dose, isDue: isDue)
                        }
                    } else if let dose = next, isWithinWindow {
                        UpcomingDoseInfoCard(dose: dose, info: home.medicationInfo(named: dose.title))
                    } else if let lastTaken = home.lastTakenToday(now: context.date) {
                        ReassuranceCard(lastTaken: lastTaken, nextDose: next, confirmedBy: lastTaken.confirmedBy)
                    } else if let dose = next {
                        UpcomingDoseInfoCard(dose: dose, info: home.medicationInfo(named: dose.title))
                    } else {
                        NoDoseCard()
                    }
                }

                FamilyFacesRow(caregivers: caregivers.caregivers) { person in
                    call(person.phone)
                }

                // وكيل الرعاية: يتحدث المريض بعفوية فيجيبه الوكيل ويبلغ العائلة بملخص مرتب مع التسجيل.
                GiantButton(
                    title: "تحدث إلى عائلتك 🎙️",
                    symbolName: "waveform",
                    tint: Color(hex: 0x6B4E9E),
                    leading: { Image(systemName: "mic.fill").font(.title2) }
                ) {
                    voice.stop()
                    familiarVoice?.stop()
                    isShowingVoice = true
                }

                // أزرار الاستغاثة السريعة بلمسة واحدة: إرسال الموقع، وطلب التحدث مع العائلة.
                GiantButton(
                    title: "أرسل مكاني لعائلتي 📍",
                    symbolName: "location.fill",
                    tint: Color(hex: 0x2D8A6B),
                    leading: { Image(systemName: "paperplane.fill").font(.title2) }
                ) {
                    sendMyLocation()
                }

                CalmHelpButton { requestHelp() }




                if let appointment = home.upcomingAppointment() {
                    UpcomingAppointmentCard(
                        appointment: appointment,
                        isSpeaking: voice.isSpeaking,
                        onDirections: { goToClinic(appointment) },
                        onSpeak: { voice.speak(spokenText(for: appointment)) }
                    )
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
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.85), in: Capsule())
                    }
                    .buttonStyle(.pressable)

                    // بطاقة التعريف: يُظهرها المريض لأي شخص يساعده، وفيها رقم القريب وعنوان المنزل.
                    Button {
                        isShowingMedicalID = true
                    } label: {
                        Label("بطاقتي", systemImage: "person.text.rectangle")
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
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
            .scrollBounceBehavior(.basedOnSize)
        }
        .preferredColorScheme(.light)
        .environment(\.colorScheme, .light)
        // اهتزاز نجاح عند تسجيل الجرعة، تأكيداً ملموساً إلى جانب النص.
        .sensoryFeedback(.success, trigger: justTookDose) { _, isConfirmed in isConfirmed }
        .onDisappear {
            voice.stop()
            familiarVoice?.stop()
            voiceDropPlayer.stop()
        }
        .centeredModal(isPresented: $isShowingVoice) {
            PatientVoiceWindow(context: agentContext, onAnalyzed: { analysis, audio in handleVoiceAnalysis(analysis, audio: audio) }, onDismiss: { isShowingVoice = false })
        }
        .centeredModal(isPresented: Binding(get: { helpSentNames != nil }, set: { if !$0 { helpSentNames = nil } })) {

            CalmHelpSentWindow(names: helpSentNames ?? [], sentViaCloud: helpSentViaCloud, onDismiss: { helpSentNames = nil })
        }

        .centeredModal(isPresented: $isShowingMemoryBank) {
            MemoryBankWindow(caregivers: caregivers.caregivers, onCall: call, onDismiss: { isShowingMemoryBank = false })
        }
        .centeredModal(isPresented: $isShowingDailyCheckIn) {
            DailyCheckInWindow(
                upcoming: home.items,
                onSave: { checkIn in
                    checkIns.save(checkIn)
                    isShowingDailyCheckIn = false
                },
                onDismiss: { isShowingDailyCheckIn = false }
            )
        }
        .centeredModal(isPresented: $isShowingMedicalID) {
            MedicalIDCardWindow(
                data: MedicalIDData(
                    profile: profile,
                    medications: home.medications,
                    caregiverName: caregiverName,
                    caregiverPhone: caregiverPhone,
                    homeAddress: homeAddress,
                    emergencyContacts: profile.emergencyContacts
                ),
                onDismiss: { isShowingMedicalID = false }
            )
        }
        .centeredModal(isPresented: $isShowingCaregiverOptions) {
            CaregiverOptionsWindow(
                onOpenFullApp: {
                    isShowingCaregiverOptions = false
                    onOpenFullApp()
                },
                onEditSafeZone: {
                    isShowingCaregiverOptions = false
                    isShowingSafeZone = true
                },
                onDisableMode: {
                    isShowingCaregiverOptions = false
                    onDisableMode()
                },
                onDismiss: { isShowingCaregiverOptions = false }
            )
        }
        .fullScreenCover(isPresented: $isShowingSafeZone) {
            NavigationStack {
                SafeZoneSettingsView(monitor: monitor, caregiverPhone: caregiverPhone, caregiverName: caregiverName, mediaStore: returnHomeMedia)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("تم") { isShowingSafeZone = false }
                        }
                    }
            }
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
        // تُعاد شاشة الطوارئ تلقائياً عند بدء طارئ جديد، حتى إن أغلقها المريض في طارئ سابق.
        .onChange(of: monitor.zoneState.isEmergency) { _, isEmergency in
            if isEmergency { isReturnHomeDismissed = false }
        }
        .centeredModal(isPresented: Binding(
            get: { monitor.zoneState.isEmergency && !isReturnHomeDismissed },
            set: { isShowing in if !isShowing { isReturnHomeDismissed = true } }
        )) {
            ReturnHomeView(
                caregiverName: caregiverName,
                caregiverPhone: caregiverPhone,
                mediaStore: returnHomeMedia,
                onTakeMeHome: takeMeHome,
                onDismiss: { isReturnHomeDismissed = true }
            )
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

    /// يقرأ التذكير: بصوت القريب المسجّل إن وُجد، وإلا بالقراءة الآلية.
    private func speakReminder(for dose: ReminderItem, isLate: Bool) {
        if familiarVoice?.isPlaying == true {
            familiarVoice?.stop()
            return
        }
        if voice.isSpeaking {
            voice.stop()
            return
        }
        if familiarVoice?.play(for: dose.title) == true { return }
        voice.speak(spokenText(for: dose, isLate: isLate))
    }

    /// عند حلول وقت الجرعة والشاشة مفتوحة: يُشغَّل صوت القريب تلقائياً مرة واحدة لكل جرعة.
    private func autoPlayFamiliarVoiceIfNeeded(for dose: ReminderItem, isDue: Bool) {
        guard isDue, autoPlayedDoseID != dose.id, Date.now.timeIntervalSince(dose.time) < 30 * 60 else { return }
        autoPlayedDoseID = dose.id
        familiarVoice?.play(for: dose.title)
    }

    /// بعد تحليل كلام المريض: يُرسل للعائلة التسجيل الأصلي مع الملخص الذكي، ويُنبَّه القريب الذي يُسأل عنه كثيراً.
    private func handleVoiceAnalysis(_ analysis: CareAgent.Analysis, audio: Data?) {
        let patient = profile.name.isEmpty ? "المريض" : profile.name
        // رصد الحاجة العاطفية: السؤال المتكرر عن الشخص نفسه خلال ساعة.
        var alerts: [(name: String, uid: String?)] = []
        for question in analysis.questions {
            if case .whenComing(let person) = question, let flagged = repeatTracker.record(person: person) {
                alerts.append((flagged, caregivers.caregivers.first { $0.name == flagged }?.followerUID))
                AgentSupervisor.shared.log(.careAgent, "تنبيه تكرار سؤال", outcome: .info, detail: flagged)
            }

        }
        guard let uid = cloudUID, let careFeedService, let careFeed, careFeedService.isAvailable else { return }
        Task {
            let summary = await CareAgent.refineSummary(analysis)
            var event = CareFeedEvent(
                kind: .voiceMessage,
                authorUID: uid,
                authorName: patient,
                text: (analysis.isUrgent ? "⚠️ عاجل: " : "") + summary,
                latitude: analysis.isUrgent ? monitor.currentLocation?.latitude : nil,
                longitude: analysis.isUrgent ? monitor.currentLocation?.longitude : nil,
                batteryLevel: analysis.isUrgent ? monitor.batteryLevel : nil,
                media: audio,
                mediaType: audio == nil ? nil : "audio"
            )
            event.transcript = analysis.transcript
            event.tone = analysis.tone.rawValue
            careFeed.insert(event, for: uid)
            await careFeedService.publish(event, patientUID: uid)
            for alert in alerts {
                var gentle = CareFeedEvent(
                    kind: .agentAlert,
                    authorUID: uid,
                    authorName: "وكيل جرعة",
                    text: "\(patient) يسأل عن \(alert.name) كثيراً هذه الساعة (\(repeatTracker.count(for: alert.name)) مرات). اتصال سريع لدقيقة واحدة سيعيد له الطمأنينة."
                )
                gentle.targetUID = alert.uid
                careFeed.insert(gentle, for: uid)
                await careFeedService.publish(gentle, patientUID: uid)
            }
        }
    }

    private func playVoiceDrop(_ event: CareFeedEvent) {
        familiarVoice?.stop()
        if event.kind == .textCard, let text = event.text {
            // البطاقة النصية تُقرأ بصوت مسموع.
            voiceDropPlayer.stop()
            voice.stop()
            voice.speak("رسالة من \(event.authorName): \(text)")
            careFeed?.markVoiceDropPlayed(event.id)
            return
        }
        guard let data = event.mediaData else { return }
        voice.stop()
        voiceDropPlayer.play(data, id: event.id)
        careFeed?.markVoiceDropPlayed(event.id)
    }


    /// صورة مرسل الرسالة: من بطاقة الشريك المحلية بمعرّف حسابه، وإلا الصورة المضمّنة في الرسالة.
    private func photo(forAuthor event: CareFeedEvent) -> Data? {
        caregivers.caregivers.first { $0.followerUID == event.authorUID }?.photoData ?? event.authorPhotoData
    }

    /// «أرسل مكاني لعائلتي»: يرسل الإحداثيات فوراً لكل الشركاء مع تأكيد صوتي مطمئن للمريض.
    private func sendMyLocation() {
        let patient = profile.name.isEmpty ? "المريض" : profile.name
        let location = monitor.currentLocation
        if let uid = cloudUID, let careFeedService, careFeedService.isAvailable {
            let event = CareFeedEvent(
                kind: .helpRequest,
                authorUID: uid,
                authorName: patient,
                text: "أرسل موقعه لعائلته",
                latitude: location?.latitude,
                longitude: location?.longitude,
                batteryLevel: monitor.batteryLevel
            )
            careFeed?.insert(event, for: uid)
            Task { await careFeedService.publish(event, patientUID: uid) }
        } else if !caregiverPhone.isEmpty, let location {
            let digits = PhoneDialer.normalizedDigits(caregiverPhone)
            let message = "من تطبيق جرعة: موقع \(patient) الآن https://maps.apple.com/?ll=\(location.latitude),\(location.longitude)"
            if let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: "sms:\(digits)&body=\(body)") {
                openURL(url)
            }
        }
        voice.stop()
        voice.speak(location == nil
                    ? "أُرسل طلبك لعائلتك. ابقَ في مكانك وسيتصلون بك."
                    : "أُرسل مكانك لعائلتك الآن. أنت بأمان، ابقَ في مكانك وسيصلون إليك.")
    }

    /// زر العون الهادئ: ينشر طلباً لكل الشركاء مع الموقع والبطارية، ويطمئن المريض فوراً بالصوت والصورة.
    private func requestHelp() {

        let patient = profile.name.isEmpty ? "المريض" : profile.name
        let names = caregivers.caregivers.filter { $0.status == .active }.map(\.name)
        let fallbackNames = names.isEmpty ? caregivers.caregivers.map(\.name) : names
        let location = monitor.currentLocation
        if let uid = cloudUID, let careFeedService, careFeedService.isAvailable {
            let event = CareFeedEvent(
                kind: .helpRequest,
                authorUID: uid,
                authorName: patient,
                text: "يحتاج للتحدث مع العائلة الآن",
                latitude: location?.latitude,
                longitude: location?.longitude,
                batteryLevel: monitor.batteryLevel
            )
            Task { await careFeedService.publish(event, patientUID: uid) }
            helpSentViaCloud = true
        } else if !caregiverPhone.isEmpty {
            // بلا حساب سحابي: رسالة نصية جاهزة بالموقع إلى القريب.
            let digits = PhoneDialer.normalizedDigits(caregiverPhone)
            var message = "تنبيه من تطبيق جرعة: \(patient) يحتاج للتحدث معكم الآن."
            if let location {
                message += " موقعه: https://maps.apple.com/?ll=\(location.latitude),\(location.longitude)"
            }
            if let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let url = URL(string: "sms:\(digits)&body=\(body)") {
                openURL(url)
            }
            helpSentViaCloud = false
        } else {
            helpSentViaCloud = false
        }
        helpSentNames = Array(fallbackNames.prefix(3))
        voice.stop()
        let spoken = fallbackNames.isEmpty
            ? "تم إبلاغ عائلتك. ابقَ في مكانك بأمان."
            : "تم إبلاغ \(fallbackNames.prefix(2).joined(separator: " و")). سيتصلون بك خلال لحظات. ابقَ في مكانك بأمان."
        voice.speak(spoken)
    }

    private func takeDose(_ dose: ReminderItem) {
        voice.stop()
        familiarVoice?.stop()
        home.markTaken(dose.id)

        withAnimation(.spring(duration: 0.4)) { justTookDose = true }
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.spring(duration: 0.4)) { justTookDose = false }
        }
    }

    /// يفتح الرسائل برسالة جاهزة إلى القريب تخبره بأن الجرعة لم تُؤكَّد بعد.
    private func notifyCaregiverAboutLateDose(_ dose: ReminderItem) {
        let digits = PhoneDialer.normalizedDigits(caregiverPhone)
        let time = dose.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic))
        let patient = profile.name.isEmpty ? "المريض" : profile.name
        let message = "تنبيه من تطبيق جرعة: لم يؤكد \(patient) تناول \(dose.title) المقرر الساعة \(time) حتى الآن. أرجو الاطمئنان عليه."
        guard !digits.isEmpty,
              let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "sms:\(digits)&body=\(body)") else {
            actionErrorMessage = "رقم القريب غير صالح لإرسال الرسالة."
            return
        }
        openURL(url) { accepted in
            if accepted {
                didNotifyCaregiverForDose = dose.id
            } else {
                actionErrorMessage = "تعذّر فتح الرسائل على هذا الجهاز. الرقم: \(digits)"
            }
        }
    }

    /// يفتح التوجيه بالسيارة إلى عنوان العيادة، أو يبحث عن اسم الموعد إن لم يُسجَّل عنوان.
    private func goToClinic(_ appointment: ReminderItem) {
        let destination = appointment.location?.isEmpty == false ? appointment.location! : appointment.title
        openInMaps(.directions(to: destination, mode: .driving))
    }

    // MARK: - النصوص المنطوقة

    /// جملة قصيرة وواضحة تُقرأ بصوت مسموع لتذكير الدواء.
    private func spokenText(for dose: ReminderItem, isLate: Bool) -> String {
        let info = home.medicationInfo(named: dose.title)
        let color = info?.color.feminineTitle ?? "البيضاء"
        let opening = isLate ? "تأخرت قليلاً عن دواء \(dose.period.title)." : "حان وقت دواء \(dose.period.title)."
        let tip = DrugCatalog.patientTip(for: dose.title, instruction: info?.instruction ?? .none)
        return "\(opening) خذ الحبة \(color)، \(dose.title). \(tip) ثم اضغط الزر الأخضر: أخذت الدواء."
    }

    /// جملة منطوقة للموعد الطبي: متى، مع من، وأين.
    private func spokenText(for appointment: ReminderItem) -> String {
        let dayWord = Calendar.current.isDateInToday(appointment.time) ? "اليوم" : "غداً"
        let time = appointment.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic))
        var text = "لديك موعد \(dayWord) \(appointment.period.adverb) الساعة \(time): \(appointment.title) مع \(appointment.detail)."
        if let location = appointment.location, !location.isEmpty { text += " المكان: \(location)." }
        text += " \(caregiverName) على علم بالموعد."
        return text
    }

    /// يتصل بالرقم بعد تطبيعه (الأرقام العربية تُحوَّل إلى غربية)، ويعرض رسالة إن تعذّر الاتصال.
    private func call(_ phone: String) {
        PhoneDialer.call(phone, using: openURL) { message in
            actionErrorMessage = message
        }
    }

    /// يفتح التوجيه مشياً إلى المنزل: موقع المنزل المحدد في النطاق الآمن أولاً (إحداثيات دقيقة)،
    /// ثم عنوان المنزل النصي من الإعدادات، ثم بطاقة «المنزل» المحفوظة في الخرائط.
    private func takeMeHome() {
        if let home = monitor.homeLocation {
            openInMaps(.directions(toLatitude: home.latitude, longitude: home.longitude, label: "البيت", mode: .walking))
            return
        }
        let destination = homeAddress.isEmpty ? "Home" : homeAddress
        openInMaps(.directions(to: destination, mode: .walking))
    }
}

// MARK: - الأقسام

/// شريط تطميني كبير: «أنت في المنزل بأمان» واليوم والفترة بالكلمات دون أرقام،
/// ويتحول حسب حالة النطاق: برفقة (أزرق)، حذر أصفر، أو طوارئ أحمر، مع المسافة المتبقية إلى المنزل.
private struct OrientationBanner: View {
    let zoneState: PatientZoneState
    let isMonitoring: Bool
    /// المسافة بالأمتار إلى المنزل، تُعرض فقط خارج الطوق الأخضر.
    let distanceFromHome: Double?

    private var isOutside: Bool { zoneState != .home }

    private var statusTitle: LocalizedStringKey {
        switch zoneState {
        case .home: return isMonitoring ? "أنت في المنزل بأمان" : "يومك بخير"
        case .accompanied(let name): return "أنت برفقة \(name)"
        case .caution: return "ابتعدت قليلاً، لا داعي للقلق"
        case .emergency: return "أنت ابتعدت عن المنزل، اضغط «طريقي إلى البيت»"
        }
    }

    private var symbolName: String {
        switch zoneState {
        case .home: "house.fill"
        case .accompanied: "figure.2.and.child.holdinghands"
        case .caution: "eye.trianglebadge.exclamationmark"
        case .emergency: "exclamationmark.triangle.fill"
        }
    }

    private var tint: Color {
        switch zoneState {
        case .home: Color(hex: 0x2D8A6B)
        case .accompanied: Color(hex: 0x2F6FA8)
        case .caution: Color(hex: 0xC98A1E)
        case .emergency: Color(hex: 0xD9534F)
        }
    }

    /// جملة قصيرة بالمسافة إلى المنزل، بالأمتار أو بالكيلومترات.
    private var distanceText: String? {
        guard isOutside, let distanceFromHome else { return nil }
        let measurement = Measurement(value: distanceFromHome, unit: UnitLength.meters)
        let display = distanceFromHome >= 1000 ? measurement.converted(to: .kilometers) : measurement
        let formatted = display.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(Locale(identifier: "ar")))
        return "البيت على بعد \(formatted) منك"
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 8) {
                Label(statusTitle, systemImage: symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
                if let distanceText {
                    Label(distanceText, systemImage: "figure.walk")
                        .font(.headline)
                        .foregroundStyle(Color(hex: 0xC98A1E))
                        .multilineTextAlignment(.center)
                }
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
                    .strokeBorder(isOutside ? tint : .clear, lineWidth: 2)
            )
            .animation(.spring(duration: 0.3), value: isOutside)
            .accessibilityElement(children: .combine)
        }
    }
}

/// بطاقة «حالتي اليوم»: ملخص موحّد بقسم واحد فقط (لا قسمين) حتى لا تزدحم الشاشة المبسّطة —
/// المزاج من التسجيل اليومي إن وُجد (وإلا زر لتسجيله)، بجانب النبض والأكسجين من صحتي إن توفّرا.
private struct HealthStatusCard: View {
    let latestCheckIn: DailyCheckIn?
    let snapshot: HealthSnapshot
    let onCheckIn: () -> Void

    private var hasCheckedInToday: Bool {
        guard let latestCheckIn else { return false }
        return Calendar.current.isDateInToday(latestCheckIn.date)
    }

    private var oxygenTint: Color {
        guard let value = snapshot.bloodOxygen?.value else { return Color(hex: 0x5B6B78) }
        if value < 90 { return JorahColor.alert }
        if value < 95 { return JorahColor.warning }
        return Color(hex: 0x2D8A6B)
    }

    var body: some View {
        VStack(spacing: 12) {
            Button(action: onCheckIn) {
                HStack(spacing: 10) {
                    if hasCheckedInToday, let latestCheckIn {
                        Text(latestCheckIn.mood.emoji)
                            .font(.system(size: 28))
                        Text(latestCheckIn.mood.title)
                            .font(.headline)
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                    } else {
                        Image(systemName: "face.smiling")
                            .font(.title2)
                            .foregroundStyle(Color(hex: 0x2F6FA8))
                        Text("كيف حالتك اليوم؟")
                            .font(.headline)
                            .foregroundStyle(Color(hex: 0x0E3A5A))
                    }
                    Spacer()
                    Image(systemName: "chevron.left")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(hex: 0x5B6B78))
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)

            if snapshot.heartRate != nil || snapshot.bloodOxygen != nil {
                FormDivider()
                HStack(spacing: 20) {
                    VitalChip(symbolName: "heart.fill", tint: Color(hex: 0xD9534F), value: snapshot.heartRate.map { "\(Int($0.value.rounded()))" } ?? "—", unit: "نبضة/د")
                    VitalChip(symbolName: "lungs.fill", tint: oxygenTint, value: snapshot.bloodOxygen.map { "\(Int($0.value.rounded()))%" } ?? "—", unit: "الأكسجين")
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// رقم صحي صغير بأيقونة ووحدة، يُستخدم داخل «حالتي اليوم».
private struct VitalChip: View {
    let symbolName: String
    let tint: Color
    let value: String
    let unit: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.subheadline)
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(hex: 0x0E3A5A))
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(Color(hex: 0x5B6B78))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// بطاقة الجرعة الحالية: صورة الحبة بحجم 100 نقطة، وصفها بالفترة واللون، والوقت، وزر «أخذت الدواء» العملاق،
/// وزر سماعة يقرأ التذكير بصوت مسموع. بعد نصف ساعة من التأخر تتحول إلى اللون الكهرماني ويظهر زر إبلاغ القريب.
private struct CurrentDoseCard: View {
    let dose: ReminderItem
    let info: MedicationInfo?
    /// صورة حقيقية لحبة الدواء التقطها القريب، تحل محل الرسم التوضيحي.
    var pillPhotoData: Data? = nil
    /// وجه القريب الذي سجّل التذكير بصوته.
    var facePhotoData: Data? = nil
    var familiarCaregiverName: String? = nil
    let justTookDose: Bool

    let isLate: Bool
    let isSpeaking: Bool
    let caregiverName: String
    let canNotifyCaregiver: Bool
    let onTake: () -> Void
    let onSpeak: () -> Void
    let onNotifyCaregiver: () -> Void

    private let takeGreen = Color(hex: 0x3E9A5C)
    private let lateAmber = Color(hex: 0xC98A1E)

    private var description: String {
        guard let info, info.dosageForm != .tablet else {
            let color = info?.color.feminineTitle ?? "البيضاء"
            return "حبة \(dose.period.title) (\(color))"
        }
        return "\(info.dosageForm.title) \(dose.period.title): \(info.dosageForm.doseText(amount: info.doseAmount, site: info.dropSite))"
    }

    private var accent: Color { isLate ? lateAmber : takeGreen }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label(isLate ? "تأخرت عن الدواء، خذه الآن" : "دواؤك الآن", systemImage: isLate ? "exclamationmark.circle.fill" : "pills.fill")
                    .font(.headline)
                    .foregroundStyle(isLate ? lateAmber : Color(hex: 0x5B6B78))
                Spacer()
                SpeakButton(isSpeaking: isSpeaking, action: onSpeak)
            }

            HStack(spacing: 18) {
                if let facePhotoData {
                    VStack(spacing: 6) {
                        FamilyFace(photoData: facePhotoData, initial: String((familiarCaregiverName ?? "").prefix(1)), size: 110)
                        if let familiarCaregiverName {
                            Text(familiarCaregiverName)
                                .font(.headline)
                                .foregroundStyle(Color(hex: 0x0E3A5A))
                                .lineLimit(1)
                        }
                    }
                }
                Group {
                    if let pillPhotoData, let image = PlatformImage.make(from: pillPhotoData) {
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 120, height: 120)
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .accessibilityLabel("صورة حبة الدواء")
                    } else {
                        PillVisual(shape: info?.shape ?? .round, color: info?.color ?? .white, size: 100)
                            .frame(width: 120, height: 120)
                            .background(Color(hex: 0xF4F6F8), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    }
                }
            }

            VStack(spacing: 4) {
                if let familiarCaregiverName, facePhotoData != nil {
                    Text("رسالة من \(familiarCaregiverName)")
                        .font(.headline)
                        .foregroundStyle(Color(hex: 0x2F6FA8))
                }
                Text(description)

                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color(hex: 0x0E3A5A))
                    .multilineTextAlignment(.center)
                Text("\(dose.title) • \(Text(dose.time, format: .dateTime.hour().minute()))")
                    .font(.title3)
                    .foregroundStyle(Color(hex: 0x5B6B78))
                // النصيحة المبسطة من الكتالوج الدوائي: جملة واحدة قابلة للتنفيذ.
                Label(DrugCatalog.patientTip(for: dose.title, instruction: info?.instruction ?? .none), systemImage: "lightbulb.fill")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Color(hex: 0x0E3A5A))
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            Button {
                onTake()
            } label: {
                Label(justTookDose ? "أحسنت! تم تسجيل الدواء" : "أخذت الدواء", systemImage: "checkmark")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 70)
                    .background(takeGreen, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.pressable)
            .disabled(justTookDose)

            if canNotifyCaregiver {
                Button {
                    onNotifyCaregiver()
                } label: {
                    Label("أبلغ \(caregiverName) بالتأخر", systemImage: "message.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(lateAmber)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(lateAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.pressable)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(accent.opacity(isLate ? 0.9 : 0.5), lineWidth: 2)
        )
        .animation(.spring(duration: 0.35), value: isLate)
        .animation(.spring(duration: 0.35), value: canNotifyCaregiver)
    }
}

/// زر سماعة دائري يقرأ محتوى البطاقة بصوت مسموع، ويتحول إلى زر إيقاف أثناء الكلام.
private struct SpeakButton: View {
    let isSpeaking: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Color(hex: 0x0E3A5A), in: Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(isSpeaking ? "إيقاف القراءة" : "اسمع التذكير")
    }
}

/// بطاقة الموعد الطبي القريب (اليوم أو غداً): متى ومع من وأين، مع زر التوجيه إلى العيادة وزر القراءة الصوتية.
private struct UpcomingAppointmentCard: View {
    let appointment: ReminderItem
    let isSpeaking: Bool
    let onDirections: () -> Void
    let onSpeak: () -> Void

    private let tint = Color(hex: 0x3B6E9E)

    private var dayWord: String {
        Calendar.current.isDateInToday(appointment.time) ? "اليوم" : "غداً"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("موعدك \(dayWord) \(appointment.period.adverb)", systemImage: "stethoscope")
                    .font(.headline)
                    .foregroundStyle(tint)
                Spacer()
                SpeakButton(isSpeaking: isSpeaking, action: onSpeak)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 2) {
                    Text(appointment.time, format: .dateTime.hour().minute())
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Color(hex: 0x0E3A5A))
                    Text(appointment.time, format: .dateTime.weekday(.wide))
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: 0x5B6B78))
                }
                .frame(minWidth: 96)
                .padding(.vertical, 10)
                .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(appointment.title)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Color(hex: 0x0E3A5A))
                    Text(appointment.detail)
                        .font(.title3)
                        .foregroundStyle(Color(hex: 0x5B6B78))
                    if let location = appointment.location, !location.isEmpty {
                        Label(location, systemImage: "mappin.and.ellipse")
                            .font(.body)
                            .foregroundStyle(Color(hex: 0x5B6B78))
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }

            Button {
                onDirections()
            } label: {
                Label("طريقي إلى العيادة", systemImage: "car.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .background(tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.pressable)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(tint.opacity(0.5), lineWidth: 2)
        )
        .accessibilityElement(children: .contain)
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
/// زر عملاق بخط كبير وأيقونة بارزة، لشاشات وضع الزهايمر الميسّر؛ يُعاد استخدامه في شاشة الطوارئ.
struct GiantButton<Leading: View>: View {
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

/// نافذة خيارات مقدم الرعاية: فتح التطبيق الكامل مؤقتاً، تعديل النطاق الآمن، أو إيقاف الوضع المبسّط.
private struct CaregiverOptionsWindow: View {
    let onOpenFullApp: () -> Void
    let onEditSafeZone: () -> Void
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
                    title: "تعديل النطاق الآمن",
                    subtitle: "حدود المنزل، الطوارئ، والصلاحيات",
                    symbolName: "location.circle.fill",
                    tint: JorahColor.success,
                    action: onEditSafeZone
                )

                OptionButton(
                    title: "إيقاف الوضع المبسّط",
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
        .alert("إيقاف الوضع المبسّط؟", isPresented: $isConfirmingDisable) {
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
        // يُعرض للتقنيات المساعدة كزر واحد بعنوانه ووصفه.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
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
        returnHomeMedia: ReturnHomeMediaStore(),
        onOpenFullApp: {},
        onDisableMode: {}
    )
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
