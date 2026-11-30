import AppKit
import SwiftUI

@main
struct MyForestApp: App {
    @StateObject private var store = ForestStore()

    init() {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--export-screenshots"), idx + 1 < args.count {
            let outputDir = args[idx + 1]
            do {
                try SnapshotExporter.exportAllViews(to: outputDir)
                print("Exported snapshots to \(outputDir)")
                exit(0)
            } catch {
                fputs("Failed exporting snapshots: \(error)\n", stderr)
                exit(1)
            }
        }

        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        Window("MyForest", id: "main") {
            MainWindowView(store: store)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuBarPopoverView(store: store)
                .preferredColorScheme(.dark)
        } label: {
            if store.isRestingPhase && !store.menuBarLabel.isEmpty {
                Image(nsImage: WindowAndAudioHelper.makeColoredMenuBarImage(text: store.menuBarLabel))
            } else {
                HStack(spacing: 4) {
                    Image(systemName: store.phase == .focusing ? "leaf.fill" : "tree.fill")
                    if !store.menuBarLabel.isEmpty {
                        Text(store.menuBarLabel)
                            .monospacedDigit()
                    }
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
