import SwiftUI
import MapKit
import CoreLocation

/// شاشة «موقعي الآن»: تحدد موقع المستخدم الحالي على الخريطة مع العنوان والدقة،
/// وتتيح فتحه في خرائط Apple أو Google، ومشاركته، وإرساله فوراً إلى شركاء الرعاية.
struct MyLocationView: View {
    let monitor: SafeZoneMonitor
    /// معرّف الحساب السحابي؛ لازم لإرسال الموقع إلى شركاء الرعاية.
    let cloudUID: String?
    let userName: String

    @Environment(LocationShareService.self) private var share: LocationShareService?
    @Environment(\.openInMaps) private var openInMaps

    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var address: String?
    @State private var geocodedPoint: GeoPoint?
    @State private var isSending = false
    @State private var infoMessage: String?

    private var location: GeoPoint? { monitor.currentLocation }

    /// نص المشاركة: العنوان إن وُجد ورابط الخريطة.
    private var shareText: String {
        guard let location else { return "" }
        var lines = ["📍 موقعي الآن"]
        if let address { lines.append(address) }
        lines.append(MapsLauncher.shareLink(latitude: location.latitude, longitude: location.longitude, label: "موقع \(userName)"))
        lines.append("— من تطبيق جرعة")
        return lines.joined(separator: "\n")
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    MyLocationMap(location: location, accuracy: monitor.currentAccuracy, cameraPosition: $cameraPosition)

                    if monitor.hasAnyAuthorization {
                        LocationDetailsCard(
                            location: location,
                            accuracy: monitor.currentAccuracy,
                            date: monitor.currentLocationDate,
                            address: address,
                            isRefreshing: monitor.isRefreshing,
                            errorMessage: monitor.locationErrorMessage,
                            hasReducedAccuracy: monitor.hasReducedAccuracy,
                            onRefresh: { monitor.refreshLocation() },
                            onRecenter: recenter,
                            onImproveAccuracy: { monitor.requestFullAccuracy() }
                        )

                        if let location {
                            FormCard(title: "الإجراءات", symbolName: "square.and.arrow.up", tint: JorahColor.appointment) {
                                PrimaryButton(title: "فتح في الخرائط", symbolName: "map.fill", tint: JorahColor.appointment, height: 48) {
                                    openInMaps(.show(latitude: location.latitude, longitude: location.longitude, label: "موقع \(userName)"))
                                }

                                ShareLink(item: shareText) {
                                    Label("مشاركة موقعي", systemImage: "square.and.arrow.up")
                                        .font(.headline)
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 48)
                                        .background(
                                            RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                                                .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                                        )
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.pressable)
                                .padding(.top, 10)

                                FormDivider().padding(.vertical, 8)

                                PrimaryButton(
                                    title: isSending ? "جارٍ الإرسال…" : "إرسال موقعي لشركاء الرعاية الآن",
                                    symbolName: "dot.radiowaves.left.and.right",
                                    tint: JorahColor.success,
                                    height: 48
                                ) {
                                    sendToCaregivers(location)
                                }
                                .disabled(isSending)

                                Text(sendHint)
                                    .font(.footnote)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, 6)
                            }
                        }
                    } else {
                        LocationPermissionCard(status: monitor.authorizationStatus) {
                            monitor.requestAuthorization()
                        }
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("موقعي الآن")
        .toolbarTitleDisplayMode(.inline)
        .onAppear {
            monitor.requestAuthorization()
            monitor.startLocationPreview()
            // قراءة فورية عند الفتح حتى لا تبقى الشاشة على «جارٍ تحديد موقعك» إن كان الجهاز ثابتاً.
            if monitor.hasAnyAuthorization { monitor.refreshLocation() }
        }
        .onDisappear { monitor.stopLocationPreview() }
        .onChange(of: monitor.authorizationStatus) {
            if monitor.hasAnyAuthorization { monitor.startLocationPreview() }
        }
        // أول موقع يصل يوجّه الكاميرا إليه، ويُعاد تحويل الإحداثيات إلى عنوان عند التحرك ٣٠ متراً.
        .task(id: location) {
            guard let location else { return }
            if geocodedPoint == nil { recenter() }
            await reverseGeocodeIfNeeded(location)
        }
        .alert("معلومة", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(infoMessage ?? "")
        }
        .tint(JorahColor.tint)
    }

    private var sendHint: String {
        guard share?.isAvailable == true else { return "الإرسال السحابي غير متاح حالياً على هذا الجهاز." }
        guard cloudUID != nil else { return "سجّل الدخول بحساب Google أو Apple أو البريد ليصل موقعك إلى شركائك." }
        return "يصل موقعك فوراً إلى كل شريك ربط حسابه برمزك، حتى لو كانت المشاركة التلقائية متوقفة."
    }

    private func recenter() {
        guard let location else { return }
        withAnimation(.spring(duration: 0.4)) {
            cameraPosition = .region(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 600, longitudinalMeters: 600))
        }
    }

    /// يحوّل الإحداثيات إلى عنوان مقروء بالعربية، فقط عند التحرك مسافة كافية لتوفير الطلبات.
    private func reverseGeocodeIfNeeded(_ point: GeoPoint) async {
        if let geocodedPoint, point.location.distance(from: geocodedPoint.location) < 30 { return }
        geocodedPoint = point
        let parts: [String]
        if #available(iOS 26, *) {
            guard let request = MKReverseGeocodingRequest(location: point.location) else { return }
            request.preferredLocale = Locale(identifier: "ar")
            guard let item = try? await request.mapItems.first else { return }
            // العنوان المختصر (الشارع والمدينة) إن توفّر، وإلا العنوان الكامل في سطر واحد.
            let shortAddress = item.address?.shortAddress
                ?? item.addressRepresentations?.fullAddress(includingRegion: false, singleLine: true)
            parts = [item.name, shortAddress].compactMap { $0 }
        } else {
            // الأنظمة الأقدم: المرمّز العكسي القديم من CoreLocation.
            guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(point.location, preferredLocale: Locale(identifier: "ar")).first else { return }
            parts = [placemark.name, placemark.thoroughfare, placemark.locality].compactMap { $0 }
        }
        var unique: [String] = []
        for part in parts where !part.isEmpty && !unique.contains(part) { unique.append(part) }
        address = unique.isEmpty ? nil : unique.joined(separator: "، ")
    }

    /// إرسال فوري للموقع الحالي إلى شركاء الرعاية متجاوزاً التخفيف الزمني.
    private func sendToCaregivers(_ point: GeoPoint) {
        guard let share, share.isAvailable else {
            infoMessage = "الإرسال السحابي غير مفعّل على هذا الجهاز."
            return
        }
        guard let cloudUID else {
            infoMessage = "سجّل الدخول بحساب سحابي أولاً ليصل موقعك إلى شركاء الرعاية."
            return
        }
        isSending = true
        Task {
            await share.publishIfNeeded(
                point,
                accuracy: monitor.currentAccuracy ?? 0,
                isOutside: monitor.isOutside,
                uid: cloudUID,
                patientName: userName,
                force: true
            )
            isSending = false
            if case .failed(let message) = share.status {
                infoMessage = "تعذّر الإرسال: \(message)"
            } else {
                infoMessage = "أُرسل موقعك الآن إلى شركاء الرعاية المرتبطين بحسابك."
            }
        }
    }
}

// MARK: - الخريطة

/// خريطة بالموقع الحالي للمستخدم ودائرة الدقة وزر إعادة التمركز.
private struct MyLocationMap: View {
    let location: GeoPoint?
    let accuracy: Double?
    @Binding var cameraPosition: MapCameraPosition

    var body: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()
            if let location, let accuracy, accuracy > 0 {
                MapCircle(center: location.coordinate, radius: accuracy)
                    .foregroundStyle(JorahColor.tint.opacity(0.12))
                    .stroke(JorahColor.tint.opacity(0.4), lineWidth: 1)
            }
        }
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .frame(height: 320)
        .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .overlay {
            if location == nil {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("جارٍ تحديد موقعك…")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .padding(16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
}

// MARK: - التفاصيل

/// بطاقة العنوان والإحداثيات والدقة ووقت آخر تحديد.
private struct LocationDetailsCard: View {
    let location: GeoPoint?
    let accuracy: Double?
    let date: Date?
    let address: String?
    let isRefreshing: Bool
    let errorMessage: String?
    let hasReducedAccuracy: Bool
    let onRefresh: () -> Void
    let onRecenter: () -> Void
    let onImproveAccuracy: () -> Void

    private var accuracyText: String {
        guard let accuracy, accuracy > 0 else { return "غير معروفة" }
        return accuracy < 1000 ? "±\(Int(accuracy)) م" : String(format: "±%.1f كم", accuracy / 1000)
    }

    private var coordinatesText: String {
        guard let location else { return "—" }
        return String(format: "%.5f، %.5f", location.latitude, location.longitude)
    }

    var body: some View {
        FormCard(title: "موقعي", symbolName: "location.fill", tint: JorahColor.success) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text(address ?? (location == nil ? "بانتظار تحديد الموقع…" : "جارٍ تحديد العنوان…"))
                    .font(.body.weight(address == nil ? .regular : .semibold))
                    .foregroundStyle(address == nil ? JorahColor.textSecondary : JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            FormDivider()

            DetailRow(symbolName: "globe", title: "الإحداثيات", value: coordinatesText)
            FormDivider()
            DetailRow(symbolName: "scope", title: "الدقة", value: accuracyText)
            FormDivider()
            TimelineView(.everyMinute) { _ in
                // الوقت النسبي يُنسَّق بالعربية صراحةً؛ النسخة الافتراضية ظهرت بالإنجليزية على أجهزة عربية.
                DetailRow(symbolName: "clock", title: "آخر تحديد", value: date.map { $0.formatted(.relative(presentation: .named).locale(Locale(identifier: "ar"))) } ?? "—")
            }

            if let errorMessage {
                FormDivider()
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.alert)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                    .transition(.opacity)
            }

            if hasReducedAccuracy {
                FormDivider()
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "location.slash.circle")
                        .font(.body)
                        .foregroundStyle(JorahColor.warning)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("الموقع التقريبي مفعّل فقط (دقة بالكيلومترات). النطاق الآمن وإرشاد المنزل يحتاجان الموقع الدقيق.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("تفعيل الموقع الدقيق") { onImproveAccuracy() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                            .frame(minHeight: 32)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
            }

            FormDivider()

            HStack(spacing: 10) {
                Button {
                    onRefresh()
                } label: {
                    HStack(spacing: 6) {
                        if isRefreshing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isRefreshing ? "جارٍ التحديث…" : "تحديث موقعي")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .disabled(isRefreshing)

                Button {
                    onRecenter()
                } label: {
                    Label("تمركز على الخريطة", systemImage: "location.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .disabled(location == nil)
            }
        }
    }
}

private struct DetailRow: View {
    let symbolName: String
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.textSecondary)
                .lineLimit(1)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

// MARK: - الصلاحية

/// بطاقة تطلب صلاحية الموقع أو تشرح كيفية تفعيلها من إعدادات النظام.
private struct LocationPermissionCard: View {
    let status: CLAuthorizationStatus
    let onRequest: () -> Void

    private var isDenied: Bool { status == .denied || status == .restricted }

    var body: some View {
        FormCard(title: "صلاحية الموقع", symbolName: "location.slash", tint: isDenied ? JorahColor.alert : JorahColor.warning) {
            Text(isDenied
                 ? "الوصول إلى الموقع مرفوض. فعّله من إعدادات النظام ← جرعة ← الموقع لتحديد موقعك على الخريطة."
                 : "اسمح لجرعة بالوصول إلى موقعك لتحديده على الخريطة ومشاركته مع شركاء الرعاية.")
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)

            if isDenied {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Link(destination: url) {
                        Label("فتح إعدادات النظام", systemImage: "gear")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
            } else {
                PrimaryButton(title: "السماح بالوصول إلى الموقع", symbolName: "location", tint: JorahColor.tint, height: 48) {
                    onRequest()
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        MyLocationView(
            monitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            cloudUID: nil,
            userName: "عبدالله"
        )
    }
    .environment(LocationShareService())
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
