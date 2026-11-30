import SwiftUI

public struct TimerView: View {
    @ObservedObject var store: ForestStore
    @State private var showTaskPickerPopover: Bool = false
    @State private var showQuickNewTaskPopover: Bool = false
    @State private var showTodoPickerPopover: Bool = false
    @State private var quickTodoDraft: String = ""
    @State private var showSpeciesSelector: Bool = false
    @State private var swayTrigger: Bool = false

    private let durationPresets = [30, 45, 60, 90, 120]
    private let pomodoroCycles: [(label: String, work: Int, rest: Int)] = [
        ("25m / 5m", 25, 5),
        ("45m / 10m", 45, 10),
        ("50m / 10m", 50, 10)
    ]

    public init(store: ForestStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 8) {
                // 1. Active Project Selector Bar + Active To-Do Pill
                VStack(spacing: 6) {
                    taskSelectorHeader
                    activeTodoPill
                }

                // 2. Motivational / Status Subtitle
                Text(statusBannerText)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.86))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 16)

                // 3. Circular Progress Ring + Growing Tree (Click to unfold tree species options)
                circularGardenDial

                if showSpeciesSelector && store.phase == .idle {
                    speciesSelectorCard
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                }

                // 4. General Session Clock Readout (Timer or Stopwatch)
                VStack(spacing: 2) {
                    Text(store.formattedTimeRemaining)
                        .font(.system(size: 40, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(store.isRestingPhase ? Color(hex: "#FFD54F") : .white)
                        .contentTransition(.numericText())

                    Text(
                        store.trackingMode == .stopwatch
                            ? "Modo Cronómetro (límite máx. 10h • trabajo + descanso)"
                            : "Objetivo general (trabajo + descanso)"
                    )
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                }

                // 5. Controls depending on Phase
                phaseControlsSection
                    .padding(.top, 2)

                Spacer(minLength: 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)

            // 6. Give Up Confirmation Modal Overlay
            if store.showGiveUpConfirmation {
                giveUpConfirmationOverlay
            }
        }
        .onAppear {
            store.refreshCurrentDayIfNeeded()
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                swayTrigger = true
            }
        }
    }

    // MARK: - Task Selector Header

    private var taskSelectorHeader: some View {
        HStack(spacing: 8) {
            Button {
                showTaskPickerPopover.toggle()
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(store.selectedTask.color)
                        .frame(width: 10, height: 10)
                    Image(systemName: store.selectedTask.iconName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                    Text(store.selectedTask.name)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .overlay(
                            Capsule()
                                .strokeBorder(store.selectedTask.color.opacity(0.55), lineWidth: 1)
                        )
                )
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(store.phase == .focusing)
            .popover(isPresented: $showTaskPickerPopover, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Seleccionar proyecto")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 2)

                    ForEach(store.activeTasks) { task in
                        Button {
                            store.selectProject(task.id)
                            showTaskPickerPopover = false
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(task.color)
                                    .frame(width: 9, height: 9)
                                Image(systemName: task.iconName)
                                    .font(.system(size: 12))
                                    .frame(width: 16)
                                Text(task.name)
                                    .font(.system(size: 12.5, weight: store.selectedTaskId == task.id ? .bold : .medium, design: .rounded))
                                Spacer()
                                if store.selectedTaskId == task.id {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .frame(width: 215)
            }

            Button {
                showQuickNewTaskPopover.toggle()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.white.opacity(0.12)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Crear nuevo proyecto")
            .disabled(store.phase == .focusing)
            .sheet(isPresented: $showQuickNewTaskPopover) {
                TaskEditorModalView(
                    title: "Crear Nuevo Proyecto",
                    onCancel: {
                        showQuickNewTaskPopover = false
                    },
                    onSave: { name, colorHex, iconName, weeklyGoalMinutes in
                        store.addTask(
                            name: name,
                            colorHex: colorHex,
                            iconName: iconName,
                            dailyGoalMinutes: max(25, weeklyGoalMinutes / 5),
                            weeklyGoalMinutes: weeklyGoalMinutes
                        )
                        showQuickNewTaskPopover = false
                    }
                )
            }
        }
    }

    // MARK: - Active To-Do Indicator & Quick Picker

    @ViewBuilder
    private var activeTodoPill: some View {
        if let activeTodo = store.selectedTodo {
            let liveSec = store.liveTrackedSeconds(for: activeTodo.id)
            HStack(spacing: 6) {
                if store.phase == .focusing {
                    Button {
                        store.toggleTodoCompletion(id: activeTodo.id)
                    } label: {
                        Image(systemName: activeTodo.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "#A5D6A7"))
                    }
                    .buttonStyle(.plain)
                    .help(activeTodo.isCompleted ? "Tarea completada" : "Marcar tarea como completada")

                    Text(activeTodo.title)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(activeTodo.isCompleted ? .white.opacity(0.65) : .white)
                        .strikethrough(activeTodo.isCompleted)
                        .lineLimit(1)

                    if liveSec > 0 {
                        Text("• \(ForestStore.formatCompactDuration(seconds: liveSec))")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color(hex: "#A5D6A7"))
                    }
                } else {
                    Button {
                        showTodoPickerPopover.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checklist")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color(hex: "#A5D6A7"))
                            Text(activeTodo.title)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if liveSec > 0 {
                                Text("(\(ForestStore.formatCompactDuration(seconds: liveSec)))")
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color(hex: "#A5D6A7"))
                            }
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.white.opacity(0.60))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showTodoPickerPopover, arrowEdge: .bottom) {
                        todoQuickPickerPopoverContent
                    }

                    Button {
                        store.selectTodo(nil)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .help("Desvincular tarea To-Do")
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 4.5)
            .background(
                Capsule()
                    .fill(Color(hex: "#A5D6A7").opacity(0.14))
                    .overlay(
                        Capsule()
                            .strokeBorder(Color(hex: "#A5D6A7").opacity(0.38), lineWidth: 1)
                    )
            )
        } else if store.phase == .idle {
            Button {
                showTodoPickerPopover.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Vincular tarea To-Do")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                }
                .foregroundStyle(.white.opacity(0.72))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showTodoPickerPopover, arrowEdge: .bottom) {
                todoQuickPickerPopoverContent
            }
        }
    }

    private var todoQuickPickerPopoverContent: some View {
        let projectTodos = store.pendingTodos.filter { $0.projectId == store.selectedTaskId }
        let otherTodos = store.pendingTodos.filter { $0.projectId != store.selectedTaskId }

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Vincular tarea To-Do")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                if store.selectedTodoId != nil {
                    Button("Quitar") {
                        store.selectTodo(nil)
                        showTodoPickerPopover = false
                    }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            if store.pendingTodos.isEmpty {
                Text("Aún no tienes tareas pendientes. Crea una abajo:")
                    .font(.system(size: 11.5, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !projectTodos.isEmpty {
                            Text(store.selectedTask.name)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                            ForEach(projectTodos) { todo in
                                todoPickerRow(todo)
                            }
                        }

                        if !otherTodos.isEmpty {
                            if !projectTodos.isEmpty {
                                Divider().padding(.vertical, 2)
                            }
                            Text("Otros proyectos")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                            ForEach(otherTodos) { todo in
                                todoPickerRow(todo)
                            }
                        }
                    }
                }
                .frame(maxHeight: 165)
            }

            Divider()

            HStack(spacing: 6) {
                TextField("Nueva tarea en \(store.selectedTask.name)...", text: $quickTodoDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .rounded))
                    .onSubmit {
                        addAndSelectQuickTodo()
                    }

                Button {
                    addAndSelectQuickTodo()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(hex: "#66BB6A"))
                }
                .buttonStyle(.plain)
                .disabled(quickTodoDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .frame(width: 265)
    }

    private func todoPickerRow(_ todo: TodoItem) -> some View {
        let project = store.tasksById[todo.projectId]
        let sec = store.trackedSeconds(for: todo.id)
        return Button {
            store.selectTodo(todo.id)
            showTodoPickerPopover = false
        } label: {
            HStack(spacing: 7) {
                Circle()
                    .fill(project?.color ?? Color(hex: "#A5D6A7"))
                    .frame(width: 7.5, height: 7.5)
                Text(todo.title)
                    .font(.system(size: 12, weight: store.selectedTodoId == todo.id ? .bold : .medium, design: .rounded))
                    .lineLimit(1)
                Spacer()
                if sec > 0 {
                    Text(ForestStore.formatCompactDuration(seconds: sec))
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                if store.selectedTodoId == todo.id {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .bold))
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func addAndSelectQuickTodo() {
        if let created = store.addTodo(title: quickTodoDraft, projectId: store.selectedTask.id) {
            store.selectTodo(created.id)
            quickTodoDraft = ""
            showTodoPickerPopover = false
        }
    }

    // MARK: - Circular Dial & Growing Tree (Click to Toggle Species Selector)

    private var circularGardenDial: some View {
        Button {
            guard store.phase == .idle else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                showSpeciesSelector.toggle()
            }
        } label: {
            ZStack {
                // Soft outer glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: "#F1F8E9").opacity(0.95),
                                Color(hex: "#DCEDC8").opacity(0.92)
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 112
                        )
                    )
                    .frame(width: 192, height: 192)
                    .shadow(color: Color.black.opacity(0.22), radius: 14, y: 6)

                // Background Ring Track
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 10)
                    .frame(width: 206, height: 206)

                // Active Progress Ring
                Circle()
                    .trim(from: 0, to: store.phase == .idle ? 1.0 : store.progress)
                    .stroke(
                        AngularGradient(
                            colors: store.subPhase == .resting && store.phase == .focusing
                                ? [Color(hex: "#FFE082"), Color(hex: "#4DB6AC"), Color(hex: "#FFE082")]
                                : [Color(hex: "#81C784"), store.selectedTask.color, Color(hex: "#AED581")],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 206, height: 206)
                    .animation(.easeInOut(duration: 0.4), value: store.progress)

                // Tree Illustration in Center
                VStack(spacing: 3) {
                    TreeIllustrationView(
                        species: store.selectedSpecies,
                        stage: displayedTreeStage,
                        taskColor: store.selectedTask.color,
                        showSoilMound: true
                    )
                    .frame(width: 130, height: 130)
                    .rotationEffect(
                        .degrees(store.phase == .focusing ? (swayTrigger ? 1.6 : -1.6) : 0),
                        anchor: .bottom
                    )

                    HStack(spacing: 4) {
                        Text(store.selectedSpecies.displayName)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        if store.phase == .idle {
                            Image(systemName: showSpeciesSelector ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .foregroundStyle(Color(hex: "#2E5A1C"))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(Color(hex: "#33691E").opacity(store.phase == .idle ? 0.12 : 0.0))
                    )
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(store.phase == .idle ? "Haz clic sobre el árbol para cambiar de especie" : "")
    }

    private var displayedTreeStage: GrowthStage {
        switch store.phase {
        case .idle:
            if let last = store.lastPlantedSession, last.status == .withered {
                return .withered
            }
            return .matureTree
        case .focusing:
            return store.currentGrowthStage
        case .completed, .onBreak:
            return .matureTree
        }
    }

    private var statusBannerText: String {
        switch store.phase {
        case .idle:
            if let last = store.lastPlantedSession, last.status == .withered {
                return "Abandonaste la sesión anterior y el árbol se marchitó."
            }
            let weekMins = store.currentWeekMinutes(for: store.selectedTask)
            return "Semana en \(store.selectedTask.name): \(weekMins) / \(store.selectedTask.weeklyGoalMinutes) min"
        case .focusing:
            if store.subPhase == .resting {
                return store.pomodoroModeEnabled
                    ? "Descanso controlado activo. El tiempo suma a tu objetivo general."
                    : "En pausa de descanso. El tiempo sigue contando hacia tu objetivo."
            }
            return store.currentGrowthStage.motivationalMessage
        case .completed:
            if let last = store.lastPlantedSession {
                return "¡Sesión completada! Trabajo: \(last.workMinutes)m • Descanso: \(last.breakMinutes)m"
            }
            return "¡Has plantado un \(store.selectedSpecies.displayName) para \(store.selectedTask.name)!"
        case .onBreak:
            return "Tiempo de descanso adicional."
        }
    }

    // MARK: - Phase Controls

    @ViewBuilder
    private var phaseControlsSection: some View {
        switch store.phase {
        case .idle:
            idleControls
        case .focusing:
            focusingControls
        case .completed:
            completedControls
        case .onBreak:
            breakControls
        }
    }

    private var idleControls: some View {
        VStack(spacing: 8) {
            // 1. Mode Toggle: Temporizador vs Cronómetro (10h limit)
            HStack(spacing: 4) {
                ForEach(TrackingMode.allCases) { mode in
                    let isSelected = store.trackingMode == mode
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.setTrackingMode(mode)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.iconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(mode == .stopwatch ? "Cronómetro (10h máx.)" : "Temporizador")
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                        }
                        .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color(hex: "#A5D6A7") : Color.clear)
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Capsule().fill(Color.white.opacity(0.10)))

            // 2. Duration Chips (Timer Mode) or 10h Limit Badge (Stopwatch Mode)
            if store.trackingMode == .timer {
                HStack(spacing: 5) {
                    ForEach(durationPresets, id: \.self) { mins in
                        let isSelected = store.selectedMinutes == mins
                        Button {
                            store.setFocusMinutes(mins)
                        } label: {
                            Text(formatPresetLabel(mins))
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isSelected ? Color(hex: "#1B3B2B") : .white.opacity(0.88))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color(hex: "#A5D6A7") : Color.white.opacity(0.12))
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        store.startFocusSession(customDurationSeconds: 15)
                    } label: {
                        Text("⚡15s")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "#FFF59D"))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                    .overlay(Capsule().stroke(Color(hex: "#FFF59D").opacity(0.45), lineWidth: 1))
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Sesión rápida de 15 segundos para probar el crecimiento completo")
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "stopwatch.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: "#A5D6A7"))
                    Text("Cuenta progresiva desde 00:00 hasta un límite de 10 horas")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.82))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }

            // 2. Optional Pomodoro Mode (Controlled Breaks) Card
            VStack(spacing: 6) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: store.pomodoroModeEnabled ? "timer.circle.fill" : "clock")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(store.pomodoroModeEnabled ? Color(hex: "#A5D6A7") : .white.opacity(0.75))

                        VStack(alignment: .leading, spacing: 1) {
                            Text("Modo Pomodoro (Descansos controlados)")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(
                                store.pomodoroModeEnabled
                                    ? "Ciclos automáticos: \(store.pomodoroWorkMinutes)m trabajo / \(store.pomodoroBreakMinutes)m descanso"
                                    : "Desactivado: registro continuo con descanso libre"
                            )
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(.white.opacity(0.68))
                        }
                    }

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.setPomodoroMode(!store.pomodoroModeEnabled)
                        }
                    } label: {
                        Text(store.pomodoroModeEnabled ? "Activo" : "Off")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(store.pomodoroModeEnabled ? Color(hex: "#163022") : .white.opacity(0.75))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(store.pomodoroModeEnabled ? Color(hex: "#A5D6A7") : Color.white.opacity(0.14))
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if store.pomodoroModeEnabled {
                    HStack(spacing: 6) {
                        Text("Ciclo:")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))

                        ForEach(pomodoroCycles, id: \.label) { cycle in
                            let selected = store.pomodoroWorkMinutes == cycle.work && store.pomodoroBreakMinutes == cycle.rest
                            Button {
                                store.setPomodoroCycle(workMinutes: cycle.work, breakMinutes: cycle.rest)
                            } label: {
                                Text(cycle.label)
                                    .font(.system(size: 10.5, weight: selected ? .bold : .medium, design: .rounded))
                                    .foregroundStyle(selected ? Color(hex: "#163022") : .white.opacity(0.85))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule()
                                            .fill(selected ? Color(hex: "#A5D6A7") : Color.white.opacity(0.12))
                                    )
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            store.toggleBreakSound()
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: store.settings.breakSoundEnabled ? "bell.fill" : "bell.slash.fill")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(store.settings.breakSoundEnabled ? "Sonido" : "Mudo")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                            }
                            .foregroundStyle(store.settings.breakSoundEnabled ? Color(hex: "#FFD54F") : .white.opacity(0.55))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(store.settings.breakSoundEnabled ? Color(hex: "#FFD54F").opacity(0.16) : Color.white.opacity(0.08))
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help(store.settings.breakSoundEnabled ? "Sonido al pasar a descanso activado" : "Sonido al pasar a descanso desactivado")
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.white.opacity(0.09))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(store.pomodoroModeEnabled ? Color(hex: "#A5D6A7").opacity(0.45) : Color.white.opacity(0.10), lineWidth: 1)
                    )
            )

            // 3. Primary CTA Button
            Button {
                showSpeciesSelector = false
                store.startFocusSession()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "leaf.fill")
                    Text("Iniciar Registro")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                .foregroundStyle(Color(hex: "#163022"))
                .frame(width: 215, height: 42)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#A5D6A7"), Color(hex: "#66BB6A")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                )
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private var speciesSelectorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Selecciona una especie de árbol")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.90))
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        showSpeciesSelector = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 6),
                    GridItem(.flexible(), spacing: 6),
                    GridItem(.flexible(), spacing: 6)
                ],
                spacing: 6
            ) {
                ForEach(TreeSpecies.allCases) { species in
                    let selected = store.selectedSpecies == species
                    Button {
                        store.selectSpecies(species)
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                            showSpeciesSelector = false
                        }
                    } label: {
                        HStack(spacing: 5) {
                            TreeIllustrationView(
                                species: species,
                                stage: .matureTree,
                                showSoilMound: false
                            )
                            .frame(width: 18, height: 18)

                            Text(species.displayName)
                                .font(.system(size: 10.5, weight: selected ? .bold : .medium, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(selected ? Color.white.opacity(0.24) : Color.white.opacity(0.08))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(selected ? Color(hex: "#A5D6A7") : .clear, lineWidth: 1.2)
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: "#193527").opacity(0.96))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
        )
    }

    private var focusingControls: some View {
        VStack(spacing: 10) {
            // Sub-phase & Pomodoro Controlled Break Status Pill
            HStack(spacing: 8) {
                Circle()
                    .fill(store.subPhase == .working ? Color(hex: "#81C784") : Color(hex: "#FFD54F"))
                    .frame(width: 8, height: 8)

                if store.pomodoroModeEnabled {
                    Text(
                        store.subPhase == .working
                            ? "Trabajo • Descanso en \(store.formattedPomodoroBlockRemaining)"
                            : "☕ Descanso controlado • \(store.formattedPomodoroBlockRemaining)"
                    )
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(store.subPhase == .resting ? Color(hex: "#FFD54F") : .white.opacity(0.92))
                } else {
                    Text(
                        store.subPhase == .working
                            ? "Trabajando (\(store.currentGrowthStage.displayName))"
                            : "☕ En descanso • Suma al objetivo general"
                    )
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(store.subPhase == .resting ? Color(hex: "#FFD54F") : .white.opacity(0.92))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(store.subPhase == .resting ? Color(hex: "#FFD54F").opacity(0.16) : Color.white.opacity(0.10))
            )

            // Work vs Break Elapsed Breakdown
            Text("Trabajo: \(store.elapsedWorkSeconds / 60)m \((store.elapsedWorkSeconds % 60))s  •  Descanso: \(store.elapsedBreakSeconds / 60)m \((store.elapsedBreakSeconds % 60))s")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.70))

            // Controls: Toggle Work/Break + Finish (Stopwatch) + Cancel/Give Up
            HStack(spacing: 8) {
                Button {
                    store.toggleWorkOrBreak()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.subPhase == .working ? "cup.and.saucer.fill" : "play.fill")
                            .font(.system(size: 11))
                        Text(
                            store.subPhase == .working
                                ? "Descansar"
                                : "Reanudar"
                        )
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(Color(hex: "#163022"))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(store.subPhase == .working ? Color(hex: "#FFE082") : Color(hex: "#A5D6A7"))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                if store.trackingMode == .stopwatch {
                    Button {
                        store.finishStopwatchSession()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11.5))
                            Text("Finalizar")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(Color(hex: "#163022"))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(hex: "#A5D6A7")))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Terminar cronómetro y plantar el árbol con el tiempo registrado")
                } else {
                    Button {
                        store.requestCancelOrGiveUp()
                    } label: {
                        Text(
                            store.isWithinGracePeriod
                                ? "Cancelar (\(store.graceRemainingSeconds)s)"
                                : "Abandonar"
                        )
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.45), lineWidth: 1.5)
                                .background(Capsule().fill(Color.white.opacity(0.10)))
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var completedControls: some View {
        VStack(spacing: 10) {
            TextField("Añadir nota sobre lo realizado (opcional)...", text: $store.sessionNoteDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.14))
                )
                .frame(maxWidth: 290)

            HStack(spacing: 10) {
                Button {
                    store.resetToIdle()
                } label: {
                    Label("Nuevo Registro", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#163022"))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(hex: "#A5D6A7")))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    store.resetToIdle()
                    store.activeTab = .forest
                } label: {
                    Label("Ver Bosque", systemImage: "tree.fill")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var breakControls: some View {
        Button {
            store.finishBreak()
        } label: {
            Text("Finalizar descanso")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.18)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func formatPresetLabel(_ minutes: Int) -> String {
        if minutes >= 60 {
            let h = minutes / 60
            let m = minutes % 60
            return m > 0 ? "\(h)h\(m)m" : "\(h)h"
        }
        return "\(minutes)m"
    }

    // MARK: - Give Up Confirmation Overlay

    private var giveUpConfirmationOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                TreeIllustrationView(
                    species: store.selectedSpecies,
                    stage: .withered,
                    showSoilMound: true
                )
                .frame(width: 76, height: 76)

                Text("¿Abandonar el registro actual?")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Si abandonas antes de cumplir el objetivo de tiempo general, tu \(store.selectedSpecies.displayName.lowercased()) se marchitará en la parcela de hoy.")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundStyle(.white.opacity(0.82))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                HStack(spacing: 12) {
                    Button {
                        store.showGiveUpConfirmation = false
                    } label: {
                        Text("Continuar sesión")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#163022"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(Color(hex: "#A5D6A7")))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.confirmGiveUp()
                    } label: {
                        Text("Abandonar")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(Color(hex: "#E57373").opacity(0.85)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(20)
            .frame(width: 320)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: "#1F3A2C"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
            )
        }
    }
}
