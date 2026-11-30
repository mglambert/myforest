import Foundation

public final class StorageService {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(customFileURL: URL? = nil) {
        if let customFileURL {
            self.fileURL = customFileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            let directory = appSupport.appendingPathComponent("MyForest", isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            self.fileURL = directory.appendingPathComponent("forest_data.json")
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load(seedSampleIfNew: Bool = true) -> PersistedForestData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            let tasks = TaskItem.defaultTasks()
            let todos = seedSampleIfNew ? Self.generateInitialSampleTodos(for: tasks) : []
            let sessions = seedSampleIfNew ? Self.generateInitialSampleSessions(for: tasks, todos: todos) : []
            let initial = PersistedForestData(tasks: tasks, sessions: sessions, todos: todos, settings: ForestSettings())
            save(initial)
            return initial
        }

        do {
            let data = try Data(contentsOf: fileURL)
            var decoded = try decoder.decode(PersistedForestData.self, from: data)
            if decoded.tasks.isEmpty {
                decoded.tasks = TaskItem.defaultTasks()
            }
            return decoded
        } catch {
            let fallback = PersistedForestData()
            return fallback
        }
    }

    public func save(_ data: PersistedForestData) {
        do {
            let parent = fileURL.deletingLastPathComponent()
            if !FileManager.default.fileExists(atPath: parent.path) {
                try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            }
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            print("MyForest StorageService error saving data: \(error)")
        }
    }

    public static func generateInitialSampleTodos(
        for tasks: [TaskItem],
        referenceDate: Date = Date()
    ) -> [TodoItem] {
        guard !tasks.isEmpty else { return [] }
        let specs: [(title: String, taskIndex: Int, isCompleted: Bool, minutesAgo: Double)] = [
            ("Implementar lista To-Do en barra superior", 0, false, 15),
            ("Refinar paleta de colores del bosque", 1, false, 40),
            ("Repasar documentación de Swift Charts", 2, false, 90),
            ("Definir arquitectura del motor Pomodoro", 0, true, 180)
        ]

        return specs.map { spec in
            let project = tasks[spec.taskIndex % tasks.count]
            let created = referenceDate.addingTimeInterval(-spec.minutesAgo * 60)
            return TodoItem(
                title: spec.title,
                projectId: project.id,
                isCompleted: spec.isCompleted,
                createdAt: created,
                completedAt: spec.isCompleted ? created.addingTimeInterval(25 * 60) : nil
            )
        }
    }

    public static func generateInitialSampleSessions(
        for tasks: [TaskItem],
        todos: [TodoItem] = [],
        referenceDate: Date = Date()
    ) -> [PomodoroSession] {
        guard !tasks.isEmpty else { return [] }
        let calendar = Calendar.current
        var sessions: [PomodoroSession] = []

        let sampleSpecs: [(dayOffset: Int, hourOffset: Int, taskIndex: Int, species: TreeSpecies, minutes: Int, status: SessionStatus, note: String, todoIndex: Int?)] = [
            // Today's sessions (rich plot on Day, Week, and Month views)
            (0, -5, 0, .pine, 25, .completed, "Arquitectura del motor Pomodoro", 3),
            (0, -4, 1, .sakura, 25, .completed, "Diseño de parcela isométrica 2.5D", 1),
            (0, -3, 0, .oak, 45, .completed, "Implementación de vistas en SwiftUI", 0),
            (0, -2, 2, .bamboo, 25, .completed, "Lectura de documentación de Swift Charts", 2),
            (0, -1, 3, .lemon, 30, .completed, "Sesión de trabajo profundo", nil),
            (0, -1, 1, .cedar, 25, .withered, "Interrupción por llamada", nil),
            // Yesterday's sessions
            (-1, -5, 0, .pine, 25, .completed, "Refactor de modelos de datos", nil),
            (-1, -4, 3, .cedar, 50, .completed, "Planificación semanal", nil),
            (-1, -1, 2, .sakura, 25, .completed, "Repaso de algoritmos", nil),
            // Earlier this month
            (-2, -3, 0, .oak, 45, .completed, "Optimización de renderizado", nil),
            (-2, -1, 1, .bamboo, 25, .completed, "Bocetos de iconos de árboles", nil),
            (-3, -4, 3, .pine, 30, .completed, "Sesión de enfoque profundo", nil)
        ]

        for (idx, spec) in sampleSpecs.enumerated() {
            let targetDay = calendar.date(byAdding: .day, value: spec.dayOffset, to: referenceDate) ?? referenceDate
            let dayStart = calendar.startOfDay(for: targetDay)
            // Keep sessions strictly within their target calendar day
            let start: Date
            if spec.dayOffset == 0 {
                let secondsSinceMidnight = max(300, referenceDate.timeIntervalSince(dayStart))
                let fraction = Double((idx % 6) + 1) / 7.0
                start = dayStart.addingTimeInterval(secondsSinceMidnight * fraction)
            } else {
                let noon = calendar.date(byAdding: .hour, value: 14, to: dayStart) ?? targetDay
                start = calendar.date(byAdding: .hour, value: spec.hourOffset, to: noon) ?? targetDay
            }
            let durationSec = spec.minutes * 60
            let actualSec = spec.status == .completed ? durationSec : max(60, durationSec / 3)
            let end = start.addingTimeInterval(TimeInterval(actualSec))
            let task = tasks[spec.taskIndex % tasks.count]
            let linkedTodo: TodoItem? = spec.todoIndex.flatMap { i in
                i < todos.count ? todos[i] : nil
            }

            sessions.append(
                PomodoroSession(
                    taskId: task.id,
                    todoItemId: linkedTodo?.id,
                    todoTitleSnapshot: linkedTodo?.title,
                    species: spec.species,
                    startTime: start,
                    endTime: end,
                    plannedDurationSeconds: durationSec,
                    actualDurationSeconds: actualSec,
                    status: spec.status,
                    note: spec.note
                )
            )
        }

        return sessions
    }
}
