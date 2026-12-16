import AppKit
import ClockWidgetCore

@MainActor
final class ClockEdgeBehaviorController: NSObject {
    private weak var window: NSWindow?
    private var settings = ClockSettings()
    private var state = ClockAutoHideState()
    private var desktopAttachment: ClockDesktopEdgeAttachment?
    private var attachedScreen: NSScreen?
    private var restoreFrame: NSRect?
    private var hideTimer: Timer?
    private var indicator: NSPanel?
    private var dragStartPoint: NSPoint?
    private var dragStartFrame: NSRect?
    private var snappedWindowID: CGWindowID?
    private var openMenuCount = 0
    private(set) var isManuallyHidden = false

    init(window: NSWindow) {
        self.window = window
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func apply(_ settings: ClockSettings) {
        let oldSettings = self.settings
        self.settings = settings
        if oldSettings.isDesktopEdgeAutoHideEnabled != settings.isDesktopEdgeAutoHideEnabled {
            if !settings.isDesktopEdgeAutoHideEnabled { restoreClock(hovered: false) }
            state.setEnabled(settings.isDesktopEdgeAutoHideEnabled)
            updateDesktopAttachment()
        }
        if !settings.isWindowEdgeSnapEnabled { snappedWindowID = nil }
        indicator?.alphaValue = settings.edgeIconOpacityPercent / 100
        indicator?.level = window?.level ?? .floating
        if oldSettings.autoHideDelaySeconds != settings.autoHideDelaySeconds ||
            oldSettings.isDesktopEdgeAutoHideEnabled != settings.isDesktopEdgeAutoHideEnabled {
            restartCountdown()
        }
    }

    func beginDragging(at point: NSPoint) {
        guard let window else { return }
        state.beginDragging()
        restartCountdown()
        dragStartPoint = point
        dragStartFrame = window.frame
        snappedWindowID = nil
    }

    func drag(to point: NSPoint) {
        guard let window, let start = dragStartPoint, let startFrame = dragStartFrame else { return }
        // Always measure from the unsnapped mouse position so a snapped edge can release.
        var proposed = startFrame.offsetBy(dx: point.x - start.x, dy: point.y - start.y)
        if settings.isWindowEdgeSnapEnabled {
            proposed = snapToApplicationWindow(proposed)
        }
        desktopAttachment = nil
        attachedScreen = screen(for: proposed)
        if settings.isDesktopEdgeAutoHideEnabled, let attachedScreen,
           let attachment = ClockDesktopEdgeGeometry.attachment(
            for: ClockDesktopFrame(proposed), within: ClockDesktopFrame(attachedScreen.visibleFrame)
           ) {
            desktopAttachment = attachment
            proposed = attachment.frame.nsRect
        }
        window.setFrame(proposed, display: true)
    }

    func endDragging() {
        guard dragStartPoint != nil else { return }
        dragStartPoint = nil
        dragStartFrame = nil
        state.endDragging(isAttached: desktopAttachment != nil)
        restartCountdown()
    }

    func pointerInsideChanged(_ inside: Bool) {
        state.setPointerInside(inside)
        restartCountdown()
    }

    func menuOpened() {
        openMenuCount += 1
        state.setMenuOpen(true)
        restartCountdown()
    }

    func menuClosed() {
        openMenuCount = max(0, openMenuCount - 1)
        state.setMenuOpen(openMenuCount > 0)
        if let window { state.setPointerInside(window.frame.contains(NSEvent.mouseLocation)) }
        restartCountdown()
    }

    func hideManually() {
        restoreClock(hovered: false)
        isManuallyHidden = true
        state.setManuallyHidden(true)
        restartCountdown()
        window?.orderOut(nil)
    }

    func showManually() {
        isManuallyHidden = false
        restoreClock(hovered: false)
        state.setManuallyHidden(false)
        window?.orderFrontRegardless()
        updateDesktopAttachment()
        restartCountdown()
    }

    func resizeClock(to size: NSSize) {
        guard let window else { return }
        let current = restoreFrame ?? window.frame
        guard abs(current.width - size.width) > 0.5 || abs(current.height - size.height) > 0.5 else { return }
        var resized = NSRect(x: current.minX, y: current.maxY - size.height, width: size.width, height: size.height)
        if let edge = desktopAttachment?.edge, let attachedScreen {
            let aligned = ClockDesktopEdgeGeometry.alignedFrame(
                for: ClockDesktopFrame(resized), edge: edge, within: ClockDesktopFrame(attachedScreen.visibleFrame)
            )
            resized = aligned.nsRect
            desktopAttachment = ClockDesktopEdgeAttachment(edge: edge, frame: aligned)
        }
        if restoreFrame != nil {
            restoreFrame = resized
            updateIndicatorFrame()
        } else {
            window.setFrame(resized, display: true)
        }
    }

    private func updateDesktopAttachment() {
        guard settings.isDesktopEdgeAutoHideEnabled, let window else {
            desktopAttachment = nil
            state.setAttached(false)
            return
        }
        let frame = restoreFrame ?? window.frame
        attachedScreen = screen(for: frame)
        desktopAttachment = attachedScreen.flatMap {
            ClockDesktopEdgeGeometry.attachment(for: ClockDesktopFrame(frame), within: ClockDesktopFrame($0.visibleFrame))
        }
        state.setAttached(desktopAttachment != nil)
        if let attachment = desktopAttachment, restoreFrame == nil {
            window.setFrame(attachment.frame.nsRect, display: true)
        }
    }

    private func restartCountdown() {
        hideTimer?.invalidate()
        hideTimer = nil
        guard state.shouldCountDown else { return }
        let timer = Timer(timeInterval: settings.autoHideDelaySeconds, target: self, selector: #selector(collapseClock), userInfo: nil, repeats: false)
        hideTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func collapseClock() {
        hideTimer = nil
        guard let window, let attachment = desktopAttachment, let attachedScreen, state.shouldCountDown else { return }
        state.collapse()
        restoreFrame = window.frame
        window.orderOut(nil)
        let collapsed = ClockDesktopEdgeGeometry.collapsedFrame(
            for: ClockDesktopFrame(window.frame), edge: attachment.edge, within: ClockDesktopFrame(attachedScreen.frame)
        )
        window.setFrame(collapsed.nsRect, display: false)
        showIndicator()
    }

    private func restoreClock(hovered: Bool) {
        guard let frame = restoreFrame else { return }
        indicator?.orderOut(nil)
        restoreFrame = nil
        window?.setFrame(frame, display: true)
        state.restore()
        state.setPointerInside(hovered)
        if !isManuallyHidden { window?.orderFrontRegardless() }
    }

    private func showIndicator() {
        if indicator == nil {
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 28, height: 28),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            let view = EdgeRestoreIconView(frame: NSRect(x: 0, y: 0, width: 28, height: 28))
            view.restore = { [weak self] in self?.restoreClock(hovered: true) }
            panel.contentView = view
            indicator = panel
        }
        indicator?.level = window?.level ?? .floating
        indicator?.collectionBehavior = window?.collectionBehavior ?? []
        indicator?.alphaValue = settings.edgeIconOpacityPercent / 100
        updateIndicatorFrame()
        indicator?.orderFrontRegardless()
    }

    private func updateIndicatorFrame() {
        guard let restoreFrame, let edge = desktopAttachment?.edge, let attachedScreen else { return }
        let frame = ClockDesktopEdgeGeometry.restoreIconFrame(
            near: ClockDesktopFrame(restoreFrame), edge: edge, size: 28, within: ClockDesktopFrame(attachedScreen.visibleFrame)
        )
        indicator?.setFrame(frame.nsRect, display: true)
    }

    private func screen(for frame: NSRect) -> NSScreen? {
        NSScreen.screens.max { left, right in
            let leftIntersection = left.frame.intersection(frame)
            let rightIntersection = right.frame.intersection(frame)
            return leftIntersection.width * leftIntersection.height < rightIntersection.width * rightIntersection.height
        }
    }

    @objc private func screenParametersChanged() {
        restoreClock(hovered: false)
        guard let window, let screen = screen(for: window.frame) else { return }
        let available = screen.visibleFrame
        var frame = window.frame
        frame.origin.x = max(available.minX, min(frame.minX, available.maxX - frame.width))
        frame.origin.y = max(available.minY, min(frame.minY, available.maxY - frame.height))
        window.setFrame(frame, display: true)
        updateDesktopAttachment()
        restartCountdown()
    }

    private func snapToApplicationWindow(_ proposed: NSRect) -> NSRect {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let primaryScreen = NSScreen.screens.first else { return proposed }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var candidates: [ClockWindowEdgeTarget] = []
        for info in windows {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != ownPID,
                  let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  rect.width > 0, rect.height > 0,
                  let number = info[kCGWindowNumber as String] as? UInt32 else { continue }
            let target = ClockDesktopFrame(x: rect.minX, y: primaryScreen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
            candidates.append(ClockWindowEdgeTarget(id: number, frame: target))
        }
        let attachment = ClockWindowEdgeGeometry.attachment(
            for: ClockDesktopFrame(proposed), candidates: candidates, attachedWindowID: snappedWindowID
        )
        snappedWindowID = attachment?.targetID
        return attachment?.frame.nsRect ?? proposed
    }
}

private final class EdgeRestoreIconView: NSImageView {
    var restore: (() -> Void)?
    private var hoverTrackingArea: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        image = NSApp.applicationIconImage
        imageScaling = .scaleProportionallyUpOrDown
        toolTip = "Show Clock Window"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) { restore?() }
    override func mouseDown(with event: NSEvent) { restore?() }
}

private extension ClockDesktopFrame {
    init(_ rect: NSRect) {
        self.init(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
    }

    var nsRect: NSRect { NSRect(x: x, y: y, width: width, height: height) }
}
