import AppKit
import HIDPPKit

@main
@MainActor
final class SqueakApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let monitor = BatteryMonitor()
    private var item: NSStatusItem?
    private let detail = NSMenuItem()
    private let login = NSMenuItem(title: "Bei Anmeldung starten", action: #selector(toggleLogin), keyEquivalent: "")
    private var panel: NSPanel?
    private let summary = NSTextField(labelWithString: "Keine SUPERSTRIKE erreichbar")

    static func main() {
        let app = NSApplication.shared
        let delegate = SqueakApp()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.onChange = { [weak self] in self?.display($0) }
        monitor.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel == nil {
            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 370, height: 110),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
            panel.title = "Squeak"
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            let buttons = NSStackView(views: [
                NSButton(title: "Jetzt aktualisieren", target: self, action: #selector(refresh)),
                NSButton(title: "Squeak beenden", target: self, action: #selector(quit))
            ])
            let stack = NSStackView(views: [summary, buttons])
            stack.orientation = .vertical
            stack.spacing = 16
            stack.translatesAutoresizingMaskIntoConstraints = false
            if let content = panel.contentView {
                content.addSubview(stack)
                NSLayoutConstraint.activate([
                    stack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
                    stack.centerYAnchor.constraint(equalTo: content.centerYAnchor)
                ])
            }
            panel.center()
            self.panel = panel
        }
        sender.activate()
        panel?.makeKeyAndOrderFront(nil)
        return false
    }

    private func makeItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(detail)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Jetzt aktualisieren", action: #selector(refresh), keyEquivalent: "r")
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Squeak beenden", action: #selector(quit), keyEquivalent: "q")
        for entry in menu.items where entry.action != nil { entry.target = self }
        item.menu = menu
        return item
    }

    func menuWillOpen(_ menu: NSMenu) {
        login.state = LoginItem.isEnabled ? .on : .off
    }

    private func display(_ mouse: RegisteredDevice?) {
        guard let mouse, let percent = mouse.percent else {
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            summary.stringValue = "Keine SUPERSTRIKE erreichbar"
            return
        }
        let status: String
        switch mouse.state {
        case .discharging: status = "Akkubetrieb"
        case .charging: status = "Wird geladen"
        case .full: status = "Voll geladen"
        case .unknown: status = "Ladestatus unbekannt"
        }
        let time = mouse.lastSeen.formatted(date: .omitted, time: .standard)
        let state = mouse.isOnline ? status : "Letzter Wert"
        summary.stringValue = "SUPERSTRIKE · \(percent) % · \(state) · \(time)"
        detail.title = summary.stringValue
        if item == nil { item = makeItem() }
        let button = item?.button
        button?.title = " \(percent)%"
        button?.image = Self.icon(percent: percent, charging: mouse.isOnline && mouse.state == .charging)
        button?.alphaValue = mouse.isOnline ? 1 : 0.55
        button?.toolTip = summary.stringValue
        button?.setAccessibilityLabel(summary.stringValue)
    }

    private static func icon(percent: Int, charging: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: charging ? 32 : 22, height: 16), flipped: false) { _ in
            NSColor.black.set()
            NSBezierPath(roundedRect: NSRect(x: 0.5, y: 2.5, width: 18, height: 11),
                         xRadius: 2.5, yRadius: 2.5).stroke()
            NSBezierPath(roundedRect: NSRect(x: 20, y: 6, width: 1.5, height: 4),
                         xRadius: 0.7, yRadius: 0.7).fill()
            let width = max(1, 15 * CGFloat(percent) / 100)
            NSBezierPath(roundedRect: NSRect(x: 2, y: 4, width: width, height: 8),
                         xRadius: 1, yRadius: 1).fill()
            if charging {
                NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
                    .draw(in: NSRect(x: 23, y: 1, width: 9, height: 14))
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    @objc private func refresh() { monitor.refresh() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            try LoginItem.setEnabled(!LoginItem.isEnabled)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
