import AppKit
import ClockWidgetCore

final class ClockView: NSView {
    var contextMenuProvider: (() -> NSMenu)?
    var dragBegan: ((NSPoint) -> Void)?
    var dragMoved: ((NSPoint) -> Void)?
    var dragEnded: (() -> Void)?
    var pointerInsideChanged: ((Bool) -> Void)?
    private var hoverTrackingArea: NSTrackingArea?

    var stringValue: String {
        get { textField.stringValue }
        set {
            textField.stringValue = newValue
            needsLayout = true
        }
    }

    private let textField: NSTextField = {
        let textField = NSTextField(labelWithString: "")
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.alignment = .center
        textField.font = .monospacedDigitSystemFont(ofSize: 34, weight: .medium)
        textField.textColor = .labelColor
        textField.backgroundColor = .clear
        textField.lineBreakMode = .byClipping
        textField.isSelectable = false
        textField.isEditable = false
        textField.refusesFirstResponder = true
        return textField
    }()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(
            calibratedWhite: 0,
            alpha: CGFloat(ClockInteractionSurface.hitTestAlpha)
        ).cgColor
        addSubview(textField)

        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(point) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        dragBegan?(window.convertPoint(toScreen: event.locationInWindow))
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window else { return }
        dragMoved?(window.convertPoint(toScreen: event.locationInWindow))
    }

    override func mouseUp(with event: NSEvent) {
        dragEnded?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        pointerInsideChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        pointerInsideChanged?(false)
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = contextMenuProvider?() else {
            return
        }

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    func applyTextStyle(font: NSFont, color: NSColor) {
        textField.font = font
        textField.textColor = color
        needsLayout = true
    }

    func measuredTextSize() -> ClockTextMeasurer.Size {
        if !stringValue.isEmpty {
            let size = textField.intrinsicContentSize
            return ClockTextMeasurer.Size(width: size.width, height: size.height)
        }
        let attributed = NSAttributedString(
            string: stringValue.isEmpty ? "00:00:00.000" : stringValue,
            attributes: [.font: textField.font ?? NSFont.systemFont(ofSize: 34)]
        )
        let size = attributed.size()
        return ClockTextMeasurer.Size(width: size.width, height: size.height)
    }
}
