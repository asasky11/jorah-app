import Foundation
import Observation

/// نوع الحدث في سجل العائلة (حلقة الرعاية).
enum CareFeedKind: String, Codable, CaseIterable {
    /// تأكيد تناول جرعة (من هاتف المريض أو من مرافق عن بُعد).
    case doseTaken
    /// صورة توثيق لعلبة الدواء عند إعطائه، وتُعدّ تأكيداً للجرعة المرتبطة.
    case photoProof
    /// رسالة طمأنة صوتية قصيرة من القريب إلى المريض.
    case voiceDrop
    /// تسجيل صوتي بصوت القريب لتذكير دواء معيّن (يُحفظ على هاتف المريض ويُشغَّل عند وقت الجرعة).
    case voiceReminder
    /// زر «أحتاج للتحدث مع عائلتي» من هاتف المريض، مع موقعه وبطاريته.
    case helpRequest
    /// «سأرافقه في هذا الموعد».
    case appointmentClaim
    /// ملاحظة سلوكية يومية للطبيب (أرق، نسيان، شهية…).
    case note
    /// كلام المريض العفوي بعد تحليل الوكيل: التسجيل الأصلي مع ملخص ذكي للعائلة.
    case voiceMessage
    /// خطة أحد أفراد العائلة لليوم («سأمرّ بعد العصر»)، يستخدمها الوكيل للرد على المريض.
    case familyPlan
    /// تنبيه لطيف من الوكيل لقريب معيّن («الوالد يسأل عنك كثيراً هذه الساعة»).
    case agentAlert
    /// بطاقة نصية من القريب تظهر بخط كبير جداً على شاشة المريض ويقرؤها النظام بصوت مسموع.
    case textCard

    var symbolName: String {

        switch self {
        case .doseTaken: "checkmark.circle.fill"
        case .photoProof: "camera.fill"
        case .voiceDrop: "waveform.circle.fill"
        case .voiceReminder: "person.wave.2.fill"
        case .helpRequest: "hand.raised.fill"
        case .appointmentClaim: "figure.2"
        case .note: "note.text"
        case .voiceMessage: "mic.circle.fill"
        case .familyPlan: "calendar.badge.clock"
        case .agentAlert: "sparkles"
        case .textCard: "text.bubble.fill"
        }
    }
}



/// وسم الملاحظة السلوكية، بلمسة واحدة بلا كتابة.
enum BehaviorTag: String, Codable, CaseIterable, Identifiable {
    case insomnia, forgetfulness, appetite, agitation, improvement, wandering, other

    var id: Self { self }

    var title: String {
        switch self {
        case .insomnia: "أرق ليلي"
        case .forgetfulness: "نسيان شديد"
        case .appetite: "تغيّر في الشهية"
        case .agitation: "توتر أو انفعال"
        case .improvement: "تحسّن ملحوظ"
        case .wandering: "تجوّل أو تشوّش"
        case .other: "أخرى"
        }
    }

    var symbolName: String {
        switch self {
        case .insomnia: "moon.zzz.fill"
        case .forgetfulness: "brain.head.profile"
        case .appetite: "fork.knife"
        case .agitation: "bolt.heart.fill"
        case .improvement: "arrow.up.heart.fill"
        case .wandering: "figure.walk.motion"
        case .other: "ellipsis.circle.fill"
        }
    }
}

/// حدث واحد في سجل العائلة اللحظي؛ يُكتب في `users/{patientUID}/careFeed/{id}` من المريض أو أي شريك مرتبط.
struct CareFeedEvent: Codable, Identifiable, Equatable {
    let id: String
    let kind: CareFeedKind
    let authorUID: String
    let authorName: String
    let date: Date
    var text: String?
    var tag: BehaviorTag?
    /// الجرعة أو الموعد المرتبط بالحدث.
    var itemID: UUID?
    var itemTitle: String?
    /// اسم الدواء للتسجيل الصوتي المألوف.
    var medicationName: String?
    var latitude: Double?
    var longitude: Double?
    var batteryLevel: Double?
    /// الوسائط المضمّنة (صوت m4a أو صورة jpeg) مرمّزة base64؛ صغيرة بما يكفي لمستند Firestore.
    var media: String?
    /// "audio" أو "image".
    var mediaType: String?
    /// صورة وجه المرسل مصغّرة لعرضها على هاتف المريض.
    var authorPhoto: String?
    /// النص الحرفي لكلام المريض (لرسائل الوكيل).
    var transcript: String?
    /// نبرة المريض كما قدّرها الوكيل.
    var tone: String?
    /// الشريك المقصود بالحدث (تنبيهات الوكيل الموجهة)؛ لا شيء يعني الجميع.
    var targetUID: String?

    init(

        id: String = UUID().uuidString,
        kind: CareFeedKind,
        authorUID: String,
        authorName: String,
        date: Date = .now,
        text: String? = nil,
        tag: BehaviorTag? = nil,
        itemID: UUID? = nil,
        itemTitle: String? = nil,
        medicationName: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        batteryLevel: Double? = nil,
        media: Data? = nil,
        mediaType: String? = nil,
        authorPhoto: Data? = nil
    ) {
        self.id = id
        self.kind = kind
        self.authorUID = authorUID
        self.authorName = authorName
        self.date = date
        self.text = text
        self.tag = tag
        self.itemID = itemID
        self.itemTitle = itemTitle
        self.medicationName = medicationName
        self.latitude = latitude
        self.longitude = longitude
        self.batteryLevel = batteryLevel
        self.media = media?.base64EncodedString()
        self.mediaType = mediaType
        self.authorPhoto = authorPhoto?.base64EncodedString()
    }

    var mediaData: Data? { media.flatMap { Data(base64Encoded: $0) } }
    var authorPhotoData: Data? { authorPhoto.flatMap { Data(base64Encoded: $0) } }

    /// الحد الأقصى لحجم الوسائط المضمّنة (قبل الترميز)؛ مستند Firestore لا يتجاوز ميغابايت.
    static let maxMediaBytes = 450_000

    /// جملة السجل كما تُقرأ في شريط العائلة: «قامت سارة بتأكيد إعطاء دواء الغداء ٠٢:١٥ م».
    var headline: String {
        let time = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar")))
        switch kind {
        case .doseTaken: return "\(authorName) أكّد تناول \(itemTitle ?? "الجرعة") الساعة \(time)"
        case .photoProof: return "\(authorName) وثّق إعطاء \(itemTitle ?? "الدواء") بالصورة الساعة \(time)"
        case .voiceDrop: return "رسالة طمأنة صوتية من \(authorName)"
        case .voiceReminder: return "\(authorName) سجّل تذكيراً بصوته لدواء \(medicationName ?? "")"
        case .helpRequest: return "\(authorName) يحتاج للتحدث مع العائلة"
        case .appointmentClaim: return "\(authorName) سيرافق المريض في موعد \(itemTitle ?? "")"
        case .note: return "\(authorName): \(tag?.title ?? "ملاحظة")\(text.map { " · \($0)" } ?? "")"
        case .voiceMessage: return "تحدث \(authorName) الساعة \(time): \(text ?? "رسالة صوتية")"
        case .familyPlan: return "\(authorName): \(text ?? "خطة اليوم")"
        case .agentAlert: return "وكيل جرعة: \(text ?? "")"
        case .textCard: return "بطاقة من \(authorName): \(text ?? "")"
        }
    }


    /// هل هذا الحدث موجّه لهذا الشريك (أو للجميع)؟
    func isAddressed(to uid: String?) -> Bool {
        targetUID == nil || targetUID == uid
    }

}

/// يحتفظ بسجل العائلة محلياً لكل مريض (على هاتف المريض نفسه وعلى هواتف الشركاء)، حتى يبقى متاحاً
/// دون اتصال ويُغذّي تقرير الطبيب بالملاحظات السلوكية.
@Observable
final class CareFeedStore {
    /// الأحداث مرتبة الأحدث أولاً، مفهرسة بمعرّف المريض.
    private(set) var eventsByPatient: [String: [CareFeedEvent]] = [:] {
        didSet { persist() }
    }
    /// رسائل الطمأنة التي استمع إليها المريض.
    private(set) var playedVoiceDropIDs: Set<String> = [] {
        didSet { persist() }
    }

    private let fileURL: URL
    private static let maxEventsPerPatient = 200

    private struct Saved: Codable {
        var eventsByPatient: [String: [CareFeedEvent]]
        var playedVoiceDropIDs: Set<String>
    }

    init(fileName: String = "careFeed.json") {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CareFeed", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent(fileName)
        if let data = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            eventsByPatient = saved.eventsByPatient
            playedVoiceDropIDs = saved.playedVoiceDropIDs
        }
    }

    func events(for patientUID: String) -> [CareFeedEvent] {
        eventsByPatient[patientUID] ?? []
    }

    /// يدمج دفعة من السحاب مع المحفوظ محلياً (الأحدث أولاً، بلا تكرار).
    func merge(_ incoming: [CareFeedEvent], for patientUID: String) {
        var merged = Dictionary(uniqueKeysWithValues: events(for: patientUID).map { ($0.id, $0) })
        for event in incoming { merged[event.id] = event }
        let sorted = merged.values.sorted { $0.date > $1.date }
        eventsByPatient[patientUID] = Array(sorted.prefix(Self.maxEventsPerPatient))
    }

    func insert(_ event: CareFeedEvent, for patientUID: String) {
        merge([event], for: patientUID)
    }

    func markVoiceDropPlayed(_ id: String) {
        playedVoiceDropIDs.insert(id)
    }

    /// آخر رسالة طمأنة (صوتية أو بطاقة نصية) لم يفتحها المريض خلال الساعات الماضية.
    func pendingVoiceDrop(for patientUID: String, within hours: Double = 24, now: Date = .now) -> CareFeedEvent? {
        events(for: patientUID).first {
            ($0.kind == .voiceDrop && $0.media != nil || $0.kind == .textCard && $0.text != nil)
                && !playedVoiceDropIDs.contains($0.id) && now.timeIntervalSince($0.date) < hours * 3600
        }
    }


    /// من أعلن مرافقة المريض في كل موعد (آخر إعلان لكل موعد).
    func appointmentClaims(for patientUID: String) -> [UUID: CareFeedEvent] {
        var claims: [UUID: CareFeedEvent] = [:]
        for event in events(for: patientUID).reversed() where event.kind == .appointmentClaim {
            if let itemID = event.itemID { claims[itemID] = event }
        }
        return claims
    }

    /// الملاحظات السلوكية في فترة، لتقرير الطبيب.
    func notes(for patientUID: String, since start: Date) -> [CareFeedEvent] {
        events(for: patientUID).filter { $0.kind == .note && $0.date >= start }
    }

    /// خطط العائلة لليوم (آخر خطة لكل فرد)، ليجيب بها الوكيل على «متى يجي أحمد؟».
    func familyPlansToday(for patientUID: String, now: Date = .now, calendar: Calendar = .current) -> [CareFeedEvent] {
        var seen: Set<String> = []
        return events(for: patientUID).filter { event in
            guard event.kind == .familyPlan, calendar.isDate(event.date, inSameDayAs: now) else { return false }
            return seen.insert(event.authorUID).inserted
        }
    }


    private func persist() {
        let saved = Saved(eventsByPatient: eventsByPatient, playedVoiceDropIDs: playedVoiceDropIDs)
        if let data = try? JSONEncoder().encode(saved) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
