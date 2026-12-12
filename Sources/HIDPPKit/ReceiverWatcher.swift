import IOKit.hid
import Foundation

public final class ReceiverWatcher {
    private let manager = HIDPP.manager()

    private final class Change: Sendable {
        let notify: @Sendable () -> Void
        init(_ notify: @escaping @Sendable () -> Void) { self.notify = notify }
    }

    public init(onChange: @escaping @Sendable () -> Void) {
        // This manager only observes enumeration. Report callbacks belong to separate scan handles.
        let change = Change(onChange)
        let context = Unmanaged.passUnretained(change).toOpaque()
        let callback: IOHIDDeviceCallback = { context, _, _, _ in
            guard let context else { return }
            Unmanaged<Change>.fromOpaque(context).takeUnretainedValue().notify()
        }
        IOHIDManagerRegisterDeviceMatchingCallback(manager, callback, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, callback, context)
        IOHIDManagerSetDispatchQueue(manager, .main)
        IOHIDManagerSetCancelHandler(manager) { withExtendedLifetime(change) {} }
        IOHIDManagerActivate(manager)
    }

    deinit { IOHIDManagerCancel(manager) }
}
