import SwiftUI

public struct MenuBarPopoverView: View {
    @ObservedObject var store: ForestStore
    @Environment(\.openWindow) private var openWindow
    @State private var newTodoTitle: String = ""
    @State private var draftProjectId: UUID? = nil
    @State private var showProjectPicker: Bool = false

    public init(store: ForestStore) {
        self.store = store
    }

    private var resolvedDraftProject: TaskItem {
        if let draftProjectId, let found = store.tasksById[draftProjectId] {
            return found
        }
        return store.selectedTask
    }

    public var body: some View {
        VStack(spacing: 11) {
            // Header
            HStack {
                HStack(spacing: 5) {
                    Circle()
                        .fill(store.selectedTask.color)
                        .frame(width: 8, height: 8)
                    Text(store.selectedTask.name)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer()

                Text("Hoy: \(store.formattedTodayFocusTime)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(hex: "#A5D6A7"))
            }

            // Mini Growing Tree + Timer
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#E8F5E9"))
                        .frame(width: 64, height: 64)
                    Circle()
                        .trim(from: 0, to: store.phase == .idle ? 1.0 : store.progress)
                        .stroke(
                            store.isRestingPhase ? Color(hex: "#FFD54F") : store.selectedTask.color,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 68, height: 68)

                    TreeIllustrationView(
                        species: store.selectedSpecies,
                        stage: store.phase == .focusing ? store.currentGrowthStage : .matureTree,
                        taskColor: store.selectedTask.color
                    )
                    .frame(width: 44, height: 44)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(store.formattedTimeRemaining)
                        .font(.system(size: 25, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(store.isRestingPhase ? Color(hex: "#FFD54F") : .white)

                    Text(
                        store.phase == .focusing
                            ? (store.subPhase == .resting
                                ? "☕ En descanso (\(store.pomodoroModeEnabled ? store.formattedPomodoroBlockRemaining : "activo"))"
                                : "Trabajando • \(store.currentGrowthStage.displayName)")
                            : (store.trackingMode == .stopwatch
                                ? "\(store.selectedSpecies.displayName) • Cronómetro"
                                : "\(store.selectedSpecies.displayName) (\(store.selectedMinutes)m)")
                    )
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(store.isRestingPhase ? Color(hex: "#FFD54F").opacity(0.9) : .white.opacity(0.75))
                    .lineLimit(1)

                    if let activeTodo = store.selectedTodo {
                        HStack(spacing: 4) {
                            Image(systemName: "checklist")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Color(hex: "#A5D6A7"))
                            Text(activeTodo.title)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                            if store.phase == .idle {
                                Button {
                                    store.selectTodo(nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.white.opacity(0.50))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Spacer()
            }

            // Action Buttons
            HStack(spacing: 6) {
                if store.phase == .idle {
                    Button {
                        store.startFocusSession()
                    } label: {
                        Label("Iniciar Registro", systemImage: "leaf.fill")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#163022"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color(hex: "#A5D6A7")))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                } else if store.phase == .focusing {
                    Button {
                        store.toggleWorkOrBreak()
                    } label: {
                        Text(store.subPhase == .working ? "☕ Descanso" : "▶ Trabajo")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#163022"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(store.subPhase == .working ? Color(hex: "#FFE082") : Color(hex: "#A5D6A7")))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if store.trackingMode == .stopwatch {
                        Button {
                            store.finishStopwatchSession()
                        } label: {
                            Text("✓ Finalizar")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#163022"))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(Color(hex: "#A5D6A7")))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            if store.isWithinGracePeriod {
                                store.requestCancelOrGiveUp()
                            } else {
                                store.confirmGiveUp()
                            }
                        } label: {
                            Text(store.isWithinGracePeriod ? "Cancelar" : "Abandonar")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(Color(hex: "#E57373").opacity(0.85)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        store.resetToIdle()
                    } label: {
                        Text("Listo")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#163022"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color(hex: "#A5D6A7")))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    openWindow(id: "main")
                    WindowAndAudioHelper.activateMainWindow(alwaysOnTop: store.settings.alwaysOnTop) {
                        openWindow(id: "main")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "macwindow")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Abrir")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.white.opacity(0.18)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Abrir ventana principal de MyForest")
            }

            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 1)

            // Compact To-Do Section
            menuBarTodoSection
        }
        .padding(14)
        .frame(width: 305)
        .background(
            LinearGradient(
                colors: [Color(hex: "#25523D"), Color(hex: "#163022")],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .onAppear {
            store.refreshCurrentDayIfNeeded()
            if draftProjectId == nil {
                draftProjectId = store.selectedTaskId
            }
        }
    }

    // MARK: - Menu Bar To-Do Section

    private var menuBarTodoSection: some View {
        let project = resolvedDraftProject
        let canAdd = !newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 8) {
            // Section header + inline project selector toggle
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color(hex: "#A5D6A7"))
                    Text("To-Do")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("(\(store.pendingTodos.count))")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.65))
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showProjectPicker.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(project.color)
                            .frame(width: 7, height: 7)
                        Text(project.name)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.90))
                            .lineLimit(1)
                        Image(systemName: showProjectPicker ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.11))
                            .overlay(
                                Capsule()
                                    .strokeBorder(project.color.opacity(0.45), lineWidth: 1)
                            )
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Elegir proyecto para la nueva tarea")
            }

            // Inline Project Chips (avoids nested popover closing MenuBarExtra on macOS)
            if showProjectPicker {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 5),
                        GridItem(.flexible(), spacing: 5)
                    ],
                    spacing: 5
                ) {
                    ForEach(store.activeTasks) { item in
                        let isSelected = item.id == project.id
                        Button {
                            draftProjectId = item.id
                            withAnimation(.easeInOut(duration: 0.15)) {
                                showProjectPicker = false
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(item.color)
                                    .frame(width: 7, height: 7)
                                Text(item.name)
                                    .font(.system(size: 10.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isSelected ? Color.white.opacity(0.20) : Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(isSelected ? item.color.opacity(0.8) : Color.clear, lineWidth: 1)
                                    )
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Quick Add Input Row
            HStack(spacing: 6) {
                TextField("Nueva tarea...", text: $newTodoTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                            )
                    )
                    .onSubmit {
                        submitNewTodo()
                    }

                Button {
                    submitNewTodo()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(canAdd ? Color(hex: "#163022") : .white.opacity(0.45))
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                .fill(canAdd ? Color(hex: "#A5D6A7") : Color.white.opacity(0.10))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)
                .help("Añadir tarea a \(project.name)")
            }

            // Pending Tasks List (compact fit for 1-4 items, scrollable for 5+)
            if store.pendingTodos.isEmpty {
                Text("Sin tareas pendientes. Escribe arriba para añadir una.")
                    .font(.system(size: 10.5, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else if store.pendingTodos.count > 4 {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(store.pendingTodos) { todo in
                            menuBarTodoRow(for: todo)
                        }
                    }
                }
                .frame(height: 172)
            } else {
                VStack(spacing: 5) {
                    ForEach(store.pendingTodos) { todo in
                        menuBarTodoRow(for: todo)
                    }
                }
            }
        }
    }

    private func menuBarTodoRow(for todo: TodoItem) -> some View {
        let project = store.tasksById[todo.projectId] ?? store.selectedTask
        let isFocusingThis = store.phase == .focusing && store.selectedTodoId == todo.id
        let isSelected = store.phase == .idle && store.selectedTodoId == todo.id
        let trackedSec = store.liveTrackedSeconds(for: todo.id)

        return HStack(spacing: 7) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.toggleTodoCompletion(id: todo.id)
                }
            } label: {
                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(project.color.opacity(0.92))
                    .frame(width: 18, height: 18)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Completar tarea")

            Button {
                guard store.phase == .idle else { return }
                store.selectTodo(isSelected ? nil : todo.id)
            } label: {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(todo.title)
                        .font(.system(size: 11.5, weight: (isFocusingThis || isSelected) ? .bold : .medium, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    HStack(spacing: 5) {
                        Circle()
                            .fill(project.color)
                            .frame(width: 5.5, height: 5.5)
                        Text(project.name)
                            .font(.system(size: 9.5, design: .rounded))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)
                        if trackedSec > 0 || isFocusingThis {
                            Text("• \(ForestStore.formatCompactDuration(seconds: trackedSec))")
                                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isFocusingThis ? Color(hex: "#A5D6A7") : Color(hex: "#C8E6C9").opacity(0.85))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isFocusingThis {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color(hex: "#A5D6A7"))
                    .frame(width: 20, height: 20)
            } else {
                Button {
                    store.startFocusOnTodo(id: todo.id, navigateToTimer: false)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 8.5))
                        .foregroundStyle(.white)
                        .frame(width: 21, height: 21)
                        .background(
                            Circle()
                                .fill(store.phase == .focusing ? Color.white.opacity(0.10) : project.color.opacity(0.82))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(store.phase == .focusing)
                .opacity(store.phase == .focusing ? 0.40 : 1.0)
                .help("Iniciar tiempo en esta tarea")
            }

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.deleteTodo(id: todo.id)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.42))
                    .frame(width: 16, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Eliminar tarea")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    isFocusingThis
                        ? Color(hex: "#A5D6A7").opacity(0.15)
                        : (isSelected ? Color.white.opacity(0.14) : Color.white.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            isFocusingThis
                                ? Color(hex: "#A5D6A7").opacity(0.55)
                                : (isSelected ? project.color.opacity(0.55) : Color.clear),
                            lineWidth: 1
                        )
                )
        )
    }

    private func submitNewTodo() {
        if store.addTodo(title: newTodoTitle, projectId: resolvedDraftProject.id) != nil {
            newTodoTitle = ""
        }
    }
}
