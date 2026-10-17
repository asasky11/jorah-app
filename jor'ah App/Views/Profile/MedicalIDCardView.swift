import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - البيانات

/// ما تحتاجه بطاقة التعريف الطبية، مجمّعاً من الملف الطبي والأدوية وشركاء الرعاية والإعدادات.
struct MedicalIDData: Equatable {
    var profile: MedicalProfile
    var medications: [MedicationInfo]
    var caregiverName: String
    var caregiverPhone: String
    var homeAddress: String
    /// أرقام هامة إضافية (طبيب، صيدلية، قريب آخر...) من الملف الطبي.
    var emergencyContacts: [EmergencyContact] = []
    var generatedAt: Date = .now

    var displayName: String { profile.name.isEmpty ? "مستخدم جرعة" : profile.name }
    var isAlzheimer: Bool { profile.isAlzheimerModeEnabled || profile.conditions.contains(.alzheimer) }
    var orderedConditions: [ChronicCondition] { ChronicCondition.allCases.filter { profile.conditions.contains($0) } }
    /// الأدوية الحرجة أولاً ثم الباقي، حتى يرى المسعف الأهم.
    var orderedMedications: [MedicationInfo] { medications.sorted { $0.isCritical && !$1.isCritical } }

    /// نص رمز QR: ما يحتاجه من يجد المريض دون فتح أي تطبيق.
    var qrPayload: String {
        var lines = ["جرعة | بطاقة تعريف طبية", "الاسم: \(displayName)"]
        if let bloodType = profile.bloodType { lines.append("فصيلة الدم: \(bloodType.title)") }
        if let birthDate = profile.birthDate {
            lines.append("تاريخ الميلاد: \(birthDate.formatted(Date.FormatStyle(date: .numeric, time: .omitted, calendar: Calendar(identifier: .gregorian))))")
        }
        if isAlzheimer { lines.append("الحالة: مريض زهايمر، قد يكون تائهاً") }
        if !caregiverPhone.isEmpty { lines.append("اتصل بـ\(caregiverName): \(PhoneDialer.normalizedDigits(caregiverPhone))") }
        if !homeAddress.isEmpty { lines.append("المنزل: \(homeAddress)") }
        if !orderedConditions.isEmpty { lines.append("أمراض: " + orderedConditions.map(\.title).joined(separator: "، ")) }
        for contact in emergencyContacts {
            lines.append("\(contact.role.title) \(contact.name): \(PhoneDialer.normalizedDigits(contact.phone))")
        }
        return lines.joined(separator: "\n")
    }
}

/// مولّد رمز QR عبر Core Image.
enum QRCodeMaker {
    static func image(for text: String, scale: CGFloat = 10) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cgImage = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - البطاقة

/// البطاقة نفسها بتصميم ثابت فاتح يصلح للشاشة والمشاركة والطباعة.
struct MedicalIDCard: View {
    let data: MedicalIDData

    private let navy = Color(hex: 0x0E3A5A)
    private let muted = Color(hex: 0x5B6B78)
    private let alert = Color(hex: 0xD9534F)
    private let success = Color(hex: 0x2D8A6B)
    private let arabic = Locale(identifier: "ar")

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            identity
            if !data.orderedConditions.isEmpty { conditions }
            if !data.orderedMedications.isEmpty { medications }
            if !data.profile.healthNotes.isEmpty { notes }
            emergency
            footer
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(navy.opacity(0.15), lineWidth: 1)
        )
        .environment(\.colorScheme, .light)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, arabic)
    }

    private var header: some View {
        HStack(spacing: 10) {
            AppLogoView(size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text("بطاقة تعريف طبية")
                    .font(.headline)
                    .foregroundStyle(navy)
                Text("جرعة | Jor'ah")
                    .font(.caption)
                    .foregroundStyle(muted)
            }
            Spacer()
            if data.isAlzheimer {
                Label("زهايمر", systemImage: "brain.head.profile")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(alert, in: Capsule())
            }
        }
    }

    private var identity: some View {
        HStack(spacing: 14) {
            ProfileAvatar(photoData: data.profile.photoData, size: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(data.displayName)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(navy)
                if let birthDate = data.profile.birthDate, let age = data.profile.ageYears {
                    Label("\(Text(birthDate, format: .dateTime.day().month().year())) • \(age) سنة", systemImage: "birthday.cake")
                        .font(.subheadline)
                        .foregroundStyle(muted)
                } else {
                    Label(data.profile.ageGroup.title, systemImage: "birthday.cake")
                        .font(.subheadline)
                        .foregroundStyle(muted)
                }
                if let cluster = data.profile.healthCluster {
                    Label(cluster.nameAr, systemImage: "building.2")
                        .font(.caption)
                        .foregroundStyle(muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            // فصيلة الدم بارزة كما في بطاقات الطوارئ.
            VStack(spacing: 2) {
                Text(data.profile.bloodType?.title ?? "—")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(data.profile.bloodType == nil ? muted : alert)
                    .environment(\.layoutDirection, .leftToRight)
                Text("فصيلة الدم")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(muted)
            }
            .frame(minWidth: 64)
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(alert.opacity(data.profile.bloodType == nil ? 0.05 : 0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityLabel("فصيلة الدم \(data.profile.bloodType?.title ?? "غير محددة")")
        }
    }

    private var conditions: some View {
        section(title: "الأمراض المزمنة", symbol: "heart.text.square.fill", tint: alert) {
            FlowChips(items: data.orderedConditions.map(\.title), tint: alert)
        }
    }

    private var medications: some View {
        section(title: "الأدوية الحالية", symbol: "pills.fill", tint: success) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(data.orderedMedications.prefix(5)) { medication in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(medication.isCritical ? alert : success)
                            .frame(width: 7, height: 7)
                        Text(medication.name)
                            .font(.subheadline.weight(medication.isCritical ? .semibold : .regular))
                            .foregroundStyle(navy)
                        if !medication.dosage.isEmpty {
                            Text("• \(medication.dosage)")
                                .font(.caption)
                                .foregroundStyle(muted)
                                .lineLimit(1)
                        }
                        if medication.isCritical {
                            Text("حرج")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(alert)
                        }
                    }
                }
                if data.orderedMedications.count > 5 {
                    Text("و\(data.orderedMedications.count - 5) أدوية أخرى في التطبيق")
                        .font(.caption)
                        .foregroundStyle(muted)
                }
            }
        }
    }

    private var notes: some View {
        section(title: "ملاحظات وحساسية", symbol: "exclamationmark.bubble.fill", tint: Color(hex: 0xD99B26)) {
            Text(data.profile.healthNotes)
                .font(.subheadline)
                .foregroundStyle(navy)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emergency: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(data.isAlzheimer ? "إن وجدتني تائهاً، اتصل من فضلك" : "في حالة الطوارئ، اتصل بـ", systemImage: "phone.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if data.caregiverPhone.isEmpty {
                        Text("لم يُسجَّل رقم مقدم الرعاية بعد")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.9))
                    } else {
                        Text(data.caregiverName)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.9))
                        Text(PhoneDialer.normalizedDigits(data.caregiverPhone))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    if !data.homeAddress.isEmpty {
                        Label(data.homeAddress, systemImage: "house.fill")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(data.emergencyContacts) { contact in
                        Text("\(contact.role.title) \(contact.name): \(PhoneDialer.normalizedDigits(contact.phone))")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                Spacer(minLength: 0)
                if let qr = QRCodeMaker.image(for: data.qrPayload) {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 84, height: 84)
                        .padding(5)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .accessibilityLabel("رمز QR ببيانات الطوارئ")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(data.isAlzheimer ? alert : navy, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var footer: some View {
        HStack {
            Text("صدرت \(Text(data.generatedAt, format: .dateTime.day().month(.wide).year()))")
            Spacer()
            Text("البيانات من تطبيق جرعة، وليست وثيقة رسمية")
        }
        .font(.caption2)
        .foregroundStyle(muted)
    }

    private func section<Content: View>(title: String, symbol: String, tint: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            content()
        }
    }
}

/// رقائق تلتف على أكثر من سطر.
private struct FlowChips: View {
    let items: [String]
    let tint: Color

    private let columns = [GridItem(.adaptive(minimum: 88), spacing: 6)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .background(tint.opacity(0.12), in: Capsule())
            }
        }
    }
}

// MARK: - المحتوى مع الإجراءات

/// البطاقة مع أزرار الاتصال والمشاركة؛ تُستخدم في شاشة «ملفي» وفي نافذة شاشة المريض.
struct MedicalIDCardContent: View {
    let data: MedicalIDData

    @Environment(\.openURL) private var openURL
    @State private var rendered: Image?
    @State private var callError: String?

    var body: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            MedicalIDCard(data: data)
                .shadow(color: .black.opacity(0.12), radius: 16, y: 6)

            HStack(spacing: 10) {
                if !data.caregiverPhone.isEmpty {
                    Button {
                        PhoneDialer.call(data.caregiverPhone, using: openURL) { callError = $0 }
                    } label: {
                        Label("اتصال بـ\(data.caregiverName)", systemImage: "phone.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(JorahColor.success, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }

                if let rendered {
                    ShareLink(item: rendered, preview: SharePreview("بطاقة التعريف الطبية لـ\(data.displayName)", image: rendered)) {
                        Label("مشاركة أو طباعة", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
            }

            if !data.emergencyContacts.isEmpty {
                VStack(spacing: 8) {
                    ForEach(data.emergencyContacts) { contact in
                        Button {
                            PhoneDialer.call(contact.phone, using: openURL) { callError = $0 }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: contact.role.symbolName)
                                    .font(.body)
                                    .foregroundStyle(.white)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(contact.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(contact.role.title)
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "phone.fill")
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 52)
                            .background(JorahColor.tint, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }

            Text(data.caregiverPhone.isEmpty
                 ? "أضف رقم مقدم الرعاية من «ملفي الطبي» ليظهر على البطاقة ورمز QR."
                 : "شاركها مع أفراد الأسرة، أو اطبعها واحتفظ بها في المحفظة. رمز QR يُقرأ بأي كاميرا ويعرض بيانات الطوارئ.")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // الهوية الطبية في صحتي تظهر من شاشة القفل، لكن Apple لا تسمح للتطبيقات بالكتابة فيها.
            if let healthURL = URL(string: "x-apple-health://") {
                FormCard(title: "الهوية الطبية في صحتي", symbolName: "staroflife.fill", tint: JorahColor.alert) {
                    Text("لتظهر بياناتك للمسعفين من شاشة القفل دون فتح الهاتف، انقلها إلى الهوية الطبية في صحتي: الملخص ← صورتك ← الهوية الطبية ← تعديل. انسخ منها \(data.profile.bloodType.map { "فصيلة الدم \($0.title) و" } ?? "")الأمراض والأدوية ورقم \(data.caregiverName) كجهة اتصال طوارئ. Apple لا تسمح لأي تطبيق بتعبئتها تلقائياً.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 10)
                    Link(destination: healthURL) {
                        Label("فتح تطبيق صحتي", systemImage: "arrow.up.forward.app")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
        // تُحوَّل البطاقة إلى صورة عالية الدقة للمشاركة كلما تغيّرت بياناتها.
        .task(id: data) { render() }
        .alert("تعذّر الاتصال", isPresented: Binding(get: { callError != nil }, set: { if !$0 { callError = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(callError ?? "")
        }
    }

    private func render() {
        let renderer = ImageRenderer(content: MedicalIDCard(data: data).frame(width: 380).padding(12).background(Color(hex: 0xF7F9FA)))
        renderer.scale = 3
        if let image = renderer.uiImage {
            rendered = Image(uiImage: image)
        }
    }
}

// MARK: - الشاشة والنافذة

/// شاشة بطاقة التعريف الطبية داخل تبويب «ملفي».
struct MedicalIDCardScreen: View {
    let data: MedicalIDData

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                MedicalIDCardContent(data: data)
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("بطاقة التعريف الطبية")
        .toolbarTitleDisplayMode(.inline)
        .tint(JorahColor.tint)
    }
}

/// نافذة مركزية تعرض البطاقة لمريض الزهايمر ليُظهرها لمن يساعده.
struct MedicalIDCardWindow: View {
    let data: MedicalIDData
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "بطاقتي", onCancel: onDismiss)
            FitOrScroll {
                MedicalIDCardContent(data: data)
                    .padding(JorahMetrics.screenMargin)
            }
        }
    }
}

#Preview {
    NavigationStack {
        MedicalIDCardScreen(data: MedicalIDData(
            profile: {
                var profile = MedicalProfile(name: "أحمد العلي", ageGroup: .over60, conditions: [.diabetes, .hypertension, .alzheimer], healthNotes: "حساسية من البنسلين", isAlzheimerModeEnabled: true, caregiverPhone: "0551234567")
                profile.healthClusterID = "riyadh-1"
                profile.bloodType = .oPositive
                profile.birthDate = Calendar.current.date(byAdding: .year, value: -72, to: .now)
                return profile
            }(),
            medications: [
                MedicationInfo(name: "كونكور ٥ ملغ", dosage: "قرص صباحاً", isCritical: true),
                MedicationInfo(name: "جلوكوفاج ٨٥٠", dosage: "مع الغداء"),
                MedicationInfo(name: "أريسبت ١٠", dosage: "قبل النوم")
            ],
            caregiverName: "خالد",
            caregiverPhone: "0551234567",
            homeAddress: "حي النرجس، الرياض"
        ))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
