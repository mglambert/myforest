import SwiftUI

public struct TreeIllustrationView: View {
    public let species: TreeSpecies
    public let stage: GrowthStage
    public var taskColor: Color? = nil
    public var showSoilMound: Bool = true

    public init(
        species: TreeSpecies,
        stage: GrowthStage,
        taskColor: Color? = nil,
        showSoilMound: Bool = true
    ) {
        self.species = species
        self.stage = stage
        self.taskColor = taskColor
        self.showSoilMound = showSoilMound
    }

    public var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let cx = w * 0.5
            let groundY = h * 0.84

            // 1. Ground shadow & optional soil mound
            let shadowRect = CGRect(
                x: cx - w * 0.28,
                y: groundY - h * 0.04,
                width: w * 0.56,
                height: h * 0.10
            )
            context.fill(
                Path(ellipseIn: shadowRect),
                with: .color(Color.black.opacity(0.18))
            )

            if let taskColor {
                let ringRect = CGRect(
                    x: cx - w * 0.22,
                    y: groundY - h * 0.025,
                    width: w * 0.44,
                    height: h * 0.07
                )
                context.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(taskColor.opacity(0.9)),
                    lineWidth: max(1.5, w * 0.025)
                )
            }

            if showSoilMound {
                var mound = Path()
                mound.move(to: CGPoint(x: cx - w * 0.20, y: groundY))
                mound.addQuadCurve(
                    to: CGPoint(x: cx + w * 0.20, y: groundY),
                    control: CGPoint(x: cx, y: groundY - h * 0.09)
                )
                mound.addQuadCurve(
                    to: CGPoint(x: cx - w * 0.20, y: groundY),
                    control: CGPoint(x: cx, y: groundY + h * 0.03)
                )
                mound.closeSubpath()
                context.fill(mound, with: .color(Color(hex: "#6D4C41")))
            }

            // 2. Render by growth stage
            switch stage {
            case .seed:
                drawSeed(context: &context, cx: cx, groundY: groundY, w: w, h: h)
            case .sprout:
                drawSprout(context: &context, cx: cx, groundY: groundY, w: w, h: h)
            case .sapling:
                drawSapling(context: &context, cx: cx, groundY: groundY, w: w, h: h)
            case .youngTree:
                drawFullTree(context: &context, cx: cx, groundY: groundY, w: w, h: h, scale: 0.76)
            case .matureTree:
                drawFullTree(context: &context, cx: cx, groundY: groundY, w: w, h: h, scale: 1.0)
            case .withered:
                drawWitheredTree(context: &context, cx: cx, groundY: groundY, w: w, h: h)
            }
        }
    }

    private func drawSeed(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat
    ) {
        let seedRect = CGRect(
            x: cx - w * 0.06,
            y: groundY - h * 0.11,
            width: w * 0.12,
            height: h * 0.09
        )
        context.fill(Path(ellipseIn: seedRect), with: .color(Color(hex: "#A1887F")))

        // Tiny green tip
        var tip = Path()
        tip.move(to: CGPoint(x: cx, y: groundY - h * 0.10))
        tip.addQuadCurve(
            to: CGPoint(x: cx + w * 0.03, y: groundY - h * 0.17),
            control: CGPoint(x: cx - w * 0.02, y: groundY - h * 0.15)
        )
        tip.addQuadCurve(
            to: CGPoint(x: cx, y: groundY - h * 0.10),
            control: CGPoint(x: cx + w * 0.04, y: groundY - h * 0.13)
        )
        context.fill(tip, with: .color(Color(hex: "#66BB6A")))
    }

    private func drawSprout(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat
    ) {
        var stem = Path()
        stem.move(to: CGPoint(x: cx, y: groundY - h * 0.02))
        stem.addQuadCurve(
            to: CGPoint(x: cx, y: groundY - h * 0.26),
            control: CGPoint(x: cx - w * 0.02, y: groundY - h * 0.14)
        )
        context.stroke(stem, with: .color(Color(hex: "#558B2F")), lineWidth: max(2.0, w * 0.035))

        // Left leaf
        var leftLeaf = Path()
        let topY = groundY - h * 0.24
        leftLeaf.move(to: CGPoint(x: cx, y: topY))
        leftLeaf.addQuadCurve(
            to: CGPoint(x: cx - w * 0.16, y: topY - h * 0.06),
            control: CGPoint(x: cx - w * 0.06, y: topY - h * 0.12)
        )
        leftLeaf.addQuadCurve(
            to: CGPoint(x: cx, y: topY),
            control: CGPoint(x: cx - w * 0.10, y: topY + h * 0.04)
        )
        context.fill(leftLeaf, with: .color(species.primaryCanopyColor))

        // Right leaf
        var rightLeaf = Path()
        rightLeaf.move(to: CGPoint(x: cx, y: topY - h * 0.02))
        rightLeaf.addQuadCurve(
            to: CGPoint(x: cx + w * 0.16, y: topY - h * 0.09),
            control: CGPoint(x: cx + w * 0.06, y: topY - h * 0.14)
        )
        rightLeaf.addQuadCurve(
            to: CGPoint(x: cx, y: topY - h * 0.02),
            control: CGPoint(x: cx + w * 0.10, y: topY + h * 0.02)
        )
        context.fill(rightLeaf, with: .color(species.secondaryCanopyColor))
    }

    private func drawSapling(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat
    ) {
        // Young trunk
        let trunkW = w * 0.06
        let trunkH = h * 0.28
        let trunkRect = CGRect(
            x: cx - trunkW * 0.5,
            y: groundY - trunkH,
            width: trunkW,
            height: trunkH
        )
        context.fill(
            Path(roundedRect: trunkRect, cornerRadius: trunkW * 0.4),
            with: .color(species.trunkColor)
        )

        // Two soft canopy puffs
        let c1 = CGRect(
            x: cx - w * 0.18,
            y: groundY - h * 0.44,
            width: w * 0.36,
            height: h * 0.24
        )
        let c2 = CGRect(
            x: cx - w * 0.13,
            y: groundY - h * 0.53,
            width: w * 0.26,
            height: h * 0.20
        )
        context.fill(Path(ellipseIn: c1), with: .color(species.primaryCanopyColor))
        context.fill(Path(ellipseIn: c2), with: .color(species.secondaryCanopyColor))
    }

    private func drawFullTree(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat,
        scale: CGFloat
    ) {
        switch species {
        case .pine, .cedar:
            drawConiferTree(context: &context, cx: cx, groundY: groundY, w: w, h: h, scale: scale)
        case .bamboo:
            drawBambooTree(context: &context, cx: cx, groundY: groundY, w: w, h: h, scale: scale)
        case .oak, .sakura, .lemon:
            drawBroadleafTree(context: &context, cx: cx, groundY: groundY, w: w, h: h, scale: scale)
        }
    }

    private func drawConiferTree(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat,
        scale: CGFloat
    ) {
        let trunkW = w * 0.09 * scale
        let trunkH = h * 0.22 * scale
        let trunkRect = CGRect(
            x: cx - trunkW * 0.5,
            y: groundY - trunkH,
            width: trunkW,
            height: trunkH
        )
        context.fill(Path(roundedRect: trunkRect, cornerRadius: 3), with: .color(species.trunkColor))

        // Three layered pine triangles
        let layers: [(widthFactor: CGFloat, bottomOffset: CGFloat, heightFactor: CGFloat, color: Color)] = [
            (0.56 * scale, 0.15 * scale, 0.26 * scale, species.primaryCanopyColor),
            (0.45 * scale, 0.31 * scale, 0.25 * scale, species.secondaryCanopyColor),
            (0.32 * scale, 0.46 * scale, 0.23 * scale, species.primaryCanopyColor)
        ]

        for layer in layers {
            let baseW = w * layer.widthFactor
            let baseY = groundY - h * layer.bottomOffset
            let peakY = baseY - h * layer.heightFactor
            var tri = Path()
            tri.move(to: CGPoint(x: cx, y: peakY))
            tri.addLine(to: CGPoint(x: cx + baseW * 0.5, y: baseY))
            tri.addQuadCurve(
                to: CGPoint(x: cx - baseW * 0.5, y: baseY),
                control: CGPoint(x: cx, y: baseY + h * 0.03)
            )
            tri.closeSubpath()
            context.fill(tri, with: .color(layer.color))
        }
    }

    private func drawBroadleafTree(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat,
        scale: CGFloat
    ) {
        let trunkW = w * 0.10 * scale
        let trunkH = h * 0.34 * scale
        var trunk = Path()
        trunk.move(to: CGPoint(x: cx - trunkW * 0.65, y: groundY))
        trunk.addLine(to: CGPoint(x: cx - trunkW * 0.35, y: groundY - trunkH))
        trunk.addLine(to: CGPoint(x: cx + trunkW * 0.35, y: groundY - trunkH))
        trunk.addLine(to: CGPoint(x: cx + trunkW * 0.65, y: groundY))
        trunk.closeSubpath()
        context.fill(trunk, with: .color(species.trunkColor))

        let centerCanopyY = groundY - h * 0.46 * scale

        let puffs: [(dx: CGFloat, dy: CGFloat, r: CGFloat, color: Color)] = [
            (-0.14 * scale, 0.04 * scale, 0.17 * scale, species.primaryCanopyColor),
            (0.14 * scale, 0.04 * scale, 0.17 * scale, species.primaryCanopyColor),
            (0.0, -0.10 * scale, 0.20 * scale, species.secondaryCanopyColor),
            (-0.08 * scale, -0.04 * scale, 0.16 * scale, species.primaryCanopyColor),
            (0.08 * scale, -0.04 * scale, 0.15 * scale, species.secondaryCanopyColor)
        ]

        for puff in puffs {
            let rw = w * puff.r * 2.0
            let rh = h * puff.r * 1.85
            let rect = CGRect(
                x: cx + w * puff.dx - rw * 0.5,
                y: centerCanopyY + h * puff.dy - rh * 0.5,
                width: rw,
                height: rh
            )
            context.fill(Path(ellipseIn: rect), with: .color(puff.color))
        }

        // Fruit / Blossom accents for Lemon or Sakura
        if species == .lemon && scale > 0.8 {
            let lemons: [(CGFloat, CGFloat)] = [(-0.10, -0.02), (0.11, 0.03), (0.02, -0.11)]
            for (lx, ly) in lemons {
                let fruitRect = CGRect(
                    x: cx + w * lx - w * 0.028,
                    y: centerCanopyY + h * ly - h * 0.028,
                    width: w * 0.056,
                    height: h * 0.048
                )
                context.fill(Path(ellipseIn: fruitRect), with: .color(Color(hex: "#FFEB3B")))
            }
        } else if species == .sakura {
            let petals: [(CGFloat, CGFloat)] = [(-0.12, -0.05), (0.09, -0.08), (0.14, 0.06), (-0.04, 0.05)]
            for (px, py) in petals {
                let petalRect = CGRect(
                    x: cx + w * px - w * 0.02,
                    y: centerCanopyY + h * py - h * 0.02,
                    width: w * 0.04,
                    height: h * 0.04
                )
                context.fill(Path(ellipseIn: petalRect), with: .color(.white.opacity(0.85)))
            }
        }
    }

    private func drawBambooTree(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat,
        scale: CGFloat
    ) {
        let stalks: [(offsetX: CGFloat, heightFactor: CGFloat, color: Color)] = [
            (-0.08 * scale, 0.58 * scale, species.trunkColor),
            (0.01 * scale, 0.68 * scale, species.primaryCanopyColor),
            (0.09 * scale, 0.50 * scale, species.trunkColor)
        ]

        for stalk in stalks {
            let sx = cx + w * stalk.offsetX
            let stalkW = max(3.0, w * 0.045 * scale)
            let totalH = h * stalk.heightFactor
            let segments = 4
            let segH = totalH / CGFloat(segments)

            for i in 0..<segments {
                let bottomY = groundY - CGFloat(i) * segH
                let rect = CGRect(
                    x: sx - stalkW * 0.5,
                    y: bottomY - segH + 1.5,
                    width: stalkW,
                    height: segH - 2.0
                )
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(stalk.color))
            }

            // Bamboo leaves near top
            let topY = groundY - totalH + h * 0.06
            var leaf = Path()
            leaf.move(to: CGPoint(x: sx, y: topY))
            leaf.addQuadCurve(
                to: CGPoint(x: sx + w * 0.14 * scale, y: topY - h * 0.06 * scale),
                control: CGPoint(x: sx + w * 0.07 * scale, y: topY - h * 0.09 * scale)
            )
            leaf.addQuadCurve(
                to: CGPoint(x: sx, y: topY),
                control: CGPoint(x: sx + w * 0.07 * scale, y: topY + h * 0.01 * scale)
            )
            context.fill(leaf, with: .color(species.secondaryCanopyColor))
        }
    }

    private func drawWitheredTree(
        context: inout GraphicsContext,
        cx: CGFloat,
        groundY: CGFloat,
        w: CGFloat,
        h: CGFloat
    ) {
        let deadColor = Color(hex: "#8D6E63")
        var trunk = Path()
        trunk.move(to: CGPoint(x: cx - w * 0.06, y: groundY))
        trunk.addLine(to: CGPoint(x: cx - w * 0.02, y: groundY - h * 0.48))
        trunk.addLine(to: CGPoint(x: cx + w * 0.02, y: groundY - h * 0.48))
        trunk.addLine(to: CGPoint(x: cx + w * 0.06, y: groundY))
        trunk.closeSubpath()
        context.fill(trunk, with: .color(deadColor))

        // Bare crooked branches
        var branches = Path()
        branches.move(to: CGPoint(x: cx, y: groundY - h * 0.30))
        branches.addLine(to: CGPoint(x: cx - w * 0.16, y: groundY - h * 0.44))
        branches.addLine(to: CGPoint(x: cx - w * 0.21, y: groundY - h * 0.41))

        branches.move(to: CGPoint(x: cx, y: groundY - h * 0.38))
        branches.addLine(to: CGPoint(x: cx + w * 0.17, y: groundY - h * 0.52))
        branches.addLine(to: CGPoint(x: cx + w * 0.22, y: groundY - h * 0.49))

        branches.move(to: CGPoint(x: cx, y: groundY - h * 0.46))
        branches.addLine(to: CGPoint(x: cx - w * 0.08, y: groundY - h * 0.58))

        context.stroke(branches, with: .color(deadColor), lineWidth: max(2.0, w * 0.032))
    }
}
