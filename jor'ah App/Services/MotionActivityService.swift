import Foundation
import CoreMotion

/// يكشف هل المريض يمشي أم راكب مركبة؛ يُشغَّل فقط خارج الطوق الأخضر لأن تشغيله الدائم يستنزف البطارية بلا داعٍ.
final class MotionActivityService {
    private(set) var current: MotionKind = .unknown
    private let manager = CMMotionActivityManager()

    static var isAvailable: Bool { CMMotionActivityManager.isActivityAvailable() }

    func start() {
        guard Self.isAvailable else { return }
        manager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity else { return }
            self?.current = Self.kind(for: activity)
        }
    }

    func stop() {
        manager.stopActivityUpdates()
        current = .unknown
    }

    private static func kind(for activity: CMMotionActivity) -> MotionKind {
        if activity.automotive { return .automotive }
        if activity.walking || activity.running || activity.cycling { return .walking }
        if activity.stationary { return .stationary }
        return .unknown
    }
}
