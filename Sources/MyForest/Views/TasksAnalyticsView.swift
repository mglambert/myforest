import Charts
import SwiftUI

public struct TasksAnalyticsView: View {
    @ObservedObject var store: ForestStore
    @State private var showCreateSheet: Bool = false
    @State private var editingTask: TaskItem? = nil

    public init(store: ForestStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // 1. Header & Custom Segmented Period Toggle
            HStack {
                Text("Tiempo por Proyecto")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                HStack(spacing: 3) {
                    ForEach(TimeRangeFilter.allCases) { range in
                        let isSelected = store.selectedTimeRange == range
                        Button {
                            store.selectedTimeRange = range
                        } label: {
                            Text(range.rawValue)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.85))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color(hex: "#A5D6A7") : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Capsule().fill(Color.white.opacity(0.10)))
            }

            // 2. Visual Distribution Card (Swift Charts)
            chartCard

            // 3. Project List & Weekly Goals Header
            HStack {
                Text("Mis Proyectos y Metas Semanales")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Button {
                    showCreateSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text("Nuevo Proyecto")
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#163022"))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: "#A5D6A7")))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            // 4. Project Cards with Weekly Progress & Quick Focus Action
            if store.taskStatsInPeriod.count > 4 {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 7) {
                        ForEach(store.taskStatsInPeriod) { row in
                            taskRowCard(for: row)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 7) {
                    ForEach(store.taskStatsInPeriod) { row in
                        taskRowCard(for: row)
                    }
                }
                Spacer(minLength: 2)
            }

            // 5. Recent Sessions Footer + Demo Controls
            recentSessionsSection
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .onAppear {
            store.refreshCurrentDayIfNeeded()
        }
        .sheet(isPresented: $showCreateSheet) {
            TaskEditorModalView(
                title: "Crear Nuevo Proyecto",
                onCancel: {
                    showCreateSheet = false
                },
                onSave: { name, colorHex, iconName, weeklyGoalMinutes in
                    store.addTask(
                        name: name,
                        colorHex: colorHex,
                        iconName: iconName,
                        dailyGoalMinutes: max(25, weeklyGoalMinutes / 5),
                        weeklyGoalMinutes: weeklyGoalMinutes
                    )
                    showCreateSheet = false
                }
            )
        }
        .sheet(item: $editingTask) { taskToEdit in
            TaskEditorModalView(
                title: "Editar Proyecto",
                initialName: taskToEdit.name,
                initialColorHex: taskToEdit.colorHex,
                initialIconName: taskToEdit.iconName,
                initialWeeklyGoalMinutes: taskToEdit.weeklyGoalMinutes,
                onCancel: {
                    editingTask = nil
                },
                onSave: { name, colorHex, iconName, weeklyGoalMinutes in
                    var updated = taskToEdit
                    let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.name = cleaned.isEmpty ? taskToEdit.name : cleaned
                    updated.colorHex = colorHex
                    updated.iconName = iconName
                    updated.weeklyGoalMinutes = weeklyGoalMinutes
                    updated.dailyGoalMinutes = max(25, weeklyGoalMinutes / 5)
                    store.updateTask(updated)
                    editingTask = nil
                }
            )
        }
    }

    // MARK: - Swift Charts Card

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            let activeStats = store.taskStatsInPeriod.filter { $0.totalMinutes > 0 }

            if activeStats.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 4) {
                        Image(systemName: "chart.bar.doc.horizontal")
                            .font(.system(size: 20))
                            .foregroundStyle(.white.opacity(0.45))
                        Text("Sin tiempo registrado en este período")
                            .font(.system(size: 11.5, design: .rounded))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.vertical, 14)
                    Spacer()
                }
            } else {
                Chart(activeStats) { stat in
                    BarMark(
                        x: .value("Minutos", stat.totalMinutes),
                        y: .value("Proyecto", stat.task.name)
                    )
                    .foregroundStyle(stat.task.color.gradient)
                    .cornerRadius(5)
                    .annotation(position: .trailing) {
                        Text("\(stat.formattedHoursAndMinutes) (\(Int(round(stat.percentage)))%)")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let name = value.as(String.self) {
                                Text(name)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.92))
                            }
                        }
                    }
                }
                .frame(height: 112)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }

    // MARK: - Individual Task Card

    private func taskRowCard(for stat: TaskStatRow) -> some View {
        let task = stat.task
        let weekMins = store.currentWeekMinutes(for: task)
        let todayMins = store.todayMinutes(for: task)
        let goalRatio = weekMins > 0
            ? min(1.0, max(0.03, Double(weekMins) / Double(max(1, task.weeklyGoalMinutes))))
            : 0.0

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(task.color.opacity(0.22))
                        .frame(width: 26, height: 26)
                    Image(systemName: task.iconName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(task.color)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(task.name)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Semana: \(weekMins) / \(task.weeklyGoalMinutes) min • Hoy: \(todayMins)m • \(stat.completedTrees) 🌲")
                        .font(.system(size: 10.5, design: .rounded))
                        .foregroundStyle(.white.opacity(0.74))
                }

                Spacer()

                Button {
                    store.selectProject(task.id)
                    store.activeTab = .plant
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 8.5))
                        Text("Enfocar")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(task.color.opacity(0.78)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    editingTask = task
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Editar proyecto y meta semanal")

                if store.activeTasks.count > 1 {
                    Button {
                        store.deleteTask(id: task.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.45))
                            .frame(width: 20, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Eliminar proyecto")
                }
            }

            // Weekly Goal Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                        .frame(maxWidth: .infinity, minHeight: 4, maxHeight: 4)
                    Capsule()
                        .fill(task.color)
                        .frame(width: max(0, geo.size.width * goalRatio), height: 4)
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.white.opacity(0.09))
        )
    }

    // MARK: - Recent Sessions Footer

    private var recentSessionsSection: some View {
        HStack {
            Text("Total acumulado: \(store.sessions.filter { $0.status == .completed }.count) árboles plantados")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.70))

            Spacer()

            Button("Recargar demo") {
                store.populateSampleForest()
            }
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .buttonStyle(.plain)
            .foregroundStyle(Color(hex: "#A5D6A7"))

            Text("•")
                .foregroundStyle(.white.opacity(0.4))

            Button("Limpiar") {
                store.clearAllSessions()
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.top, 2)
    }
}
