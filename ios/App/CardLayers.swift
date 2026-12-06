import SpriteKit
import GameCore

/// Title screen and the help overlay: the same how-to card with a different
/// header and footer. Screen-space, drawn over everything else.
final class CardLayer: SKNode {
    private let shade = SKSpriteNode(color: Theme.rgb(8, 8, 14, 0.94), size: .zero)
    private let titleLabel = HUDLayer.label("", size: 34, color: Theme.goal, bold: true)
    private let taglineLabel = HUDLayer.label("", size: 14, color: Theme.dimText)
    private let footerLabel = HUDLayer.label("", size: 18, color: Theme.text, bold: true)
    private var rows: [(icon: SKNode, label: SKLabelNode)] = []

    private static func rowData(_ cfg: Config) -> [(String, String)] {
        [
            ("robot", "You're the cyan robot. Touch and drag anywhere to move."),
            ("goal", "Reach the gold circle to deliver. Faster = more points."),
            ("walk", "Sidewalks and parks are shortcuts, but stepping on them breaks them."),
            ("damaged", "Broken tiles stay broken. Cars can't use broken roads, so they reroute."),
            ("heat", "Each new damaged area adds HEAT. Above \(Int(cfg.heatHotThreshold)), traffic gets heavier."),
            ("fence", "Boxed in by cars? Walk into a yellow fence to break through."),
            ("clean", "Clean deliveries (nothing broken) cool heat and score a bonus."),
            ("busted", "Heat at \(Int(cfg.heatMax)) for \(Int(cfg.heatCaughtSeconds))s = BUSTED. "
                + "Each run lasts \(Int(cfg.runSeconds) / 60) minutes."),
        ]
    }

    init(config: Config) {
        super.init()
        zPosition = 200
        shade.anchorPoint = .zero
        addChild(shade)
        titleLabel.horizontalAlignmentMode = .center
        taglineLabel.horizontalAlignmentMode = .center
        footerLabel.horizontalAlignmentMode = .center
        [titleLabel, taglineLabel, footerLabel].forEach(addChild)

        for (kind, text) in CardLayer.rowData(config) {
            let icon = CardLayer.icon(kind)
            let label = HUDLayer.label(text, size: 14, color: Theme.text)
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .left
            addChild(icon)
            addChild(label)
            rows.append((icon, label))
        }
        footerLabel.run(.repeatForever(.sequence([.fadeAlpha(to: 0.45, duration: 0.7), .fadeAlpha(to: 1, duration: 0.7)])))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    func show(title: String, tagline: String?, footer: String, opaque: Bool) {
        titleLabel.text = title
        taglineLabel.text = tagline ?? ""
        footerLabel.text = footer
        shade.color = opaque ? Theme.bg : Theme.rgb(8, 8, 14, 0.94)
        isHidden = false
    }

    func hide() { isHidden = true }

    func layout(size: CGSize) {
        shade.size = size
        let titleSize = max(20, min(38, size.height / 11))
        titleLabel.fontSize = titleSize
        titleLabel.position = CGPoint(x: size.width / 2, y: size.height - 12)
        taglineLabel.position = CGPoint(x: size.width / 2, y: size.height - 12 - titleSize - 4)
        footerLabel.fontSize = max(14, min(20, size.height / 20))
        footerLabel.verticalAlignmentMode = .bottom
        footerLabel.position = CGPoint(x: size.width / 2, y: 10)

        let topY = size.height - 12 - titleSize - 34
        let bottomY = 10 + footerLabel.fontSize + 10
        let spacing = (topY - bottomY) / CGFloat(rows.count)
        let fontSize = max(11, min(18, spacing * 0.5))
        let iconScale = max(0.55, min(1.0, spacing / 40))
        // Center the block horizontally using the widest row.
        for row in rows { row.label.fontSize = fontSize }
        let widest = rows.map { $0.label.frame.width }.max() ?? 0
        let blockW = 44 * iconScale + widest
        let startX = max(12, (size.width - blockW) / 2)
        for (i, row) in rows.enumerated() {
            let y = topY - spacing * (CGFloat(i) + 0.5)
            row.icon.setScale(iconScale)
            row.icon.position = CGPoint(x: startX + 14 * iconScale, y: y)
            row.label.position = CGPoint(x: startX + 40 * iconScale, y: y)
        }
    }

    // MARK: Icons (28x28, centered on the node's origin)

    private static func box(_ color: SKColor, _ w: CGFloat, _ h: CGFloat, at p: CGPoint = .zero) -> SKSpriteNode {
        let s = SKSpriteNode(color: color, size: CGSize(width: w, height: h))
        s.position = p
        return s
    }

    private static func icon(_ kind: String) -> SKNode {
        let n = SKNode()
        switch kind {
        case "robot":
            let r = SKShapeNode(rectOf: CGSize(width: 24, height: 24), cornerRadius: 6)
            r.fillColor = Theme.robot; r.strokeColor = Theme.robotEdge; r.lineWidth = 2
            n.addChild(r)
        case "goal":
            let c = SKShapeNode(circleOfRadius: 12)
            c.fillColor = Theme.goal; c.strokeColor = Theme.goalEdge; c.lineWidth = 2
            n.addChild(c)
        case "walk":
            n.addChild(box(Theme.sidewalk, 14, 28, at: CGPoint(x: -7, y: 0)))
            n.addChild(box(Theme.park, 14, 28, at: CGPoint(x: 7, y: 0)))
        case "damaged":
            n.addChild(box(Theme.damaged, 28, 28))
            for a in [CGFloat.pi / 4, -CGFloat.pi / 4] {
                let l = box(Theme.damagedMark, 36, 2)
                l.zRotation = a
                n.addChild(l)
            }
        case "heat":
            n.addChild(box(Theme.rgb(60, 60, 68), 28, 10))
            n.addChild(box(Theme.heatHot, 20, 10, at: CGPoint(x: -4, y: 0)))
        case "fence":
            n.addChild(box(Theme.sidewalk, 28, 28))
            n.addChild(box(Theme.fence, 24, 24))
            n.addChild(box(Theme.sidewalk, 18, 18))
            n.addChild(box(Theme.fence, 24, 3))
        case "clean":
            let c = SKShapeNode(circleOfRadius: 13)
            c.fillColor = Theme.heatOK; c.strokeColor = .clear
            n.addChild(c)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7, y: 0))
            p.addLine(to: CGPoint(x: -2, y: -6))
            p.addLine(to: CGPoint(x: 8, y: 6))
            let check = SKShapeNode(path: p)
            check.strokeColor = Theme.rgb(10, 40, 15); check.lineWidth = 3
            n.addChild(check)
        default: // "busted"
            let c = SKShapeNode(circleOfRadius: 13)
            c.fillColor = Theme.heatHot; c.strokeColor = .clear
            n.addChild(c)
            n.addChild(box(.white, 3, 11, at: CGPoint(x: 0, y: 3)))
            n.addChild(box(.white, 3, 3, at: CGPoint(x: 0, y: -8)))
        }
        return n
    }
}

/// End-of-run overlay: final score and stats, tap to restart.
final class GameOverLayer: SKNode {
    private let shade = SKSpriteNode(color: Theme.rgb(0, 0, 0, 0.67), size: .zero)
    private let reasonLabel = HUDLayer.label("", size: 52, color: Theme.heatHot, bold: true)
    private let scoreLabel = HUDLayer.label("", size: 28, color: Theme.text, bold: true)
    private let statsLabel = HUDLayer.label("", size: 15, color: Theme.text)
    private let footerLabel = HUDLayer.label("Tap to restart", size: 16, color: Theme.dimText)

    override init() {
        super.init()
        zPosition = 150
        shade.anchorPoint = .zero
        addChild(shade)
        for l in [reasonLabel, scoreLabel, statsLabel, footerLabel] {
            l.horizontalAlignmentMode = .center
            l.verticalAlignmentMode = .center
            addChild(l)
        }
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    func layout(size: CGSize) {
        shade.size = size
        let cy = size.height / 2
        let big = max(30, min(56, size.height / 7))
        reasonLabel.fontSize = big
        reasonLabel.position = CGPoint(x: size.width / 2, y: cy + big * 0.9)
        scoreLabel.position = CGPoint(x: size.width / 2, y: cy + 4)
        statsLabel.position = CGPoint(x: size.width / 2, y: cy - 30)
        footerLabel.position = CGPoint(x: size.width / 2, y: cy - 64)
    }

    func show(world: World) {
        guard let reason = world.over else { isHidden = true; return }
        reasonLabel.text = reason.rawValue
        reasonLabel.fontColor = reason == .busted ? Theme.heatHot : Theme.goal
        scoreLabel.text = "Final score  \(world.score.total)"
        let best = world.goal.bestTime.map { String(format: "%.1fs", $0) } ?? "-"
        let avg = world.goal.averageTime.map { String(format: "%.1fs", $0) } ?? "-"
        statsLabel.text = "Deliveries \(world.goal.deliveries)    Best \(best)    Avg \(avg)"
        isHidden = false
    }

    func hide() { isHidden = true }
}
