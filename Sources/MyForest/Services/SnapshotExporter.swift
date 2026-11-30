import AppKit
import Foundation
import SwiftUI

@MainActor
public enum SnapshotExporter {
    public static func exportAllViews(to directoryPath: String) throws {
        let dirURL = URL(fileURLWithPath: directoryPath, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let tempFile = dirURL.appendingPathComponent("snapshot_temp_store.json")
        try? FileManager.default.removeItem(at: tempFile)
        let storage = StorageService(customFileURL: tempFile)
        let store = ForestStore(storage: storage, seedSampleIfNew: true)

        // 1. Tab 1: Plantar (Idle state ready to plant, with linked To-Do)
        store.activeTab = .plant
        if let firstPending = store.pendingTodos.first {
            store.selectTodo(firstPending.id)
        }
        try render(
            view: MainWindowView(store: store).frame(width: 520, height: 630),
            to: dirURL.appendingPathComponent("01_plantar_idle.png")
        )

        // 2. Tab 1: Plantar (Focusing in progress - Young Tree)
        store.startFocusSession(customDurationSeconds: 25 * 60)
        store.advanceTimer(by: 19 * 60) // 76% progress -> Young Tree
        try render(
            view: MainWindowView(store: store).frame(width: 520, height: 630),
            to: dirURL.appendingPathComponent("02_plantar_focusing.png")
        )
        store.resetToIdle()

        // 3. Tab 2: To-Do List
        store.activeTab = .todo
        try render(
            view: MainWindowView(store: store).frame(width: 520, height: 630),
            to: dirURL.appendingPathComponent("03_todo_list.png")
        )

        // 4. Tab 3: Bosque 2.5D Isometric Plot (Month view with multiple species & projects)
        store.activeTab = .forest
        store.selectedTimeRange = .month
        if let linkedSession = store.completedSessionsInPeriod.first(where: { $0.todoItemId != nil }) ?? store.completedSessionsInPeriod.first {
            store.inspectedSessionId = linkedSession.id
        }
        try render(
            view: MainWindowView(store: store).frame(width: 520, height: 630),
            to: dirURL.appendingPathComponent("04_bosque_isometrico.png")
        )

        // 5. Tab 4: Proyectos & Estadísticas
        store.activeTab = .tasks
        store.selectedTimeRange = .month
        try render(
            view: MainWindowView(store: store).frame(width: 520, height: 630),
            to: dirURL.appendingPathComponent("05_proyectos_estadisticas.png")
        )

        // 6. MenuBar Popover with integrated To-Do list
        if let firstPending = store.pendingTodos.first {
            store.selectTodo(firstPending.id)
        }
        try render(
            view: MenuBarPopoverView(store: store),
            to: dirURL.appendingPathComponent("06_menubar_popover.png")
        )

        // 7. Sub-window: Crear Nuevo Proyecto (TaskEditorModalView)
        try render(
            view: TaskEditorModalView(
                title: "Crear Nuevo Proyecto",
                initialName: "Arquitectura Backend",
                initialColorHex: "#2ECC71",
                initialIconName: "chevron.left.forwardslash.chevron.right",
                initialWeeklyGoalMinutes: 480,
                onCancel: {},
                onSave: { _, _, _, _ in }
            ),
            to: dirURL.appendingPathComponent("07_nuevo_proyecto_modal.png")
        )

        try? FileManager.default.removeItem(at: tempFile)
    }

    private static func render<V: View>(view: V, to fileURL: URL) throws {
        _ = NSApplication.shared
        let rootView = view.environment(\.colorScheme, .dark)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.appearance = NSAppearance(named: .darkAqua)
        let fittingSize = hostingView.fittingSize
        let size = NSSize(
            width: max(1, ceil(fittingSize.width)),
            height: max(1, ceil(fittingSize.height))
        )
        hostingView.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hostingView
        window.layoutIfNeeded()
        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        hostingView.layoutSubtreeIfNeeded()

        let scale: CGFloat = 2.0
        let pixelWidth = Int(size.width * scale)
        let pixelHeight = Int(size.height * scale)
        guard let bitmapRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelWidth,
            pixelsHigh: pixelHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "SnapshotExporter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate bitmap"])
        }
        bitmapRep.size = size
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmapRep)

        guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "SnapshotExporter", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try pngData.write(to: fileURL)
        window.orderOut(nil)
    }
}
