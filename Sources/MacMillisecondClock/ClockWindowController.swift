import AppKit
import ClockWidgetCore

final class ClockWindowController: NSWindowController {
    private let displayModel: ClockDisplayModel
    private let aboutPresenter: AboutPresenter
    private let edgeSettingsMenu: EdgeSettingsMenuController
    private let clockView = ClockView(frame: NSRect(x: 0, y: 0, width: 260, height: 74))
    private var activeFont: NSFont
    private var appliedSettings: ClockSettings?
    private var edgeBehavior: ClockEdgeBehaviorController!

    init(displayModel: ClockDisplayModel, aboutPresenter: AboutPresenter) {
        self.displayModel = displayModel
        self.aboutPresenter = aboutPresenter
        self.edgeSettingsMenu = EdgeSettingsMenuController(displayModel: displayModel)
        self.activeFont = ClockWindowController.font(from: displayModel.settings)

        let window = NSWindow(
            contentRect: NSRect(x: 240, y: 240, width: 260, height: 74),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        super.init(window: window)

        edgeBehavior = ClockEdgeBehaviorController(window: window)
        configureWindow(window)
        configureClockView()
        applySettings()
        displayModel.addObserver { [weak self] text in
            self?.updateClock(text: text)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configureWindow(_ window: NSWindow) {
        window.isOpaque = false
        window.backgroundColor = ClockWindowController.hitTestBackgroundColor
        window.hasShadow = false
        window.isMovableByWindowBackground = false
        window.delegate = self
        window.contentView = clockView
    }

    private func configureClockView() {
        clockView.contextMenuProvider = { [weak self] in
            self?.makeContextMenu() ?? NSMenu()
        }
        clockView.dragBegan = { [weak self] in self?.edgeBehavior.beginDragging(at: $0) }
        clockView.dragMoved = { [weak self] in self?.edgeBehavior.drag(to: $0) }
        clockView.dragEnded = { [weak self] in self?.edgeBehavior.endDragging() }
        clockView.pointerInsideChanged = { [weak self] in self?.edgeBehavior.pointerInsideChanged($0) }
        NSFontManager.shared.target = self
        NSFontManager.shared.action = #selector(changeFont(_:))
    }

    private func updateClock(text: String) {
        if appliedSettings != displayModel.settings { applySettings() }
        clockView.stringValue = text
        resizeWindowToFitClock()
    }

    private func applySettings() {
        let settings = displayModel.settings
        activeFont = Self.font(from: settings)
        clockView.applyTextStyle(font: activeFont, color: Self.color(from: settings))
        window?.level = nsWindowLevel(for: WindowPinning.windowLevel(forPinnedState: settings.isPinned))
        edgeBehavior.apply(settings)
        appliedSettings = settings
    }

    var isClockWindowShown: Bool { !edgeBehavior.isManuallyHidden }

    func hideClockWindow() { edgeBehavior.hideManually() }

    func showClockWindow() { edgeBehavior.showManually() }

    func menuOpened() { edgeBehavior.menuOpened() }

    func menuClosed() { edgeBehavior.menuClosed() }

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let pinItem = NSMenuItem(
            title: "Pin",
            action: #selector(togglePin),
            keyEquivalent: ""
        )
        pinItem.target = self
        pinItem.state = displayModel.settings.isPinned ? .on : .off
        menu.addItem(pinItem)

        menu.addItem(.separator())
        edgeSettingsMenu.addItems(to: menu)

        menu.addItem(.separator())
        menu.addItem(formatItem(title: "HH:mm:ss.SSS", format: "HH:mm:ss.SSS"))
        menu.addItem(formatItem(title: "yyyy-MM-dd HH:mm:ss.SSS", format: "yyyy-MM-dd HH:mm:ss.SSS"))

        let customFormatItem = NSMenuItem(
            title: "Custom Format...",
            action: #selector(showCustomFormatDialog),
            keyEquivalent: ""
        )
        customFormatItem.target = self
        menu.addItem(customFormatItem)

        menu.addItem(.separator())

        let colorItem = NSMenuItem(
            title: "Text Color...",
            action: #selector(showColorPanel),
            keyEquivalent: ""
        )
        colorItem.target = self
        menu.addItem(colorItem)

        let fontItem = NSMenuItem(
            title: "Font...",
            action: #selector(showFontPanel),
            keyEquivalent: ""
        )
        fontItem.target = self
        menu.addItem(fontItem)

        let fontSizeItem = NSMenuItem(
            title: "Font Size...",
            action: #selector(showFontSizeDialog),
            keyEquivalent: ""
        )
        fontSizeItem.target = self
        menu.addItem(fontSizeItem)

        menu.addItem(.separator())

        let aboutItem = NSMenuItem(
            title: "About...",
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(
            title: "Quit",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    private func formatItem(title: String, format: String) -> NSMenuItem {
        let item = FormatMenuItem(
            title: title,
            action: #selector(selectFormat(_:)),
            keyEquivalent: ""
        )
        item.target = self
        item.format = format
        item.state = displayModel.settings.timeFormat == format ? .on : .off
        return item
    }

    @objc private func togglePin() {
        displayModel.updateSettings { $0.isPinned.toggle() }
        applySettings()
    }

    @objc private func selectFormat(_ sender: FormatMenuItem) {
        displayModel.updateTimeFormat(sender.format)
    }

    @objc private func showCustomFormatDialog() {
        let input = NSTextField(string: displayModel.settings.timeFormat)
        input.frame = NSRect(x: 0, y: 0, width: 260, height: 24)

        let alert = NSAlert()
        alert.messageText = "Custom Time Format"
        alert.informativeText = "Use DateFormatter syntax."
        alert.accessoryView = input
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else {
            return
        }

        let trimmed = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        displayModel.updateTimeFormat(trimmed)
    }

    @objc private func showColorPanel() {
        let panel = NSColorPanel.shared
        panel.color = Self.color(from: displayModel.settings)
        NotificationCenter.default.removeObserver(
            self,
            name: NSColorPanel.colorDidChangeNotification,
            object: panel
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(colorPanelColorDidChange(_:)),
            name: NSColorPanel.colorDidChangeNotification,
            object: panel
        )
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func colorPanelColorDidChange(_ notification: Notification) {
        guard let panel = notification.object as? NSColorPanel else {
            return
        }

        displayModel.updateSettings { $0.textColorHex = Self.hexString(from: panel.color) }
        applySettings()
    }

    @objc private func showFontPanel() {
        NSFontManager.shared.setSelectedFont(activeFont, isMultiple: false)
        NSFontManager.shared.orderFrontFontPanel(nil)
    }

    @objc private func changeFont(_ sender: NSFontManager) {
        activeFont = sender.convert(activeFont)
        displayModel.updateSettings {
            $0.fontName = activeFont.fontName
            $0.fontSize = Double(activeFont.pointSize)
        }
        applySettings()
    }

    @objc private func showFontSizeDialog() {
        let input = NSTextField(string: String(format: "%.0f", displayModel.settings.fontSize))
        input.frame = NSRect(x: 0, y: 0, width: 140, height: 24)

        let alert = NSAlert()
        alert.messageText = "Font Size"
        alert.informativeText = "Enter a value from 8 to 160."
        alert.accessoryView = input
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        guard response == .alertFirstButtonReturn,
              let size = Double(input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return
        }

        displayModel.updateSettings { $0.fontSize = size }
        applySettings()
    }

    @objc private func showAbout() {
        aboutPresenter.showAbout()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func resizeWindowToFitClock() {
        guard let window else {
            return
        }

        let fittedSize = ClockWidgetSizing.fittedSize(forTextSize: clockView.measuredTextSize())
        let currentFrame = window.frame
        let newSize = NSSize(width: fittedSize.width, height: fittedSize.height)
        guard abs(currentFrame.width - newSize.width) > 0.5 ||
              abs(currentFrame.height - newSize.height) > 0.5 else {
            return
        }

        edgeBehavior.resizeClock(to: newSize)
        clockView.frame = NSRect(origin: .zero, size: newSize)
    }

    private func nsWindowLevel(for level: ClockWindowLevel) -> NSWindow.Level {
        switch level {
        case .normal:
            return .normal
        case .floating:
            return .floating
        }
    }

    private static func font(from settings: ClockSettings) -> NSFont {
        if let fontName = settings.fontName,
           let font = NSFont(name: fontName, size: settings.fontSize) {
            return font
        }

        return .monospacedDigitSystemFont(ofSize: settings.fontSize, weight: .medium)
    }

    private static func color(from settings: ClockSettings) -> NSColor {
        guard let textColorHex = settings.textColorHex,
              let color = HexColorCodec.color(from: textColorHex) else {
            return .labelColor
        }

        return NSColor(
            calibratedRed: CGFloat(color.red) / 255.0,
            green: CGFloat(color.green) / 255.0,
            blue: CGFloat(color.blue) / 255.0,
            alpha: CGFloat(color.alpha) / 255.0
        )
    }

    private static func hexString(from color: NSColor) -> String? {
        guard let rgb = color.usingColorSpace(.sRGB) else {
            return nil
        }

        return HexColorCodec.hexString(
            from: RGBAColor(
                red: UInt8(clamping: Int(round(rgb.redComponent * 255.0))),
                green: UInt8(clamping: Int(round(rgb.greenComponent * 255.0))),
                blue: UInt8(clamping: Int(round(rgb.blueComponent * 255.0))),
                alpha: UInt8(clamping: Int(round(rgb.alphaComponent * 255.0)))
            )
        )
    }

    private static var hitTestBackgroundColor: NSColor {
        NSColor(
            calibratedWhite: 0,
            alpha: CGFloat(ClockInteractionSurface.hitTestAlpha)
        )
    }
}

private final class FormatMenuItem: NSMenuItem {
    var format = ""
}

extension ClockWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {}
}

extension ClockWindowController: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) { menuOpened() }
    func menuDidClose(_ menu: NSMenu) { menuClosed() }
}
