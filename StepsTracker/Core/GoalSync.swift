import WatchConnectivity
#if os(watchOS)
import WidgetKit
#endif

/// Only the goal is exchanged. Each device reads its own HealthKit store.
@MainActor
final class GoalSync: NSObject, WCSessionDelegate {
    static let shared = GoalSync()
    private override init() {}

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState == .notActivated { session.activate() }
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        guard activationState == .activated else { return }
        #if os(iOS)
        Task { @MainActor in sendLatestGoal() }
        #elseif os(watchOS)
        receive(session.receivedApplicationContext)
        #endif
    }

    #if os(iOS)
    private var latestGoal: Int?

    func publish(_ goal: Int) {
        guard (1...100_000).contains(goal), WCSession.isSupported() else { return }
        latestGoal = goal
        activate()
        sendLatestGoal()
    }

    private func sendLatestGoal() {
        let session = WCSession.default
        guard let latestGoal, session.activationState == .activated,
              session.isPaired, session.isWatchAppInstalled else { return }
        // A failed transfer is retried on foreground or a new pairing.
        try? session.updateApplicationContext(["goalSteps": latestGoal])
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in sendLatestGoal() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #elseif os(watchOS)
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        receive(context)
    }

    private nonisolated func receive(_ context: [String: Any]) {
        guard let goal = context[WatchGoal.key] as? Int, (1...100_000).contains(goal) else { return }
        Task { @MainActor in
            guard WatchGoal.current != goal else { return }
            WatchGoal.store?.set(goal, forKey: WatchGoal.key)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    #endif
}
