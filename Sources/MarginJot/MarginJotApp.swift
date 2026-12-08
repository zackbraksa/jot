import AppKit
import ServiceManagement
import Sparkle
import SwiftUI

@main
@MainActor
enum MarginJotApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
        withExtendedLifetime(delegate) {}
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSMenuItemValidation {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let note = Note()
    private let focus = EditorFocus()
    private var shortcut: GlobalShortcut?
    private let updater: SPUStandardUpdaterController? = {
        let info = Bundle.main.infoDictionary ?? [:]
        guard info["SparkleUpdatesEnabled"] as? Bool == true,
              let feed = info["SUFeedURL"] as? String,
              let url = URL(string: feed), url.scheme?.lowercased() == "https",
              url.host != nil, url.user == nil, url.password == nil,
              let key = info["SUPublicEDKey"] as? String, Data(base64Encoded: key)?.count == 32 else {
            return nil
        }
        return SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        shortcut = GlobalShortcut { [weak self] in self?.toggleNote() }
        NSApp.mainMenu = makeMainMenu()
        popover.behavior = .transient
        popover.delegate = self
        popover.contentSize = NSSize(width: 340, height: 260)
        popover.contentViewController = NSHostingController(
            rootView: NoteView(note: note, focus: focus, dismiss: { [weak self] in
                self?.closeNote()
            })
        )

        guard let button = statusItem.button else { return }
        let icon = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Jot")
        icon?.isTemplate = true
        button.image = icon
        button.toolTip = "Jot"
        button.setAccessibilityLabel("Jot")
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func togglePopover(_ button: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp ||
           (event.type == .leftMouseUp && event.modifierFlags.contains(.control)) {
            popover.performClose(button)
            let menu = makeAppMenu()
            let bottom = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            menu.popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: bottom), in: button)
            return
        }
        toggleNote()
    }

    @objc private func toggleNote() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            closeNote()
        } else {
            NSApp.unhideWithoutActivation()
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            focus.makeFirstResponder()
        }
    }

    // Only for deliberate closes. Clicking elsewhere already moves focus.
    private func closeNote() {
        popover.performClose(nil)
        NSApp.hide(nil)
    }

    func popoverDidShow(_ notification: Notification) {
        focus.makeFirstResponder()
    }

    @objc private func checkForUpdates(_ sender: NSMenuItem) {
        popover.performClose(nil)
        updater?.checkForUpdates(sender)
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
                return
            case .requiresApproval:
                break
            default:
                try service.register()
            }
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleLaunchAtLogin(_:)) {
            switch SMAppService.mainApp.status {
            case .enabled: menuItem.state = .on
            case .requiresApproval: menuItem.state = .mixed
            default: menuItem.state = .off
            }
        }
        return menuItem.action != #selector(checkForUpdates(_:)) || updater?.updater.canCheckForUpdates == true
    }

    private func makeAppMenu() -> NSMenu {
        let menu = NSMenu()
        let open = menu.addItem(withTitle: "Open Note", action: #selector(toggleNote), keyEquivalent: "")
        open.target = self
        if shortcut != nil {
            open.keyEquivalent = "j"
            open.keyEquivalentModifierMask = [.control, .option]
        }
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "Launch at Login", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")
        login.target = self
        if updater != nil {
            let check = menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates(_:)), keyEquivalent: "")
            check.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Jot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private func makeMainMenu() -> NSMenu {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        appItem.submenu = makeAppMenu()

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        return mainMenu
    }
}
