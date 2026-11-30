import AppKit
import Foundation

@MainActor
public enum MyForestTestSuite {
    private static var passedCount = 0
    private static var failedCount = 0

    private static func assertTrue(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #fileID, line: Int = #line) {
        if condition() {
            passedCount += 1
        } else {
            failedCount += 1
            fputs("❌ Assertion failed at \(file):\(line) — \(message)\n", stderr)
        }
    }

    private static func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "", file: String = #fileID, line: Int = #line) {
        if actual == expected {
            passedCount += 1
        } else {
            failedCount += 1
            fputs("❌ Assertion failed at \(file):\(line) — expected \(expected), got \(actual). \(message)\n", stderr)
        }
    }

    private static func makeIsolatedStore(seedSample: Bool = false) -> (ForestStore, URL) {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MyForestTests_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let fileURL = tempDir.appendingPathComponent("test_forest_data.json")
        let storage = StorageService(customFileURL: fileURL)
        let store = ForestStore(storage: storage, seedSampleIfNew: seedSample)
        return (store, tempDir)
    }

    public static func runAll() -> Bool {
        print("🌲 Ejecutando suite de pruebas unitarias de MyForest...\n")

        testGrowthStageProgression()
        testCancelDuringGracePeriodDoesNotWitherTree()
        testGiveUpAfterGracePeriodPlantsWitheredTree()
        testCompletingPomodoroAndTaskAnalytics()
        testIsometricGridLayoutNoCollisionsAndDepthSorted()
        testStorageRoundTripPersistence()
        testWindowActivationFromMenuBar()
        testForestBackwardOnlyDateNavigation()
        testGeneralTimeTrackingAndControlledPomodoroBreaks()
        testStopwatchModeAndTenHourLimit()
        testDayRolloverUpdatesDefaultAnchorDateToToday()
        testTodoCreationCompletionDeletionAndProjectSync()
        testFocusSessionTracksTimeOnTodoAndProject()
        testCompletingTodoDuringActiveSessionPreservesTime()
        testDeletingProjectReassignsOrphanedTodos()
        testTodoPersistenceAndLegacyJsonDecoding()

        print("\n--------------------------------------------------")
        print("✅ Aserciones exitosas: \(passedCount)")
        if failedCount > 0 {
            print("❌ Aserciones fallidas: \(failedCount)")
            return false
        } else {
            print("🎉 Todas las pruebas unitarias de MyForest pasaron exitosamente.")
            return true
        }
    }

    private static func testGrowthStageProgression() {
        print("• [TEST 1/6] testGrowthStageProgression")
        assertEqual(GrowthStage.from(progress: 0.0), .seed)
        assertEqual(GrowthStage.from(progress: 0.14), .seed)
        assertEqual(GrowthStage.from(progress: 0.15), .sprout)
        assertEqual(GrowthStage.from(progress: 0.39), .sprout)
        assertEqual(GrowthStage.from(progress: 0.40), .sapling)
        assertEqual(GrowthStage.from(progress: 0.69), .sapling)
        assertEqual(GrowthStage.from(progress: 0.70), .youngTree)
        assertEqual(GrowthStage.from(progress: 0.98), .youngTree)
        assertEqual(GrowthStage.from(progress: 1.0), .matureTree)
        assertEqual(GrowthStage.from(progress: 0.5, isWithered: true), .withered)
    }

    private static func testCancelDuringGracePeriodDoesNotWitherTree() {
        print("• [TEST 2/6] testCancelDuringGracePeriodDoesNotWitherTree")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        store.setFocusMinutes(25)
        store.startFocusSession()
        assertEqual(store.phase, .focusing)
        assertTrue(store.isWithinGracePeriod, "Should start inside 10s grace period")

        // Advance 5 seconds (still inside 10s grace period)
        store.advanceTimer(by: 5)
        assertTrue(store.isWithinGracePeriod, "At 5s should still be inside grace period")
        assertEqual(store.graceRemainingSeconds, 5)

        // Cancel during grace period
        store.requestCancelOrGiveUp()
        assertEqual(store.phase, .idle)
        assertEqual(store.showGiveUpConfirmation, false)
        assertEqual(store.sessions.count, 0, "No withered tree should be planted during grace period")
    }

    private static func testGiveUpAfterGracePeriodPlantsWitheredTree() {
        print("• [TEST 3/6] testGiveUpAfterGracePeriodPlantsWitheredTree")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        store.setFocusMinutes(25)
        store.selectSpecies(.sakura)
        store.startFocusSession()

        // Advance 15 minutes (900s, past 10s grace period) and abandon
        store.advanceTimer(by: 15 * 60)
        assertEqual(store.isWithinGracePeriod, false)

        store.requestCancelOrGiveUp()
        assertEqual(store.showGiveUpConfirmation, true)

        store.confirmGiveUp()
        assertEqual(store.phase, .idle)
        assertEqual(store.sessions.count, 1)
        assertEqual(store.sessions.first?.status, .withered)
        assertEqual(store.sessions.first?.species, .sakura)
        assertEqual(store.totalFocusMinutesInPeriod, 15, "Abandoned session duration must count in total time")
        assertEqual(store.todayMinutes(for: store.selectedTask), 15, "Abandoned session duration must count in today task minutes")
        assertEqual(store.currentWeekMinutes(for: store.selectedTask), 15, "Abandoned session duration must count in weekly task minutes")
        let taskStat = store.taskStatsInPeriod.first(where: { $0.task.id == store.selectedTask.id })
        assertEqual(taskStat?.totalMinutes, 15)
        assertEqual(taskStat?.formattedHoursAndMinutes, "0h 15m")
    }

    private static func testCompletingPomodoroAndTaskAnalytics() {
        print("• [TEST 4/6] testCompletingPomodoroAndTaskAnalytics")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        let customTask = store.addTask(
            name: "Desarrollo Swift",
            colorHex: "#2ECC71",
            iconName: "laptopcomputer",
            dailyGoalMinutes: 90,
            weeklyGoalMinutes: 450
        )
        assertEqual(customTask.weeklyGoalMinutes, 450)
        store.selectedTaskId = customTask.id
        store.setFocusMinutes(45)
        store.selectSpecies(.oak)

        store.startFocusSession()
        store.advanceTimer(by: 45 * 60)

        assertEqual(store.phase, .idle, "Completing a session must return directly to home (.idle)")
        assertEqual(store.lastPlantedSession?.status, .completed)
        assertEqual(store.sessions.count, 1)
        assertEqual(store.completedSessionsInPeriod.count, 1)
        assertEqual(store.totalFocusMinutesInPeriod, 45)
        assertEqual(store.todayMinutes(for: customTask), 45)
        assertEqual(store.currentWeekMinutes(for: customTask), 45)
    }

    private static func testIsometricGridLayoutNoCollisionsAndDepthSorted() {
        print("• [TEST 5/6] testIsometricGridLayoutNoCollisionsAndDepthSorted")
        let tasks = TaskItem.defaultTasks()
        let tasksById = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let sessions = StorageService.generateInitialSampleSessions(for: tasks)

        let (gridSize, placedTrees) = IsometricGridLayout.layout(
            sessions: sessions,
            tasksById: tasksById
        )

        assertTrue(gridSize >= 5, "Grid size must be at least 5x5")
        assertEqual(placedTrees.count, sessions.count)

        let uniqueCoords = Set(placedTrees.map { $0.coordinate })
        assertEqual(uniqueCoords.count, placedTrees.count, "Every planted tree must have a unique isometric tile coordinate")

        for i in 1..<placedTrees.count {
            assertTrue(
                placedTrees[i - 1].depthKey <= placedTrees[i].depthKey,
                "Trees must be depth-sorted back-to-front by (row + col)"
            )
        }
    }

    private static func testStorageRoundTripPersistence() {
        print("• [TEST 6/6] testStorageRoundTripPersistence")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        let task = store.addTask(name: "Arquitectura", colorHex: "#3498DB")
        store.selectedTaskId = task.id
        store.setFocusMinutes(30)
        store.startFocusSession()
        store.advanceTimer(by: 30 * 60)

        let fileURL = tempDir.appendingPathComponent("test_forest_data.json")
        let reloadedStore = ForestStore(storage: StorageService(customFileURL: fileURL), seedSampleIfNew: false)

        assertTrue(reloadedStore.tasks.contains(where: { $0.name == "Arquitectura" }), "Persisted custom task should reload")
        assertEqual(reloadedStore.sessions.count, 1)
        assertEqual(reloadedStore.sessions.first?.actualMinutes, 30)
    }

    private static func testWindowActivationFromMenuBar() {
        print("• [TEST 7/7] testWindowActivationFromMenuBar")
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 615),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 265, height: 180),
            styleMask: [.nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        WindowAndAudioHelper.configureMainWindow(window, alwaysOnTop: true)
        assertTrue(WindowAndAudioHelper.isMainWindow(window), "Configured NSWindow must be recognized as main window")
        assertEqual(WindowAndAudioHelper.isMainWindow(panel), false, "NSPanel (MenuBarExtra) must not be treated as main window")
        assertEqual(window.isReleasedWhenClosed, false, "Main window should not be deallocated when closed")
        assertEqual(window.level, .floating)

        // Simulate closing the main window and reopening via MenuBar button action
        window.orderOut(nil)
        var openWindowCalled = false
        WindowAndAudioHelper.activateMainWindow(alwaysOnTop: true) {
            openWindowCalled = true
        }
        assertTrue(openWindowCalled, "activateMainWindow must invoke SwiftUI openWindow callback")
    }

    private static func testForestBackwardOnlyDateNavigation() {
        print("• [TEST 8/8] testForestBackwardOnlyDateNavigation")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.selectedTimeRange = .day
        assertTrue(store.isViewingCurrentPeriod, "Initially should view current day")
        assertEqual(store.canStepForward, false, "Cannot step forward into the future from today")

        // Attempting to step forward (+1) from today must be ignored
        let initialAnchor = store.anchorDate
        store.stepDate(by: 1)
        assertEqual(store.anchorDate, initialAnchor, "Stepping forward into future must not be allowed")
        assertTrue(store.isViewingCurrentPeriod, "Still on current day after ignored forward step")

        // Stepping backward twice (-2 days) enables stepping forward
        store.stepDate(by: -1)
        store.stepDate(by: -1)
        assertEqual(store.isViewingCurrentPeriod, false, "Stepping backward must move to past period")
        assertEqual(store.canStepForward, true, "Should allow stepping forward when in the past")

        // Stepping forward once (+1 day) moves to yesterday
        store.stepDate(by: 1)
        assertEqual(store.isViewingCurrentPeriod, false, "One step forward from -2 days is yesterday")
        assertEqual(store.canStepForward, true, "Yesterday can still step forward to today")

        // Jumping to today restores current day and disables forward step
        store.jumpToToday()
        assertTrue(store.isViewingCurrentPeriod, "jumpToToday must return to the current day")
        assertEqual(store.canStepForward, false, "At today, forward stepping is disabled again")
    }

    private static func testGeneralTimeTrackingAndControlledPomodoroBreaks() {
        print("• [TEST 9/9] testGeneralTimeTrackingAndControlledPomodoroBreaks")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false

        // 1. Default base mode is general Time Tracking (pomodoroModeEnabled == false)
        assertEqual(store.pomodoroModeEnabled, false, "Base mode must be general time tracking, not Pomodoro")
        store.setFocusMinutes(60)
        store.startFocusSession()
        assertEqual(store.subPhase, .working)

        // Work 40m, then take manual 10m break, then work 10m -> total 60m general objective reached
        store.advanceTimer(by: 40 * 60)
        assertEqual(store.phase, .focusing)
        store.toggleWorkOrBreak()
        assertEqual(store.subPhase, .resting)
        store.advanceTimer(by: 10 * 60)
        assertEqual(store.elapsedBreakSeconds, 10 * 60)
        store.toggleWorkOrBreak()
        assertEqual(store.subPhase, .working)
        store.advanceTimer(by: 10 * 60)

        assertEqual(store.phase, .idle, "General time target (work + break) must complete at 60m and return directly to .idle")
        assertEqual(store.lastPlantedSession?.status, .completed)
        assertEqual(store.lastPlantedSession?.actualMinutes, 60)
        assertEqual(store.lastPlantedSession?.workMinutes, 50)
        assertEqual(store.lastPlantedSession?.breakMinutes, 10)

        // 2. Enable Pomodoro Mode (Controlled Breaks: 25m work / 5m break) on a 60m general objective
        store.setPomodoroMode(true)
        store.setPomodoroCycle(workMinutes: 25, breakMinutes: 5)
        store.setFocusMinutes(60)
        assertEqual(store.settings.breakSoundEnabled, true)
        store.toggleBreakSound()
        assertEqual(store.settings.breakSoundEnabled, false)
        store.toggleBreakSound()
        assertEqual(store.settings.breakSoundEnabled, true)

        store.startFocusSession()
        assertEqual(store.isRestingPhase, false)

        // Advance 25m -> automatically enters controlled break (.resting)
        store.advanceTimer(by: 25 * 60)
        assertEqual(store.subPhase, .resting, "After 25m work in Pomodoro mode, must auto-switch to controlled break")
        assertEqual(store.isRestingPhase, true, "isRestingPhase must be true during Pomodoro break")
        assertEqual(store.pomodoroBlockRemainingSeconds, 5 * 60)

        // Advance 5m of controlled break -> automatically returns to work (.working)
        store.advanceTimer(by: 5 * 60)
        assertEqual(store.subPhase, .working, "After 5m controlled break, must auto-switch back to work")
        assertEqual(store.isRestingPhase, false, "isRestingPhase must be false when back to work")
        assertEqual(store.elapsedWorkSeconds, 25 * 60)
        assertEqual(store.elapsedBreakSeconds, 5 * 60)
        assertEqual(store.remainingSeconds, 30 * 60)

        // Advance remaining 30m (25m work + 5m break) -> completes 60m session and returns to .idle
        store.advanceTimer(by: 30 * 60)
        assertEqual(store.phase, .idle)
        assertEqual(store.lastPlantedSession?.status, .completed)
        assertEqual(store.lastPlantedSession?.actualMinutes, 60)
        assertEqual(store.lastPlantedSession?.workMinutes, 50)
        assertEqual(store.lastPlantedSession?.breakMinutes, 10)
        assertEqual(store.lastPlantedSession?.wasPomodoroMode, true)
    }

    private static func testStopwatchModeAndTenHourLimit() {
        print("• [TEST 10/10] testStopwatchModeAndTenHourLimit")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        store.setTrackingMode(.stopwatch)
        assertEqual(store.trackingMode, .stopwatch)
        assertEqual(store.totalDurationSeconds, 10 * 3600, "Stopwatch limit must be 10 hours (36,000s)")
        assertEqual(store.formattedTimeRemaining, "00:00", "Stopwatch starts counting up from 00:00")

        // 1. Run stopwatch for 1h 15m (4500s) and finish manually
        store.startFocusSession()
        store.advanceTimer(by: 75 * 60)
        assertEqual(store.phase, .focusing)
        assertEqual(store.formattedTimeRemaining, "01:15:00")
        assertEqual(store.currentGrowthStage, .matureTree)

        store.finishStopwatchSession()
        assertEqual(store.phase, .idle, "Finishing stopwatch session must return directly to .idle")
        assertEqual(store.lastPlantedSession?.status, .completed)
        assertEqual(store.lastPlantedSession?.actualMinutes, 75)

        // 2. Run stopwatch up to/past the 10-hour limit -> auto-completes at exactly 10h (600m) and returns to .idle
        store.startFocusSession()
        store.advanceTimer(by: 11 * 3600)
        assertEqual(store.phase, .idle, "Stopwatch must auto-complete and return directly to .idle when reaching the 10h limit")
        assertEqual(store.lastPlantedSession?.status, .completed)
        assertEqual(store.lastPlantedSession?.actualMinutes, 600, "Recorded session must be capped at 600m (10h)")
    }

    private static func testDayRolloverUpdatesDefaultAnchorDateToToday() {
        print("• [TEST 11/11] testDayRolloverUpdatesDefaultAnchorDateToToday")
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MyForestTests_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("test_forest_data.json")
        let storage = StorageService(customFileURL: fileURL)

        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        // Simulate launching the app yesterday and leaving it running overnight
        let store = ForestStore(storage: storage, seedSampleIfNew: false, initialNow: yesterday)
        store.selectedTimeRange = .day
        assertEqual(store.formattedPeriodTitle, "Ayer", "Before rollover check, yesterday's anchorDate would read as Ayer today")

        // When day rollover is detected today (via system notification, wake, focus, or starting a session), anchorDate updates to today
        store.refreshCurrentDayIfNeeded(now: today)
        assertTrue(calendar.isDateInToday(store.anchorDate), "anchorDate must advance to today on day rollover")
        assertEqual(store.formattedPeriodTitle, "Hoy", "Default period title must now be Hoy")
        assertTrue(store.isViewingCurrentPeriod, "isViewingCurrentPeriod must be true after day rollover")
    }

    private static func testTodoCreationCompletionDeletionAndProjectSync() {
        print("• [TEST 12/16] testTodoCreationCompletionDeletionAndProjectSync")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let projectA = store.activeTasks[0]
        let projectB = store.activeTasks[1]

        // Blank title is rejected
        assertTrue(store.addTodo(title: "   ", projectId: projectA.id) == nil, "Blank todo title must not be created")

        let todoA = store.addTodo(title: "  Escribir endpoints API  ", projectId: projectA.id)!
        let todoB = store.addTodo(title: "Prototipo de iconos", projectId: projectB.id)!
        assertEqual(todoA.title, "Escribir endpoints API")
        assertEqual(todoA.projectId, projectA.id)
        assertEqual(store.pendingTodos.count, 2)
        assertEqual(store.completedTodos.count, 0)

        // Selecting todoB syncs active project to projectB
        store.selectTodo(todoB.id)
        assertEqual(store.selectedTodoId, todoB.id)
        assertEqual(store.selectedTaskId, projectB.id, "Selecting a todo must automatically select its associated project")

        // Switching project manually to projectA clears incompatible selectedTodoId
        store.selectProject(projectA.id)
        assertEqual(store.selectedTaskId, projectA.id)
        assertTrue(store.selectedTodoId == nil, "Switching to a different project must clear selectedTodoId")

        // Filtering by project
        store.todoFilterProjectId = projectB.id
        assertEqual(store.filteredPendingTodos.count, 1)
        assertEqual(store.filteredPendingTodos.first?.id, todoB.id)
        store.todoFilterProjectId = nil

        // Toggle completion
        store.selectTodo(todoA.id)
        store.toggleTodoCompletion(id: todoA.id)
        assertEqual(store.pendingTodos.count, 1)
        assertEqual(store.completedTodos.count, 1)
        assertTrue(store.selectedTodoId == nil, "Completing selected todo while idle should deselect it")

        // Clear completed and delete remaining
        store.clearCompletedTodos()
        assertEqual(store.completedTodos.count, 0)
        store.deleteTodo(id: todoB.id)
        assertEqual(store.todos.count, 0)
    }

    private static func testFocusSessionTracksTimeOnTodoAndProject() {
        print("• [TEST 13/16] testFocusSessionTracksTimeOnTodoAndProject")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        let project = store.activeTasks[1]
        let todo = store.addTodo(title: "Diseñar pantalla To-Do", projectId: project.id)!

        // 1. Timer session launched directly from To-Do
        store.setTrackingMode(.timer)
        store.setFocusMinutes(30)
        store.startFocusOnTodo(id: todo.id, navigateToTimer: true)
        assertEqual(store.activeTab, .plant)
        assertEqual(store.selectedTaskId, project.id)
        assertEqual(store.selectedTodoId, todo.id)
        assertEqual(store.phase, .focusing)

        // Check live tracked seconds mid-session
        store.advanceTimer(by: 10 * 60)
        assertEqual(store.liveTrackedSeconds(for: todo.id), 10 * 60)

        // Finish remaining 20m -> completes 30m session
        store.advanceTimer(by: 20 * 60)
        assertEqual(store.phase, .idle)
        assertEqual(store.trackedSeconds(for: todo.id), 30 * 60)
        assertEqual(store.todayMinutes(for: project), 30)
        assertEqual(store.sessions.last?.todoItemId, todo.id)
        assertEqual(store.sessions.last?.todoTitleSnapshot, "Diseñar pantalla To-Do")
        assertEqual(store.selectedTodoId, todo.id, "Pending todo remains selected for follow-up sessions")

        // 2. Stopwatch session on same To-Do adds 15m (total 45m)
        store.setTrackingMode(.stopwatch)
        store.startFocusOnTodo(id: todo.id, navigateToTimer: false)
        store.advanceTimer(by: 15 * 60)
        store.finishStopwatchSession()
        assertEqual(store.trackedSeconds(for: todo.id), 45 * 60)
        assertEqual(store.sessionCount(for: todo.id), 2)
        assertEqual(store.todayMinutes(for: project), 45)
        assertEqual(ForestStore.formatCompactDuration(seconds: store.trackedSeconds(for: todo.id)), "45m")

        // Deleting todo preserves historical snapshot title on past sessions
        store.deleteTodo(id: todo.id)
        assertEqual(store.todoTitle(for: store.sessions[0]), "Diseñar pantalla To-Do")
    }

    private static func testCompletingTodoDuringActiveSessionPreservesTime() {
        print("• [TEST 14/16] testCompletingTodoDuringActiveSessionPreservesTime")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        let project = store.activeTasks[0]
        let todo = store.addTodo(title: "Corregir bug de rollover", projectId: project.id)!

        store.setTrackingMode(.stopwatch)
        store.startFocusOnTodo(id: todo.id)
        store.advanceTimer(by: 12 * 60)

        // User checks off the task mid-session -> timer stays alive and credits time on finish
        store.toggleTodoCompletion(id: todo.id)
        assertEqual(store.phase, .focusing, "Completing a todo mid-session must not abort/wither the active timer")
        assertEqual(store.selectedTodoId, todo.id)

        store.advanceTimer(by: 3 * 60)
        store.finishStopwatchSession()
        assertEqual(store.phase, .idle)
        assertEqual(store.trackedSeconds(for: todo.id), 15 * 60)
        assertTrue(store.selectedTodoId == nil, "After finishing session on an already-completed todo, selectedTodoId should clear")
    }

    private static func testDeletingProjectReassignsOrphanedTodos() {
        print("• [TEST 15/16] testDeletingProjectReassignsOrphanedTodos")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let tempProject = store.addTask(name: "Proyecto Temporal", colorHex: "#E74C3C")
        let todo = store.addTodo(title: "Tarea temporal", projectId: tempProject.id)!
        store.todoFilterProjectId = tempProject.id

        store.deleteTask(id: tempProject.id)
        let reassigned = store.todosById[todo.id]
        assertTrue(reassigned != nil, "Todo should not be deleted when its project is removed")
        assertTrue(reassigned?.projectId != tempProject.id, "Orphaned todo must be reassigned to a surviving project")
        assertTrue(store.tasksById[reassigned!.projectId] != nil, "Reassigned projectId must reference an existing project")
        assertTrue(store.todoFilterProjectId == nil, "Deleted project filter should reset to nil")
    }

    private static func testTodoPersistenceAndLegacyJsonDecoding() {
        print("• [TEST 16/16] testTodoPersistenceAndLegacyJsonDecoding")
        let (store, tempDir) = makeIsolatedStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        store.settings.soundEnabled = false
        let project = store.activeTasks[0]
        let todo = store.addTodo(title: "Persistir To-Do", projectId: project.id)!
        store.setFocusMinutes(20)
        store.startFocusOnTodo(id: todo.id)
        store.advanceTimer(by: 20 * 60)

        // 1. Round-trip persistence check
        let fileURL = tempDir.appendingPathComponent("test_forest_data.json")
        let reloaded = ForestStore(storage: StorageService(customFileURL: fileURL), seedSampleIfNew: false)
        assertEqual(reloaded.todos.count, 1)
        assertEqual(reloaded.todos.first?.title, "Persistir To-Do")
        assertEqual(reloaded.trackedSeconds(for: todo.id), 20 * 60)

        // 2. Legacy JSON without "todos" or "todoItemId" must decode cleanly preserving sessions
        let legacyURL = tempDir.appendingPathComponent("legacy_forest_data.json")
        let legacyJSON = """
        {
          "tasks": [
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "name": "Programación",
              "colorHex": "#2ECC71",
              "iconName": "laptopcomputer",
              "dailyGoalMinutes": 100,
              "weeklyGoalMinutes": 500,
              "isArchived": false,
              "createdAt": "2026-01-01T10:00:00Z"
            }
          ],
          "sessions": [
            {
              "id": "99999999-9999-9999-9999-999999999999",
              "taskId": "11111111-1111-1111-1111-111111111111",
              "species": "pine",
              "startTime": "2026-01-01T10:00:00Z",
              "endTime": "2026-01-01T10:25:00Z",
              "plannedDurationSeconds": 1500,
              "actualDurationSeconds": 1500,
              "status": "completed",
              "note": "Legacy session"
            }
          ],
          "settings": {
            "defaultFocusMinutes": 25
          }
        }
        """
        try! legacyJSON.data(using: .utf8)!.write(to: legacyURL)
        let legacyStore = ForestStore(storage: StorageService(customFileURL: legacyURL), seedSampleIfNew: false)
        assertEqual(legacyStore.tasks.count, 1, "Legacy tasks must decode intact")
        assertEqual(legacyStore.sessions.count, 1, "Legacy sessions must decode intact without hitting fallback")
        assertEqual(legacyStore.sessions.first?.note, "Legacy session")
        assertTrue(legacyStore.sessions.first?.todoItemId == nil, "Legacy session todoItemId must default to nil")
        assertEqual(legacyStore.todos.count, 0, "Legacy JSON without todos key must default to empty todos array")
    }
}
