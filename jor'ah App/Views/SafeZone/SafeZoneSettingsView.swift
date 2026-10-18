import SwiftUI
import MapKit
import CoreLocation
import PhotosUI

/// شاشة النطاق الآمن: الأطواق الثلاثة على الخريطة، شبكة واي فاي المنزل، رسالة العودة الصوتية وصورته،
/// الصلاحيات، المراقب الصحي، وسجل تغيّرات الحالة.
struct SafeZoneSettingsView: View {
    let monitor: SafeZoneMonitor
    let caregiverPhone: String
    let caregiverName: String
    let mediaStore: ReturnHomeMediaStore

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var draftCenter: GeoPoint?
    @State private var greenRadius: Double = 100
    @State private var redRadius: Double = 350
    @State private var graceMinutes: Double = 3
    @State private var homeWiFiSSID: String?
    @State private var isEnabled = false
    @State private var didLoad = false
    @State private var infoMessage: String?
    @State private var isCheckingWiFi = false
    @State private var photoSelection: PhotosPickerItem?
    /// البحث عن عنوان المنزل الجديد بالنص.
    @State private var addressQuery = ""
    @State private var isSearchingAddress = false
    /// العنوان النصي للمركز الحالي (تحويل عكسي للعرض فقط).
    @State private var centerAddress: String?
    @State private var isConfirmingHomeChange = false

    private var canSave: Bool { draftCenter != nil }

    /// هل يختلف المركز المختار عن منزل محفوظ سابقاً (بأكثر من ٥٠ متراً)؟
    private var isHomeChanged: Bool {
        guard let saved = monitor.zone?.center, let draft = draftCenter else { return false }
        return saved.location.distance(from: draft.location) > 50
    }


    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    SafeZoneMap(
                        cameraPosition: $cameraPosition,
                        center: draftCenter,
                        greenRadius: greenRadius,
                        redRadius: redRadius,
                        zoneState: monitor.zoneState
                    ) { point in
                        withAnimation(.spring(duration: 0.3)) { draftCenter = point }
                    }

                    homeLocationCard
                    radiiCard

                    homeWiFiCard
                    returnHomeMediaCard

                    PermissionCard(monitor: monitor)

                    FormCard(title: "المراقب الصحي", symbolName: "person.badge.shield.checkmark.fill", tint: JorahColor.appointment) {
                        HStack(spacing: 12) {
                            CaregiverAvatar(initial: String(caregiverName.prefix(1)), isActive: !caregiverPhone.isEmpty, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(caregiverName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text(caregiverPhone.isEmpty ? "لا يوجد رقم. أضف رقم مقدم الرعاية من الملف الطبي أو شركاء الرعاية." : caregiverPhone)
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(caregiverPhone.isEmpty ? JorahColor.alert : JorahColor.textSecondary)
                            }
                            Spacer()
                        }
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        Text("عند الطوارئ: يصل المريض إشعار، ويُرسل موقعه تلقائياً إلى شركاء الرعاية المرتبطين، وتُفتح رسالة جاهزة بموقعه إلى هذا الرقم، ويُسجَّل الحدث هنا.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                    }

                    EventsCard(events: monitor.events, onClear: { monitor.clearEvents() })
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    PrimaryButton(title: isHomeChanged ? "حفظ موقع المنزل الجديد" : "حفظ النطاق الآمن", symbolName: "checkmark.shield.fill", tint: JorahColor.success, height: 54, cornerRadius: 16) {
                        if isHomeChanged { isConfirmingHomeChange = true } else { save() }
                    }

                    .disabled(!canSave)
                    if !canSave {
                        Label("حدد موقع المنزل أولاً: اضغط على الخريطة أو «استخدام موقعي كمركز».", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            // عند توفر الموقع لأول مرة ولم يُحدَّد مركز بعد، يُستخدم تلقائياً ليصبح الحفظ متاحاً.
            .onChange(of: monitor.currentLocation) { _, location in
                guard draftCenter == nil, monitor.zone == nil, let location else { return }
                let region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: greenRadius * 4, longitudinalMeters: greenRadius * 4)
                withAnimation(.spring(duration: 0.3)) {
                    draftCenter = location
                    cameraPosition = .region(region)
                }
            }
        }
        .navigationTitle("النطاق الآمن")
        .toolbarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onChange(of: photoSelection) {
            guard let photoSelection else { return }
            Task {
                if let data = await ProfileImageLoader.thumbnailData(from: photoSelection, maxSize: 640) {
                    mediaStore.saveHomePhoto(data)
                }
            }
        }
        .alert("تغيير موقع المنزل؟", isPresented: $isConfirmingHomeChange) {
            Button("نعم، هذا هو المنزل الجديد", role: .destructive) { save() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيصبح الموقع المختار هو منزل المريض الثابت الذي تُقاس منه كل تنبيهات النطاق الآمن، ويظهر لشركاء الرعاية على الخريطة.")
        }
        .alert("معلومة", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {

            Button("حسناً", role: .cancel) {}
        } message: {
            Text(infoMessage ?? "")
        }
        .tint(JorahColor.tint)
    }

    // MARK: - البطاقات

    /// موقع المنزل الثابت: مركز النطاق الآمن لا يتغير بتنقّل المريض، ويُبدَّل فقط باختيار موقع جديد هنا ثم الحفظ.
    private var homeLocationCard: some View {
        FormCard(title: "موقع المنزل الثابت", symbolName: "house.fill", tint: JorahColor.primary) {
            Text("مركز النطاق الآمن هو منزل المريض الثابت. لا يتغير بتنقّله، ولا يتغير إلا إذا اخترت موقعاً جديداً هنا وحفظته.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            FormDivider()
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: monitor.zone == nil ? "house.slash" : "mappin.and.ellipse")
                    .foregroundStyle(monitor.zone == nil ? JorahColor.warning : JorahColor.success)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(monitor.zone == nil ? "لم يُحدَّد المنزل بعد" : "المنزل المحفوظ")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(centerAddress ?? (draftCenter.map { String(format: "%.5f، %.5f", $0.latitude, $0.longitude) } ?? "اختر الموقع بإحدى الطرق أدناه"))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            if isHomeChanged {
                HStack(spacing: 8) {
                    Label("سيُغيَّر موقع المنزل عند الحفظ", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.warning)
                    Spacer()
                    Button("تراجع") {
                        guard let saved = monitor.zone?.center else { return }
                        withAnimation(.spring(duration: 0.3)) {
                            draftCenter = saved
                            cameraPosition = .region(MKCoordinateRegion(center: saved.coordinate, latitudinalMeters: greenRadius * 4, longitudinalMeters: greenRadius * 4))
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.tint)
                    .buttonStyle(.pressable)
                }
                .padding(10)
                .background(JorahColor.warning.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            FormDivider()
            Text("تغيير الموقع")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.textSecondary)

            Button(action: useCurrentLocation) {
                Label("أنا في المنزل الآن: استخدام موقعي", systemImage: "location.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)

            HStack(spacing: 8) {
                IconTextField(symbolName: "magnifyingglass", placeholder: "أو ابحث بعنوان المنزل (الحي، الشارع، المدينة)", text: $addressQuery)
                    .adaptiveTextDirection(for: addressQuery)
                    .onSubmit { searchAddress() }
                Button(action: searchAddress) {
                    Group {
                        if isSearchingAddress { ProgressView().tint(.white) } else { Image(systemName: "arrow.left") }
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(JorahColor.primary, in: Circle())
                }
                .buttonStyle(.pressable)
                .disabled(addressQuery.trimmingCharacters(in: .whitespaces).isEmpty || isSearchingAddress)
                .accessibilityLabel("بحث عن العنوان")
            }

            Label("أو انقر على الخريطة أعلاه لتحديد موقع المنزل بدقة.", systemImage: "hand.tap")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 4)
        }
        .task(id: draftCenter) { await reverseGeocodeCenter() }
    }

    private var radiiCard: some View {

        FormCard(title: "حدود النطاق", symbolName: "location.circle.fill", tint: JorahColor.success) {
            radiusRow(title: "الطوق الأخضر (المنزل)", value: greenRadius, tint: JorahColor.success)
            Slider(value: Binding(get: { greenRadius }, set: { newValue in
                greenRadius = newValue
                redRadius = max(redRadius, newValue + 100)
            }), in: 50...500, step: 25)
                .tint(JorahColor.success)
            Text("داخله لا توجد أي مراقبة؛ أقصى توفير للبطارية.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)

            FormDivider()

            radiusRow(title: "الطوق الأحمر (الطوارئ)", value: redRadius, tint: JorahColor.alert)
            Slider(value: $redRadius, in: (greenRadius + 100)...3000, step: 50)
                .tint(JorahColor.alert)
            Text("تجاوزه نهاراً بمفرده، أو الخروج ليلاً، أو ركوب مركبة بمفرده = طوارئ فورية. بينهما «الطوق الأصفر»: مراقبة صامتة بمهلة سماح.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)

            FormDivider()

            HStack(spacing: 10) {
                Image(systemName: "hourglass")
                    .font(.body)
                    .foregroundStyle(JorahColor.warning)
                    .frame(width: 24)
                Text("مهلة السماح نهاراً")
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                Text("\(Int(graceMinutes)) دقائق")
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.warning)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            Slider(value: $graceMinutes, in: 1...10, step: 1)
                .tint(JorahColor.warning)
            Text("الوقت المسموح به في الطوق الأصفر نهاراً قبل اعتبار الابتعاد المستمر طوارئ؛ لا مهلة ليلاً.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)

            FormDivider()

            Toggle(isOn: $isEnabled) {

                HStack(spacing: 10) {
                    Image(systemName: "sensor.tag.radiowaves.forward.fill")
                        .font(.body)
                        .foregroundStyle(JorahColor.alert)
                        .frame(width: 24)
                    Text("تفعيل مراقبة النطاق الآمن")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)
        }
    }

    private func radiusRow(title: String, value: Double, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "ruler")
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            Text(Self.radiusText(value))
                .font(.body.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }

    private var homeWiFiCard: some View {
        FormCard(title: "واي فاي المنزل", symbolName: "wifi", tint: JorahColor.tint) {
            if let homeWiFiSSID {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(JorahColor.success)
                    Text(homeWiFiSSID)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                    Button("إزالة") { self.homeWiFiSSID = nil }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.alert)
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
            } else {
                Text("احفظ اسم شبكة المنزل لتجاهل قفزات GPS الخاطئة بينما المريض متصل بها فعلياً داخل البيت.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: saveCurrentWiFi) {
                Label(isCheckingWiFi ? "جارٍ القراءة…" : "احفظ شبكة الواي فاي الحالية", systemImage: "wifi.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .disabled(isCheckingWiFi)
        }
    }

    private var returnHomeMediaCard: some View {
        FormCard(title: "شاشة العودة إلى المنزل", symbolName: "house.and.flag.fill", tint: JorahColor.warning) {
            Text("تظهر للمريض عند الطوارئ: صورة المنزل ورسالة طمأنة بصوتك تُشغَّل تلقائياً.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            PhotosPicker(selection: $photoSelection, matching: .images) {
                HStack(spacing: 12) {
                    homePhotoThumbnail
                    Text(mediaStore.homePhotoData == nil ? "إضافة صورة المنزل" : "تغيير صورة المنزل")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                    Spacer()
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)

            FormDivider()

            HStack(spacing: 12) {
                Image(systemName: mediaStore.hasRecording ? "waveform.circle.fill" : "mic.circle")
                    .font(.title2)
                    .foregroundStyle(mediaStore.hasRecording ? JorahColor.success : JorahColor.textSecondary)
                Text(mediaStore.hasRecording ? "رسالة مسجَّلة" : "لا توجد رسالة مسجَّلة؛ سيُنطق نص افتراضي بدلاً منها.")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            HStack(spacing: 10) {
                Button(action: toggleRecording) {
                    Label(mediaStore.isRecording ? "إيقاف التسجيل" : "تسجيل رسالة جديدة", systemImage: mediaStore.isRecording ? "stop.circle.fill" : "mic.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.pressable)
                .foregroundStyle(.white)
                .background(mediaStore.isRecording ? JorahColor.alert : JorahColor.tint, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

                if mediaStore.hasRecording {
                    Button(action: togglePlayback) {
                        Image(systemName: mediaStore.isPlaying ? "stop.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                            .frame(width: 44, height: 44)
                            .background(Color.primary.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    @ViewBuilder
    private var homePhotoThumbnail: some View {
        if let data = mediaStore.homePhotoData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.08))
                .frame(width: 44, height: 44)
                .overlay(Image(systemName: "house").foregroundStyle(JorahColor.textSecondary))
        }
    }

    private static func radiusText(_ value: Double) -> String {
        value >= 1000 ? String(format: "%.1f كم", value / 1000) : "\(Int(value)) م"
    }

    // MARK: - الإجراءات

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        monitor.requestAuthorization()
        monitor.startLocationPreview()
        if let zone = monitor.zone {
            draftCenter = zone.center
            greenRadius = zone.radius
            redRadius = zone.redRadius
            graceMinutes = zone.graceMinutes
            homeWiFiSSID = zone.homeWiFiSSID
            isEnabled = zone.isEnabled
            let region = MKCoordinateRegion(center: zone.center.coordinate, latitudinalMeters: zone.radius * 4, longitudinalMeters: zone.radius * 4)
            cameraPosition = .region(region)
        } else if let current = monitor.currentLocation {
            cameraPosition = .region(MKCoordinateRegion(center: current.coordinate, latitudinalMeters: 1200, longitudinalMeters: 1200))
        } else {
            cameraPosition = .userLocation(fallback: .automatic)
        }
    }

    private func useCurrentLocation() {
        guard let current = monitor.currentLocation else {
            infoMessage = monitor.hasAnyAuthorization
                ? "جارٍ تحديد موقعك، حاول بعد لحظات."
                : "اسمح بالوصول إلى الموقع أولاً من بطاقة الصلاحيات."
            return
        }
        let region = MKCoordinateRegion(center: current.coordinate, latitudinalMeters: greenRadius * 4, longitudinalMeters: greenRadius * 4)
        withAnimation(.spring(duration: 0.3)) {
            draftCenter = current
            cameraPosition = .region(region)
        }
    }

    /// يحوّل العنوان المكتوب إلى موقع ويجعله مركز المنزل الجديد (بانتظار الحفظ).
    private func searchAddress() {
        let query = addressQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        isSearchingAddress = true
        Task {
            defer { isSearchingAddress = false }
            let placemarks = (try? await CLGeocoder().geocodeAddressString(query, in: nil, preferredLocale: Locale(identifier: "ar"))) ?? []
            guard let coordinate = placemarks.first?.location?.coordinate else {
                infoMessage = "لم يُعثر على هذا العنوان. جرّب صيغة أوضح (الحي والمدينة) أو انقر على الخريطة."
                return
            }
            let point = GeoPoint(latitude: coordinate.latitude, longitude: coordinate.longitude)
            withAnimation(.spring(duration: 0.3)) {
                draftCenter = point
                cameraPosition = .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: greenRadius * 4, longitudinalMeters: greenRadius * 4))
            }
        }
    }

    /// عنوان نصي مختصر للمركز الحالي، للعرض فقط.
    private func reverseGeocodeCenter() async {
        guard let draftCenter else {
            centerAddress = nil
            return
        }
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(draftCenter.location, preferredLocale: Locale(identifier: "ar")).first
        let parts = [placemark?.thoroughfare, placemark?.subLocality, placemark?.locality].compactMap { $0 }.filter { !$0.isEmpty }
        centerAddress = parts.isEmpty ? nil : parts.joined(separator: "، ")
    }

    private func saveCurrentWiFi() {

        isCheckingWiFi = true
        Task {
            let ssid = await HomeWiFiService.currentSSID()
            isCheckingWiFi = false
            if let ssid {
                homeWiFiSSID = ssid
            } else {
                infoMessage = "تعذّرت قراءة اسم الشبكة. تأكد أن الجهاز متصل بواي فاي المنزل فعلاً، وهذا لا يعمل على المحاكي."
            }
        }
    }

    private func toggleRecording() {
        if mediaStore.isRecording {
            mediaStore.stopRecording()
        } else {
            mediaStore.startRecording()
        }
    }

    private func togglePlayback() {
        if mediaStore.isPlaying {
            mediaStore.stopPlaying()
        } else {
            mediaStore.play()
        }
    }

    private func save() {
        guard let draftCenter else { return }
        monitor.caregiverPhone = caregiverPhone
        monitor.saveZone(SafeZone(
            center: draftCenter,
            radius: greenRadius,
            isEnabled: isEnabled,
            redRadius: redRadius,
            graceMinutes: graceMinutes,
            homeWiFiSSID: homeWiFiSSID
        ))
        if isEnabled && !monitor.hasAlwaysAuthorization {
            infoMessage = "حُفظ النطاق. لرصد الخروج والتطبيق مغلق، اختر «السماح دائماً» للموقع من الإعدادات."
        } else {
            infoMessage = isEnabled ? "حُفظ النطاق وبدأت المراقبة." : "حُفظ النطاق والمراقبة متوقفة."
        }
    }
}

// MARK: - الخريطة

/// خريطة تفاعلية: مركز النطاق كدبوس منزل ودائرتان بالأخضر والأحمر، والنقر يحدد المركز.
private struct SafeZoneMap: View {
    @Binding var cameraPosition: MapCameraPosition
    let center: GeoPoint?
    let greenRadius: Double
    let redRadius: Double
    let zoneState: PatientZoneState
    let onPick: (GeoPoint) -> Void

    private var tint: Color {
        switch zoneState {
        case .home: JorahColor.success
        case .accompanied: JorahColor.tint
        case .caution: JorahColor.warning
        case .emergency: JorahColor.alert
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    UserAnnotation()
                    if let center {
                        MapCircle(center: center.coordinate, radius: redRadius)
                            .foregroundStyle(.clear)
                            .stroke(JorahColor.alert.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        MapCircle(center: center.coordinate, radius: greenRadius)
                            .foregroundStyle(tint.opacity(0.18))
                            .stroke(tint, lineWidth: 2)
                        Annotation("المنزل", coordinate: center.coordinate) {
                            Image(systemName: "house.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(JorahColor.success, in: Circle())
                                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        }
                    }
                }
                // المحتوى الشرطي (if let center) داخل Map أحياناً لا يُرسم فعلياً رغم ظهوره في شجرة
                // العرض (خلل معروف في مطابقة MapKit لمحتوى Map الشرطي)؛ تغيير الهوية هنا يجبر
                // SwiftUI على إنشاء خريطة جديدة بالكامل فتُرسم الدوائر والعلامة من جديد بشكل صحيح.
                .id(center)
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }
                .onTapGesture { point in
                    if let coordinate = proxy.convert(point, from: .local) {
                        onPick(GeoPoint(coordinate))
                    }
                }
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            Label(
                center == nil
                    ? "اضغط على الخريطة لتحديد موقع المنزل، وهو مركز النطاق ووجهة العودة."
                    : "اضغط في مكان آخر لتغيير موقع المنزل. الدائرة الخضراء هي المنزل الآمن، والمتقطعة الحمراء حد الطوارئ.",
                systemImage: "hand.tap"
            )
            .font(.footnote)
            .foregroundStyle(JorahColor.textSecondary)
        }
    }
}

// MARK: - الصلاحيات والسجل

private struct PermissionCard: View {
    let monitor: SafeZoneMonitor

    private var statusText: (title: String, tint: Color) {
        switch monitor.authorizationStatus {
        case .authorizedAlways: ("مسموح دائماً، المراقبة تعمل في الخلفية", JorahColor.success)
        case .authorizedWhenInUse: ("مسموح أثناء الاستخدام فقط، اختر «دائماً» للخلفية", JorahColor.warning)
        case .denied, .restricted: ("مرفوض، فعّله من إعدادات النظام", JorahColor.alert)
        default: ("لم يُطلب بعد", JorahColor.textSecondary)
        }
    }

    var body: some View {
        FormCard(title: "صلاحية الموقع", symbolName: "location.fill.viewfinder", tint: statusText.tint) {
            Text(statusText.title)
                .font(.subheadline)
                .foregroundStyle(statusText.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: JorahMetrics.minTouchTarget)
            if !monitor.hasAlwaysAuthorization {
                PrimaryButton(title: monitor.hasAnyAuthorization ? "السماح دائماً" : "السماح بالوصول إلى الموقع", symbolName: "location", tint: JorahColor.tint, height: 48) {
                    monitor.requestAuthorization()
                }
            }
        }
    }
}

private struct EventsCard: View {
    let events: [ZoneEvent]
    let onClear: () -> Void

    @Environment(\.openInMaps) private var openInMaps

    var body: some View {
        FormCard(title: "سجل تغيّرات النطاق", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning) {
            if events.isEmpty {
                Text("لا توجد أحداث بعد. سيظهر هنا كل تغيّر في حالة النطاق مع الوقت والموقع.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                ForEach(Array(events.prefix(10).enumerated()), id: \.element.id) { index, event in
                    let display = Self.display(for: event.kind)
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
                            HStack(spacing: 4) {
                                Text(event.date, format: .dateTime.weekday(.abbreviated).hour().minute())
                                if event.kind == .emergency {
                                    Text("•")
                                    Text(event.wasCaregiverNotified ? "أُبلغ المراقب" : "لم تُرسل الرسالة")
                                        .foregroundStyle(event.wasCaregiverNotified ? JorahColor.success : JorahColor.warning)
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer()
                        IconButton(symbolName: "map", label: "فتح الموقع على الخريطة", tint: JorahColor.appointment) {
                            openInMaps(.show(latitude: event.point.latitude, longitude: event.point.longitude, label: "موقع المريض"))
                        }
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    if index < min(events.count, 10) - 1 { FormDivider() }
                }
                Button("مسح السجل", role: .destructive) { onClear() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.alert)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .padding(.top, 4)
            }
        }
    }

    private static func display(for kind: ZoneEvent.Kind) -> (symbol: String, title: String, tint: Color) {
        switch kind {
        case .exit: ("figure.walk.departure", "خروج من النطاق", JorahColor.alert)
        case .returned: ("figure.walk.arrival", "عودة إلى النطاق", JorahColor.success)
        case .accompanied: ("figure.2.and.child.holdinghands", "خرج برفقة أحد الأبناء", JorahColor.tint)
        case .caution: ("eye.trianglebadge.exclamationmark", "ابتعد قليلاً عن المنزل", JorahColor.warning)
        case .emergency: ("exclamationmark.triangle.fill", "طوارئ: تجاوز النطاق بمفرده", JorahColor.alert)
        }
    }
}

#Preview {
    NavigationStack {
        SafeZoneSettingsView(monitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard), caregiverPhone: "0551234567", caregiverName: "خالد", mediaStore: ReturnHomeMediaStore())
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
