import SwiftUI
import UIKit

// MARK: - التطبيقات والتفضيل

/// تطبيق الخرائط الذي يُفتح فيه الموقع أو التوجيه.
enum MapsProvider: String, CaseIterable, Identifiable, Equatable {
    case appleMaps
    case googleMaps

    var id: Self { self }

    var title: String {
        switch self {
        case .appleMaps: "خرائط Apple"
        case .googleMaps: "خرائط Google"
        }
    }

    var symbolName: String {
        switch self {
        case .appleMaps: "map.fill"
        case .googleMaps: "globe.americas.fill"
        }
    }

    var tint: Color {
        switch self {
        case .appleMaps: JorahColor.tint
        case .googleMaps: JorahColor.success
        }
    }

    /// حالة التوفر المعروضة تحت اسم التطبيق في نافذة الاختيار.
    var availabilityText: String {
        switch self {
        case .appleMaps:
            "مثبت على الجهاز"
        case .googleMaps:
            MapsLauncher.isGoogleMapsInstalled ? "مثبت على الجهاز" : "غير مثبت، سيُفتح في المتصفح"
        }
    }

    var preference: MapsPreference {
        switch self {
        case .appleMaps: .appleMaps
        case .googleMaps: .googleMaps
        }
    }
}

/// تفضيل المستخدم المحفوظ: السؤال عند كل مرة (الافتراضي) أو تطبيق ثابت.
enum MapsPreference: String, CaseIterable, Identifiable, Equatable {
    case askEveryTime
    case appleMaps
    case googleMaps

    var id: Self { self }

    /// مفتاح الحفظ في UserDefaults، مشترك بين الإعدادات ونافذة الاختيار.
    static let storageKey = "jorah.mapsPreference"

    static var current: MapsPreference {
        get {
            guard let raw = UserDefaults.standard.string(forKey: storageKey) else { return .askEveryTime }
            return MapsPreference(rawValue: raw) ?? .askEveryTime
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: storageKey) }
    }

    var title: String {
        switch self {
        case .askEveryTime: "اسألني كل مرة"
        case .appleMaps: MapsProvider.appleMaps.title
        case .googleMaps: MapsProvider.googleMaps.title
        }
    }

    var symbolName: String {
        switch self {
        case .askEveryTime: "questionmark.circle"
        case .appleMaps: MapsProvider.appleMaps.symbolName
        case .googleMaps: MapsProvider.googleMaps.symbolName
        }
    }

    /// التطبيق الثابت إن اختير، أو لا شيء عند «اسألني كل مرة».
    var fixedProvider: MapsProvider? {
        switch self {
        case .askEveryTime: nil
        case .appleMaps: .appleMaps
        case .googleMaps: .googleMaps
        }
    }
}

/// وسيلة التنقل المطلوبة في التوجيه.
enum TravelMode: Equatable {
    case driving
    case walking

    fileprivate var appleFlag: String {
        switch self {
        case .driving: "d"
        case .walking: "w"
        }
    }

    fileprivate var googleMode: String {
        switch self {
        case .driving: "driving"
        case .walking: "walking"
        }
    }
}

// MARK: - الطلب

/// طلب فتح الخرائط: وجهة (عنوان نصي أو إحداثيات) ونوع الفتح (توجيه أو عرض).
struct MapsRequest: Identifiable, Equatable {
    enum Destination: Equatable {
        case address(String)
        case coordinate(latitude: Double, longitude: Double, label: String)
    }

    enum Kind: Equatable {
        case directions(TravelMode)
        case show
    }

    let id = UUID()
    var destination: Destination
    var kind: Kind

    /// توجيه إلى عنوان نصي (عيادة، منزل…).
    static func directions(to address: String, mode: TravelMode = .driving) -> MapsRequest {
        MapsRequest(destination: .address(address), kind: .directions(mode))
    }

    /// توجيه إلى إحداثيات محددة (مثل موقع المنزل المحفوظ في النطاق الآمن).
    static func directions(toLatitude latitude: Double, longitude: Double, label: String, mode: TravelMode = .driving) -> MapsRequest {
        MapsRequest(destination: .coordinate(latitude: latitude, longitude: longitude, label: label), kind: .directions(mode))
    }

    /// عرض عنوان نصي على الخريطة.
    static func show(_ address: String) -> MapsRequest {
        MapsRequest(destination: .address(address), kind: .show)
    }

    /// عرض إحداثيات على الخريطة.
    static func show(latitude: Double, longitude: Double, label: String) -> MapsRequest {
        MapsRequest(destination: .coordinate(latitude: latitude, longitude: longitude, label: label), kind: .show)
    }

    /// وصف الوجهة المعروض في نافذة الاختيار.
    var destinationText: String {
        switch destination {
        case .address(let address): address
        case .coordinate(_, _, let label): label
        }
    }

    /// عنوان نافذة الاختيار بحسب نوع الطلب.
    var actionTitle: LocalizedStringKey {
        switch kind {
        case .directions: "بدء التوجيه عبر"
        case .show: "عرض الموقع في"
        }
    }
}

// MARK: - بناء الروابط والفتح

/// يبني روابط خرائط Apple وGoogle ويفتحها، ويتراجع إلى نسخة الويب من خرائط Google إن لم يكن التطبيق مثبتاً.
enum MapsLauncher {
    /// هل تطبيق خرائط Google مثبت؟ يتطلب إدراج `comgooglemaps` في LSApplicationQueriesSchemes.
    static var isGoogleMapsInstalled: Bool {
        guard let url = URL(string: "comgooglemaps://") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// الرابط المناسب للطلب في التطبيق المحدد.
    static func url(for request: MapsRequest, provider: MapsProvider) -> URL? {
        guard let target = encodedDestination(request.destination) else { return nil }
        switch (provider, request.kind) {
        case (.appleMaps, .directions(let mode)):
            return URL(string: "maps://?daddr=\(target)&dirflg=\(mode.appleFlag)")
        case (.appleMaps, .show):
            return URL(string: "maps://?q=\(target)")
        case (.googleMaps, .directions(let mode)):
            if isGoogleMapsInstalled {
                return URL(string: "comgooglemaps://?daddr=\(target)&directionsmode=\(mode.googleMode)")
            }
            return URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(target)&travelmode=\(mode.googleMode)")
        case (.googleMaps, .show):
            if isGoogleMapsInstalled {
                return URL(string: "comgooglemaps://?q=\(target)")
            }
            return URL(string: "https://www.google.com/maps/search/?api=1&query=\(target)")
        }
    }

    /// رابط ويب لإحداثيات محددة، صالح للمشاركة في الرسائل لأي جهاز (iPhone أو Android).
    /// عند «اسألني كل مرة» يُستخدم رابط خرائط Apple.
    static func shareLink(
        latitude: Double,
        longitude: Double,
        label: String,
        provider: MapsProvider = MapsPreference.current.fixedProvider ?? .appleMaps
    ) -> String {
        let coordinates = "\(latitude),\(longitude)"
        switch provider {
        case .appleMaps:
            return "https://maps.apple.com/?ll=\(coordinates)&q=\(encode(label) ?? "")"
        case .googleMaps:
            return "https://www.google.com/maps/search/?api=1&query=\(coordinates)"
        }
    }

    /// يفتح الطلب في التطبيق المحدد ويستدعي `onFailure` برسالة عربية إن تعذّر.
    static func open(
        _ request: MapsRequest,
        in provider: MapsProvider,
        using openURL: OpenURLAction,
        onFailure: ((String) -> Void)? = nil
    ) {
        guard let url = url(for: request, provider: provider) else {
            onFailure?("تعذّر تجهيز رابط الخريطة لهذا العنوان.")
            return
        }
        openURL(url) { accepted in
            if !accepted {
                onFailure?("تعذّر فتح \(provider.title) على هذا الجهاز.")
            }
        }
    }

    private static func encodedDestination(_ destination: MapsRequest.Destination) -> String? {
        switch destination {
        case .address(let address):
            return encode(address)
        case .coordinate(let latitude, let longitude, _):
            return "\(latitude),\(longitude)"
        }
    }

    private static func encode(_ text: String) -> String? {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
    }
}

// MARK: - إجراء البيئة

/// إجراء متاح لكل الشاشات: يفتح الخرائط مباشرة إن كان التفضيل ثابتاً،
/// وإلا يعرض نافذة وسطية لاختيار خرائط Apple أو Google.
struct OpenInMapsAction {
    let handler: (MapsRequest) -> Void

    func callAsFunction(_ request: MapsRequest) {
        handler(request)
    }
}

extension EnvironmentValues {
    /// الافتراضي (دون مضيف، كما في المعاينات): يفتح في التطبيق الثابت أو خرائط Apple.
    @Entry var openInMaps = OpenInMapsAction { request in
        let provider = MapsPreference.current.fixedProvider ?? .appleMaps
        guard let url = MapsLauncher.url(for: request, provider: provider) else { return }
        UIApplication.shared.open(url)
    }
}

/// يُركَّب مرة واحدة في جذر التطبيق: يستقبل طلبات الخرائط من أي شاشة ويعرض نافذة الاختيار الوسطية.
private struct MapsChooserHost: ViewModifier {
    @Environment(\.openURL) private var openURL
    @State private var pendingRequest: MapsRequest?
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .environment(\.openInMaps, OpenInMapsAction(handler: handle))
            .centeredModal(item: $pendingRequest) { request in
                MapsChooserWindow(
                    request: request,
                    onPick: { provider, remember in
                        if remember { MapsPreference.current = provider.preference }
                        pendingRequest = nil
                        MapsLauncher.open(request, in: provider, using: openURL) { errorMessage = $0 }
                    },
                    onDismiss: { pendingRequest = nil }
                )
            }
            .alert("تعذّر فتح الخرائط", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("حسناً", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func handle(_ request: MapsRequest) {
        if let provider = MapsPreference.current.fixedProvider {
            MapsLauncher.open(request, in: provider, using: openURL) { errorMessage = $0 }
        } else {
            pendingRequest = request
        }
    }
}

extension View {
    /// يفعّل إجراء `openInMaps` ونافذة اختيار تطبيق الخرائط لكل الشاشات التابعة.
    func mapsChooserHost() -> some View {
        modifier(MapsChooserHost())
    }
}

// MARK: - نافذة الاختيار

/// نافذة وسطية: الوجهة، زرّان كبيران لخرائط Apple وGoogle، وخيار تذكّر الاختيار.
private struct MapsChooserWindow: View {
    let request: MapsRequest
    let onPick: (MapsProvider, _ remember: Bool) -> Void
    let onDismiss: () -> Void

    @State private var remember = false

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: request.actionTitle, onCancel: onDismiss)

            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.body)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: 24)
                    Text(request.destinationText)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)

                VStack(spacing: 10) {
                    ForEach(MapsProvider.allCases) { provider in
                        Button {
                            onPick(provider, remember)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: provider.symbolName)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 46, height: 46)
                                    .background(provider.tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(provider.title)
                                        .font(.headline)
                                        .foregroundStyle(JorahColor.textPrimary)
                                    Text(provider.availabilityText)
                                        .font(.caption)
                                        .foregroundStyle(JorahColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 68)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                        .accessibilityHint(provider.availabilityText)
                    }
                }

                Toggle(isOn: $remember) {
                    Text("تذكّر اختياري ولا تسألني مجدداً")
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                }
                .tint(JorahColor.success)
                .frame(minHeight: JorahMetrics.minTouchTarget)

                Text("يمكنك تغيير تطبيق الخرائط في أي وقت من الإعدادات.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            MapsChooserWindow(
                request: .directions(to: "مجمع الشفاء الطبي، حي العليا"),
                onPick: { _, _ in },
                onDismiss: {}
            )
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
