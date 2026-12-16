import Foundation
import CoreFoundation

public protocol ClockSettingsStore: AnyObject {
    func string(forKey key: String) -> String?
    func bool(forKey key: String) -> Bool?
    func double(forKey key: String) -> Double?
    func set(_ value: String, forKey key: String)
    func set(_ value: Bool, forKey key: String)
    func set(_ value: Double, forKey key: String)
}

public final class InMemorySettingsStore: ClockSettingsStore {
    private var values: [String: Any] = [:]

    public init() {}

    public func string(forKey key: String) -> String? {
        values[key] as? String
    }

    public func bool(forKey key: String) -> Bool? {
        values[key] as? Bool
    }

    public func double(forKey key: String) -> Double? {
        values[key] as? Double
    }

    public func set(_ value: String, forKey key: String) {
        values[key] = value
    }

    public func set(_ value: Bool, forKey key: String) {
        values[key] = value
    }

    public func set(_ value: Double, forKey key: String) {
        values[key] = value
    }
}

public final class UserDefaultsSettingsStore: ClockSettingsStore {
    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func string(forKey key: String) -> String? {
        userDefaults.string(forKey: key)
    }

    public func bool(forKey key: String) -> Bool? {
        guard let number = userDefaults.object(forKey: key) as? NSNumber,
              CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }

        return number.boolValue
    }

    public func double(forKey key: String) -> Double? {
        guard let number = userDefaults.object(forKey: key) as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return nil
        }

        return number.doubleValue
    }

    public func set(_ value: String, forKey key: String) {
        userDefaults.set(value, forKey: key)
    }

    public func set(_ value: Bool, forKey key: String) {
        if let existing = userDefaults.object(forKey: key),
           CFGetTypeID(existing as CFTypeRef) != CFBooleanGetTypeID() {
            userDefaults.removeObject(forKey: key)
        }
        userDefaults.set(value, forKey: key)
    }

    public func set(_ value: Double, forKey key: String) {
        if let existing = userDefaults.object(forKey: key),
           CFGetTypeID(existing as CFTypeRef) == CFBooleanGetTypeID() {
            userDefaults.removeObject(forKey: key)
        }
        userDefaults.set(value, forKey: key)
    }
}

public struct ClockSettings: Equatable {
    public static let defaultTimeFormat = "HH:mm:ss.SSS"
    public static let defaultFontSize = 34.0
    public static let validFontSizeRange = 8.0...160.0
    public static let autoHideDelayPresets = [1.0, 3.0, 5.0, 10.0]
    public static let defaultAutoHideDelaySeconds = 3.0
    public static let edgeIconOpacityPresets = [20.0, 35.0, 50.0]
    public static let defaultEdgeIconOpacityPercent = 35.0

    private static let timeFormatKey = "clock.timeFormat"
    private static let isPinnedKey = "clock.isPinned"
    private static let textColorHexKey = "clock.textColorHex"
    private static let fontNameKey = "clock.fontName"
    private static let isWindowEdgeSnapEnabledKey = "clock.isWindowEdgeSnapEnabled"
    private static let isDesktopEdgeAutoHideEnabledKey = "clock.isDesktopEdgeAutoHideEnabled"
    private static let autoHideDelaySecondsKey = "clock.autoHideDelaySeconds"
    private static let edgeIconOpacityPercentKey = "clock.edgeIconOpacityPercent"
    public static let fontSizeKey = "clock.fontSize"

    public var timeFormat: String
    public var isPinned: Bool
    public var textColorHex: String?
    public var fontName: String?
    public var fontSize: Double {
        didSet {
            fontSize = Self.validatedFontSize(fontSize)
        }
    }
    public var isWindowEdgeSnapEnabled: Bool
    public var isDesktopEdgeAutoHideEnabled: Bool
    public var autoHideDelaySeconds: Double {
        didSet {
            autoHideDelaySeconds = Self.validatedAutoHideDelay(autoHideDelaySeconds)
        }
    }
    public var edgeIconOpacityPercent: Double {
        didSet {
            edgeIconOpacityPercent = Self.validatedEdgeIconOpacity(edgeIconOpacityPercent)
        }
    }

    public init(
        timeFormat: String = Self.defaultTimeFormat,
        isPinned: Bool = true,
        textColorHex: String? = nil,
        fontName: String? = nil,
        fontSize: Double = Self.defaultFontSize,
        isWindowEdgeSnapEnabled: Bool = false,
        isDesktopEdgeAutoHideEnabled: Bool = false,
        autoHideDelaySeconds: Double = Self.defaultAutoHideDelaySeconds,
        edgeIconOpacityPercent: Double = Self.defaultEdgeIconOpacityPercent
    ) {
        self.timeFormat = timeFormat
        self.isPinned = isPinned
        self.textColorHex = textColorHex
        self.fontName = fontName
        self.fontSize = Self.validatedFontSize(fontSize)
        self.isWindowEdgeSnapEnabled = isWindowEdgeSnapEnabled
        self.isDesktopEdgeAutoHideEnabled = isDesktopEdgeAutoHideEnabled
        self.autoHideDelaySeconds = Self.validatedAutoHideDelay(autoHideDelaySeconds)
        self.edgeIconOpacityPercent = Self.validatedEdgeIconOpacity(edgeIconOpacityPercent)
    }

    public static func load(from store: ClockSettingsStore) -> ClockSettings {
        ClockSettings(
            timeFormat: store.string(forKey: timeFormatKey) ?? defaultTimeFormat,
            isPinned: store.bool(forKey: isPinnedKey) ?? true,
            textColorHex: store.string(forKey: textColorHexKey),
            fontName: store.string(forKey: fontNameKey),
            fontSize: store.double(forKey: fontSizeKey) ?? defaultFontSize,
            isWindowEdgeSnapEnabled: store.bool(forKey: isWindowEdgeSnapEnabledKey) ?? false,
            isDesktopEdgeAutoHideEnabled: store.bool(forKey: isDesktopEdgeAutoHideEnabledKey) ?? false,
            autoHideDelaySeconds: store.double(forKey: autoHideDelaySecondsKey) ?? defaultAutoHideDelaySeconds,
            edgeIconOpacityPercent: store.double(forKey: edgeIconOpacityPercentKey) ?? defaultEdgeIconOpacityPercent
        )
    }

    public func save(to store: ClockSettingsStore) {
        store.set(timeFormat, forKey: Self.timeFormatKey)
        store.set(isPinned, forKey: Self.isPinnedKey)
        if let textColorHex {
            store.set(textColorHex, forKey: Self.textColorHexKey)
        }
        if let fontName {
            store.set(fontName, forKey: Self.fontNameKey)
        }
        store.set(fontSize, forKey: Self.fontSizeKey)
        store.set(isWindowEdgeSnapEnabled, forKey: Self.isWindowEdgeSnapEnabledKey)
        store.set(isDesktopEdgeAutoHideEnabled, forKey: Self.isDesktopEdgeAutoHideEnabledKey)
        store.set(autoHideDelaySeconds, forKey: Self.autoHideDelaySecondsKey)
        store.set(edgeIconOpacityPercent, forKey: Self.edgeIconOpacityPercentKey)
    }

    private static func validatedFontSize(_ fontSize: Double) -> Double {
        validFontSizeRange.contains(fontSize) ? fontSize : defaultFontSize
    }

    private static func validatedAutoHideDelay(_ seconds: Double) -> Double {
        autoHideDelayPresets.contains(seconds) ? seconds : defaultAutoHideDelaySeconds
    }

    private static func validatedEdgeIconOpacity(_ percent: Double) -> Double {
        edgeIconOpacityPresets.contains(percent) ? percent : defaultEdgeIconOpacityPercent
    }
}

public struct ClockDesktopFrame: Equatable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
}

public enum ClockDesktopEdge: Equatable, CaseIterable {
    case left
    case right
    case bottom
    case top
}

public struct ClockDesktopEdgeAttachment: Equatable {
    public let edge: ClockDesktopEdge
    public let frame: ClockDesktopFrame

    public init(edge: ClockDesktopEdge, frame: ClockDesktopFrame) {
        self.edge = edge
        self.frame = frame
    }
}

public enum ClockDesktopEdgeGeometry {
    public static let defaultSnapDistance = 24.0

    public static func attachment(
        for frame: ClockDesktopFrame,
        within availableFrame: ClockDesktopFrame,
        snapDistance: Double = defaultSnapDistance
    ) -> ClockDesktopEdgeAttachment? {
        let edgeDistances: [(ClockDesktopEdge, Double)] = [
            (.left, abs(frame.minX - availableFrame.minX)),
            (.right, abs(availableFrame.maxX - frame.maxX)),
            (.bottom, abs(frame.minY - availableFrame.minY)),
            (.top, abs(availableFrame.maxY - frame.maxY))
        ]

        guard let closest = edgeDistances.min(by: { $0.1 < $1.1 }),
              closest.1 <= snapDistance else {
            return nil
        }

        return ClockDesktopEdgeAttachment(
            edge: closest.0,
            frame: alignedFrame(for: frame, edge: closest.0, within: availableFrame)
        )
    }

    public static func collapsedFrame(
        for frame: ClockDesktopFrame,
        edge: ClockDesktopEdge,
        within screenFrame: ClockDesktopFrame
    ) -> ClockDesktopFrame {
        switch edge {
        case .left:
            return ClockDesktopFrame(x: screenFrame.minX - frame.width - 1, y: frame.y, width: frame.width, height: frame.height)
        case .right:
            return ClockDesktopFrame(x: screenFrame.maxX + 1, y: frame.y, width: frame.width, height: frame.height)
        case .bottom:
            return ClockDesktopFrame(x: frame.x, y: screenFrame.minY - frame.height - 1, width: frame.width, height: frame.height)
        case .top:
            return ClockDesktopFrame(x: frame.x, y: screenFrame.maxY + 1, width: frame.width, height: frame.height)
        }
    }

    public static func restoreIconFrame(
        near frame: ClockDesktopFrame,
        edge: ClockDesktopEdge,
        size: Double,
        within availableFrame: ClockDesktopFrame
    ) -> ClockDesktopFrame {
        let centered = ClockDesktopFrame(
            x: frame.x + (frame.width - size) / 2,
            y: frame.y + (frame.height - size) / 2,
            width: size,
            height: size
        )
        return alignedFrame(for: centered, edge: edge, within: availableFrame)
    }

    public static func alignedFrame(
        for originalFrame: ClockDesktopFrame,
        edge: ClockDesktopEdge,
        within availableFrame: ClockDesktopFrame
    ) -> ClockDesktopFrame {
        switch edge {
        case .left:
            return ClockDesktopFrame(
                x: availableFrame.minX,
                y: clamped(originalFrame.y, minimum: availableFrame.minY, maximum: availableFrame.maxY - originalFrame.height),
                width: originalFrame.width,
                height: originalFrame.height
            )
        case .right:
            return ClockDesktopFrame(
                x: availableFrame.maxX - originalFrame.width,
                y: clamped(originalFrame.y, minimum: availableFrame.minY, maximum: availableFrame.maxY - originalFrame.height),
                width: originalFrame.width,
                height: originalFrame.height
            )
        case .bottom:
            return ClockDesktopFrame(
                x: clamped(originalFrame.x, minimum: availableFrame.minX, maximum: availableFrame.maxX - originalFrame.width),
                y: availableFrame.minY,
                width: originalFrame.width,
                height: originalFrame.height
            )
        case .top:
            return ClockDesktopFrame(
                x: clamped(originalFrame.x, minimum: availableFrame.minX, maximum: availableFrame.maxX - originalFrame.width),
                y: availableFrame.maxY - originalFrame.height,
                width: originalFrame.width,
                height: originalFrame.height
            )
        }
    }

    private static func clamped(_ value: Double, minimum: Double, maximum: Double) -> Double {
        max(minimum, min(value, maximum))
    }
}

public struct ClockAutoHideState {
    public private(set) var isCollapsed = false
    private var isEnabled = false
    private var isAttached = false
    private var isDragging = false
    private var isMenuOpen = false
    private var isPointerInside = false
    private var isManuallyHidden = false

    public init() {}

    public var shouldCountDown: Bool {
        isEnabled && isAttached && !isDragging && !isMenuOpen &&
            !isPointerInside && !isManuallyHidden && !isCollapsed
    }

    public mutating func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled { isCollapsed = false }
    }

    public mutating func setAttached(_ attached: Bool) {
        isAttached = attached
    }

    public mutating func beginDragging() {
        isDragging = true
    }

    public mutating func endDragging(isAttached: Bool) {
        isDragging = false
        self.isAttached = isAttached
        // A drop starts the delay even while the pointer still rests on the clock.
        isPointerInside = false
    }

    public mutating func setMenuOpen(_ open: Bool) {
        isMenuOpen = open
    }

    public mutating func setPointerInside(_ inside: Bool) {
        isPointerInside = inside
    }

    public mutating func setManuallyHidden(_ hidden: Bool) {
        isManuallyHidden = hidden
        isCollapsed = false
        isPointerInside = false
    }

    public mutating func collapse() {
        if shouldCountDown { isCollapsed = true }
    }

    public mutating func restore() {
        isCollapsed = false
        isPointerInside = true
    }
}

public struct ClockWindowEdgeTarget: Equatable {
    public let id: UInt32
    public let frame: ClockDesktopFrame

    public init(id: UInt32, frame: ClockDesktopFrame) {
        self.id = id
        self.frame = frame
    }
}

public struct ClockWindowEdgeAttachment: Equatable {
    public let targetID: UInt32
    public let frame: ClockDesktopFrame
}

public enum ClockWindowEdgeGeometry {
    // Candidates are in front-to-back order, matching the on-screen window list.
    public static func attachment(
        for frame: ClockDesktopFrame,
        candidates: [ClockWindowEdgeTarget],
        attachedWindowID: UInt32?
    ) -> ClockWindowEdgeAttachment? {
        for (index, target) in candidates.enumerated() {
            guard let snapped = snappedFrame(for: frame, target: target.frame, isAttached: target.id == attachedWindowID) else {
                continue
            }
            let overlapLeft = max(frame.minX, target.frame.minX)
            let overlapRight = min(frame.maxX, target.frame.maxX)
            let isCovered = candidates[..<index].contains {
                $0.frame.minY <= target.frame.maxY && $0.frame.maxY >= target.frame.maxY &&
                    $0.frame.minX < overlapRight && $0.frame.maxX > overlapLeft
            }
            if !isCovered { return ClockWindowEdgeAttachment(targetID: target.id, frame: snapped) }
        }
        return nil
    }

    public static func snappedFrame(
        for frame: ClockDesktopFrame,
        target: ClockDesktopFrame,
        isAttached: Bool
    ) -> ClockDesktopFrame? {
        let distance = isAttached ? 24.0 : 16.0
        guard frame.minX < target.maxX, frame.maxX > target.minX,
              abs(frame.minY - target.maxY) <= distance else {
            return nil
        }
        return ClockDesktopFrame(x: frame.x, y: target.maxY, width: frame.width, height: frame.height)
    }
}

public struct RGBAColor: Equatable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8
    public let alpha: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public enum HexColorCodec {
    public static func hexString(from color: RGBAColor) -> String {
        String(
            format: "#%02X%02X%02X%02X",
            color.red,
            color.green,
            color.blue,
            color.alpha
        )
    }

    public static func color(from hexString: String) -> RGBAColor? {
        var value = hexString
        if value.hasPrefix("#") {
            value.removeFirst()
        }

        guard value.count == 6 || value.count == 8,
              let integer = UInt32(value, radix: 16) else {
            return nil
        }

        if value.count == 6 {
            return RGBAColor(
                red: UInt8((integer >> 16) & 0xFF),
                green: UInt8((integer >> 8) & 0xFF),
                blue: UInt8(integer & 0xFF)
            )
        }

        return RGBAColor(
            red: UInt8((integer >> 24) & 0xFF),
            green: UInt8((integer >> 16) & 0xFF),
            blue: UInt8((integer >> 8) & 0xFF),
            alpha: UInt8(integer & 0xFF)
        )
    }
}

public enum ClockTextMeasurer {
    public struct Size: Equatable {
        public let width: Double
        public let height: Double

        public init(width: Double, height: Double) {
            self.width = width
            self.height = height
        }
    }
}

public enum ClockWidgetSizing {
    public static let horizontalPadding = 24.0
    public static let verticalPadding = 16.0

    public static func fittedSize(forTextSize textSize: ClockTextMeasurer.Size) -> ClockTextMeasurer.Size {
        ClockTextMeasurer.Size(
            width: ceil(textSize.width + horizontalPadding),
            height: ceil(textSize.height + verticalPadding)
        )
    }
}

public enum ClockInteractionSurface {
    public static let hitTestAlpha = 0.005
}

public struct ClockFormatter {
    private let format: String

    public init(format: String) {
        self.format = format
    }

    public func string(from date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

public final class ClockDisplayModel {
    public typealias Observer = (String) -> Void

    private let settingsStore: ClockSettingsStore
    private var formatter: ClockFormatter
    private var observers: [Observer] = []

    public private(set) var settings: ClockSettings

    public init(settingsStore: ClockSettingsStore) {
        self.settingsStore = settingsStore
        self.settings = ClockSettings.load(from: settingsStore)
        self.formatter = ClockFormatter(format: settings.timeFormat)
    }

    public func addObserver(_ observer: @escaping Observer) {
        observers.append(observer)
    }

    public func displayText(for date: Date, timeZone: TimeZone = .current) -> String {
        formatter.string(from: date, timeZone: timeZone)
    }

    public func refresh(date: Date = Date(), timeZone: TimeZone = .current) {
        let text = displayText(for: date, timeZone: timeZone)
        observers.forEach { $0(text) }
    }

    public func updateSettings(
        _ update: (inout ClockSettings) -> Void,
        refreshDate: Date = Date(),
        timeZone: TimeZone = .current
    ) {
        update(&settings)
        applySettings(refreshDate: refreshDate, timeZone: timeZone)
    }

    public func updateTimeFormat(
        _ timeFormat: String,
        refreshDate: Date = Date(),
        timeZone: TimeZone = .current
    ) {
        updateSettings({ $0.timeFormat = timeFormat }, refreshDate: refreshDate, timeZone: timeZone)
    }

    private func applySettings(refreshDate: Date, timeZone: TimeZone) {
        formatter = ClockFormatter(format: settings.timeFormat)
        settings.save(to: settingsStore)
        refresh(date: refreshDate, timeZone: timeZone)
    }
}

public struct AboutPageContent: Equatable {
    public let appName: String
    public let version: String
    public let build: String?

    public init(appName: String, version: String, build: String? = nil) {
        self.appName = appName
        self.version = version
        self.build = build
    }

    public static func defaultContent() -> AboutPageContent {
        AboutPageContent(appName: "MacMillisecondClock", version: "0.4.0", build: "alpha.2")
    }

    public var versionText: String {
        guard let build, !build.isEmpty else {
            return "Version \(version)"
        }

        if build.rangeOfCharacter(from: .letters) != nil {
            return "Version \(semverTag)-\(build)"
        }

        return "Version \(version) (\(build))"
    }

    private var semverTag: String {
        version.hasPrefix("v") ? version : "v\(version)"
    }
}

public enum ClockWindowLevel: Equatable {
    case normal
    case floating
}

public enum WindowPinning {
    public static func windowLevel(forPinnedState isPinned: Bool) -> ClockWindowLevel {
        isPinned ? .floating : .normal
    }
}

public enum ClockRefreshPolicy {
    public static let targetFramesPerSecond = 60
    public static let refreshInterval = 1.0 / Double(targetFramesPerSecond)
}
