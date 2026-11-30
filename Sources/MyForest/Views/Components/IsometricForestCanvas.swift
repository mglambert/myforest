import SwiftUI

public struct IsometricForestCanvas: View {
    public let sessions: [PomodoroSession]
    public let tasksById: [UUID: TaskItem]
    @Binding public var inspectedSessionId: UUID?

    public init(
        sessions: [PomodoroSession],
        tasksById: [UUID: TaskItem],
        inspectedSessionId: Binding<UUID?>
    ) {
        self.sessions = sessions
        self.tasksById = tasksById
        self._inspectedSessionId = inspectedSessionId
    }

    public var body: some View {
        let layoutResult = IsometricGridLayout.layout(sessions: sessions, tasksById: tasksById)
        let gridSize = layoutResult.gridSize
        let placedTrees = layoutResult.placedTrees

        GeometryReader { geo in
            let availW = geo.size.width
            let availH = geo.size.height

            // Compute tile dimensions so the entire grid fits comfortably
            let maxBoardWidth = min(availW * 0.88, availH * 1.48)
            let tileW = maxBoardWidth / CGFloat(gridSize)
            let tileH = tileW * 0.52
            let soilDepth = max(14.0, tileH * 0.72)
            let lipDepth = max(5.0, tileH * 0.24)

            let topOriginX = availW * 0.5
            let totalGridHeight = CGFloat(gridSize) * tileH
            let topOriginY = (availH - totalGridHeight - soilDepth) * 0.52 + tileH * 0.35

            ZStack {
                // 1. Isometric Floating Earth Platform (Canvas)
                Canvas { context, _ in
                    let topVertex = CGPoint(x: topOriginX, y: topOriginY)
                    let rightVertex = CGPoint(
                        x: topOriginX + CGFloat(gridSize) * (tileW * 0.5),
                        y: topOriginY + CGFloat(gridSize) * (tileH * 0.5)
                    )
                    let bottomVertex = CGPoint(
                        x: topOriginX,
                        y: topOriginY + CGFloat(gridSize) * tileH
                    )
                    let leftVertex = CGPoint(
                        x: topOriginX - CGFloat(gridSize) * (tileW * 0.5),
                        y: topOriginY + CGFloat(gridSize) * (tileH * 0.5)
                    )

                    // Drop shadow under floating island
                    var shadowPath = Path()
                    let shadowOffset = soilDepth + 14
                    shadowPath.move(to: CGPoint(x: topVertex.x, y: topVertex.y + shadowOffset))
                    shadowPath.addLine(to: CGPoint(x: rightVertex.x * 0.98 + topOriginX * 0.02, y: rightVertex.y + shadowOffset))
                    shadowPath.addLine(to: CGPoint(x: bottomVertex.x, y: bottomVertex.y + shadowOffset))
                    shadowPath.addLine(to: CGPoint(x: leftVertex.x * 0.98 + topOriginX * 0.02, y: leftVertex.y + shadowOffset))
                    shadowPath.closeSubpath()
                    context.fill(shadowPath, with: .color(Color.black.opacity(0.28)))

                    // Left soil face
                    var leftSoil = Path()
                    leftSoil.move(to: leftVertex)
                    leftSoil.addLine(to: bottomVertex)
                    leftSoil.addLine(to: CGPoint(x: bottomVertex.x, y: bottomVertex.y + soilDepth))
                    leftSoil.addLine(to: CGPoint(x: leftVertex.x, y: leftVertex.y + soilDepth))
                    leftSoil.closeSubpath()
                    context.fill(leftSoil, with: .color(Color(hex: "#6D4C41")))

                    // Right soil face (darker shade)
                    var rightSoil = Path()
                    rightSoil.move(to: bottomVertex)
                    rightSoil.addLine(to: rightVertex)
                    rightSoil.addLine(to: CGPoint(x: rightVertex.x, y: rightVertex.y + soilDepth))
                    rightSoil.addLine(to: CGPoint(x: bottomVertex.x, y: bottomVertex.y + soilDepth))
                    rightSoil.closeSubpath()
                    context.fill(rightSoil, with: .color(Color(hex: "#4E342E")))

                    // Grass overhang lip (left & right)
                    var leftLip = Path()
                    leftLip.move(to: leftVertex)
                    leftLip.addLine(to: bottomVertex)
                    leftLip.addLine(to: CGPoint(x: bottomVertex.x, y: bottomVertex.y + lipDepth))
                    leftLip.addLine(to: CGPoint(x: leftVertex.x, y: leftVertex.y + lipDepth))
                    leftLip.closeSubpath()
                    context.fill(leftLip, with: .color(Color(hex: "#558B2F")))

                    var rightLip = Path()
                    rightLip.move(to: bottomVertex)
                    rightLip.addLine(to: rightVertex)
                    rightLip.addLine(to: CGPoint(x: rightVertex.x, y: rightVertex.y + lipDepth))
                    rightLip.addLine(to: CGPoint(x: bottomVertex.x, y: bottomVertex.y + lipDepth))
                    rightLip.closeSubpath()
                    context.fill(rightLip, with: .color(Color(hex: "#33691E")))

                    // Individual Checkerboard Grass Tiles
                    for r in 0..<gridSize {
                        for c in 0..<gridSize {
                            let pTop = tilePoint(row: r, col: c, originX: topOriginX, originY: topOriginY, tileW: tileW, tileH: tileH)
                            let pRight = tilePoint(row: r, col: c + 1, originX: topOriginX, originY: topOriginY, tileW: tileW, tileH: tileH)
                            let pBottom = tilePoint(row: r + 1, col: c + 1, originX: topOriginX, originY: topOriginY, tileW: tileW, tileH: tileH)
                            let pLeft = tilePoint(row: r + 1, col: c, originX: topOriginX, originY: topOriginY, tileW: tileW, tileH: tileH)

                            var tilePath = Path()
                            tilePath.move(to: pTop)
                            tilePath.addLine(to: pRight)
                            tilePath.addLine(to: pBottom)
                            tilePath.addLine(to: pLeft)
                            tilePath.closeSubpath()

                            let isEven = (r + c) % 2 == 0
                            let grassColor = isEven ? Color(hex: "#7CB342") : Color(hex: "#689F38")
                            context.fill(tilePath, with: .color(grassColor))
                            context.stroke(tilePath, with: .color(Color.white.opacity(0.08)), lineWidth: 0.7)
                        }
                    }
                }

                // 2. Depth-Sorted Planted Trees on Isometric Tiles
                ForEach(placedTrees) { placed in
                    let r = placed.coordinate.row
                    let c = placed.coordinate.col
                    let center = tileCenterPoint(
                        row: r,
                        col: c,
                        originX: topOriginX,
                        originY: topOriginY,
                        tileW: tileW,
                        tileH: tileH
                    )
                    let treeW = tileW * 0.88
                    let treeH = tileW * 0.96
                    let isSelected = inspectedSessionId == placed.id
                    let stage: GrowthStage = placed.session.status == .withered ? .withered : .matureTree

                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                            if inspectedSessionId == placed.id {
                                inspectedSessionId = nil
                            } else {
                                inspectedSessionId = placed.id
                            }
                        }
                    } label: {
                        ZStack {
                            if isSelected {
                                Ellipse()
                                    .stroke(Color.white, lineWidth: 2.2)
                                    .background(Ellipse().fill(Color.white.opacity(0.22)))
                                    .frame(width: tileW * 0.56, height: tileH * 0.56)
                                    .offset(y: treeH * 0.34)
                            }

                            TreeIllustrationView(
                                species: placed.session.species,
                                stage: stage,
                                taskColor: placed.task?.color,
                                showSoilMound: false
                            )
                            .frame(width: treeW, height: treeH)
                            .scaleEffect(isSelected ? 1.12 : 1.0)
                        }
                    }
                    .buttonStyle(.plain)
                    .position(x: center.x, y: center.y - treeH * 0.32)
                    .zIndex(Double(placed.depthKey * 10 + r))
                    .help("\(placed.task?.name ?? "Tarea") • \(placed.session.actualMinutes) min (\(placed.session.species.displayName))")
                }
            }
        }
    }

    private func tilePoint(
        row: Int,
        col: Int,
        originX: CGFloat,
        originY: CGFloat,
        tileW: CGFloat,
        tileH: CGFloat
    ) -> CGPoint {
        let iso = IsometricGridLayout.isometricPoint(
            row: row,
            col: col,
            tileWidth: tileW,
            tileHeight: tileH
        )
        return CGPoint(x: originX + iso.x, y: originY + iso.y)
    }

    private func tileCenterPoint(
        row: Int,
        col: Int,
        originX: CGFloat,
        originY: CGFloat,
        tileW: CGFloat,
        tileH: CGFloat
    ) -> CGPoint {
        let x = originX + (CGFloat(col - row) * (tileW * 0.5))
        let y = originY + (CGFloat(col + row + 1) * (tileH * 0.5))
        return CGPoint(x: x, y: y)
    }
}
