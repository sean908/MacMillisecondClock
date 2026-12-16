import AppKit
import ClockWidgetCore

@MainActor
final class EdgeSettingsMenuController: NSObject {
    private let displayModel: ClockDisplayModel

    init(displayModel: ClockDisplayModel) {
        self.displayModel = displayModel
    }

    func addItems(to menu: NSMenu) {
        let settings = displayModel.settings
        menu.addItem(toggleItem(
            title: "Window Edge Snap",
            action: #selector(toggleWindowEdgeSnap),
            enabled: settings.isWindowEdgeSnapEnabled
        ))
        menu.addItem(toggleItem(
            title: "Desktop Edge Auto-Hide",
            action: #selector(toggleDesktopEdgeAutoHide),
            enabled: settings.isDesktopEdgeAutoHideEnabled
        ))
        addPresets(
            to: menu,
            title: "Auto-Hide Delay",
            presets: ClockSettings.autoHideDelayPresets,
            selected: settings.autoHideDelaySeconds,
            suffix: " s",
            action: #selector(selectDelay(_:))
        )
        addPresets(
            to: menu,
            title: "Edge Icon Opacity",
            presets: ClockSettings.edgeIconOpacityPresets,
            selected: settings.edgeIconOpacityPercent,
            suffix: "%",
            action: #selector(selectOpacity(_:))
        )
    }

    private func toggleItem(title: String, action: Selector, enabled: Bool) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = enabled ? .on : .off
        return item
    }

    private func addPresets(
        to menu: NSMenu,
        title: String,
        presets: [Double],
        selected: Double,
        suffix: String,
        action: Selector
    ) {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        for value in presets {
            let item = NSMenuItem(title: "\(Int(value))\(suffix)", action: action, keyEquivalent: "")
            item.target = self
            item.representedObject = value
            item.state = selected == value ? .on : .off
            submenu.addItem(item)
        }
        parent.submenu = submenu
        menu.addItem(parent)
    }

    @objc private func toggleWindowEdgeSnap() {
        displayModel.updateSettings { $0.isWindowEdgeSnapEnabled.toggle() }
    }

    @objc private func toggleDesktopEdgeAutoHide() {
        displayModel.updateSettings { $0.isDesktopEdgeAutoHideEnabled.toggle() }
    }

    @objc private func selectDelay(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        displayModel.updateSettings { $0.autoHideDelaySeconds = value }
    }

    @objc private func selectOpacity(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        displayModel.updateSettings { $0.edgeIconOpacityPercent = value }
    }
}
