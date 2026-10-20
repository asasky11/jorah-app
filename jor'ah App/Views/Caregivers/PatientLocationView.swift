import SwiftUI
import MapKit

/// شاشة شريك الرعاية: موقع المريض الحي على الخريطة، حالته داخل أو خارج النطاق،
/// فتح موقعه أو التوجيه إليه في الخرائط، وآخر تنبيهات الخروج والعودة.
struct PatientLocationView: View {
    let patient: LinkedPatient
    let onUnlink: () -> Void
    /// معرّف حساب هذا الشريك نفسه؛ يُمرَّر إلى بطاقة متابعة العلاج لقراءة تفضيلات تنبيهه الخاصة.
    var cloudUID: String? = nil
    /// اسم هذا الشريك وصورته كما تظهر للمريض في رسائل الطمأنة والسجل.
    var authorName: String = "شريك الرعاية"
    var authorPhotoData: Data? = nil

    @Environment(LocationShareService.self) private var share: LocationShareService?
    @Environment(PatientLinkModel.self) private var patientLink: PatientLinkModel?
    @Environment(CareFeedStore.self) private var careFeedStore: CareFeedStore?
    @Environment(CareFeedService.self) private var careFeedService: CareFeedService?
    @State private var photoProofDose: ReminderItem?
    @State private var voiceReminderMedication: VoiceReminderTarget?
    @State private var composeWindow: CareComposeWindow?

    /// اسم دواء مغلّف ليُعرض في نافذة مركزية.
    private struct VoiceReminderTarget: Identifiable {
        let name: String
        var id: String { name }
    }


    /// أدوات الإرسال لسجل العائلة، متاحة فقط بحساب سحابي.
    private var composer: CareFeedComposer? {
        guard let cloudUID, let careFeedService, let careFeedStore, careFeedService.isAvailable else { return nil }
        return CareFeedComposer(patientUID: patient.uid, authorUID: cloudUID, authorName: authorName, authorPhotoData: authorPhotoData, service: careFeedService, store: careFeedStore)
    }

    @Environment(\.openInMaps) private var openInMaps

    @State private var location: SharedLocation?
    /// منزل المريض المثبّت (مركز النطاق الآمن) كما حدده من هاتفه؛ لا يتحرك مع تنقّله.
    @State private var zone: SharedZone?

    /// أوقف المريض مشاركة موقعه من جهازه.
    @State private var isSharingPaused = false
    @State private var alerts: [LocationAlert] = []
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var isConfirmingUnlink = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    // ١) الموقع الحي والنطاق الآمن: الخريطة، الحالة، الحركة والبطارية.
                    PatientMap(location: location, zone: zone, isSharingPaused: isSharingPaused, patientName: patient.name, cameraPosition: $cameraPosition)

                    HomePinStatusRow(patientName: patient.name, zone: zone, location: location)


                    StatusCard(patientName: patient.name, location: location, isSharingPaused: isSharingPaused, isAvailable: share?.isAvailable ?? false)

                    if let battery = location?.batteryLevel, battery <= 0.2 {
                        Label("بطارية هاتف \(patient.name) منخفضة (\(Int(battery * 100))٪)؛ قد ينقطع تتبع موقعه. ذكّره بالشحن.", systemImage: "battery.25")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(JorahMetrics.cardPadding)
                            .glassCard()
                    }

                    // ٢) الحالة اليومية واحتياجات الدواء: الجرعات، المزاج والألم، إعادة الصرف.

                    PatientCareStatusCard(
                        patient: patient,
                        cloudUID: cloudUID,
                        claims: careFeedStore?.appointmentClaims(for: patient.uid) ?? [:],
                        onClaimAppointment: composer.map { composer in { appointment in claim(appointment, with: composer) } },
                        onPhotoProof: composer == nil ? nil : { dose in photoProofDose = dose },
                        onVoiceReminder: composer == nil ? nil : { name in voiceReminderMedication = VoiceReminderTarget(name: name) },
                        nearestFollowerUID: location?.nearestFollowerUID,
                        claimedAppointmentIDs: Set((careFeedStore?.appointmentClaims(for: patient.uid) ?? [:]).keys)
                    )


                    // ٣) مركز التواصل السريع الناطق.
                    if composer != nil {
                        QuickCommsCard(patientName: patient.name) { composeWindow = $0 }
                    }

                    // ٤) سجل الأحداث: من أعطى الدواء ومتى، التوثيق، الملاحظات، الرسائل، والخروج والدخول.
                    EventsTimelineCard(
                        events: careFeedStore?.events(for: patient.uid) ?? [],
                        alerts: alerts,
                        composer: composer
                    )

                    CompanionSharingCard(
                        patientName: patient.name,
                        isSharing: patient.sharesCompanionLocation,
                        onToggle: { isOn in patientLink?.setCompanionSharing(isOn, patientUID: patient.uid) }
                    )



                    if let location {
                        FormCard(title: "الوصول إليه", symbolName: "location.fill", tint: JorahColor.appointment) {
                            PrimaryButton(title: "التوجيه إلى موقعه", symbolName: "car.fill", tint: JorahColor.appointment, height: 48) {
                                openInMaps(MapsRequest(
                                    destination: .coordinate(latitude: location.point.latitude, longitude: location.point.longitude, label: "موقع \(patient.name)"),
                                    kind: .directions(.driving)
                                ))
                            }
                            Button {
                                openInMaps(.show(latitude: location.point.latitude, longitude: location.point.longitude, label: "موقع \(patient.name)"))
                            } label: {
                                Label("عرض الموقع في الخرائط", systemImage: "map")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.tint)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: JorahMetrics.minTouchTarget)
                            }
                            .buttonStyle(.pressable)
                            .padding(.top, 6)
                        }
                    }



                    Button(role: .destructive) {
                        isConfirmingUnlink = true
                    } label: {
                        Label("إلغاء الربط بهذا المريض", systemImage: "person.crop.circle.badge.xmark")
                            .font(.headline)
                            .foregroundStyle(JorahColor.alert)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
                    }
                    .buttonStyle(.pressable)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("موقع \(patient.name)")
        .toolbarTitleDisplayMode(.inline)
        .task(id: patient.uid) {
            guard let share else { return }
            for await update in share.locationUpdates(patientUID: patient.uid) {
                let isFirst = location == nil
                location = update
                // الكاميرا لا تلاحق كل تحديث حتى لا يبدو كل موقع كأنه المنزل؛ تُضبط أول مرة وعند الطوارئ فقط،
                // ودائماً بحيث يبقى المنزل المثبّت ظاهراً مع المريض.
                if let update, isFirst || update.isOutsideSafeZone {
                    withAnimation(.spring(duration: 0.4)) {
                        cameraPosition = .region(Self.region(including: zone?.center ?? update.point, and: update.point, minimumMeters: max(800, (zone?.redRadius ?? 0) * 2.4)))
                    }
                }

            }
        }
        // منزل المريض المثبّت من النطاق الآمن؛ الخريطة تُمركز أول مرة لتشمل المنزل والمريض معاً.
        .task(id: patient.uid) {
            guard let share else { return }
            for await update in share.zoneUpdates(patientUID: patient.uid) {
                let isFirst = zone == nil
                zone = update
                if isFirst, let update {
                    withAnimation(.spring(duration: 0.4)) {
                        cameraPosition = .region(Self.region(including: update.center, and: location?.point, minimumMeters: update.redRadius * 2.4))
                    }
                }
            }
        }
        .task(id: patient.uid) {
            guard let share else { return }
            for await isSharing in share.sharingStatusUpdates(patientUID: patient.uid) {

                withAnimation(.spring(duration: 0.3)) { isSharingPaused = isSharing == false }
            }
        }
        // الإشعار المحلي بالتنبيهات الجديدة يُدار على مستوى التطبيق (ContentView) لا هذه الشاشة فقط،
        // حتى يصل للشريك حتى لو لم تكن شاشة الموقع مفتوحة. هنا نكتفي بتحديث القائمة المعروضة.
        .task(id: patient.uid) {
            guard let share else { return }
            for await update in share.alertUpdates(patientUID: patient.uid) {
                alerts = update
            }
        }
        .careComposeWindows($composeWindow, composer: composer)
        .centeredModal(item: $photoProofDose) { dose in
            if let composer {
                PhotoProofWindow(composer: composer, dose: dose, onDismiss: { photoProofDose = nil })
            }
        }
        .centeredModal(item: $voiceReminderMedication) { target in
            if let composer {
                VoiceDropComposerWindow(composer: composer, onDismiss: { voiceReminderMedication = nil }, medicationName: target.name)
            }
        }

        .alert("إلغاء الربط؟", isPresented: $isConfirmingUnlink) {

            Button("إلغاء الربط", role: .destructive) { onUnlink() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("لن تصلك تحديثات موقع \(patient.name) بعد الآن. يمكنك الربط مجدداً برمز جديد.")
        }
        .tint(JorahColor.tint)
    }
}

extension PatientLocationView {
    /// منطقة خريطة تشمل نقطتين (المنزل والمريض) بهامش، ولا تقل عن حد أدنى بالأمتار.
    static func region(including first: GeoPoint, and second: GeoPoint?, minimumMeters: Double) -> MKCoordinateRegion {
        guard let second else {
            return MKCoordinateRegion(center: first.coordinate, latitudinalMeters: minimumMeters, longitudinalMeters: minimumMeters)
        }
        let center = CLLocationCoordinate2D(latitude: (first.latitude + second.latitude) / 2, longitude: (first.longitude + second.longitude) / 2)
        let distance = first.location.distance(from: second.location)
        let span = max(minimumMeters, distance * 2.6)
        return MKCoordinateRegion(center: center, latitudinalMeters: span, longitudinalMeters: span)
    }

    /// يعلن للعائلة أن هذا الشريك سيرافق المريض في الموعد.

    private func claim(_ appointment: ReminderItem, with composer: CareFeedComposer) {
        let base = composer.makeEvent(kind: .appointmentClaim)
        let event = CareFeedEvent(id: base.id, kind: .appointmentClaim, authorUID: base.authorUID, authorName: base.authorName, itemID: appointment.id, itemTitle: appointment.title)
        Task { await composer.send(event) }
    }
}

// MARK: - الخريطة

/// خريطة بموقع المريض ودائرة دقة؛ اللون أحمر خارج النطاق وأخضر داخله.

private struct PatientMap: View {
    let location: SharedLocation?
    /// المنزل المثبّت وطوقاه الأخضر والأحمر؛ ثابتان على الخريطة مهما تنقّل المريض.
    var zone: SharedZone? = nil
    let isSharingPaused: Bool
    let patientName: String
    @Binding var cameraPosition: MapCameraPosition

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Map(position: $cameraPosition) {
                if let zone {
                    MapCircle(center: zone.center.coordinate, radius: zone.redRadius)
                        .foregroundStyle(JorahColor.alert.opacity(0.06))
                        .stroke(JorahColor.alert.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    MapCircle(center: zone.center.coordinate, radius: zone.greenRadius)
                        .foregroundStyle(JorahColor.success.opacity(0.12))
                        .stroke(JorahColor.success.opacity(0.7), lineWidth: 2)
                    Annotation("منزل \(patientName)", coordinate: zone.center.coordinate, anchor: .bottom) {
                        Image(systemName: "house.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.white, lineWidth: 2))
                            .shadow(radius: 4, y: 2)
                    }
                }
                if let location {

                    let tint = location.isOutsideSafeZone ? JorahColor.alert : JorahColor.success
                    if location.accuracy > 0 {
                        MapCircle(center: location.point.coordinate, radius: location.accuracy)
                            .foregroundStyle(tint.opacity(0.15))
                            .stroke(tint.opacity(0.5), lineWidth: 1)
                    }
                    Annotation(location.patientName, coordinate: location.point.coordinate) {
                        Image(systemName: "figure.walk")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(tint, in: Circle())
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .shadow(radius: 4, y: 2)
                    }
                }
            }
            .mapControls { MapCompass() }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .overlay {
                if location == nil && isSharingPaused {
                    VStack(spacing: 8) {
                        Image(systemName: "location.slash.fill")
                            .font(.title2)
                            .foregroundStyle(JorahColor.textSecondary)
                        Text("أوقف \(patientName) مشاركة موقعه")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                    }
                    .padding(16)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else if location == nil {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text("بانتظار أول موقع من هاتف المريض…")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .padding(16)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }
}

// MARK: - الحالة

private struct StatusCard: View {
    let patientName: String
    let location: SharedLocation?
    let isSharingPaused: Bool
    let isAvailable: Bool

    private var state: (title: String, detail: String, symbolName: String, tint: Color) {
        guard isAvailable else {
            return ("المشاركة السحابية غير مفعّلة", "غير متاحة حالياً على هذا الجهاز.", "icloud.slash", JorahColor.warning)
        }
        if isSharingPaused {
            return ("المشاركة متوقفة", "أوقف \(patientName) مشاركة موقعه من هاتفه. سيظهر موقعه هنا تلقائياً عند إعادة تفعيلها.", "location.slash.fill", JorahColor.textSecondary)
        }
        guard let location else {
            return ("لم يصل موقع بعد", "تأكد أن \(patientName) سجّل الدخول بحسابه، وأن مشاركة الموقع مفعّلة لديه، وأنه سمح بالوصول إلى الموقع.", "location.slash", JorahColor.textSecondary)
        }
        if location.isStale {
            return ("آخر موقع معروف", "لم يصل تحديث منذ \(location.ageText). قد يكون الهاتف مغلقاً أو بلا اتصال.", "clock.badge.exclamationmark", JorahColor.warning)
        }
        switch location.state {
        case "emergency":
            let reason = location.reason.map { "، السبب: \($0)" } ?? ""
            return ("🚨 طوارئ: خارج النطاق بمفرده", "آخر تحديث \(location.ageText)\(reason).", "exclamationmark.triangle.fill", JorahColor.alert)
        case "caution":
            return ("ابتعد قليلاً عن المنزل", "مراقبة صامتة قائمة؛ آخر تحديث \(location.ageText).", "eye.trianglebadge.exclamationmark", JorahColor.warning)
        case "accompanied":
            let name = location.companionName ?? "أحد أفراد العائلة"
            return ("خرج برفقة \(name)", "لا حاجة لأي إجراء. آخر تحديث \(location.ageText).", "figure.2.and.child.holdinghands", JorahColor.tint)
        default:
            return ("في الموقع المعتاد", "آخر تحديث \(location.ageText).", "checkmark.shield.fill", JorahColor.success)
        }
    }

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    Image(systemName: state.symbolName)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(state.tint, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(state.title)
                            .font(.headline)
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(state.detail)
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                if let location, location.motion != nil || location.batteryLevel != nil {
                    InfoChips(location: location)
                }
            }
            .padding(JorahMetrics.cardPadding)
            .glassCard()
        }
    }
}

/// شرائح صغيرة: نوع الحركة ونسبة بطارية جوال المريض، عند توفرهما.
private struct InfoChips: View {
    let location: SharedLocation

    private var motionLabel: String? {
        switch location.motion {
        case "walking": "يمشي"
        case "automotive": "في مركبة"
        case "stationary": "ثابت"
        default: nil
        }
    }

    private var motionSymbol: String {
        switch location.motion {
        case "automotive": "car.fill"
        case "walking": "figure.walk"
        default: "figure.stand"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            if let motionLabel {
                Label(motionLabel, systemImage: motionSymbol)
            }
            if let battery = location.batteryLevel {
                Label("\(Int(battery * 100))٪", systemImage: "battery.25")
                    .foregroundStyle(battery <= 0.15 ? JorahColor.alert : JorahColor.textSecondary)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(JorahColor.textSecondary)
    }
}

/// تفعيل مشاركة موقع الشريك نفسه، ليتحقق النطاق الآمن من مرافقته للمريض عند خروجه معه.
private struct CompanionSharingCard: View {
    let patientName: String
    let isSharing: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        FormCard(title: "مرافقة \(patientName)", symbolName: "figure.2.and.child.holdinghands", tint: JorahColor.tint) {
            Toggle(isOn: Binding(get: { isSharing }, set: onToggle)) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("شارك موقعي للتحقق من المرافقة")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("إن كنت معه عند خروجه من النطاق الآمن، لن تصل طوارئ كاذبة للعائلة. يعمل في الخلفية بموافقتك.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)
        }
    }
}

// MARK: - التنبيهات

private struct AlertsCard: View {
    let alerts: [LocationAlert]
    let onOpen: (LocationAlert) -> Void

    var body: some View {
        FormCard(title: "تنبيهات الخروج والعودة", symbolName: "bell.badge.waveform.fill", tint: JorahColor.warning) {
            if alerts.isEmpty {
                Text("لا توجد تنبيهات بعد. سيظهر هنا كل خروج من النطاق الآمن فور حدوثه.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                ForEach(Array(alerts.enumerated()), id: \.element.id) { index, alert in
                    let display = Self.display(for: alert)
                    HStack(spacing: 12) {
                        Image(systemName: display.symbol)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(display.tint, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(display.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text(alert.date, format: .dateTime.weekday(.abbreviated).day().month().hour().minute())
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer()
                        IconButton(symbolName: "map", label: "فتح الموقع على الخريطة", tint: JorahColor.appointment) {
                            onOpen(alert)
                        }
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    if index < alerts.count - 1 { FormDivider() }
                }
            }
        }
    }

    private static func display(for alert: LocationAlert) -> (symbol: String, title: String, tint: Color) {
        switch alert.kind {
        case .exit: ("figure.walk.departure", "خروج من النطاق", JorahColor.alert)
        case .returned: ("figure.walk.arrival", "عودة إلى النطاق", JorahColor.success)
        case .accompanied: ("figure.2.and.child.holdinghands", "خرج برفقة \(alert.companionName ?? "أحد أفراد العائلة")", JorahColor.tint)
        case .caution: ("eye.trianglebadge.exclamationmark", "ابتعد قليلاً عن المنزل", JorahColor.warning)
        case .emergency: ("exclamationmark.triangle.fill", "طوارئ: خارج النطاق بمفرده", JorahColor.alert)
        }
    }
}

// MARK: - نافذة الربط

/// نافذة وسطية يدخل فيها شريك الرعاية رمز الربط الظاهر على هاتف المريض.
struct JoinPatientWindow: View {
    let followerUID: String?
    let followerName: String
    /// بريد حساب الشريك ليُسجَّل مع الربط فيتعرف عليه المريض كمن دعاه (إن فوّض الشريك بإظهاره).
    let followerEmail: String?
    /// رمز وصل جاهزاً من رابط دعوة؛ يُتحقق منه تلقائياً عند الظهور.
    private let initialCode: String
    let onLinked: (LinkedPatient) -> Void
    let onDismiss: () -> Void

    @Environment(LocationShareService.self) private var share: LocationShareService?

    @State private var code: String
    @State private var isResolving = false
    @State private var isShowingQRScanner = false
    /// رمز تحقّقنا منه من السحاب؛ عند وجوده تُعرض شاشة المشاركة والتفويض بدل إدخال الرمز.
    @State private var resolvedInvite: ResolvedInvite?
    @State private var errorMessage: String?

    /// `initialCode` يأتي من رابط دعوة فتح التطبيق (مسح QR بكاميرا iPhone).
    init(followerUID: String?, followerName: String, followerEmail: String? = nil, initialCode: String = "", onLinked: @escaping (LinkedPatient) -> Void, onDismiss: @escaping () -> Void) {
        self.followerUID = followerUID
        self.followerName = followerName
        self.followerEmail = followerEmail
        self.onLinked = onLinked
        self.onDismiss = onDismiss
        self.initialCode = initialCode
        _code = State(initialValue: initialCode)
    }

    private var canLink: Bool {
        InviteCode.code(fromScanned: code) != nil && !isResolving
    }

    var body: some View {
        codeEntry
        .animation(.easeInOut(duration: 0.25), value: resolvedInvite?.id)
        .fullScreenCover(isPresented: $isShowingQRScanner) {
            scannerCover
        }
        .fullScreenCover(item: $resolvedInvite) { invite in
            ShareAuthorizationPage(
                invite: invite,
                followerName: followerName,
                followerEmail: followerEmail,
                onConfirm: { displayName, shareEmail in
                    await confirmLink(invite, displayName: displayName, shareEmail: shareEmail)
                },
                onBack: { resolvedInvite = nil },
                onDismiss: onDismiss
            )
        }
        // رمز وصل جاهزاً من رابط الدعوة: يُتحقق منه مباشرة فتظهر شاشة المشاركة والتفويض دون خطوة إضافية.
        .task {
            guard !initialCode.isEmpty, canLink, resolvedInvite == nil else { return }
            await resolve()
        }
    }

    /// خطوة إدخال الرمز: المسح بالكاميرا أو الكتابة اليدوية.
    private var codeEntry: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "الانضمام كشريك رعاية", onCancel: onDismiss)

            VStack(spacing: 14) {
                Text("امسح رمز الدعوة الذي يعرضه المريض، أو الصق رابط الدعوة/الرمز هنا. الرابط صالح لعشر دقائق ولمرة واحدة.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if QRScannerView.isSupported {
                    Button {
                        errorMessage = nil
                        isShowingQRScanner = true
                    } label: {
                        Label("مسح رمز QR بالكاميرا", systemImage: "qrcode.viewfinder")
                            .font(.headline)
                            .foregroundStyle(JorahColor.success)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(JorahColor.success.opacity(0.12), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }

                TextField("الصق رابط الدعوة أو الرمز", text: $code)
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .foregroundStyle(JorahColor.textPrimary)
                    .frame(height: 52)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    .onChange(of: code) { _, newValue in
                        if let parsed = InviteCode.code(fromScanned: newValue) {
                            if parsed != newValue { code = parsed }
                        } else {
                            let cleaned = String(newValue.filter {
                                let value = $0.unicodeScalars.first?.value ?? 0
                                return (48...57).contains(value)
                                    || (65...90).contains(value)
                                    || (97...122).contains(value)
                                    || value == 45
                                    || value == 95
                            }.prefix(43))
                            if cleaned != newValue { code = cleaned }
                        }
                        errorMessage = nil
                    }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.alert)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                PrimaryButton(title: isResolving ? "جارٍ التحقق من الرمز…" : "متابعة", symbolName: "checkmark.shield", tint: JorahColor.success) {
                    Task { await resolve() }
                }
                .disabled(!canLink)

                Text("قبل إتمام الربط تظهر شاشة المشاركة والتفويض: ما سيُشارك معك من بيانات المريض، وما يراه عنك، وموافقتك.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }

    /// يتحقق من الرمز في السحاب دون تسجيل أي ربط، ثم ينتقل إلى شاشة المشاركة والتفويض.
    private func resolve() async {
        guard let share else {
            errorMessage = LocationShareService.LinkError.unavailable.errorDescription
            return
        }
        isResolving = true
        defer { isResolving = false }
        do {
            guard let normalized = InviteCode.code(fromScanned: code) else {
                errorMessage = LocationShareService.LinkError.notFound.errorDescription
                return
            }
            resolvedInvite = try await share.resolveInvite(code: normalized, followerUID: followerUID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// صفحة الكاميرا مستقلة؛ بعد القراءة يُتحقق من الدعوة ثم تظهر شاشة التفويض قبل الربط.
    private var scannerCover: some View {
        QRInviteScannerPage(
            onCodeRead: { scannedCode in
                code = scannedCode
                isShowingQRScanner = false
                Task { await resolve() }
            },
            onDismiss: { isShowingQRScanner = false }
        )
    }

    /// يُتمّ الربط بعد موافقة الشريك؛ يعيد رسالة خطأ عند الفشل أو لا شيء عند النجاح.
    private func confirmLink(_ invite: ResolvedInvite, displayName: String, shareEmail: Bool) async -> String? {
        guard let share else { return LocationShareService.LinkError.unavailable.errorDescription }
        do {
            let patient = try await share.link(invite, followerUID: followerUID, followerName: displayName, followerEmail: shareEmail ? followerEmail : nil)
            onLinked(patient)
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        PatientLocationView(
            patient: LinkedPatient(uid: "preview", name: "عبدالله", code: "ABC123", linkedAt: .now),
            onUnlink: {}
        )
    }
    .environment(LocationShareService())
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

/// سجل الأحداث الموحّد: أحداث العائلة (جرعات، توثيق، رسائل، ملاحظات) وحركات الخروج والدخول من النطاق الآمن
/// في جدول زمني واحد، الأحدث أولاً.
private struct EventsTimelineCard: View {
    let events: [CareFeedEvent]
    let alerts: [LocationAlert]
    let composer: CareFeedComposer?

    @Environment(\.openInMaps) private var openInMaps

    private struct Entry: Identifiable {
        let id: String
        let date: Date
        let symbolName: String
        let tint: Color
        let text: String
        let alert: LocationAlert?
    }

    private var entries: [Entry] {
        let feed = events.prefix(40).map { event in
            Entry(id: "f.\(event.id)", date: event.date, symbolName: event.kind.symbolName, tint: tint(for: event.kind), text: event.headline, alert: nil)
        }
        let zone = alerts.prefix(20).map { alert in
            Entry(id: "a.\(alert.id)", date: alert.date, symbolName: symbol(for: alert.kind), tint: alert.kind.isOutside ? JorahColor.alert : JorahColor.success, text: title(for: alert), alert: alert)
        }
        return (feed + zone).sorted { $0.date > $1.date }
    }

    var body: some View {
        FormCard(title: "سجل الأحداث والإشعارات", symbolName: "list.bullet.rectangle.portrait.fill", tint: JorahColor.tint) {
            if entries.isEmpty {
                Text("لا أحداث بعد. يظهر هنا كل تأكيد جرعة أو رسالة أو خروج من النطاق الآمن لحظياً.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            ForEach(Array(entries.prefix(40).enumerated()), id: \.element.id) { index, entry in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: entry.symbolName)
                        .font(.body)
                        .foregroundStyle(entry.tint)
                        .frame(width: 24)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.text)
                            .font(.subheadline)
                            .foregroundStyle(JorahColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(entry.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ar"))))
                            .font(.caption2)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                    if let alert = entry.alert {
                        Button {
                            openInMaps(.show(latitude: alert.point.latitude, longitude: alert.point.longitude, label: "موقع \(alert.patientName)"))
                        } label: {
                            Image(systemName: "map")
                                .font(.body)
                                .foregroundStyle(JorahColor.appointment)
                                .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel("عرض الموقع على الخريطة")
                    }
                }
                .padding(.vertical, 6)
                if index < min(entries.count, 40) - 1 { FormDivider() }
            }
        }
    }

    private func tint(for kind: CareFeedKind) -> Color {
        switch kind {
        case .doseTaken, .photoProof: JorahColor.success
        case .voiceDrop, .voiceReminder: JorahColor.appointment
        case .helpRequest, .voiceMessage, .familyPlan, .agentAlert, .textCard: Color(hex: 0x6B4E9E)
        case .appointmentClaim: JorahColor.tint
        case .note: JorahColor.warning
        }
    }

    private func symbol(for kind: ZoneEvent.Kind) -> String {
        switch kind {
        case .exit: "figure.walk.departure"
        case .returned: "house.fill"
        case .accompanied: "figure.2.and.child.holdinghands"
        case .caution: "eye.trianglebadge.exclamationmark"
        case .emergency: "exclamationmark.triangle.fill"
        }
    }

    private func title(for alert: LocationAlert) -> String {
        switch alert.kind {
        case .exit: "خرج \(alert.patientName) من النطاق الآمن"
        case .returned: "عاد \(alert.patientName) إلى المنزل"
        case .accompanied: "خرج \(alert.patientName) برفقة \(alert.companionName ?? "أحد أفراد العائلة")"
        case .caution: "ابتعد \(alert.patientName) قليلاً عن المنزل"
        case .emergency: "🚨 \(alert.patientName) خارج النطاق بمفرده" + (alert.reason.map { " · \($0)" } ?? "")
        }
    }
}

/// سطر تحت الخريطة يوضح أن المنزل مثبّت من هاتف المريض وكم يبعد عنه الآن، أو أنه لم يُحدَّد بعد.
private struct HomePinStatusRow: View {
    let patientName: String
    let zone: SharedZone?
    let location: SharedLocation?

    private var distanceText: String? {
        guard let zone, let location else { return nil }
        let meters = zone.center.location.distance(from: location.point.location)
        let measurement = Measurement(value: meters, unit: UnitLength.meters)
        let display = meters >= 1000 ? measurement.converted(to: .kilometers) : measurement
        return display.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(Locale(identifier: "ar")))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: zone == nil ? "house.slash" : "house.fill")
                .font(.body)
                .foregroundStyle(zone == nil ? JorahColor.warning : JorahColor.primary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                if zone != nil {
                    Text("منزل \(patientName) مثبّت على الخريطة")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(distanceText.map { "يبعد عنه الآن \($0). المنزل لا يتغير بتنقّله؛ يُعدَّل فقط من إعدادات النطاق الآمن على هاتفه." }
                         ?? "المنزل لا يتغير بتنقّله؛ يُعدَّل فقط من إعدادات النطاق الآمن على هاتفه.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("لم يُحدَّد منزل \(patientName) بعد")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("ثبّت موقع المنزل من هاتفه: ملفي ← النطاق الآمن ← «استخدام موقعي الحالي» وهو في البيت. بعدها يظهر المنزل ثابتاً هنا مع طوقي الأمان.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}
