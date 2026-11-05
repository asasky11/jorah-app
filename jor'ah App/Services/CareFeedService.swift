import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

/// سجل العائلة اللحظي عبر Firestore: `users/{patientUID}/careFeed/{eventID}`.
///
/// يكتب فيه المريض (تأكيد الجرعات، طلب العون) وكل شريك مرتبط (رسائل الطمأنة، التوثيق بالصورة،
/// الملاحظات، مرافقة المواعيد)، ويقرؤه الجميع لحظياً. الوسائط الصغيرة (صوت ١٠ ثوانٍ أو صورة مصغّرة)
/// تُضمَّن في المستند نفسه حتى لا نحتاج خدمة تخزين إضافية.
@Observable
final class CareFeedService {
    enum Status: Equatable {
        case unavailable
        case idle
        case sending
        case failed(String)
    }

    private(set) var status: Status = FirebaseBootstrap.isConfigured ? .idle : .unavailable

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    /// ينشر حدثاً في سجل مريض معيّن؛ يعيد `true` عند النجاح.
    @discardableResult
    func publish(_ event: CareFeedEvent, patientUID: String) async -> Bool {
        guard isAvailable else { return false }
        #if canImport(FirebaseFirestore)
        status = .sending
        var data: [String: Any] = [
            "kind": event.kind.rawValue,
            "authorUID": event.authorUID,
            "authorName": String(event.authorName.prefix(80)),
            "date": FieldValue.serverTimestamp()
        ]
        if let text = event.text, !text.isEmpty { data["text"] = String(text.prefix(300)) }
        if let tag = event.tag { data["tag"] = tag.rawValue }
        if let itemID = event.itemID { data["itemID"] = itemID.uuidString }
        if let itemTitle = event.itemTitle { data["itemTitle"] = String(itemTitle.prefix(120)) }
        if let name = event.medicationName { data["medicationName"] = String(name.prefix(120)) }
        if let latitude = event.latitude { data["latitude"] = latitude }
        if let longitude = event.longitude { data["longitude"] = longitude }
        if let battery = event.batteryLevel { data["batteryLevel"] = battery }
        if let media = event.media, let type = event.mediaType { data["media"] = media; data["mediaType"] = type }
        if let photo = event.authorPhoto { data["authorPhoto"] = photo }
        if let transcript = event.transcript, !transcript.isEmpty { data["transcript"] = String(transcript.prefix(600)) }
        if let tone = event.tone { data["tone"] = tone }
        if let target = event.targetUID { data["targetUID"] = target }

        do {
            try await Firestore.firestore().document("users/\(patientUID)/careFeed/\(event.id)").setData(data)
            status = .idle
            return true
        } catch {
            AppHealthService.shared.report(.sync, "تعذر نشر حدث سجل العائلة: \(error.localizedDescription)", context: "careFeed")
            status = .failed(error.localizedDescription)
            return false
        }
        #else
        return false
        #endif
    }

    /// تدفق لحظي بآخر أحداث سجل مريض (الأحدث أولاً، بحد أقصى ١٠٠).
    func updates(patientUID: String) -> AsyncStream<[CareFeedEvent]> {
        AsyncStream { continuation in
            #if canImport(FirebaseFirestore)
            let listener = Firestore.firestore()
                .collection("users/\(patientUID)/careFeed")
                .order(by: "date", descending: true)
                .limit(to: 100)
                .addSnapshotListener { snapshot, _ in
                    // الكتابات المحلية المعلّقة تحمل تاريخاً فارغاً حتى يصل ختم الخادم؛ تُتجاهل حتى تكتمل.
                    guard let snapshot, !snapshot.metadata.hasPendingWrites else { return }
                    let events = snapshot.documents.compactMap { Self.event(id: $0.documentID, from: $0.data()) }
                    continuation.yield(events)
                }
            continuation.onTermination = { _ in listener.remove() }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    #if canImport(FirebaseFirestore)
    private static func event(id: String, from data: [String: Any]) -> CareFeedEvent? {
        guard let kindRaw = data["kind"] as? String, let kind = CareFeedKind(rawValue: kindRaw),
              let authorUID = data["authorUID"] as? String else { return nil }
        var event = CareFeedEvent(
            id: id,
            kind: kind,
            authorUID: authorUID,
            authorName: data["authorName"] as? String ?? "أحد أفراد العائلة",
            date: (data["date"] as? Timestamp)?.dateValue() ?? .now,
            text: data["text"] as? String,
            tag: (data["tag"] as? String).flatMap(BehaviorTag.init(rawValue:)),
            itemID: (data["itemID"] as? String).flatMap(UUID.init(uuidString:)),
            itemTitle: data["itemTitle"] as? String,
            medicationName: data["medicationName"] as? String,
            latitude: data["latitude"] as? Double,
            longitude: data["longitude"] as? Double,
            batteryLevel: data["batteryLevel"] as? Double
        )
        event.media = data["media"] as? String
        event.mediaType = data["mediaType"] as? String
        event.authorPhoto = data["authorPhoto"] as? String
        event.transcript = data["transcript"] as? String
        event.tone = data["tone"] as? String
        event.targetUID = data["targetUID"] as? String
        return event

    }
    #endif
}
