import SwiftUI

public struct TaskEditorModalView: View {
    public let title: String
    @State private var name: String
    @State private var colorHex: String
    @State private var iconName: String
    @State private var weeklyGoalMinutes: Int

    public let onCancel: () -> Void
    public let onSave: (_ name: String, _ colorHex: String, _ iconName: String, _ weeklyGoalMinutes: Int) -> Void

    private let weeklyPresets: [(label: String, minutes: Int)] = [
        ("2h", 120),
        ("4h", 240),
        ("6h", 360),
        ("8h", 480),
        ("10h", 600),
        ("15h", 900)
    ]

    public init(
        title: String = "Crear Nuevo Proyecto",
        initialName: String = "",
        initialColorHex: String = TaskItem.presetColors[0].hex,
        initialIconName: String = TaskItem.presetIcons[0],
        initialWeeklyGoalMinutes: Int = 300,
        onCancel: @escaping () -> Void,
        onSave: @escaping (_ name: String, _ colorHex: String, _ iconName: String, _ weeklyGoalMinutes: Int) -> Void
    ) {
        self.title = title
        self._name = State(initialValue: initialName)
        self._colorHex = State(initialValue: initialColorHex)
        self._iconName = State(initialValue: initialIconName)
        self._weeklyGoalMinutes = State(initialValue: initialWeeklyGoalMinutes)
        self.onCancel = onCancel
        self.onSave = onSave
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 1. Header with live preview badge
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(hex: colorHex).opacity(0.25))
                        .frame(width: 38, height: 38)
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color(hex: colorHex))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Configura el nombre, estilo y meta semanal de enfoque")
                        .font(.system(size: 11.5, design: .rounded))
                        .foregroundStyle(.white.opacity(0.68))
                }

                Spacer()
            }

            // 2. Project Name Field with generous inner padding
            VStack(alignment: .leading, spacing: 7) {
                Text("Nombre del proyecto")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))

                TextField("Ej. Proyecto Tesis, Inglés, Backend...", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                            )
                    )
            }

            // 3. Color Selector
            VStack(alignment: .leading, spacing: 8) {
                Text("Color identificador")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))

                HStack(spacing: 12) {
                    ForEach(TaskItem.presetColors, id: \.hex) { item in
                        let isSelected = colorHex == item.hex
                        Button {
                            colorHex = item.hex
                        } label: {
                            Circle()
                                .fill(Color(hex: item.hex))
                                .frame(width: 26, height: 26)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white, lineWidth: isSelected ? 2.5 : 0)
                                )
                                .scaleEffect(isSelected ? 1.08 : 1.0)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }

            // 4. Icon Selector (2x5 Grid so it never crowds horizontal borders)
            VStack(alignment: .leading, spacing: 8) {
                Text("Icono")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5),
                    spacing: 10
                ) {
                    ForEach(TaskItem.presetIcons, id: \.self) { icon in
                        let isSelected = iconName == icon
                        Button {
                            iconName = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.88))
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isSelected ? Color(hex: "#A5D6A7") : Color.white.opacity(0.10))
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 5. Weekly Goal Selector
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Meta semanal")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))

                    Spacer()

                    Text(formattedGoal(weeklyGoalMinutes))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#A5D6A7"))
                }

                // Preset chips + fine +/- 25m buttons
                HStack(spacing: 6) {
                    ForEach(weeklyPresets, id: \.minutes) { preset in
                        let isSelected = weeklyGoalMinutes == preset.minutes
                        Button {
                            weeklyGoalMinutes = preset.minutes
                        } label: {
                            Text(preset.label)
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.85))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color(hex: "#A5D6A7") : Color.white.opacity(0.10))
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        Button {
                            weeklyGoalMinutes = max(25, weeklyGoalMinutes - 25)
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(Color.white.opacity(0.14)))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            weeklyGoalMinutes = min(2400, weeklyGoalMinutes + 25)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(Color.white.opacity(0.14)))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 6. Action Buttons
            HStack(spacing: 10) {
                Spacer()

                Button {
                    onCancel()
                } label: {
                    Text("Cancelar")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    onSave(name, colorHex, iconName, weeklyGoalMinutes)
                } label: {
                    Text("Guardar Proyecto")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#163022"))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(hex: "#A5D6A7")))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(width: 410)
        .background(
            LinearGradient(
                colors: [Color(hex: "#244D39"), Color(hex: "#163022")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func formattedGoal(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 && m > 0 {
            return "\(h)h \(m)m"
        } else if h > 0 {
            return "\(h)h (\(minutes)m)"
        }
        return "\(minutes)m"
    }
}
