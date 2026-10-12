import SwiftUI
import MapKit
import CoreLocation

/// شاشة النطاق الآمن: تحديد المركز على الخريطة ونصف القطر، الصلاحيات، المراقب الصحي، وسجل الخروج.
struct SafeZoneSettingsView: View {
    let monitor: SafeZoneMonitor
    let caregiverPhone: String
    let caregiverName: String

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var draftCenter: GeoPoint?
    @State private var radius: Double = 200
    @State private var isEnabled = false
    @State private var didLoad = false
    @State private var infoMessage: String?

    private var canSave: Bool { draftCenter != nil }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    SafeZoneMap(
                        cameraPosition: $cameraPosition,
                        center: draftCenter,
                        radius: radius,
                        isOutside: monitor.isOutside
                    ) { point in
                        withAnimation(.spring(duration: 0.3)) { draftCenter = point }
                    }

                    FormCard(title: "حدود النطاق", symbolName: "location.circle.fill", tint: JorahColor.success) {
                        HStack(spacing: 10) {
                            Image(systemName: "ruler")
                                .font(.body)
                                .foregroundStyle(JorahColor.textSecondary)
                                .frame(width: 24)
                            Text("نصف القطر")
                                .font(.body)
                                .foregroundStyle(JorahColor.textPrimary)
                            Spacer()
                            Text(radiusText)
                                .font(.body.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(JorahColor.success)
                        }
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        Slider(value: $radius, in: 100...2000, step: 50)
                            .tint(JorahColor.success)
                        Text("مثال: ٢٠٠ متر تغطي المنزل والشارع، و١٠٠٠ متر تغطي الحي.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)

                        FormDivider()

                        Button {
                            useCurrentLocation()
                        } label: {
                            Label("استخدام موقعي الحالي كمركز", systemImage: "location.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.tint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)

                        FormDivider()

                        Toggle(isOn: $isEnabled) {
                            HStack(spacing: 10) {
                                Image(systemName: "sensor.tag.radiowaves.forward.fill")
                                    .font(.body)
                                    .foregroundStyle(JorahColor.alert)
                                    .frame(width: 24)
                                Text("تفعيل مراقبة الخروج من النطاق")
                                    .font(.body)
                                    .foregroundStyle(JorahColor.textPrimary)
                            }
                        }
                        .tint(JorahColor.success)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                    }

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
                        Text("عند الخروج من النطاق: يصل المريض إشعار صاخب، وتُفتح رسالة جاهزة بموقعه ورابط الخريطة إلى هذا الرقم، ويُسجَّل الحدث هنا.")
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
                    PrimaryButton(title: "حفظ النطاق الآمن", symbolName: "checkmark.shield.fill", tint: JorahColor.success, height: 54, cornerRadius: 16) {
                        save()
                    }
                    .disabled(!canSave)
                    if !canSave {
                        Label("حدد مركز النطاق أولاً: اضغط على الخريطة أو «استخدام موقعي الحالي».", systemImage: "info.circle")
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
                withAnimation(.spring(duration: 0.3)) {
                    draftCenter = location
                    cameraPosition = .region(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: radius * 4, longitudinalMeters: radius * 4))
                }
            }
        }
        .navigationTitle("النطاق الآمن")
        .toolbarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .alert("معلومة", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(infoMessage ?? "")
        }
        .tint(JorahColor.tint)
    }

    private var radiusText: String {
        radius >= 1000 ? String(format: "%.1f كم", radius / 1000) : "\(Int(radius)) م"
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        monitor.requestAuthorization()
        monitor.startLocationPreview()
        if let zone = monitor.zone {
            draftCenter = zone.center
            radius = zone.radius
            isEnabled = zone.isEnabled
            cameraPosition = .region(MKCoordinateRegion(center: zone.center.coordinate, latitudinalMeters: zone.radius * 4, longitudinalMeters: zone.radius * 4))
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
        withAnimation(.spring(duration: 0.3)) {
            draftCenter = current
            cameraPosition = .region(MKCoordinateRegion(center: current.coordinate, latitudinalMeters: radius * 4, longitudinalMeters: radius * 4))
        }
    }

    private func save() {
        guard let draftCenter else { return }
        monitor.caregiverPhone = caregiverPhone
        monitor.saveZone(SafeZone(center: draftCenter, radius: radius, isEnabled: isEnabled))
        if isEnabled && !monitor.hasAlwaysAuthorization {
            infoMessage = "حُفظ النطاق. لرصد الخروج والتطبيق مغلق، اختر «السماح دائماً» للموقع من الإعدادات."
        } else {
            infoMessage = isEnabled ? "حُفظ النطاق وبدأت المراقبة." : "حُفظ النطاق والمراقبة متوقفة."
        }
    }
}

// MARK: - الخريطة

/// خريطة تفاعلية: مركز النطاق كدبوس منزل ودائرة بنصف القطر، والنقر يحدد المركز.
private struct SafeZoneMap: View {
    @Binding var cameraPosition: MapCameraPosition
    let center: GeoPoint?
    let radius: Double
    let isOutside: Bool
    let onPick: (GeoPoint) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    UserAnnotation()
                    if let center {
                        MapCircle(center: center.coordinate, radius: radius)
                            .foregroundStyle((isOutside ? JorahColor.alert : JorahColor.success).opacity(0.18))
                            .stroke(isOutside ? JorahColor.alert : JorahColor.success, lineWidth: 2)
                        Annotation("مركز النطاق", coordinate: center.coordinate) {
                            Image(systemName: "house.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(JorahColor.success, in: Circle())
                                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        }
                    }
                }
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

            Label(center == nil ? "اضغط على الخريطة لتحديد مركز النطاق (المنزل عادةً)." : "اضغط في مكان آخر لتغيير المركز.", systemImage: "hand.tap")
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

    @Environment(\.openURL) private var openURL

    var body: some View {
        FormCard(title: "سجل الخروج والعودة", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning) {
            if events.isEmpty {
                Text("لا توجد أحداث بعد. سيظهر هنا كل خروج من النطاق مع الوقت والموقع.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                ForEach(Array(events.prefix(10).enumerated()), id: \.element.id) { index, event in
                    HStack(spacing: 12) {
                        Image(systemName: event.kind == .exit ? "figure.walk.departure" : "figure.walk.arrival")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(event.kind == .exit ? JorahColor.alert : JorahColor.success, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.kind == .exit ? "خروج من النطاق" : "عودة إلى النطاق")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            HStack(spacing: 4) {
                                Text(event.date, format: .dateTime.weekday(.abbreviated).hour().minute())
                                if event.kind == .exit {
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
                            if let url = URL(string: event.point.mapsLink) { openURL(url) }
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
}

#Preview {
    NavigationStack {
        SafeZoneSettingsView(monitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard), caregiverPhone: "0551234567", caregiverName: "خالد")
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
