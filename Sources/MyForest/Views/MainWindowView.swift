import SwiftUI

public struct MainWindowView: View {
    @ObservedObject var store: ForestStore

    public init(store: ForestStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            // Deep Forest Minimalist Background Gradient
            LinearGradient(
                colors: [
                    Color(hex: "#285943"),
                    Color(hex: "#1B3B2B"),
                    Color(hex: "#132A1F")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 8) {
                // Top Navigation Bar
                topHeaderBar

                // Active View Content
                Group {
                    switch store.activeTab {
                    case .plant:
                        TimerView(store: store)
                    case .todo:
                        TodoListView(store: store)
                    case .forest:
                        ForestOverviewView(store: store)
                    case .tasks:
                        TasksAnalyticsView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 500, idealWidth: 520, maxWidth: 600, minHeight: 600, idealHeight: 630, maxHeight: 740)
        .background(MainWindowAccessor(alwaysOnTop: store.settings.alwaysOnTop))
        .onAppear {
            store.refreshCurrentDayIfNeeded()
            WindowAndAudioHelper.applyAlwaysOnTop(store.settings.alwaysOnTop)
        }
    }

    private var topHeaderBar: some View {
        HStack(spacing: 8) {
            // Brand Pill
            HStack(spacing: 5) {
                Image(systemName: "tree.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: "#A5D6A7"))
                Text("MyForest")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 6)

            // Custom Minimalist Segmented Tab Bar
            HStack(spacing: 3) {
                ForEach(AppTab.allCases) { tab in
                    let isSelected = store.activeTab == tab
                    Button {
                        store.refreshCurrentDayIfNeeded()
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.activeTab = tab
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(isSelected ? Color(hex: "#163022") : .white.opacity(0.85))
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color(hex: "#A5D6A7") : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(3)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.12))
            )

            Spacer(minLength: 6)

            // Utility Buttons: Sound + Always on Top Pin
            HStack(spacing: 6) {
                Button {
                    store.toggleSound()
                } label: {
                    Image(systemName: store.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(store.settings.soundEnabled ? .white.opacity(0.85) : .white.opacity(0.45))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .help(store.settings.soundEnabled ? "Sonidos activados" : "Sonidos silenciados")

                Button {
                    store.toggleAlwaysOnTop()
                } label: {
                    Image(systemName: store.settings.alwaysOnTop ? "pin.fill" : "pin")
                        .font(.system(size: 11.5))
                        .foregroundStyle(store.settings.alwaysOnTop ? Color(hex: "#FFD54F") : .white.opacity(0.75))
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                .fill(store.settings.alwaysOnTop ? Color.white.opacity(0.22) : Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .help(store.settings.alwaysOnTop ? "Ventana flotante activa (Always on Top)" : "Fijar ventana sobre otras apps")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }
}
