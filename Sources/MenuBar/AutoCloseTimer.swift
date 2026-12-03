import Foundation

/// Counts idle time while the panel is open and fires once the configured
/// duration has passed without being reset. While `shouldPause` returns true
/// the idle time is held at zero, so counting starts over once it turns false.
@MainActor
final class AutoCloseTimer {
    private static let tickInterval: Duration = .milliseconds(250)

    private let duration: () -> Duration
    private let shouldPause: () -> Bool
    private let onTimeout: () -> Void
    private var task: Task<Void, Never>?
    private var idleSince = ContinuousClock.now

    init(
        duration: @escaping () -> Duration,
        shouldPause: @escaping () -> Bool,
        onTimeout: @escaping () -> Void
    ) {
        self.duration = duration
        self.shouldPause = shouldPause
        self.onTimeout = onTimeout
    }

    func start() {
        reset()
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.tickInterval)
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func reset() {
        idleSince = .now
    }

    private func tick() {
        if shouldPause() {
            reset()
            return
        }
        guard ContinuousClock.now - idleSince >= duration() else { return }
        stop()
        onTimeout()
    }
}
