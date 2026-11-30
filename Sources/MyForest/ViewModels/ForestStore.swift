import AppKit
import Combine
import Foundation
import SwiftUI

public enum AppTab: String, CaseIterable, Identifiable {
    case plant = "Plantar"
    case todo = "To-Do"
    case forest = "Bosque"
    case tasks = "Proyectos"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .plant: return "leaf.fill"
        case .todo: return "checklist"
        case .forest: return "tree.fill"
        case .tasks: return "chart.bar.xaxis"
        }
    }
}

public enum TimerPhase: Equatable {
    case idle
    case focusing
    case completed
    case onBreak
}

public enum SessionSubPhase: String, Equatable {
    case working = "Trabajo"
    case resting = "Descanso"
}

public struct TaskStatRow: Identifiable, Equatable {
    public var id: UUID { task.id }
    public let task: TaskItem
    public let totalMinutes: Int
    public let completedTrees: Int
    public let witheredTrees: Int
    public let percentage: Double

    public var formattedHoursAndMinutes: String {
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        return "\(h)h \(m)m"
    }
}

@MainActor
public final class ForestStore: ObservableObject {
    public static let gracePeriodSeconds: Int = 10
    public static let stopwatchLimitSeconds: Int = 10 * 3600 // 10h limit (36,000s)

    // MARK: - Navigation & Persisted Data
    @Published public var activeTab: AppTab = .plant
    @Published public private(set) var tasks: [TaskItem]
    @Published public private(set) var sessions: [PomodoroSession]
    @Published public private(set) var todos: [TodoItem]
    @Published public var settings: ForestSettings

    // MARK: - Active Session & Time Tracking State
    @Published public var trackingMode: TrackingMode
    @Published public var phase: TimerPhase = .idle
    @Published public var subPhase: SessionSubPhase = .working
    @Published public var pomodoroModeEnabled: Bool
    @Published public var pomodoroWorkMinutes: Int
    @Published public var pomodoroBreakMinutes: Int
    @Published public var selectedTaskId: UUID
    @Published public var selectedTodoId: UUID? = nil
    @Published public var selectedSpecies: TreeSpecies
    @Published public var selectedMinutes: Int
    @Published public var totalDurationSeconds: Int
    @Published public var remainingSeconds: Int
    @Published public var elapsedSeconds: Int = 0
    @Published public var elapsedWorkSeconds: Int = 0
    @Published public var elapsedBreakSeconds: Int = 0
    @Published public var currentBlockElapsedSeconds: Int = 0
    @Published public var showGiveUpConfirmation: Bool = false
    @Published public var lastPlantedSession: PomodoroSession?
    @Published public var sessionNoteDraft: String = ""

    // MARK: - Forest, To-Do & Analytics Filter State
    @Published public var selectedTimeRange: TimeRangeFilter = .day
    @Published public var anchorDate: Date = Date()
    @Published public var filterTaskId: UUID? = nil
    @Published public var todoFilterProjectId: UUID? = nil
    @Published public var inspectedSessionId: UUID? = nil

    private let storage: StorageService
    private var timerCancellable: AnyCancellable?
    private var dayChangeCancellables = Set<AnyCancellable>()
    private var sessionStartTime: Date?
    private var lastObservedDayStart: Date

    public init(
        storage: StorageService = StorageService(),
        seedSampleIfNew: Bool = true,
        initialNow: Date = Date()
    ) {
        self.storage = storage
        let loaded = storage.load(seedSampleIfNew: seedSampleIfNew)
        self.tasks = loaded.tasks
        self.sessions = loaded.sessions
        self.todos = loaded.todos
        self.settings = loaded.settings

        let firstTask = loaded.tasks.first(where: { !$0.isArchived }) ?? TaskItem.defaultTasks()[0]
        self.trackingMode = loaded.settings.trackingMode
        self.selectedTaskId = firstTask.id
        self.selectedSpecies = loaded.settings.selectedSpecies
        self.selectedMinutes = loaded.settings.defaultFocusMinutes
        self.pomodoroModeEnabled = loaded.settings.pomodoroModeEnabled
        self.pomodoroWorkMinutes = loaded.settings.pomodoroWorkMinutes
        self.pomodoroBreakMinutes = loaded.settings.pomodoroBreakMinutes
        let seconds = loaded.settings.trackingMode == .stopwatch
            ? Self.stopwatchLimitSeconds
            : loaded.settings.defaultFocusMinutes * 60
        self.totalDurationSeconds = seconds
        self.remainingSeconds = seconds
        self.anchorDate = initialNow
        self.lastObservedDayStart = Calendar.current.startOfDay(for: initialNow)

        setupDayRolloverObservers()
    }

    private func setupDayRolloverObservers() {
        // 1. System midnight calendar day change
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshCurrentDayIfNeeded()
            }
            .store(in: &dayChangeCancellables)

        // 2. Mac waking from sleep on a new day
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshCurrentDayIfNeeded()
            }
            .store(in: &dayChangeCancellables)

        // 3. App becoming active or any window becoming key on a new day
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshCurrentDayIfNeeded()
            }
            .store(in: &dayChangeCancellables)

        NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshCurrentDayIfNeeded()
            }
            .store(in: &dayChangeCancellables)
    }

    /// Detects wall-clock day rollovers when the app remains open across days and resets the default anchorDate to today.
    public func refreshCurrentDayIfNeeded(now: Date = Date()) {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        guard todayStart != lastObservedDayStart else { return }

        lastObservedDayStart = todayStart
        anchorDate = now
        inspectedSessionId = nil
        objectWillChange.send()
    }

    // MARK: - Computed Properties for Active Timer

    public var activeTasks: [TaskItem] {
        tasks.filter { !$0.isArchived }
    }

    public var tasksById: [UUID: TaskItem] {
        Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
    }

    public var selectedTask: TaskItem {
        tasksById[selectedTaskId] ?? activeTasks.first ?? TaskItem.defaultTasks()[0]
    }

    public var todosById: [UUID: TodoItem] {
        Dictionary(uniqueKeysWithValues: todos.map { ($0.id, $0) })
    }

    public var selectedTodo: TodoItem? {
        guard let id = selectedTodoId else { return nil }
        return todosById[id]
    }

    public var pendingTodos: [TodoItem] {
        todos
            .filter { !$0.isCompleted }
            .sorted { a, b in
                if a.createdAt != b.createdAt {
                    return a.createdAt > b.createdAt
                }
                return a.id.uuidString < b.id.uuidString
            }
    }

    public var completedTodos: [TodoItem] {
        todos
            .filter { $0.isCompleted }
            .sorted { a, b in
                let dateA = a.completedAt ?? a.createdAt
                let dateB = b.completedAt ?? b.createdAt
                if dateA != dateB {
                    return dateA > dateB
                }
                return a.id.uuidString < b.id.uuidString
            }
    }

    public var filteredPendingTodos: [TodoItem] {
        guard let projectId = todoFilterProjectId else { return pendingTodos }
        return pendingTodos.filter { $0.projectId == projectId }
    }

    public var filteredCompletedTodos: [TodoItem] {
        guard let projectId = todoFilterProjectId else { return completedTodos }
        return completedTodos.filter { $0.projectId == projectId }
    }

    public func trackedSeconds(for todoId: UUID) -> Int {
        sessions
            .filter { $0.todoItemId == todoId }
            .reduce(0) { $0 + $1.actualDurationSeconds }
    }

    public func liveTrackedSeconds(for todoId: UUID) -> Int {
        let persisted = trackedSeconds(for: todoId)
        if phase == .focusing && selectedTodoId == todoId {
            return persisted + elapsedSeconds
        }
        return persisted
    }

    public func sessionCount(for todoId: UUID) -> Int {
        sessions.filter { $0.todoItemId == todoId }.count
    }

    public func todoTitle(for session: PomodoroSession) -> String? {
        if let id = session.todoItemId, let live = todosById[id] {
            return live.title
        }
        return session.todoTitleSnapshot
    }

    public static func formatCompactDuration(seconds: Int) -> String {
        let clamped = max(0, seconds)
        guard clamped > 0 else { return "0m" }
        if clamped < 60 {
            return "\(clamped)s"
        }
        let totalMinutes = Int(round(Double(clamped) / 60.0))
        if totalMinutes >= 60 {
            let h = totalMinutes / 60
            let m = totalMinutes % 60
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(totalMinutes)m"
    }

    public var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        switch phase {
        case .idle:
            return 0.0
        case .focusing, .onBreak:
            return min(1.0, max(0.0, Double(elapsedSeconds) / Double(totalDurationSeconds)))
        case .completed:
            return 1.0
        }
    }

    public var currentGrowthStage: GrowthStage {
        switch phase {
        case .idle:
            if let last = lastPlantedSession, last.status == .withered {
                return .withered
            }
            return .sapling
        case .focusing:
            if trackingMode == .stopwatch {
                // In Stopwatch mode (up to 10h limit), reach full maturity over the first 60 minutes
                let maturitySeconds = Double(min(totalDurationSeconds, 60 * 60))
                let growthRatio = min(1.0, Double(elapsedSeconds) / max(1.0, maturitySeconds))
                return GrowthStage.from(progress: growthRatio, isWithered: false)
            }
            return GrowthStage.from(progress: progress, isWithered: false)
        case .completed:
            return .matureTree
        case .onBreak:
            return .matureTree
        }
    }

    public var isWithinGracePeriod: Bool {
        phase == .focusing && elapsedSeconds < Self.gracePeriodSeconds
    }

    public var graceRemainingSeconds: Int {
        max(0, Self.gracePeriodSeconds - elapsedSeconds)
    }

    public static func formatClock(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        if clamped >= 3600 {
            let hrs = clamped / 3600
            let mins = (clamped % 3600) / 60
            let secs = clamped % 60
            return String(format: "%02d:%02d:%02d", hrs, mins, secs)
        } else {
            let mins = clamped / 60
            let secs = clamped % 60
            return String(format: "%02d:%02d", mins, secs)
        }
    }

    public var formattedTimeRemaining: String {
        if trackingMode == .stopwatch {
            return Self.formatClock(elapsedSeconds)
        }
        return Self.formatClock(remainingSeconds)
    }

    public var pomodoroBlockRemainingSeconds: Int {
        let limit = (subPhase == .working ? pomodoroWorkMinutes : pomodoroBreakMinutes) * 60
        return min(remainingSeconds, max(0, limit - currentBlockElapsedSeconds))
    }

    public var formattedPomodoroBlockRemaining: String {
        Self.formatClock(pomodoroBlockRemainingSeconds)
    }

    public var isRestingPhase: Bool {
        (phase == .focusing && subPhase == .resting) || phase == .onBreak
    }

    public var menuBarLabel: String {
        switch phase {
        case .focusing:
            if subPhase == .resting {
                return "☕ \(formattedTimeRemaining)"
            }
            return formattedTimeRemaining
        case .onBreak:
            return "☕ \(formattedTimeRemaining)"
        case .idle, .completed:
            return ""
        }
    }

    // MARK: - Timer, Stopwatch & Pomodoro Controls

    public func setTrackingMode(_ mode: TrackingMode) {
        guard phase == .idle else { return }
        trackingMode = mode
        settings.trackingMode = mode
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        lastPlantedSession = nil
        if mode == .stopwatch {
            totalDurationSeconds = Self.stopwatchLimitSeconds
            remainingSeconds = Self.stopwatchLimitSeconds
        } else {
            totalDurationSeconds = selectedMinutes * 60
            remainingSeconds = totalDurationSeconds
        }
        persist()
    }

    public func setFocusMinutes(_ minutes: Int) {
        guard phase == .idle else { return }
        let clamped = max(1, min(600, minutes))
        selectedMinutes = clamped
        if trackingMode == .timer {
            totalDurationSeconds = clamped * 60
            remainingSeconds = totalDurationSeconds
        }
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        lastPlantedSession = nil
        settings.defaultFocusMinutes = clamped
        persist()
    }

    public func setPomodoroMode(_ enabled: Bool) {
        pomodoroModeEnabled = enabled
        settings.pomodoroModeEnabled = enabled
        currentBlockElapsedSeconds = 0
        persist()
    }

    public func setPomodoroCycle(workMinutes: Int, breakMinutes: Int) {
        pomodoroWorkMinutes = max(1, workMinutes)
        pomodoroBreakMinutes = max(1, breakMinutes)
        settings.pomodoroWorkMinutes = pomodoroWorkMinutes
        settings.pomodoroBreakMinutes = pomodoroBreakMinutes
        currentBlockElapsedSeconds = 0
        persist()
    }

    public func toggleWorkOrBreak() {
        guard phase == .focusing else { return }
        subPhase = (subPhase == .working) ? .resting : .working
        currentBlockElapsedSeconds = 0
        if subPhase == .resting {
            WindowAndAudioHelper.playBreakSound(enabled: settings.soundEnabled && settings.breakSoundEnabled)
        } else {
            WindowAndAudioHelper.playPlantSound(enabled: settings.soundEnabled)
        }
    }

    public func selectSpecies(_ species: TreeSpecies) {
        guard phase == .idle else { return }
        selectedSpecies = species
        settings.selectedSpecies = species
        lastPlantedSession = nil
        persist()
    }

    public func startFocusSession(customDurationSeconds: Int? = nil, now: Date = Date()) {
        refreshCurrentDayIfNeeded(now: now)
        stopTimer()
        showGiveUpConfirmation = false
        lastPlantedSession = nil
        sessionNoteDraft = ""

        let duration: Int
        if let customDurationSeconds {
            duration = customDurationSeconds
        } else if trackingMode == .stopwatch {
            duration = Self.stopwatchLimitSeconds
        } else {
            duration = selectedMinutes * 60
        }
        totalDurationSeconds = max(1, min(Self.stopwatchLimitSeconds, duration))
        remainingSeconds = totalDurationSeconds
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        subPhase = .working
        sessionStartTime = now
        phase = .focusing

        WindowAndAudioHelper.playPlantSound(enabled: settings.soundEnabled)
        startTicker()
    }

    public func finishStopwatchSession(now: Date = Date()) {
        guard phase == .focusing && trackingMode == .stopwatch else { return }
        completeCurrentSession(now: now)
    }

    /// Advances the timer toward the general session time objective (counting both work and break time)
    public func advanceTimer(by seconds: Int, now: Date = Date()) {
        guard phase == .focusing || phase == .onBreak else { return }

        let secondsToAdvance = min(max(0, seconds), totalDurationSeconds - elapsedSeconds)
        guard secondsToAdvance > 0 || remainingSeconds == 0 else { return }

        if phase == .focusing {
            if pomodoroModeEnabled {
                var rem = secondsToAdvance
                let workLimit = max(1, pomodoroWorkMinutes * 60)
                let breakLimit = max(1, pomodoroBreakMinutes * 60)
                var didTransitionBlock = false

                while rem > 0 {
                    let blockLimit = (subPhase == .working) ? workLimit : breakLimit
                    let neededInBlock = max(1, blockLimit - currentBlockElapsedSeconds)
                    let step = min(rem, neededInBlock)

                    if subPhase == .working {
                        elapsedWorkSeconds += step
                    } else {
                        elapsedBreakSeconds += step
                    }
                    elapsedSeconds += step
                    currentBlockElapsedSeconds += step
                    rem -= step

                    if currentBlockElapsedSeconds >= blockLimit && elapsedSeconds < totalDurationSeconds {
                        subPhase = (subPhase == .working) ? .resting : .working
                        currentBlockElapsedSeconds = 0
                        didTransitionBlock = true
                    }
                }

                if didTransitionBlock {
                    if subPhase == .resting {
                        WindowAndAudioHelper.playBreakSound(enabled: settings.soundEnabled && settings.breakSoundEnabled)
                    } else {
                        WindowAndAudioHelper.playPlantSound(enabled: settings.soundEnabled)
                    }
                }
            } else {
                // Base Time Tracking mode: continuous tracking where user can toggle work/rest freely
                if subPhase == .working {
                    elapsedWorkSeconds += secondsToAdvance
                } else {
                    elapsedBreakSeconds += secondsToAdvance
                }
                elapsedSeconds += secondsToAdvance
                currentBlockElapsedSeconds += secondsToAdvance
            }
        } else {
            elapsedSeconds = min(totalDurationSeconds, elapsedSeconds + secondsToAdvance)
        }

        remainingSeconds = max(0, totalDurationSeconds - elapsedSeconds)

        if remainingSeconds == 0 {
            if phase == .focusing {
                completeCurrentSession(now: now)
            } else if phase == .onBreak {
                finishBreak()
            }
        }
    }

    public func requestCancelOrGiveUp(now: Date = Date()) {
        guard phase == .focusing else { return }
        if isWithinGracePeriod {
            // Cancel within first 10 seconds: no tree is withered
            stopTimer()
            phase = .idle
            subPhase = .working
            elapsedSeconds = 0
            elapsedWorkSeconds = 0
            elapsedBreakSeconds = 0
            currentBlockElapsedSeconds = 0
            let defaultSec = trackingMode == .stopwatch ? Self.stopwatchLimitSeconds : selectedMinutes * 60
            totalDurationSeconds = defaultSec
            remainingSeconds = defaultSec
            showGiveUpConfirmation = false
        } else {
            showGiveUpConfirmation = true
        }
    }

    public func confirmGiveUp(now: Date = Date()) {
        guard phase == .focusing else { return }
        refreshCurrentDayIfNeeded(now: now)
        let start = sessionStartTime ?? now.addingTimeInterval(TimeInterval(-elapsedSeconds))
        stopTimer()
        showGiveUpConfirmation = false

        let linkedTodoId = selectedTodoId
        let linkedTodoTitle = selectedTodo?.title

        let witheredSession = PomodoroSession(
            taskId: selectedTask.id,
            todoItemId: linkedTodoId,
            todoTitleSnapshot: linkedTodoTitle,
            species: selectedSpecies,
            startTime: start,
            endTime: now,
            plannedDurationSeconds: trackingMode == .stopwatch ? max(1, elapsedSeconds) : totalDurationSeconds,
            actualDurationSeconds: max(1, elapsedSeconds),
            workDurationSeconds: elapsedWorkSeconds,
            breakDurationSeconds: elapsedBreakSeconds,
            wasPomodoroMode: pomodoroModeEnabled,
            status: .withered,
            note: "Sesión abandonada"
        )

        sessions.append(witheredSession)
        lastPlantedSession = witheredSession
        if let linkedTodoId, todosById[linkedTodoId]?.isCompleted == true {
            selectedTodoId = nil
        }
        phase = .idle
        subPhase = .working
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        let defaultSec = trackingMode == .stopwatch ? Self.stopwatchLimitSeconds : selectedMinutes * 60
        totalDurationSeconds = defaultSec
        remainingSeconds = defaultSec

        WindowAndAudioHelper.playWitherSound(enabled: settings.soundEnabled)
        persist()
    }

    public func completeCurrentSession(now: Date = Date()) {
        refreshCurrentDayIfNeeded(now: now)
        let recordedSeconds = trackingMode == .stopwatch
            ? min(Self.stopwatchLimitSeconds, max(1, elapsedSeconds))
            : totalDurationSeconds
        let start = sessionStartTime ?? now.addingTimeInterval(TimeInterval(-recordedSeconds))
        stopTimer()
        showGiveUpConfirmation = false

        let finalWork = (elapsedWorkSeconds + elapsedBreakSeconds == recordedSeconds)
            ? elapsedWorkSeconds
            : max(0, recordedSeconds - elapsedBreakSeconds)

        let linkedTodoId = selectedTodoId
        let linkedTodoTitle = selectedTodo?.title

        let completedSession = PomodoroSession(
            taskId: selectedTask.id,
            todoItemId: linkedTodoId,
            todoTitleSnapshot: linkedTodoTitle,
            species: selectedSpecies,
            startTime: start,
            endTime: now,
            plannedDurationSeconds: trackingMode == .stopwatch ? recordedSeconds : totalDurationSeconds,
            actualDurationSeconds: recordedSeconds,
            workDurationSeconds: finalWork,
            breakDurationSeconds: elapsedBreakSeconds,
            wasPomodoroMode: pomodoroModeEnabled,
            status: .completed,
            note: nil
        )

        sessions.append(completedSession)
        lastPlantedSession = completedSession
        if let linkedTodoId, todosById[linkedTodoId]?.isCompleted == true {
            selectedTodoId = nil
        }
        phase = .idle
        subPhase = .working
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        let defaultSec = trackingMode == .stopwatch ? Self.stopwatchLimitSeconds : selectedMinutes * 60
        totalDurationSeconds = defaultSec
        remainingSeconds = defaultSec

        WindowAndAudioHelper.playSuccessSound(enabled: settings.soundEnabled)
        persist()
    }

    public func saveNoteForLastSession() {
        guard let lastId = lastPlantedSession?.id else { return }
        let trimmed = sessionNoteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateSessionNote(sessionId: lastId, note: trimmed)
    }

    public func resetToIdle() {
        saveNoteForLastSession()
        stopTimer()
        phase = .idle
        subPhase = .working
        lastPlantedSession = nil
        sessionNoteDraft = ""
        elapsedSeconds = 0
        elapsedWorkSeconds = 0
        elapsedBreakSeconds = 0
        currentBlockElapsedSeconds = 0
        let defaultSec = trackingMode == .stopwatch ? Self.stopwatchLimitSeconds : selectedMinutes * 60
        totalDurationSeconds = defaultSec
        remainingSeconds = defaultSec
    }

    public func startBreak(minutes: Int) {
        saveNoteForLastSession()
        stopTimer()
        phase = .onBreak
        totalDurationSeconds = max(1, minutes * 60)
        remainingSeconds = totalDurationSeconds
        elapsedSeconds = 0
        sessionStartTime = Date()
        startTicker()
    }

    public func finishBreak() {
        stopTimer()
        WindowAndAudioHelper.playSuccessSound(enabled: settings.soundEnabled)
        resetToIdle()
    }

    private func startTicker() {
        timerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] tickDate in
                guard let self else { return }
                if let start = self.sessionStartTime {
                    let delta = max(0, Int(tickDate.timeIntervalSince(start)))
                    let increment = max(1, delta - self.elapsedSeconds)
                    self.advanceTimer(by: increment, now: tickDate)
                } else {
                    self.advanceTimer(by: 1, now: tickDate)
                }
            }
    }

    private func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
        sessionStartTime = nil
    }

    // MARK: - Window & Sound Toggles

    public func toggleAlwaysOnTop() {
        settings.alwaysOnTop.toggle()
        WindowAndAudioHelper.applyAlwaysOnTop(settings.alwaysOnTop)
        persist()
    }

    public func toggleSound() {
        settings.soundEnabled.toggle()
        persist()
    }

    public func toggleBreakSound() {
        settings.breakSoundEnabled.toggle()
        persist()
    }

    // MARK: - Project (TaskItem) Management (CRUD)

    public func selectProject(_ projectId: UUID) {
        guard phase == .idle else { return }
        guard tasksById[projectId] != nil else { return }
        selectedTaskId = projectId
        if let activeTodo = selectedTodo, activeTodo.projectId != projectId {
            selectedTodoId = nil
        }
    }

    @discardableResult
    public func addTask(
        name: String,
        colorHex: String,
        iconName: String = "leaf.fill",
        dailyGoalMinutes: Int = 100,
        weeklyGoalMinutes: Int? = nil
    ) -> TaskItem {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedWeekly = max(25, weeklyGoalMinutes ?? max(150, dailyGoalMinutes * 5))
        let task = TaskItem(
            name: cleaned.isEmpty ? "Nuevo Proyecto" : cleaned,
            colorHex: colorHex,
            iconName: iconName,
            dailyGoalMinutes: max(15, dailyGoalMinutes),
            weeklyGoalMinutes: resolvedWeekly
        )
        tasks.append(task)
        selectedTaskId = task.id
        if let activeTodo = selectedTodo, activeTodo.projectId != task.id {
            selectedTodoId = nil
        }
        persist()
        return task
    }

    public func updateTask(_ updated: TaskItem) {
        guard let idx = tasks.firstIndex(where: { $0.id == updated.id }) else { return }
        tasks[idx] = updated
        persist()
    }

    public func deleteTask(id: UUID) {
        guard activeTasks.count > 1 else { return }
        tasks.removeAll { $0.id == id }
        let fallbackId = activeTasks.first?.id
        if let fallbackId {
            for idx in todos.indices where todos[idx].projectId == id {
                todos[idx].projectId = fallbackId
            }
            if selectedTaskId == id {
                selectedTaskId = fallbackId
            }
        }
        if filterTaskId == id {
            filterTaskId = nil
        }
        if todoFilterProjectId == id {
            todoFilterProjectId = nil
        }
        persist()
    }

    // MARK: - To-Do Management (CRUD & Session Linkage)

    @discardableResult
    public func addTodo(
        title: String,
        projectId: UUID? = nil,
        now: Date = Date()
    ) -> TodoItem? {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        let resolvedProjectId: UUID
        if let projectId, tasksById[projectId] != nil {
            resolvedProjectId = projectId
        } else {
            resolvedProjectId = selectedTask.id
        }
        let item = TodoItem(
            title: cleaned,
            projectId: resolvedProjectId,
            isCompleted: false,
            createdAt: now
        )
        todos.append(item)
        persist()
        return item
    }

    public func toggleTodoCompletion(id: UUID, now: Date = Date()) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[idx].isCompleted.toggle()
        todos[idx].completedAt = todos[idx].isCompleted ? now : nil
        if todos[idx].isCompleted && selectedTodoId == id && phase == .idle {
            selectedTodoId = nil
        }
        persist()
    }

    public func updateTodo(id: UUID, title: String? = nil, projectId: UUID? = nil) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        if let title {
            let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                todos[idx].title = cleaned
            }
        }
        if let projectId, tasksById[projectId] != nil {
            todos[idx].projectId = projectId
            if selectedTodoId == id && phase == .idle {
                selectedTaskId = projectId
            }
        }
        persist()
    }

    public func deleteTodo(id: UUID) {
        todos.removeAll { $0.id == id }
        if selectedTodoId == id {
            selectedTodoId = nil
        }
        persist()
    }

    public func clearCompletedTodos() {
        let completedIds = Set(todos.filter { $0.isCompleted }.map { $0.id })
        guard !completedIds.isEmpty else { return }
        todos.removeAll { $0.isCompleted }
        if let selected = selectedTodoId, completedIds.contains(selected) {
            selectedTodoId = nil
        }
        persist()
    }

    public func selectTodo(_ todoId: UUID?) {
        guard phase == .idle else { return }
        guard let todoId else {
            selectedTodoId = nil
            return
        }
        guard let todo = todosById[todoId] else { return }
        selectedTodoId = todo.id
        if tasksById[todo.projectId] != nil {
            selectedTaskId = todo.projectId
        }
    }

    public func startFocusOnTodo(id: UUID, navigateToTimer: Bool = false, now: Date = Date()) {
        guard let todo = todosById[id] else { return }
        if phase == .focusing {
            if selectedTodoId == id && navigateToTimer {
                activeTab = .plant
            }
            return
        }
        if tasksById[todo.projectId] != nil {
            selectedTaskId = todo.projectId
        }
        selectedTodoId = todo.id
        if navigateToTimer {
            activeTab = .plant
        }
        startFocusSession(now: now)
    }

    public func updateSessionNote(sessionId: UUID, note: String) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionId }) else { return }
        sessions[idx].note = note
        if lastPlantedSession?.id == sessionId {
            lastPlantedSession = sessions[idx]
        }
        persist()
    }

    // MARK: - Date Range & Task Filtering

    public var currentDateInterval: DateInterval {
        let calendar = Calendar.current
        switch selectedTimeRange {
        case .day:
            let start = calendar.startOfDay(for: anchorDate)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? anchorDate
            return DateInterval(start: start, end: end)
        case .week:
            if let interval = calendar.dateInterval(of: .weekOfYear, for: anchorDate) {
                return interval
            }
            let start = calendar.startOfDay(for: anchorDate)
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? anchorDate
            return DateInterval(start: start, end: end)
        case .month:
            if let interval = calendar.dateInterval(of: .month, for: anchorDate) {
                return interval
            }
            let start = calendar.startOfDay(for: anchorDate)
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? anchorDate
            return DateInterval(start: start, end: end)
        case .year:
            if let interval = calendar.dateInterval(of: .year, for: anchorDate) {
                return interval
            }
            let start = calendar.startOfDay(for: anchorDate)
            let end = calendar.date(byAdding: .year, value: 1, to: start) ?? anchorDate
            return DateInterval(start: start, end: end)
        }
    }

    public var formattedPeriodTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        let calendar = Calendar.current

        switch selectedTimeRange {
        case .day:
            if calendar.isDateInToday(anchorDate) {
                return "Hoy"
            } else if calendar.isDateInYesterday(anchorDate) {
                return "Ayer"
            }
            formatter.dateFormat = "d MMM yyyy"
            return formatter.string(from: anchorDate).capitalized
        case .week:
            let interval = currentDateInterval
            formatter.dateFormat = "d MMM"
            let startStr = formatter.string(from: interval.start)
            let endDay = calendar.date(byAdding: .second, value: -1, to: interval.end) ?? interval.end
            let endStr = formatter.string(from: endDay)
            return "\(startStr) – \(endStr)"
        case .month:
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: anchorDate).capitalized
        case .year:
            formatter.dateFormat = "yyyy"
            return formatter.string(from: anchorDate)
        }
    }

    public var isViewingCurrentPeriod: Bool {
        let now = Date()
        let interval = currentDateInterval
        return interval.end > now
    }

    public var canStepForward: Bool {
        !isViewingCurrentPeriod
    }

    public func stepDate(by offset: Int) {
        guard offset != 0 else { return }
        if offset > 0 && !canStepForward {
            return
        }
        let calendar = Calendar.current
        let component: Calendar.Component
        switch selectedTimeRange {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        case .year: component = .year
        }
        if let nextDate = calendar.date(byAdding: component, value: offset, to: anchorDate) {
            let now = Date()
            anchorDate = nextDate > now ? now : nextDate
            inspectedSessionId = nil
        }
    }

    public func jumpToToday() {
        anchorDate = Date()
        inspectedSessionId = nil
    }

    public var sessionsInPeriod: [PomodoroSession] {
        let interval = currentDateInterval
        return sessions.filter { session in
            let inTime = session.startTime >= interval.start && session.startTime < interval.end
            let matchesTask = filterTaskId == nil || session.taskId == filterTaskId
            return inTime && matchesTask
        }.sorted { $0.startTime > $1.startTime }
    }

    public var completedSessionsInPeriod: [PomodoroSession] {
        sessionsInPeriod.filter { $0.status == .completed }
    }

    public var witheredSessionsInPeriod: [PomodoroSession] {
        sessionsInPeriod.filter { $0.status == .withered }
    }

    public var totalFocusMinutesInPeriod: Int {
        // Count both completed and abandoned (withered) session durations
        let totalSec = sessionsInPeriod.reduce(0) { $0 + $1.actualDurationSeconds }
        guard totalSec > 0 else { return 0 }
        return max(1, Int(round(Double(totalSec) / 60.0)))
    }

    public var formattedFocusTimeInPeriod: String {
        let mins = totalFocusMinutesInPeriod
        if mins >= 60 {
            let h = mins / 60
            let rem = mins % 60
            return rem > 0 ? "\(h)h \(rem)m" : "\(h)h"
        }
        return "\(mins) min"
    }

    public func todayFocusMinutes(now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        let totalSec = sessions
            .filter { $0.startTime >= start && $0.startTime < end }
            .reduce(0) { $0 + $1.actualDurationSeconds }
        guard totalSec > 0 else { return 0 }
        return max(1, Int(round(Double(totalSec) / 60.0)))
    }

    public var formattedTodayFocusTime: String {
        let mins = todayFocusMinutes()
        if mins >= 60 {
            let h = mins / 60
            let rem = mins % 60
            return rem > 0 ? "\(h)h \(rem)m" : "\(h)h"
        }
        return "\(mins) min"
    }

    public var completionRatePercentage: Int {
        let all = sessionsInPeriod.count
        guard all > 0 else { return 100 }
        return Int(round((Double(completedSessionsInPeriod.count) / Double(all)) * 100.0))
    }

    public var taskStatsInPeriod: [TaskStatRow] {
        let interval = currentDateInterval
        let periodSessions = sessions.filter {
            $0.startTime >= interval.start && $0.startTime < interval.end
        }
        let totalPeriodSec = max(
            1,
            periodSessions.reduce(0) { $0 + $1.actualDurationSeconds }
        )

        var rows: [TaskStatRow] = []
        for task in activeTasks {
            let taskSessions = periodSessions.filter { $0.taskId == task.id }
            let completed = taskSessions.filter { $0.status == .completed }
            let withered = taskSessions.filter { $0.status == .withered }
            // Include both completed and abandoned (withered) durations in task time
            let sec = taskSessions.reduce(0) { $0 + $1.actualDurationSeconds }
            let mins = sec > 0 ? max(1, Int(round(Double(sec) / 60.0))) : 0
            let pct = sec > 0 ? (Double(sec) / Double(totalPeriodSec)) * 100.0 : 0.0

            rows.append(
                TaskStatRow(
                    task: task,
                    totalMinutes: mins,
                    completedTrees: completed.count,
                    witheredTrees: withered.count,
                    percentage: pct
                )
            )
        }

        return rows.sorted { a, b in
            if a.totalMinutes != b.totalMinutes {
                return a.totalMinutes > b.totalMinutes
            }
            return a.task.name < b.task.name
        }
    }

    public func todayMinutes(for task: TaskItem, now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        let sec = sessions
            .filter { $0.taskId == task.id && $0.startTime >= start && $0.startTime < end }
            .reduce(0) { $0 + $1.actualDurationSeconds }
        guard sec > 0 else { return 0 }
        return max(1, Int(round(Double(sec) / 60.0)))
    }

    public func currentWeekMinutes(for task: TaskItem, now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let interval: DateInterval
        if let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now) {
            interval = weekInterval
        } else {
            let start = calendar.startOfDay(for: now)
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? now
            interval = DateInterval(start: start, end: end)
        }
        let sec = sessions
            .filter { $0.taskId == task.id && $0.startTime >= interval.start && $0.startTime < interval.end }
            .reduce(0) { $0 + $1.actualDurationSeconds }
        guard sec > 0 else { return 0 }
        return max(1, Int(round(Double(sec) / 60.0)))
    }

    // MARK: - Demo & Persistence Helpers

    public func populateSampleForest() {
        if todos.isEmpty {
            todos = StorageService.generateInitialSampleTodos(for: activeTasks, referenceDate: Date())
        }
        let samples = StorageService.generateInitialSampleSessions(for: activeTasks, todos: todos, referenceDate: Date())
        sessions = samples
        persist()
    }

    public func clearAllSessions() {
        sessions.removeAll()
        inspectedSessionId = nil
        lastPlantedSession = nil
        persist()
    }

    private func persist() {
        let snapshot = PersistedForestData(tasks: tasks, sessions: sessions, todos: todos, settings: settings)
        storage.save(snapshot)
    }
}
