import Foundation
@testable import ClockWidgetCore

private func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        fatalError(message)
    }
}

func testDefaultSettingsUseMillisecondTimeFormat() {
    let store = InMemorySettingsStore()
    let settings = ClockSettings.load(from: store)

    expect(settings.timeFormat == "HH:mm:ss.SSS", "default format should include milliseconds")
    expect(settings.isPinned, "clock should default to pinned")
}

func testClockFormatterRendersMilliseconds() {
    let formatter = ClockFormatter(format: "HH:mm:ss.SSS")
    let date = Date(timeIntervalSince1970: 1.234)

    expect(
        formatter.string(from: date, timeZone: TimeZone(secondsFromGMT: 0)!) == "00:00:01.234",
        "formatter should render milliseconds"
    )
}

func testCustomFormatPersistsAcrossSettingsReload() {
    let store = InMemorySettingsStore()
    let original = ClockSettings(timeFormat: "yyyy-MM-dd HH:mm:ss.SSS", isPinned: false)

    original.save(to: store)
    let reloaded = ClockSettings.load(from: store)

    expect(reloaded.timeFormat == "yyyy-MM-dd HH:mm:ss.SSS", "custom format should persist")
    expect(!reloaded.isPinned, "pin state should persist")
}

func testDefaultSettingsUseDefaultTextStyle() {
    let store = InMemorySettingsStore()
    let settings = ClockSettings.load(from: store)

    expect(settings.textColorHex == nil, "default color should use the system label color")
    expect(settings.fontName == nil, "default font should use the monospaced digit system font")
    expect(settings.fontSize == 34, "default font size should be 34")
}

func testCustomTextStylePersistsAcrossSettingsReload() {
    let store = InMemorySettingsStore()
    let original = ClockSettings(
        timeFormat: "HH:mm:ss.SSS",
        isPinned: true,
        textColorHex: "#336699CC",
        fontName: "Helvetica",
        fontSize: 48
    )

    original.save(to: store)
    let reloaded = ClockSettings.load(from: store)

    expect(reloaded.textColorHex == "#336699CC", "custom color should persist")
    expect(reloaded.fontName == "Helvetica", "custom font should persist")
    expect(reloaded.fontSize == 48, "custom font size should persist")
}

func testInvalidFontSizeFallsBackToDefault() {
    let store = InMemorySettingsStore()
    store.set(4.0, forKey: "clock.fontSize")

    let settings = ClockSettings.load(from: store)

    expect(settings.fontSize == 34, "invalid saved font sizes should fall back to default")
}

func testEdgeAutoHideSettingsUseDocumentedDefaults() {
    let settings = ClockSettings.load(from: InMemorySettingsStore())

    expect(!settings.isWindowEdgeSnapEnabled, "window edge snap should default to disabled")
    expect(!settings.isDesktopEdgeAutoHideEnabled, "desktop edge auto-hide should default to disabled")
    expect(settings.autoHideDelaySeconds == 3, "auto-hide delay should default to 3 seconds")
    expect(settings.edgeIconOpacityPercent == 35, "edge icon opacity should default to 35 percent")
}

func testEdgeAutoHideSettingsPersistAcrossReload() {
    let store = InMemorySettingsStore()
    var settings = ClockSettings()
    settings.isWindowEdgeSnapEnabled = true
    settings.isDesktopEdgeAutoHideEnabled = true
    settings.autoHideDelaySeconds = 10
    settings.edgeIconOpacityPercent = 50

    settings.save(to: store)
    let reloaded = ClockSettings.load(from: store)

    expect(reloaded.isWindowEdgeSnapEnabled, "window edge snap should persist")
    expect(reloaded.isDesktopEdgeAutoHideEnabled, "desktop edge auto-hide should persist")
    expect(reloaded.autoHideDelaySeconds == 10, "auto-hide delay should persist")
    expect(reloaded.edgeIconOpacityPercent == 50, "edge icon opacity should persist")
}

func testInvalidEdgeAutoHideSettingsFallBackToDefaults() {
    let store = InMemorySettingsStore()
    store.set(2.0, forKey: "clock.autoHideDelaySeconds")
    store.set(30.0, forKey: "clock.edgeIconOpacityPercent")

    let settings = ClockSettings.load(from: store)

    expect(settings.autoHideDelaySeconds == 3, "unsupported auto-hide delays should fall back to 3 seconds")
    expect(settings.edgeIconOpacityPercent == 35, "unsupported icon opacity should fall back to 35 percent")
}

func testUnsupportedEdgeAutoHideSettingsAssignedAtRuntimeFallBackToDefaults() {
    var settings = ClockSettings()
    settings.autoHideDelaySeconds = 2
    settings.edgeIconOpacityPercent = 30

    expect(settings.autoHideDelaySeconds == 3, "unsupported runtime delays should fall back to 3 seconds")
    expect(settings.edgeIconOpacityPercent == 35, "unsupported runtime opacity should fall back to 35 percent")
}

func testUserDefaultsRejectsMalformedEdgeSettingsAndPersistsValidPresets() {
    let suiteName = "ClockWidgetCoreBehaviorTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.set("true", forKey: "clock.isDesktopEdgeAutoHideEnabled")
    defaults.set(2, forKey: "clock.isWindowEdgeSnapEnabled")
    defaults.set(true, forKey: "clock.autoHideDelaySeconds")
    defaults.set("35", forKey: "clock.edgeIconOpacityPercent")
    let store = UserDefaultsSettingsStore(userDefaults: defaults)
    let malformed = ClockSettings.load(from: store)

    expect(!malformed.isDesktopEdgeAutoHideEnabled && !malformed.isWindowEdgeSnapEnabled, "non-boolean saved switches should fall back to disabled")
    expect(malformed.autoHideDelaySeconds == 3, "a boolean delay should be invalid even though its numeric value is a preset")
    expect(malformed.edgeIconOpacityPercent == 35, "invalid opacity should use the default")

    for delay in [1.0, 3.0, 5.0, 10.0] {
        for opacity in [20.0, 35.0, 50.0] {
            let settings = ClockSettings(isDesktopEdgeAutoHideEnabled: true, autoHideDelaySeconds: delay, edgeIconOpacityPercent: opacity)
            settings.save(to: store)
            let reloaded = ClockSettings.load(from: store)
            expect(reloaded == settings, "all documented presets should round-trip through UserDefaults: expected \(settings), got \(reloaded)")
        }
    }
}

func testDesktopEdgeAttachmentSnapsWithinThresholdAndClampsAlongEdge() {
    let available = ClockDesktopFrame(x: 0, y: 0, width: 1000, height: 800)
    let nearLeft = ClockDesktopFrame(x: 8, y: 760, width: 200, height: 80)

    let attachment = ClockDesktopEdgeGeometry.attachment(
        for: nearLeft,
        within: available
    )

    expect(attachment?.edge == .left, "nearest available edge should be selected")
    expect(attachment?.frame == ClockDesktopFrame(x: 0, y: 720, width: 200, height: 80), "attached frame should align and remain within the usable area")
}

func testDesktopEdgeAttachmentDoesNotSnapWhenOutsideThreshold() {
    let available = ClockDesktopFrame(x: 0, y: 0, width: 1000, height: 800)
    let centered = ClockDesktopFrame(x: 400, y: 300, width: 200, height: 80)

    expect(
        ClockDesktopEdgeGeometry.attachment(for: centered, within: available) == nil,
        "frames away from the usable-area edges should remain free-floating"
    )
}

func testDesktopEdgeAttachmentSupportsAllFourUsableEdges() {
    let available = ClockDesktopFrame(x: 0, y: 0, width: 1000, height: 800)
    let cases: [(ClockDesktopFrame, ClockDesktopEdge, ClockDesktopFrame)] = [
        (ClockDesktopFrame(x: 791, y: 300, width: 200, height: 80), .right, ClockDesktopFrame(x: 800, y: 300, width: 200, height: 80)),
        (ClockDesktopFrame(x: 300, y: 8, width: 200, height: 80), .bottom, ClockDesktopFrame(x: 300, y: 0, width: 200, height: 80)),
        (ClockDesktopFrame(x: 300, y: 711, width: 200, height: 80), .top, ClockDesktopFrame(x: 300, y: 720, width: 200, height: 80))
    ]

    for (frame, expectedEdge, expectedFrame) in cases {
        let attachment = ClockDesktopEdgeGeometry.attachment(for: frame, within: available)
        expect(attachment?.edge == expectedEdge, "attachment should detect each usable-area edge")
        expect(attachment?.frame == expectedFrame, "attachment should align each detected usable-area edge")
    }
}

func testCollapsedFrameAndRestoreIconStayNearSelectedDesktopEdge() {
    let screen = ClockDesktopFrame(x: 0, y: 0, width: 1000, height: 800)
    let usable = ClockDesktopFrame(x: 0, y: 25, width: 1000, height: 750)
    let clock = ClockDesktopFrame(x: 0, y: 400, width: 220, height: 80)

    let collapsed = ClockDesktopEdgeGeometry.collapsedFrame(for: clock, edge: .left, within: screen)
    let icon = ClockDesktopEdgeGeometry.restoreIconFrame(near: clock, edge: .left, size: 28, within: usable)

    expect(collapsed.maxX < screen.minX, "collapsed clock should be completely outside the screen")
    expect(icon.width == 28 && icon.height == 28, "restore icon should use the requested size")
    expect(icon.minX >= usable.minX && icon.maxX <= usable.maxX, "restore icon should remain in the usable screen area")
    expect(icon.minY >= usable.minY && icon.maxY <= usable.maxY, "restore icon should avoid the menu bar and Dock area")
    expect(icon.x == usable.minX, "restore icon should sit directly at the attached edge")
}

func testAutoHideCountdownPausesForInteractionAndRestartsAfterLeaving() {
    var state = ClockAutoHideState()
    state.setEnabled(true)
    state.beginDragging()
    expect(!state.shouldCountDown, "dragging should pause the countdown")

    state.endDragging(isAttached: true)
    expect(state.shouldCountDown, "dropping at a desktop edge should start the countdown")
    state.setMenuOpen(true)
    expect(!state.shouldCountDown, "an open menu should pause the countdown")
    state.setMenuOpen(false)
    expect(state.shouldCountDown, "closing the menu should restart the countdown")
    state.collapse()
    expect(state.isCollapsed, "the countdown should collapse an attached clock")
    state.restore()
    expect(!state.shouldCountDown, "hover restoration should keep the clock visible until the pointer leaves")
    state.setPointerInside(false)
    expect(state.shouldCountDown, "leaving a restored clock should restart the countdown")
    state.setEnabled(false)
    expect(!state.isCollapsed && !state.shouldCountDown, "disabling auto-hide should restore and cancel the countdown")
}

func testManualHideRemovesAutoHidePresentationUntilShownAgain() {
    var state = ClockAutoHideState()
    state.setEnabled(true)
    state.endDragging(isAttached: true)
    state.collapse()
    state.setManuallyHidden(true)

    expect(!state.isCollapsed && !state.shouldCountDown, "manual hide should remove the collapsed presentation and cancel auto-hide")
    state.setManuallyHidden(false)
    expect(state.shouldCountDown, "showing a manually hidden attached clock should allow auto-hide again")
}

func testWindowEdgeSnapUsesSixteenPointEntryAndTwentyFourPointReleaseDistances() {
    let target = ClockDesktopFrame(x: 100, y: 100, width: 600, height: 400)
    let nearTop = ClockDesktopFrame(x: 250, y: 516, width: 200, height: 80)
    let attached = ClockWindowEdgeGeometry.snappedFrame(for: nearTop, target: target, isAttached: false)
    expect(attached == ClockDesktopFrame(x: 250, y: 500, width: 200, height: 80), "clock bottom should snap at 16 pt while retaining its horizontal position")

    let withinRelease = ClockDesktopFrame(x: 280, y: 524, width: 200, height: 80)
    expect(ClockWindowEdgeGeometry.snappedFrame(for: withinRelease, target: target, isAttached: true)?.y == 500, "an attached clock should stay snapped through 24 pt")
    expect(ClockWindowEdgeGeometry.snappedFrame(for: withinRelease, target: target, isAttached: false) == nil, "a detached clock should not attach outside 16 pt")

    let beyondRelease = ClockDesktopFrame(x: 280, y: 525, width: 200, height: 80)
    expect(ClockWindowEdgeGeometry.snappedFrame(for: beyondRelease, target: target, isAttached: true) == nil, "dragging beyond 24 pt should release the clock")
    let outsideWidth = ClockDesktopFrame(x: 710, y: 500, width: 200, height: 80)
    expect(ClockWindowEdgeGeometry.snappedFrame(for: outsideWidth, target: target, isAttached: true) == nil, "a clock that no longer overlaps a window should release")
}

func testWindowEdgeSnapDoesNotAttachThroughAFrontmostWindow() {
    let clock = ClockDesktopFrame(x: 250, y: 510, width: 200, height: 80)
    let background = ClockWindowEdgeTarget(id: 2, frame: ClockDesktopFrame(x: 100, y: 100, width: 600, height: 400))
    let foreground = ClockWindowEdgeTarget(id: 1, frame: ClockDesktopFrame(x: 150, y: 200, width: 600, height: 500))

    expect(
        ClockWindowEdgeGeometry.attachment(for: clock, candidates: [foreground, background], attachedWindowID: nil) == nil,
        "a background window edge covered by the frontmost window must not attract the clock"
    )
    let attachment = ClockWindowEdgeGeometry.attachment(for: clock, candidates: [background], attachedWindowID: nil)
    expect(attachment?.targetID == 2, "the frontmost available window should attract the clock")
    expect(attachment?.frame.y == 500, "the clock bottom should align with the selected window top")
}

func testDistantForegroundWindowDoesNotBlockAnExposedWindowEdge() {
    let clock = ClockDesktopFrame(x: 250, y: 510, width: 200, height: 80)
    let distantForeground = ClockWindowEdgeTarget(id: 1, frame: ClockDesktopFrame(x: 100, y: 0, width: 600, height: 100))
    let exposedBackground = ClockWindowEdgeTarget(id: 2, frame: ClockDesktopFrame(x: 100, y: 100, width: 600, height: 400))
    let attachment = ClockWindowEdgeGeometry.attachment(
        for: clock, candidates: [distantForeground, exposedBackground], attachedWindowID: nil
    )
    expect(attachment?.targetID == 2 && attachment?.frame.y == 500, "a distant window must not block snapping to an exposed edge behind it")
}

func testDesktopEdgeResizeRetainsTheSelectedEdgeNearACorner() {
    let available = ClockDesktopFrame(x: 0, y: 0, width: 1000, height: 800)
    let resized = ClockDesktopFrame(x: 800, y: 0, width: 300, height: 80)
    let aligned = ClockDesktopEdgeGeometry.alignedFrame(for: resized, edge: .right, within: available)
    expect(aligned == ClockDesktopFrame(x: 700, y: 0, width: 300, height: 80), "resizing near a corner should retain the right attachment rather than switching to the bottom edge")
}

func testHexColorRoundTripsRGBAValues() {
    let color = RGBAColor(red: 51, green: 102, blue: 153, alpha: 204)
    let hex = HexColorCodec.hexString(from: color)
    let parsed = HexColorCodec.color(from: hex)

    expect(hex == "#336699CC", "RGBA color should encode to #RRGGBBAA")
    expect(parsed == color, "RGBA color should round-trip from hex")
}

func testClockViewSizingAddsPaddingAroundRenderedText() {
    let textSize = ClockTextMeasurer.Size(width: 240, height: 40)
    let fittedSize = ClockWidgetSizing.fittedSize(forTextSize: textSize)

    expect(fittedSize.width == 264, "widget width should add horizontal padding around rendered text")
    expect(fittedSize.height == 56, "widget height should add vertical padding around rendered text")
}

func testInteractionSurfaceUsesNonZeroAlphaForTransparentHitTesting() {
    expect(ClockInteractionSurface.hitTestAlpha > 0, "hit-test surface alpha must be non-zero")
    expect(ClockInteractionSurface.hitTestAlpha <= 0.01, "hit-test surface should remain visually transparent")
}

func testPinEnabledMapsToFloatingWindowLevel() {
    expect(WindowPinning.windowLevel(forPinnedState: true) == .floating, "pinned windows should float")
}

func testPinDisabledMapsToNormalWindowLevel() {
    expect(WindowPinning.windowLevel(forPinnedState: false) == .normal, "unpinned windows should be normal")
}

func testRefreshSchedulerTargetsSixtyFramesPerSecond() {
    expect(ClockRefreshPolicy.targetFramesPerSecond == 60, "refresh policy should target 60 fps")
    expect(
        abs(ClockRefreshPolicy.refreshInterval - (1.0 / 60.0)) < 0.000_001,
        "refresh interval should match 60 fps"
    )
}

func testMenuBarClockUsesDefaultMillisecondFormat() {
    let store = InMemorySettingsStore()
    let model = ClockDisplayModel(settingsStore: store)
    let date = Date(timeIntervalSince1970: 1.234)

    expect(
        model.displayText(for: date, timeZone: TimeZone(secondsFromGMT: 0)!) == "00:00:01.234",
        "menu bar clock should use the default millisecond format"
    )
}

func testMenuBarClockUsesConfiguredTimeFormat() {
    let store = InMemorySettingsStore()
    ClockSettings(timeFormat: "yyyy-MM-dd HH:mm:ss.SSS").save(to: store)
    let model = ClockDisplayModel(settingsStore: store)
    let date = Date(timeIntervalSince1970: 1.234)

    expect(
        model.displayText(for: date, timeZone: TimeZone(secondsFromGMT: 0)!) == "1970-01-01 00:00:01.234",
        "menu bar clock should use the configured time format"
    )
}

func testClockDisplayTextIsSharedAcrossSurfaces() {
    let store = InMemorySettingsStore()
    let model = ClockDisplayModel(settingsStore: store)
    let date = Date(timeIntervalSince1970: 1.234)
    var desktopText = ""
    var menuBarText = ""

    model.addObserver { text in
        desktopText = text
    }
    model.addObserver { text in
        menuBarText = text
    }
    model.refresh(date: date, timeZone: TimeZone(secondsFromGMT: 0)!)

    expect(desktopText == "00:00:01.234", "desktop clock should receive refreshed display text")
    expect(menuBarText == desktopText, "menu bar clock should receive the same display text")
}

func testFormatSelectionUpdatesAllClockSurfaces() {
    let store = InMemorySettingsStore()
    let model = ClockDisplayModel(settingsStore: store)
    let date = Date(timeIntervalSince1970: 1.234)
    var desktopText = ""
    var menuBarText = ""

    model.addObserver { text in
        desktopText = text
    }
    model.addObserver { text in
        menuBarText = text
    }
    model.updateTimeFormat("yyyy-MM-dd HH:mm:ss.SSS", refreshDate: date, timeZone: TimeZone(secondsFromGMT: 0)!)
    let reloaded = ClockSettings.load(from: store)

    expect(reloaded.timeFormat == "yyyy-MM-dd HH:mm:ss.SSS", "format selection should persist")
    expect(desktopText == "1970-01-01 00:00:01.234", "desktop clock should update after format selection")
    expect(menuBarText == desktopText, "menu bar clock should update after format selection")
}

func testAboutPageDisplaysDefaultAppVersion() {
    let content = AboutPageContent.defaultContent()

    expect(content.appName == "MacMillisecondClock", "about page should display the app name")
    expect(content.version == "0.4.0", "about page should use the 0.4.0 marketing version")
    expect(content.build == "alpha.1", "about page should use the alpha.1 prerelease build")
    expect(content.versionText == "Version v0.4.0-alpha.1", "about page should display the default prerelease version")
}

func testAboutPageDisplaysBuildNumberWhenAvailable() {
    let content = AboutPageContent(appName: "Clock", version: "2.1.0", build: "42")

    expect(content.versionText == "Version 2.1.0 (42)", "about page should include the build number")
}

func testAboutPageFormatsPrereleaseBuildAsSemver() {
    let content = AboutPageContent(appName: "Clock", version: "0.4.0", build: "alpha.1")

    expect(content.versionText == "Version v0.4.0-alpha.1", "about page should format prerelease builds as semver")
}

testDefaultSettingsUseMillisecondTimeFormat()
testClockFormatterRendersMilliseconds()
testCustomFormatPersistsAcrossSettingsReload()
testDefaultSettingsUseDefaultTextStyle()
testCustomTextStylePersistsAcrossSettingsReload()
testInvalidFontSizeFallsBackToDefault()
testEdgeAutoHideSettingsUseDocumentedDefaults()
testEdgeAutoHideSettingsPersistAcrossReload()
testInvalidEdgeAutoHideSettingsFallBackToDefaults()
testUnsupportedEdgeAutoHideSettingsAssignedAtRuntimeFallBackToDefaults()
testUserDefaultsRejectsMalformedEdgeSettingsAndPersistsValidPresets()
testDesktopEdgeAttachmentSnapsWithinThresholdAndClampsAlongEdge()
testDesktopEdgeAttachmentDoesNotSnapWhenOutsideThreshold()
testDesktopEdgeAttachmentSupportsAllFourUsableEdges()
testCollapsedFrameAndRestoreIconStayNearSelectedDesktopEdge()
testAutoHideCountdownPausesForInteractionAndRestartsAfterLeaving()
testManualHideRemovesAutoHidePresentationUntilShownAgain()
testWindowEdgeSnapUsesSixteenPointEntryAndTwentyFourPointReleaseDistances()
testWindowEdgeSnapDoesNotAttachThroughAFrontmostWindow()
testDistantForegroundWindowDoesNotBlockAnExposedWindowEdge()
testDesktopEdgeResizeRetainsTheSelectedEdgeNearACorner()
testHexColorRoundTripsRGBAValues()
testClockViewSizingAddsPaddingAroundRenderedText()
testInteractionSurfaceUsesNonZeroAlphaForTransparentHitTesting()
testPinEnabledMapsToFloatingWindowLevel()
testPinDisabledMapsToNormalWindowLevel()
testRefreshSchedulerTargetsSixtyFramesPerSecond()
testMenuBarClockUsesDefaultMillisecondFormat()
testMenuBarClockUsesConfiguredTimeFormat()
testClockDisplayTextIsSharedAcrossSurfaces()
testFormatSelectionUpdatesAllClockSurfaces()
testAboutPageDisplaysDefaultAppVersion()
testAboutPageDisplaysBuildNumberWhenAvailable()
testAboutPageFormatsPrereleaseBuildAsSemver()

print("ClockWidgetCoreBehaviorTests passed")
