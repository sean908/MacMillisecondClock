# MacMillisecondClock

[中文](README.zh-CN.md)

MacMillisecondClock is a lightweight native macOS floating clock widget that displays the current time with millisecond precision. It can stay above normal windows, be dragged around the desktop, and lets you customize the clock text style.

## Features

- Millisecond-precision time display
- Floating macOS widget window
- Pin-to-top behavior for normal app windows
- Drag the widget from the clock rectangle
- Right-click context menu from the clock rectangle
- Custom time format presets and custom format input
- Custom text color, font, and font size
- Automatic widget resizing when text style changes
- Optional desktop edge auto-hide with a hover-to-restore app icon
- Optional snapping to the top edge of the frontmost app window underneath the clock
- Native AppKit implementation with Swift Package Manager
- `.app` packaging script with app icon support

## Requirements

- macOS 13.0 or later
- Swift toolchain with Swift Package Manager
- Xcode Command Line Tools

The app is built locally for the architecture of the current machine unless you customize the build process.

## Use a Release Build

For normal use, download the latest `.app` package from GitHub Releases, unzip it if needed, and launch `MacMillisecondClock.app`.

Usage:

- Drag the clock rectangle to move the widget.
- Right-click the clock rectangle to open the context menu.
- Use the menu to toggle pinning, change the time format, customize text color, choose a font, adjust font size, or quit.
- Both the menu bar menu and the clock's right-click menu offer **Desktop Edge Auto-Hide** and **Window Edge Snap**. These are independent, default to off, and remember your choice after restarting.
- With **Desktop Edge Auto-Hide** on, drag near any edge of the screen's usable area and release. The clock snaps to the edge, avoiding the menu bar and Dock, then hides after the selected delay. A 28 pt app icon remains at that edge; hover over it to restore the clock. Leaving the restored clock starts the delay again. Dragging or opening either menu pauses the countdown.
- Choose **Auto-Hide Delay** (1, 3, 5, or 10 seconds; default 3) and **Edge Icon Opacity** (20%, 35%, or 50%; default 35%) in either menu. Changes take effect immediately and persist. Turning auto-hide off restores a collapsed clock. **Hide Clock Window** in the menu bar hides it without leaving a restore icon; use **Show Clock Window** to bring it back.
- With **Window Edge Snap** on, drag the clock's bottom edge within 16 pt of the top of the frontmost normal app window underneath it. It snaps to that top edge while you slide horizontally, then releases when dragged more than 24 pt away. This setting does not change desktop auto-hide. Window detection reads window bounds and stacking order; it does not capture window contents.

## DIY: Build, Test, and Package

Clone the repository:

```sh
git clone git@github.com:sean908/MacMillisecondClock.git
cd MacMillisecondClock
```

### Build

Build the executable:

```sh
swift build
```

Run the app from SwiftPM:

```sh
swift run MacMillisecondClock
```

### Test

Run the project test gate:

```sh
sh scripts/test.sh
```

This runs a debug build and the executable behavior tests in `ClockWidgetCoreBehaviorTests`.

### Package as `.app`

Build a release `.app` bundle:

```sh
sh scripts/package-app.sh
```

The packaged app is written to:

```text
dist/MacMillisecondClock.app
```

If `assets/AppIcon.png` exists and is square, the packaging script generates a macOS `.icns` file and embeds it into the app bundle.

## License

MIT License. See [LICENSE](LICENSE).
