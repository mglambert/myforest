import SwiftUI

public struct ForestOverviewView: View {
    @ObservedObject var store: ForestStore
    @State private var showTaskFilterPopover: Bool = false

    public init(store: ForestStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 12) {
            // 1. Time Range & Task Filter Controls
            filterBar

            // 2. Date Navigator
            dateNavigatorBar

            // 3. 2.5D Isometric Plot Container
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.11),
                                Color.black.opacity(0.16)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )

                VStack(spacing: 0) {
                    IsometricForestCanvas(
                        sessions: store.sessionsInPeriod,
                        tasksById: store.tasksById,
                        inspectedSessionId: $store.inspectedSessionId
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if store.sessionsInPeriod.isEmpty {
                        Text("Aún no hay árboles en este período. ¡Planta un Pomodoro para empezar!")
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.70))
                            .padding(.bottom, 10)
                    } else if inspectedSession == nil {
                        Text("Haz clic sobre cualquier árbol en la parcela para ver su proyecto y detalles")
                            .font(.system(size: 11, weight: .regular, design: .rounded))
                            .foregroundStyle(.white.opacity(0.60))
                            .padding(.bottom, 8)
                    }
                }

                if let session = inspectedSession {
                    inspectedTreeBanner(for: session)
                        .padding(10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(height: 255)

            // 4. Summary KPI Cards
            summaryMetricsGrid

            // 5. Task Color Legend for the Plot
            taskLegendStrip

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .onAppear {
            store.refreshCurrentDayIfNeeded()
        }
    }

    private var inspectedSession: PomodoroSession? {
        guard let id = store.inspectedSessionId else { return nil }
        return store.sessionsInPeriod.first(where: { $0.id == id })
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        HStack(spacing: 8) {
            // Segmented Time Range
            HStack(spacing: 3) {
                ForEach(TimeRangeFilter.allCases) { range in
                    let isSelected = store.selectedTimeRange == range
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.selectedTimeRange = range
                            store.inspectedSessionId = nil
                        }
                    } label: {
                        Text(range.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                            .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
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

            Spacer()

            // Task Filter Button + Popover
            Button {
                showTaskFilterPopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    if let filterId = store.filterTaskId, let task = store.tasksById[filterId] {
                        Circle()
                            .fill(task.color)
                            .frame(width: 8, height: 8)
                        Text(task.name)
                            .lineLimit(1)
                    } else {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        Text("Todos los proyectos")
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showTaskFilterPopover, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        store.filterTaskId = nil
                        store.inspectedSessionId = nil
                        showTaskFilterPopover = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.grid.2x2")
                            Text("Todos los proyectos")
                                .font(.system(size: 12, weight: store.filterTaskId == nil ? .bold : .medium, design: .rounded))
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    Divider()

                    ForEach(store.activeTasks) { task in
                        Button {
                            store.filterTaskId = task.id
                            store.inspectedSessionId = nil
                            showTaskFilterPopover = false
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(task.color)
                                    .frame(width: 8, height: 8)
                                Text(task.name)
                                    .font(.system(size: 12, weight: store.filterTaskId == task.id ? .bold : .medium, design: .rounded))
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
                .frame(width: 190)
            }
        }
    }

    // MARK: - Date Navigator Bar

    private var dateNavigatorBar: some View {
        HStack(spacing: 6) {
            Button {
                store.stepDate(by: -1)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("Anterior")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.90))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.12)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Retroceder en el tiempo")

            Spacer(minLength: 4)

            HStack(spacing: 5) {
                Image(systemName: "calendar")
                    .font(.system(size: 11))
                Text(store.formattedPeriodTitle)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)

            Spacer(minLength: 4)

            HStack(spacing: 5) {
                Button {
                    store.stepDate(by: 1)
                } label: {
                    HStack(spacing: 4) {
                        Text("Siguiente")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(store.canStepForward ? .white.opacity(0.90) : .white.opacity(0.35))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(store.canStepForward ? Color.white.opacity(0.14) : Color.white.opacity(0.06))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!store.canStepForward)
                .help("Adelantar el tiempo (hasta hoy)")

                Button {
                    store.jumpToToday()
                } label: {
                    Text("Hoy")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(store.isViewingCurrentPeriod ? .white.opacity(0.40) : Color(hex: "#163022"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(store.isViewingCurrentPeriod ? Color.white.opacity(0.08) : Color(hex: "#A5D6A7"))
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(store.isViewingCurrentPeriod)
                .help("Volver al día actual")
            }
        }
    }

    // MARK: - Inspected Tree Detail Banner

    private func inspectedTreeBanner(for session: PomodoroSession) -> some View {
        let task = store.tasksById[session.taskId]
        let linkedTodoTitle = store.todoTitle(for: session)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateFormat = "d MMM, HH:mm"

        return HStack(spacing: 10) {
            Circle()
                .fill(task?.color ?? Color(hex: "#81C784"))
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(task?.name ?? "Proyecto")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("• \(session.species.displayName)")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.80))
                }

                if let linkedTodoTitle, !linkedTodoTitle.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "checklist")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Color(hex: "#A5D6A7"))
                        Text(linkedTodoTitle)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 6) {
                    Text("\(session.actualMinutes) min")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#A5D6A7"))
                    Text("• \(formatter.string(from: session.startTime))")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.70))
                    if let note = session.note, !note.isEmpty {
                        Text("• “\(note)”")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            Button {
                store.inspectedSessionId = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(hex: "#183225").opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 1)
                )
        )
    }

    // MARK: - KPI Cards

    private var summaryMetricsGrid: some View {
        HStack(spacing: 8) {
            metricTile(
                icon: "clock.fill",
                value: store.formattedFocusTimeInPeriod,
                label: "Enfoque",
                accent: Color(hex: "#81C784")
            )
            metricTile(
                icon: "tree.fill",
                value: "\(store.completedSessionsInPeriod.count)",
                label: "Plantados",
                accent: Color(hex: "#AED581")
            )
            metricTile(
                icon: "leaf.arrow.triangle.circlepath",
                value: "\(store.witheredSessionsInPeriod.count)",
                label: "Marchitos",
                accent: Color(hex: "#E57373")
            )
            metricTile(
                icon: "sparkles",
                value: "\(store.completionRatePercentage)%",
                label: "Constancia",
                accent: Color(hex: "#FFD54F")
            )
        }
    }

    private func metricTile(icon: String, value: String, label: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(accent)
                Text(label)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
            }
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
    }

    // MARK: - Task Legend Strip

    private var taskLegendStrip: some View {
        HStack(spacing: 12) {
            ForEach(store.taskStatsInPeriod.filter { $0.completedTrees > 0 || $0.witheredTrees > 0 }) { stat in
                HStack(spacing: 5) {
                    Circle()
                        .fill(stat.task.color)
                        .frame(width: 8, height: 8)
                    Text(stat.task.name)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                    Text("(\(stat.totalMinutes)m)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
    }
}
