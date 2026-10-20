import Foundation
import Observation
import WatchConnectivity
import WatchKit
import WidgetKit

/// حالة تطبيق الساعة: آخر لقطة جرعات من الآيفون، وإرسال أزرار المستخدم إليه.
///
/// اللقطة تُحفظ في حاوية App Group فيقرؤها التعقيد على وجه الساعة، وتُحدَّث فوراً (تفاؤلياً) عند الضغط
/// على زر، ثم تصل النسخة المؤكدة من الآيفون بعد تطبيق الإجراء على الجدول.
@Observable
final class WatchStore: NSObject {
    static let shared = WatchStore()

    private(set) var snapshot: WatchSnapshot?

    /// تأكيد آخر زر ضُغط، يظهر ثانيتين مكان بطاقة الجرعة حتى لا تُسجَّل الجرعة التالية بضغطة مكررة.
    struct Confirmation: Equatable {
        let doseTitle: String
        let kind: WatchDoseAction.Kind
        let minutes: Int
    }

    private(set) var confirmation: Confirmation?
    private var confirmationTask: Task<Void, Never>?

    override init() {
        snapshot = WatchSnapshot.loadShared()
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// يطلب من الآيفون إعادة إرسال اللقطة (عند فتح التطبيق).
    func requestRefresh() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage([WatchSync.requestSnapshotKey: true], replyHandler: { @Sendable reply in
            nonisolated(unsafe) let reply = reply
            Task { @MainActor in WatchStore.shared.receive(context: reply) }
        }, errorHandler: nil)
    }

    func markTaken(_ dose: WatchDose) { perform(.taken, on: dose) }
    func snooze(_ dose: WatchDose, minutes: Int = 15) { perform(.snooze, on: dose, minutes: minutes) }
    func skip(_ dose: WatchDose) { perform(.skip, on: dose) }

    /// يطبّق الإجراء على اللقطة المحلية فوراً ويرسله إلى الآيفون.
    func perform(_ kind: WatchDoseAction.Kind, on dose: WatchDose, minutes: Int = 15, now: Date = .now) {
        let action = WatchDoseAction(doseID: dose.id, kind: kind, minutes: minutes, expectedTime: dose.time, date: now)
        applyLocally(action)
        send(action)
        confirm(Confirmation(doseTitle: dose.title, kind: kind, minutes: minutes))
    }

    private func confirm(_ confirmation: Confirmation) {
        WKInterfaceDevice.current().play(confirmation.kind == .taken ? .success : .click)
        self.confirmation = confirmation
        confirmationTask?.cancel()
        confirmationTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self.confirmation = nil
        }
    }

    /// إجراء قادم من زر إشعار على الساعة؛ يحتاج وقت الجرعة من اللقطة لمنع التأجيل المزدوج.
    func perform(_ kind: WatchDoseAction.Kind, doseID: UUID, minutes: Int = 15) {
        guard let dose = snapshot?.doses.first(where: { $0.id == doseID }) else {
            // الجرعة ليست في اللقطة (لقطة قديمة): يُرسل الإجراء بوقت مجهول، فيُطبَّق التناول والتخطي فقط.
            send(WatchDoseAction(doseID: doseID, kind: kind, minutes: minutes, expectedTime: .distantPast))
            return
        }
        perform(kind, on: dose, minutes: minutes)
    }

    private func applyLocally(_ action: WatchDoseAction) {
        guard var snapshot, let index = snapshot.doses.firstIndex(where: { $0.id == action.doseID }) else { return }
        switch action.kind {
        case .taken:
            snapshot.doses[index].status = .taken
        case .skip:
            snapshot.doses[index].status = .skipped
        case .snooze:
            let dose = snapshot.doses[index]
            snapshot.doses[index].time = max(dose.time, action.date).addingTimeInterval(Double(action.minutes) * 60)
        }
        snapshot.doses.sort { $0.time < $1.time }
        apply(snapshot)
    }

    private func send(_ action: WatchDoseAction) {
        guard let data = action.encoded() else { return }
        nonisolated(unsafe) let payload: [String: Any] = [WatchSync.actionKey: data]
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        if session.isReachable {
            // الآيفون قريب: رسالة فورية، وإن فشلت يُنقل الإجراء مؤجلاً (الآيفون يتجاهل التكرار بمعرّف الإجراء).
            // معالج الخطأ يُستدعى على خيط خلفي، فلا يرث عزل الخيط الرئيسي.
            session.sendMessage(payload, replyHandler: nil) { @Sendable _ in
                WCSession.default.transferUserInfo(payload)
            }
        } else {
            session.transferUserInfo(payload)
        }
    }

    private func apply(_ snapshot: WatchSnapshot) {
        self.snapshot = snapshot
        snapshot.saveShared()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func receive(context: [String: Any]) {
        guard let data = context[WatchSync.snapshotKey] as? Data, let snapshot = WatchSnapshot.decode(data) else { return }
        apply(snapshot)
    }
}

extension WatchStore: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        nonisolated(unsafe) let context = session.receivedApplicationContext
        Task { @MainActor in
            self.receive(context: context)
            self.requestRefresh()
        }
    }

    /// اقتراب الآيفون (أو فتح تطبيقه) فرصة لطلب أحدث جدول.
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        Task { @MainActor in self.requestRefresh() }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        nonisolated(unsafe) let context = applicationContext
        Task { @MainActor in self.receive(context: context) }
    }
}
