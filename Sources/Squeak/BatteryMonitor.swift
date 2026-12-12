import AppKit
import HIDPPKit

@MainActor
final class BatteryMonitor: NSObject {
    private var presence = MousePresence()
    private var watcher: ReceiverWatcher?
    private var timer: Task<Void, Never>?
    private var sleeping = false
    private var rescan = false
    private var retryOnMiss = false
    private(set) var scanning = false
    private let scan: @Sendable () async -> DeviceScan
    var onChange: ((RegisteredDevice?) -> Void)?

    init(scan: @escaping @Sendable () async -> DeviceScan = {
        await Task.detached(priority: .utility) { HIDPP.scan() }.value
    }) {
        self.scan = scan
    }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        watcher = ReceiverWatcher { [weak self] in
            Task { @MainActor in self?.connectionChanged() }
        }
        connectionChanged()
    }

    @objc func sleep() {
        sleeping = true
        timer?.cancel()
    }

    @objc func wake() {
        sleeping = false
        connectionChanged()
    }

    func connectionChanged() {
        guard !sleeping else { return }
        retryOnMiss = true
        if scanning {
            rescan = true
        } else {
            schedule(after: .milliseconds(750))
        }
    }

    private func schedule(after delay: Duration) {
        timer?.cancel()
        timer = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    func refresh() {
        guard !scanning, !sleeping else { return }
        timer?.cancel()
        scanning = true
        rescan = false
        Task {
            let result = await scan()
            scanning = false
            guard !sleeping else { return }
            // USB changes invalidate an in-flight reply. Coalesce them into one fresh scan.
            guard !rescan else {
                connectionChanged()
                return
            }
            presence.update(result, now: Date())
            onChange?(presence.mouse)
            // A LIGHTSPEED receiver can enumerate before its radio link is ready.
            let retry = retryOnMiss && !result.attached.isEmpty && presence.mouse?.isOnline != true
            retryOnMiss = false
            schedule(after: .seconds(retry ? 2 : presence.pollSeconds))
        }
    }
}
