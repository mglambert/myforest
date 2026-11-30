import Foundation
import SwiftUI

// MARK: - Color Hex Helper

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 76, 175, 80)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Task Model

public struct TaskItem: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var iconName: String
    public var dailyGoalMinutes: Int
    public var weeklyGoalMinutes: Int
    public var isArchived: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        iconName: String = "leaf.fill",
        dailyGoalMinutes: Int = 100,
        weeklyGoalMinutes: Int? = nil,
        isArchived: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.iconName = iconName
        self.dailyGoalMinutes = dailyGoalMinutes
        self.weeklyGoalMinutes = weeklyGoalMinutes ?? max(150, dailyGoalMinutes * 5)
        self.isArchived = isArchived
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id, name, colorHex, iconName, dailyGoalMinutes, weeklyGoalMinutes, isArchived, createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.colorHex = try container.decode(String.self, forKey: .colorHex)
        self.iconName = try container.decodeIfPresent(String.self, forKey: .iconName) ?? "leaf.fill"
        let daily = try container.decodeIfPresent(Int.self, forKey: .dailyGoalMinutes) ?? 100
        self.dailyGoalMinutes = daily
        self.weeklyGoalMinutes = try container.decodeIfPresent(Int.self, forKey: .weeklyGoalMinutes) ?? max(150, daily * 5)
        self.isArchived = try container.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    public var formattedWeeklyGoal: String {
        let h = weeklyGoalMinutes / 60
        let m = weeklyGoalMinutes % 60
        if h > 0 && m > 0 {
            return "\(h)h \(m)m"
        } else if h > 0 {
            return "\(h)h (\(weeklyGoalMinutes)m)"
        }
        return "\(weeklyGoalMinutes) min"
    }

    public var color: Color {
        Color(hex: colorHex)
    }

    public static let presetColors: [(name: String, hex: String)] = [
        ("Esmeralda", "#2ECC71"),
        ("Océano", "#3498DB"),
        ("Ámbar", "#F39C12"),
        ("Coral", "#E74C3C"),
        ("Lavanda", "#9B59B6"),
        ("Turquesa", "#1ABC9C"),
        ("Rosa Sakura", "#EC7063"),
        ("Pizarra", "#5D6D7E")
    ]

    public static let presetIcons: [String] = [
        "chevron.left.forwardslash.chevron.right",
        "paintbrush.pointed.fill",
        "book.closed.fill",
        "graduationcap.fill",
        "laptopcomputer",
        "pencil.and.outline",
        "lightbulb.fill",
        "briefcase.fill",
        "music.note",
        "leaf.fill"
    ]

    public static func defaultTasks() -> [TaskItem] {
        [
            TaskItem(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                name: "Programación",
                colorHex: "#2ECC71",
                iconName: "chevron.left.forwardslash.chevron.right",
                dailyGoalMinutes: 100,
                weeklyGoalMinutes: 500
            ),
            TaskItem(
                id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                name: "Diseño UI",
                colorHex: "#3498DB",
                iconName: "paintbrush.pointed.fill",
                dailyGoalMinutes: 75,
                weeklyGoalMinutes: 350
            ),
            TaskItem(
                id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                name: "Estudio & Lectura",
                colorHex: "#F39C12",
                iconName: "book.closed.fill",
                dailyGoalMinutes: 50,
                weeklyGoalMinutes: 250
            ),
            TaskItem(
                id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                name: "Trabajo Profundo",
                colorHex: "#9B59B6",
                iconName: "laptopcomputer",
                dailyGoalMinutes: 100,
                weeklyGoalMinutes: 500
            )
        ]
    }
}

// MARK: - Tree Species & Growth Stages

public enum TreeSpecies: String, CaseIterable, Codable, Identifiable {
    case pine = "pine"
    case oak = "oak"
    case sakura = "sakura"
    case bamboo = "bamboo"
    case lemon = "lemon"
    case cedar = "cedar"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pine: return "Pino Alpino"
        case .oak: return "Roble Frondoso"
        case .sakura: return "Cerezo Sakura"
        case .bamboo: return "Bambú Zen"
        case .lemon: return "Limonero"
        case .cedar: return "Cedro Dorado"
        }
    }

    public var subtitle: String {
        switch self {
        case .pine: return "El clásico perenne de Forest"
        case .oak: return "Copa amplia de raíces fuertes"
        case .sakura: return "Pétalos rosados de primavera"
        case .bamboo: return "Minimalismo y serenidad"
        case .lemon: return "Frutos cítricos soleados"
        case .cedar: return "Hojas cálidas de otoño"
        }
    }

    public var primaryCanopyColor: Color {
        switch self {
        case .pine: return Color(hex: "#2E8B57")
        case .oak: return Color(hex: "#4CAF50")
        case .sakura: return Color(hex: "#F48FB1")
        case .bamboo: return Color(hex: "#66BB6A")
        case .lemon: return Color(hex: "#43A047")
        case .cedar: return Color(hex: "#E67E22")
        }
    }

    public var secondaryCanopyColor: Color {
        switch self {
        case .pine: return Color(hex: "#3CB371")
        case .oak: return Color(hex: "#81C784")
        case .sakura: return Color(hex: "#FCE4EC")
        case .bamboo: return Color(hex: "#A5D6A7")
        case .lemon: return Color(hex: "#FDD835")
        case .cedar: return Color(hex: "#F39C12")
        }
    }

    public var trunkColor: Color {
        switch self {
        case .bamboo: return Color(hex: "#388E3C")
        case .sakura: return Color(hex: "#5D4037")
        default: return Color(hex: "#6D4C41")
        }
    }
}

public enum GrowthStage: String, Codable, Equatable, CaseIterable {
    case seed
    case sprout
    case sapling
    case youngTree
    case matureTree
    case withered

    public var displayName: String {
        switch self {
        case .seed: return "Semilla plantada"
        case .sprout: return "Brote tierno"
        case .sapling: return "Plántula en crecimiento"
        case .youngTree: return "Árbol joven"
        case .matureTree: return "Árbol maduro"
        case .withered: return "Árbol marchito"
        }
    }

    public var motivationalMessage: String {
        switch self {
        case .seed: return "Tu semilla está germinando. ¡Mantén el enfoque!"
        case .sprout: return "Un pequeño brote asoma de la tierra..."
        case .sapling: return "¡Va tomando fuerza! Sigue concentrado en tu tarea."
        case .youngTree: return "¡Ya casi es un árbol completo! No te rindas ahora."
        case .matureTree: return "¡Excelente trabajo! Un nuevo árbol vive en tu bosque."
        case .withered: return "Abandonaste la sesión y el árbol se ha marchitado."
        }
    }

    public static func from(progress: Double, isWithered: Bool = false) -> GrowthStage {
        if isWithered { return .withered }
        let clamped = max(0.0, min(1.0, progress))
        switch clamped {
        case 0.0..<0.15:
            return .seed
        case 0.15..<0.40:
            return .sprout
        case 0.40..<0.70:
            return .sapling
        case 0.70..<0.999:
            return .youngTree
        default:
            return .matureTree
        }
    }
}

// MARK: - To-Do Item Model

public struct TodoItem: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var title: String
    public var projectId: UUID
    public var isCompleted: Bool
    public var createdAt: Date
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        projectId: UUID,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.projectId = projectId
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.completedAt = completedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, title, projectId, isCompleted, createdAt, completedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.title = try container.decode(String.self, forKey: .title)
        self.projectId = try container.decode(UUID.self, forKey: .projectId)
        self.isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
    }
}

// MARK: - Pomodoro Session

public enum SessionStatus: String, Codable, Equatable {
    case completed
    case withered
}

public struct PomodoroSession: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var taskId: UUID
    public var todoItemId: UUID?
    public var todoTitleSnapshot: String?
    public var species: TreeSpecies
    public var startTime: Date
    public var endTime: Date
    public var plannedDurationSeconds: Int
    public var actualDurationSeconds: Int
    public var workDurationSeconds: Int
    public var breakDurationSeconds: Int
    public var wasPomodoroMode: Bool
    public var status: SessionStatus
    public var note: String?

    public init(
        id: UUID = UUID(),
        taskId: UUID,
        todoItemId: UUID? = nil,
        todoTitleSnapshot: String? = nil,
        species: TreeSpecies,
        startTime: Date,
        endTime: Date,
        plannedDurationSeconds: Int,
        actualDurationSeconds: Int,
        workDurationSeconds: Int? = nil,
        breakDurationSeconds: Int = 0,
        wasPomodoroMode: Bool = false,
        status: SessionStatus,
        note: String? = nil
    ) {
        self.id = id
        self.taskId = taskId
        self.todoItemId = todoItemId
        self.todoTitleSnapshot = todoTitleSnapshot
        self.species = species
        self.startTime = startTime
        self.endTime = endTime
        self.plannedDurationSeconds = plannedDurationSeconds
        self.actualDurationSeconds = actualDurationSeconds
        self.workDurationSeconds = workDurationSeconds ?? max(0, actualDurationSeconds - breakDurationSeconds)
        self.breakDurationSeconds = breakDurationSeconds
        self.wasPomodoroMode = wasPomodoroMode
        self.status = status
        self.note = note
    }

    enum CodingKeys: String, CodingKey {
        case id, taskId, todoItemId, todoTitleSnapshot, species, startTime, endTime
        case plannedDurationSeconds, actualDurationSeconds
        case workDurationSeconds, breakDurationSeconds, wasPomodoroMode
        case status, note
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.taskId = try container.decode(UUID.self, forKey: .taskId)
        self.todoItemId = try container.decodeIfPresent(UUID.self, forKey: .todoItemId)
        self.todoTitleSnapshot = try container.decodeIfPresent(String.self, forKey: .todoTitleSnapshot)
        self.species = try container.decode(TreeSpecies.self, forKey: .species)
        self.startTime = try container.decode(Date.self, forKey: .startTime)
        self.endTime = try container.decode(Date.self, forKey: .endTime)
        let planned = try container.decode(Int.self, forKey: .plannedDurationSeconds)
        let actual = try container.decode(Int.self, forKey: .actualDurationSeconds)
        self.plannedDurationSeconds = planned
        self.actualDurationSeconds = actual
        let breakSec = try container.decodeIfPresent(Int.self, forKey: .breakDurationSeconds) ?? 0
        self.breakDurationSeconds = breakSec
        self.workDurationSeconds = try container.decodeIfPresent(Int.self, forKey: .workDurationSeconds) ?? max(0, actual - breakSec)
        self.wasPomodoroMode = try container.decodeIfPresent(Bool.self, forKey: .wasPomodoroMode) ?? false
        self.status = try container.decode(SessionStatus.self, forKey: .status)
        self.note = try container.decodeIfPresent(String.self, forKey: .note)
    }

    public var actualMinutes: Int {
        max(1, Int(round(Double(actualDurationSeconds) / 60.0)))
    }

    public var workMinutes: Int {
        Int(round(Double(workDurationSeconds) / 60.0))
    }

    public var breakMinutes: Int {
        Int(round(Double(breakDurationSeconds) / 60.0))
    }

    public var plannedMinutes: Int {
        max(1, Int(round(Double(plannedDurationSeconds) / 60.0)))
    }
}

// MARK: - Isometric Plot Layout Engine

public struct GridCoordinate: Hashable, Codable, Equatable {
    public let row: Int
    public let col: Int

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }

    public var depthKey: Int {
        row + col
    }
}

public struct PlacedTree: Identifiable, Equatable {
    public var id: UUID { session.id }
    public let coordinate: GridCoordinate
    public let session: PomodoroSession
    public let task: TaskItem?

    public var depthKey: Int {
        coordinate.depthKey
    }
}

public enum IsometricGridLayout {
    /// Projects grid (row, col) into 2D isometric offsets relative to top vertex (0,0)
    public static func isometricPoint(
        row: Int,
        col: Int,
        tileWidth: CGFloat,
        tileHeight: CGFloat
    ) -> CGPoint {
        let x = CGFloat(col - row) * (tileWidth / 2.0)
        let y = CGFloat(col + row) * (tileHeight / 2.0)
        return CGPoint(x: x, y: y)
    }

    /// Assigns sessions onto an isometric grid of appropriate size and sorts them back-to-front
    public static func layout(
        sessions: [PomodoroSession],
        tasksById: [UUID: TaskItem],
        minimumGridSize: Int = 5
    ) -> (gridSize: Int, placedTrees: [PlacedTree]) {
        let count = sessions.count
        var gridSize = max(minimumGridSize, 5)
        while gridSize * gridSize < max(count, 1) {
            gridSize += 1
        }
        // Add breathing room when plot is over 70% full
        if count > Int(Double(gridSize * gridSize) * 0.72) {
            gridSize += 1
        }

        // Generate all coordinates in the grid
        var allCoords: [GridCoordinate] = []
        for r in 0..<gridSize {
            for c in 0..<gridSize {
                allCoords.append(GridCoordinate(row: r, col: c))
            }
        }

        var usedCoords = Set<GridCoordinate>()
        var placed: [PlacedTree] = []

        // Sort chronologically so placement is stable
        let orderedSessions = sessions.sorted { $0.startTime < $1.startTime }

        for session in orderedSessions {
            // Deterministic hash from UUID bytes so each tree keeps its spot in the plot
            let uuidString = session.id.uuidString
            var hash: UInt64 = 5381
            for byte in uuidString.utf8 {
                hash = ((hash << 5) &+ hash) &+ UInt64(byte)
            }

            let totalCells = allCoords.count
            let startIndex = Int(hash % UInt64(totalCells))
            var chosenCoord = allCoords[startIndex]

            // Linear probe with prime step if collision
            var attempt = 0
            let step = max(1, (totalCells / 2) | 1)
            while usedCoords.contains(chosenCoord) && attempt < totalCells {
                attempt += 1
                let idx = (startIndex + attempt * step) % totalCells
                chosenCoord = allCoords[idx]
            }
            if usedCoords.contains(chosenCoord) {
                if let fallback = allCoords.first(where: { !usedCoords.contains($0) }) {
                    chosenCoord = fallback
                }
            }

            usedCoords.insert(chosenCoord)
            placed.append(
                PlacedTree(
                    coordinate: chosenCoord,
                    session: session,
                    task: tasksById[session.taskId]
                )
            )
        }

        // Painter's algorithm: sort back-to-front by (row + col), tie-break by row
        placed.sort { a, b in
            if a.depthKey != b.depthKey {
                return a.depthKey < b.depthKey
            }
            return a.coordinate.row < b.coordinate.row
        }

        return (gridSize, placed)
    }
}

// MARK: - Filters & Settings

public enum TimeRangeFilter: String, CaseIterable, Identifiable {
    case day = "Día"
    case week = "Semana"
    case month = "Mes"
    case year = "Año"

    public var id: String { rawValue }
}

public enum TrackingMode: String, Codable, CaseIterable, Identifiable {
    case timer = "Temporizador"
    case stopwatch = "Cronómetro"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .timer: return "timer"
        case .stopwatch: return "stopwatch.fill"
        }
    }
}

public struct ForestSettings: Codable, Equatable {
    public var trackingMode: TrackingMode
    public var defaultFocusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var pomodoroModeEnabled: Bool
    public var pomodoroWorkMinutes: Int
    public var pomodoroBreakMinutes: Int
    public var soundEnabled: Bool
    public var breakSoundEnabled: Bool
    public var alwaysOnTop: Bool
    public var selectedSpecies: TreeSpecies

    public init(
        trackingMode: TrackingMode = .timer,
        defaultFocusMinutes: Int = 60,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        pomodoroModeEnabled: Bool = false,
        pomodoroWorkMinutes: Int = 25,
        pomodoroBreakMinutes: Int = 5,
        soundEnabled: Bool = true,
        breakSoundEnabled: Bool = true,
        alwaysOnTop: Bool = false,
        selectedSpecies: TreeSpecies = .pine
    ) {
        self.trackingMode = trackingMode
        self.defaultFocusMinutes = defaultFocusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.pomodoroModeEnabled = pomodoroModeEnabled
        self.pomodoroWorkMinutes = pomodoroWorkMinutes
        self.pomodoroBreakMinutes = pomodoroBreakMinutes
        self.soundEnabled = soundEnabled
        self.breakSoundEnabled = breakSoundEnabled
        self.alwaysOnTop = alwaysOnTop
        self.selectedSpecies = selectedSpecies
    }

    enum CodingKeys: String, CodingKey {
        case trackingMode
        case defaultFocusMinutes, shortBreakMinutes, longBreakMinutes
        case pomodoroModeEnabled, pomodoroWorkMinutes, pomodoroBreakMinutes
        case soundEnabled, breakSoundEnabled, alwaysOnTop, selectedSpecies
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.trackingMode = try container.decodeIfPresent(TrackingMode.self, forKey: .trackingMode) ?? .timer
        self.defaultFocusMinutes = try container.decodeIfPresent(Int.self, forKey: .defaultFocusMinutes) ?? 60
        self.shortBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5
        self.longBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15
        self.pomodoroModeEnabled = try container.decodeIfPresent(Bool.self, forKey: .pomodoroModeEnabled) ?? false
        self.pomodoroWorkMinutes = try container.decodeIfPresent(Int.self, forKey: .pomodoroWorkMinutes) ?? 25
        self.pomodoroBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .pomodoroBreakMinutes) ?? 5
        self.soundEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        self.breakSoundEnabled = try container.decodeIfPresent(Bool.self, forKey: .breakSoundEnabled) ?? true
        self.alwaysOnTop = try container.decodeIfPresent(Bool.self, forKey: .alwaysOnTop) ?? false
        self.selectedSpecies = try container.decodeIfPresent(TreeSpecies.self, forKey: .selectedSpecies) ?? .pine
    }
}

public struct PersistedForestData: Codable, Equatable {
    public var tasks: [TaskItem]
    public var sessions: [PomodoroSession]
    public var todos: [TodoItem]
    public var settings: ForestSettings

    public init(
        tasks: [TaskItem] = TaskItem.defaultTasks(),
        sessions: [PomodoroSession] = [],
        todos: [TodoItem] = [],
        settings: ForestSettings = ForestSettings()
    ) {
        self.tasks = tasks
        self.sessions = sessions
        self.todos = todos
        self.settings = settings
    }

    enum CodingKeys: String, CodingKey {
        case tasks, sessions, todos, settings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.tasks = try container.decodeIfPresent([TaskItem].self, forKey: .tasks) ?? TaskItem.defaultTasks()
        self.sessions = try container.decodeIfPresent([PomodoroSession].self, forKey: .sessions) ?? []
        self.todos = try container.decodeIfPresent([TodoItem].self, forKey: .todos) ?? []
        self.settings = try container.decodeIfPresent(ForestSettings.self, forKey: .settings) ?? ForestSettings()
    }
}
