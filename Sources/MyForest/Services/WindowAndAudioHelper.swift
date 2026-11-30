import AppKit
import Foundation
import SwiftUI

public struct MainWindowAccessor: NSViewRepresentable {
    public let alwaysOnTop: Bool

    public init(alwaysOnTop: Bool) {
        self.alwaysOnTop = alwaysOnTop
    }

    public func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                WindowAndAudioHelper.configureMainWindow(window, alwaysOnTop: alwaysOnTop)
            }
        }
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                WindowAndAudioHelper.configureMainWindow(window, alwaysOnTop: alwaysOnTop)
            }
        }
    }
}

@MainActor
public enum WindowAndAudioHelper {
    public static let mainWindowIdentifier = NSUserInterfaceItemIdentifier("MyForestMainWindow")
    public static weak var trackedMainWindow: NSWindow?

    public static func configureMainWindow(_ window: NSWindow, alwaysOnTop: Bool) {
        trackedMainWindow = window
        if window.identifier != mainWindowIdentifier {
            window.identifier = mainWindowIdentifier
        }
        window.title = "MyForest"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.level = alwaysOnTop ? .floating : .normal
    }

    public static func isMainWindow(_ window: NSWindow) -> Bool {
        if window === trackedMainWindow || window.identifier == mainWindowIdentifier {
            return true
        }
        let className = String(describing: type(of: window))
        if className.contains("StatusBar") || className.contains("Popover") || className.contains("MenuBar") {
            return false
        }
        if window is NSPanel {
            return false
        }
        return window.canBecomeMain
    }

    public static func applyAlwaysOnTop(_ enabled: Bool) {
        if let trackedMainWindow {
            trackedMainWindow.level = enabled ? .floating : .normal
        }
        for window in NSApplication.shared.windows where isMainWindow(window) {
            window.level = enabled ? .floating : .normal
        }
    }

    public static func activateMainWindow(alwaysOnTop: Bool = false, openWindowAction: (() -> Void)? = nil) {
        // 1. Dismiss any open MenuBarExtra window/panel so it releases key focus
        for window in NSApplication.shared.windows where !isMainWindow(window) {
            let className = String(describing: type(of: window))
            if !className.contains("NSStatusBarWindow") {
                window.orderOut(nil)
            }
        }

        // 2. Request SwiftUI to open/recreate the "main" Window scene
        openWindowAction?()

        // 3. Activate the app and bring the main window to the front
        focusMainWindowNow(alwaysOnTop: alwaysOnTop)
        DispatchQueue.main.async {
            focusMainWindowNow(alwaysOnTop: alwaysOnTop)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            focusMainWindowNow(alwaysOnTop: alwaysOnTop)
        }
    }

    private static func focusMainWindowNow(alwaysOnTop: Bool) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.unhide(nil)
        NSApplication.shared.activate()
        NSRunningApplication.current.activate(options: [.activateAllWindows])

        var candidates: [NSWindow] = []
        if let trackedMainWindow {
            candidates.append(trackedMainWindow)
        }
        for window in NSApplication.shared.windows where isMainWindow(window) {
            if !candidates.contains(where: { $0 === window }) {
                candidates.append(window)
            }
        }

        for window in candidates {
            configureMainWindow(window, alwaysOnTop: alwaysOnTop)
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }

    public static func playPlantSound(enabled: Bool) {
        guard enabled else { return }
        NSSound(named: NSSound.Name("Pop"))?.play()
    }

    public static func playBreakSound(enabled: Bool) {
        guard enabled else { return }
        NSSound(named: NSSound.Name("Ping"))?.play()
    }

    public static func playSuccessSound(enabled: Bool) {
        guard enabled else { return }
        NSSound(named: NSSound.Name("Glass"))?.play()
    }

    public static func playWitherSound(enabled: Bool) {
        guard enabled else { return }
        NSSound(named: NSSound.Name("Basso"))?.play()
    }

    public static func makeColoredMenuBarImage(
        text: String,
        color: NSColor = NSColor(calibratedRed: 1.0, green: 0.835, blue: 0.31, alpha: 1.0)
    ) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let attrString = NSAttributedString(string: text, attributes: attrs)
        let textSize = attrString.size()
        let icon = NSImage(systemSymbolName: "leaf.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 12.5, weight: .semibold))
        let iconSize = icon?.size ?? .zero
        let spacing: CGFloat = 4
        let width = max(1, ceil(iconSize.width + spacing + textSize.width))
        let height = max(ceil(textSize.height), ceil(iconSize.height), 18)

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            var xOffset: CGFloat = 0
            if let icon, let tinted = icon.copy() as? NSImage {
                tinted.isTemplate = false
                tinted.lockFocus()
                color.set()
                NSRect(origin: .zero, size: iconSize).fill(using: .sourceAtop)
                tinted.unlockFocus()
                let iconRect = NSRect(
                    x: 0,
                    y: (rect.height - iconSize.height) / 2.0,
                    width: iconSize.width,
                    height: iconSize.height
                )
                tinted.draw(in: iconRect)
                xOffset = iconSize.width + spacing
            }
            let textRect = NSRect(
                x: xOffset,
                y: (rect.height - textSize.height) / 2.0,
                width: textSize.width,
                height: textSize.height
            )
            attrString.draw(in: textRect)
            return true
        }
        image.isTemplate = false
        return image
    }
}
