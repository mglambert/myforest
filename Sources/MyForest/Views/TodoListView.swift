import SwiftUI

public struct TodoListView: View {
    @ObservedObject var store: ForestStore
    @State private var newTodoTitle: String = ""
    @State private var draftProjectId: UUID? = nil
    @State private var showProjectPickerPopover: Bool = false
    @State private var showFilterPopover: Bool = false
    @State private var showCompletedSection: Bool = true

    public init(store: ForestStore) {
        self.store = store
    }

    private var resolvedDraftProject: TaskItem {
        if let draftProjectId, let found = store.tasksById[draftProjectId] {
            return found
        }
        if let filterId = store.todoFilterProjectId, let filtered = store.tasksById[filterId] {
            return filtered
        }
        return store.selectedTask
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // 1. Header & Project Filter
            headerBar

            // 2. Quick Add Task Composer
            composerCard

            // 3. Active Session Banner (when focusing)
            if store.phase == .focusing {
                activeSessionBanner
            }

            // 4. Scrollable Pending & Completed Lists
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8) {
                    if store.filteredPendingTodos.isEmpty {
                        emptyPendingState
                    } else {
                        ForEach(store.filteredPendingTodos) { todo in
                            todoRowCard(for: todo)
                        }
                    }

                    if !store.filteredCompletedTodos.isEmpty {
                        completedSection
                            .padding(.top, 6)
                    }
                }
                .padding(.bottom, 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .onAppear {
            store.refreshCurrentDayIfNeeded()
            if draftProjectId == nil {
                draftProjectId = store.todoFilterProjectId ?? store.selectedTaskId
            }
        }
        .onChange(of: store.todoFilterProjectId) { _, newFilter in
            if let newFilter {
                draftProjectId = newFilter
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                Text("Lista de Tareas")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                let pendingCount = store.filteredPendingTodos.count
                Text("\(pendingCount) \(pendingCount == 1 ? "pendiente" : "pendientes")")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: "#A5D6A7"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.10)))
            }

            Spacer()

            Button {
                showFilterPopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    if let filterId = store.todoFilterProjectId, let project = store.tasksById[filterId] {
                        Circle()
                            .fill(project.color)
                            .frame(width: 8, height: 8)
                        Text(project.name)
                            .lineLimit(1)
                    } else {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        Text("Todos los proyectos")
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.14)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showFilterPopover, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        store.todoFilterProjectId = nil
                        showFilterPopover = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.grid.2x2")
                            Text("Todos los proyectos")
                                .font(.system(size: 12, weight: store.todoFilterProjectId == nil ? .bold : .medium, design: .rounded))
                            Spacer()
                            if store.todoFilterProjectId == nil {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()

                    ForEach(store.activeTasks) { project in
                        Button {
                            store.todoFilterProjectId = project.id
                            showFilterPopover = false
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(project.color)
                                    .frame(width: 8, height: 8)
                                Text(project.name)
                                    .font(.system(size: 12, weight: store.todoFilterProjectId == project.id ? .bold : .medium, design: .rounded))
                                Spacer()
                                if store.todoFilterProjectId == project.id {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10.5, weight: .bold))
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
                .frame(width: 205)
            }
        }
    }

    // MARK: - Composer Card

    private var composerCard: some View {
        let project = resolvedDraftProject
        let canSubmit = !newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: "#A5D6A7").opacity(canSubmit ? 1.0 : 0.6))

                TextField("Escribe una nueva tarea...", text: $newTodoTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.white)
                    .onSubmit {
                        submitNewTodo()
                    }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
            )

            HStack(spacing: 8) {
                Button {
                    showProjectPickerPopover.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Text("Proyecto:")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.65))
                        Circle()
                            .fill(project.color)
                            .frame(width: 8, height: 8)
                        Text(project.name)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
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
                .popover(isPresented: $showProjectPickerPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Asignar proyecto")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 2)

                        ForEach(store.activeTasks) { item in
                            Button {
                                draftProjectId = item.id
                                showProjectPickerPopover = false
                            } label: {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(item.color)
                                        .frame(width: 9, height: 9)
                                    Image(systemName: item.iconName)
                                        .font(.system(size: 11.5))
                                        .frame(width: 15)
                                    Text(item.name)
                                        .font(.system(size: 12, weight: project.id == item.id ? .bold : .medium, design: .rounded))
                                    Spacer()
                                    if project.id == item.id {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10.5, weight: .bold))
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(11)
                    .frame(width: 215)
                }

                Spacer()

                Button {
                    submitNewTodo()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("Añadir")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(canSubmit ? Color(hex: "#163022") : .white.opacity(0.45))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .background(
                        Capsule()
                            .fill(canSubmit ? Color(hex: "#A5D6A7") : Color.white.opacity(0.10))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.13), lineWidth: 1)
                )
        )
    }

    // MARK: - Active Session Banner

    private var activeSessionBanner: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(store.isRestingPhase ? Color(hex: "#FFD54F") : Color(hex: "#81C784"))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(store.selectedTodo?.title ?? store.selectedTask.name)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(
                    store.selectedTodo != nil
                        ? "\(store.selectedTask.name) • \(store.isRestingPhase ? "En descanso" : "Registrando tiempo")"
                        : (store.isRestingPhase ? "En descanso" : "Sesión activa en proyecto")
                )
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
            }

            Spacer()

            Text(store.formattedTimeRemaining)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(store.isRestingPhase ? Color(hex: "#FFD54F") : Color(hex: "#A5D6A7"))

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    store.activeTab = .plant
                }
            } label: {
                Text("Ver")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#163022"))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(hex: "#A5D6A7")))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(hex: "#A5D6A7").opacity(0.13))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color(hex: "#A5D6A7").opacity(0.35), lineWidth: 1)
                )
        )
    }

    // MARK: - Empty State

    private var emptyPendingState: some View {
        VStack(spacing: 6) {
            Image(systemName: "checklist")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.40))
            Text(
                store.todoFilterProjectId == nil
                    ? "No hay tareas pendientes"
                    : "No hay tareas pendientes en este proyecto"
            )
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.80))
            Text("Escribe una tarea arriba para organizarla y registrar tu tiempo de enfoque.")
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }

    // MARK: - Todo Row Card

    private func todoRowCard(for todo: TodoItem) -> some View {
        let project = store.tasksById[todo.projectId] ?? store.selectedTask
        let isFocusingThis = store.phase == .focusing && store.selectedTodoId == todo.id
        let isSelectedForNext = store.phase == .idle && store.selectedTodoId == todo.id
        let trackedSec = store.liveTrackedSeconds(for: todo.id)
        let sessionCount = store.sessionCount(for: todo.id)

        return HStack(spacing: 10) {
            // Checkbox
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    store.toggleTodoCompletion(id: todo.id)
                }
            } label: {
                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(todo.isCompleted ? Color(hex: "#A5D6A7") : project.color.opacity(0.90))
                    .frame(width: 24, height: 24)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(todo.isCompleted ? "Marcar como pendiente" : "Marcar como completada")

            // Title & Project / Tracked Time Metadata
            Button {
                guard !todo.isCompleted && store.phase == .idle else { return }
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.selectTodo(isSelectedForNext ? nil : todo.id)
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(todo.title)
                        .font(.system(size: 12.5, weight: (isFocusingThis || isSelectedForNext) ? .bold : .semibold, design: .rounded))
                        .foregroundStyle(todo.isCompleted ? .white.opacity(0.50) : .white)
                        .strikethrough(todo.isCompleted, color: .white.opacity(0.45))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 7) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(project.color)
                                .frame(width: 6.5, height: 6.5)
                            Text(project.name)
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(1)
                        }

                        if trackedSec > 0 || isFocusingThis {
                            HStack(spacing: 3) {
                                Image(systemName: "clock.fill")
                                    .font(.system(size: 9))
                                Text(ForestStore.formatCompactDuration(seconds: trackedSec))
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                if sessionCount > 0 && !isFocusingThis {
                                    Text("(\(sessionCount) 🌲)")
                                        .font(.system(size: 10, design: .rounded))
                                }
                            }
                            .foregroundStyle(isFocusingThis ? Color(hex: "#A5D6A7") : Color(hex: "#C8E6C9").opacity(0.85))
                        } else if isSelectedForNext {
                            Text("• Seleccionada")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(hex: "#A5D6A7"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Focus / Play Action
            if !todo.isCompleted {
                if isFocusingThis {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.activeTab = .plant
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 9))
                            Text("En curso")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(Color(hex: "#163022"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(Color(hex: "#A5D6A7")))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        store.startFocusOnTodo(id: todo.id, navigateToTimer: true)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8.5))
                            Text("Enfocar")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule()
                                .fill(store.phase == .focusing ? Color.white.opacity(0.10) : project.color.opacity(0.78))
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.phase == .focusing)
                    .opacity(store.phase == .focusing ? 0.45 : 1.0)
                    .help("Iniciar sesión de enfoque para esta tarea en \(project.name)")
                }
            }

            // Delete
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    store.deleteTodo(id: todo.id)
                }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Eliminar tarea")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    isFocusingThis
                        ? Color(hex: "#A5D6A7").opacity(0.14)
                        : (isSelectedForNext ? Color.white.opacity(0.13) : Color.white.opacity(todo.isCompleted ? 0.05 : 0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            isFocusingThis
                                ? Color(hex: "#A5D6A7").opacity(0.55)
                                : (isSelectedForNext ? project.color.opacity(0.55) : Color.clear),
                            lineWidth: 1
                        )
                )
        )
    }

    // MARK: - Completed Section

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showCompletedSection.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: showCompletedSection ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                        Text("Completadas (\(store.filteredCompletedTodos.count))")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.70))
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Limpiar") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.clearCompletedTodos()
                    }
                }
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)

            if showCompletedSection {
                ForEach(store.filteredCompletedTodos) { todo in
                    todoRowCard(for: todo)
                }
            }
        }
    }

    // MARK: - Helpers

    private func submitNewTodo() {
        let projectId = resolvedDraftProject.id
        if store.addTodo(title: newTodoTitle, projectId: projectId) != nil {
            newTodoTitle = ""
        }
    }
}
