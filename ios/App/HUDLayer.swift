import SpriteKit
import GameCore

/// Screen-space HUD: heat and busted countdown on the left, score and clock on
/// the right, three small buttons, and the first-time hint banner. Lives outside
/// the scaled map so text stays readable and sits in the phone's side margins.
final class HUDLayer: SKNode {
    static let helpButton = "btn_help"
    static let soundButton = "btn_sound"
    static let restartButton = "btn_restart"

    private let leftPanel = SKShapeNode()
    private let rightPanel = SKShapeNode()
    private let heatTitle = HUDLayer.label("HEAT", size: 12, color: Theme.dimText)
    private let heatBarBack = SKSpriteNode(color: Theme.rgb(60, 60, 68), size: .zero)
    private let heatBarFill = SKSpriteNode(color: Theme.heatOK, size: .zero)
    private let heatValue = HUDLayer.label("0", size: 14, color: Theme.text)
    private let bustedLabel = HUDLayer.label("", size: 13, color: Theme.heatHot)

    private let scoreTitle = HUDLayer.label("SCORE", size: 12, color: Theme.dimText)
    private let scoreValue = HUDLayer.label("0", size: 26, color: Theme.goal, bold: true)
    private let deliveryLabel = HUDLayer.label("", size: 13, color: Theme.text)
    private let statsLabel = HUDLayer.label("", size: 13, color: Theme.text)
    private let clockLabel = HUDLayer.label("", size: 16, color: Theme.text, bold: true)

    private let helpButtonNode: SKNode
    private let soundButtonNode: SKNode
    private let restartButtonNode: SKNode
    private let soundGlyph = HUDLayer.label("♪", size: 16, color: Theme.text)

    private let hintBack = SKShapeNode()
    private let hintLabel = HUDLayer.label("", size: 14, color: Theme.text)

    private var size = CGSize.zero
    private var barWidth: CGFloat = 96

    override init() {
        helpButtonNode = HUDLayer.button(named: HUDLayer.helpButton, glyph: "?")
        soundButtonNode = HUDLayer.button(named: HUDLayer.soundButton, glyph: nil)
        restartButtonNode = HUDLayer.button(named: HUDLayer.restartButton, glyph: "↻")
        super.init()
        zPosition = 100

        for panel in [leftPanel, rightPanel] {
            panel.fillColor = Theme.hudBg
            panel.strokeColor = .clear
            addChild(panel)
        }

        heatTitle.horizontalAlignmentMode = .left
        heatValue.horizontalAlignmentMode = .left
        bustedLabel.horizontalAlignmentMode = .left
        heatBarBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        heatBarFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        [heatTitle, heatBarBack, heatBarFill, heatValue, bustedLabel].forEach(addChild)

        for l in [scoreTitle, scoreValue, deliveryLabel, statsLabel, clockLabel] {
            l.horizontalAlignmentMode = .right
            addChild(l)
        }

        soundGlyph.verticalAlignmentMode = .center
        soundGlyph.horizontalAlignmentMode = .center
        soundButtonNode.addChild(soundGlyph)
        [helpButtonNode, soundButtonNode, restartButtonNode].forEach(addChild)

        hintBack.fillColor = Theme.rgb(15, 15, 22, 0.92)
        hintBack.strokeColor = Theme.goal
        hintBack.lineWidth = 2
        hintLabel.horizontalAlignmentMode = .center
        hintLabel.verticalAlignmentMode = .center
        hintLabel.zPosition = 1
        hintBack.addChild(hintLabel)
        hintBack.alpha = 0
        addChild(hintBack)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: Factories

    static func label(_ text: String, size: CGFloat, color: SKColor, bold: Bool = false) -> SKLabelNode {
        let l = SKLabelNode(fontNamed: bold ? Theme.fontBold : Theme.font)
        l.text = text
        l.fontSize = size
        l.fontColor = color
        l.verticalAlignmentMode = .top
        return l
    }

    private static func button(named name: String, glyph: String?) -> SKNode {
        let node = SKShapeNode(circleOfRadius: 17)
        node.name = name
        node.fillColor = Theme.rgb(28, 28, 34, 0.85)
        node.strokeColor = Theme.rgb(150, 150, 160, 0.8)
        node.lineWidth = 1.5
        if let glyph {
            let l = label(glyph, size: 17, color: Theme.text, bold: true)
            l.verticalAlignmentMode = .center
            l.horizontalAlignmentMode = .center
            l.name = name  // taps on the glyph count as taps on the button
            node.addChild(l)
        }
        return node
    }

    // MARK: Layout

    func layout(size: CGSize, safe: (left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat)) {
        self.size = size
        let pad: CGFloat = 10
        let panelW: CGFloat = 122
        let top = size.height - max(safe.top, 6) - 6
        let leftX = max(safe.left, 6) + pad
        let rightX = size.width - max(safe.right, 6) - pad

        // Left panel: heat
        let leftH: CGFloat = 78
        leftPanel.path = CGPath(roundedRect: CGRect(x: 0, y: 0, width: panelW, height: leftH),
                                cornerWidth: 8, cornerHeight: 8, transform: nil)
        leftPanel.position = CGPoint(x: leftX - 6, y: top - leftH + 4)
        heatTitle.position = CGPoint(x: leftX, y: top - 4)
        barWidth = panelW - 22
        heatBarBack.size = CGSize(width: barWidth, height: 12)
        heatBarBack.position = CGPoint(x: leftX, y: top - 32)
        heatBarFill.position = heatBarBack.position
        heatValue.position = CGPoint(x: leftX, y: top - 42)
        bustedLabel.position = CGPoint(x: leftX, y: top - 60)

        // Right panel: score and clock
        let rightH: CGFloat = 112
        rightPanel.path = CGPath(roundedRect: CGRect(x: 0, y: 0, width: panelW, height: rightH),
                                 cornerWidth: 8, cornerHeight: 8, transform: nil)
        rightPanel.position = CGPoint(x: rightX - panelW + 6, y: top - rightH + 4)
        scoreTitle.position = CGPoint(x: rightX, y: top - 4)
        scoreValue.position = CGPoint(x: rightX, y: top - 18)
        deliveryLabel.position = CGPoint(x: rightX, y: top - 52)
        statsLabel.position = CGPoint(x: rightX, y: top - 70)
        clockLabel.position = CGPoint(x: rightX, y: top - 90)

        // Buttons, bottom-right
        let by = max(safe.bottom, 6) + 24
        restartButtonNode.position = CGPoint(x: rightX - 17, y: by)
        soundButtonNode.position = CGPoint(x: rightX - 17 - 44, y: by)
        helpButtonNode.position = CGPoint(x: rightX - 17 - 88, y: by)
    }

    // MARK: Per-frame update

    func update(world: World, hints: Hints, muted: Bool, time: TimeInterval) {
        let cfg = world.config
        let heat = world.heat.value
        heatBarFill.size = CGSize(width: barWidth * CGFloat(heat / cfg.heatMax), height: 12)
        let color: SKColor = heat > cfg.heatHotThreshold ? Theme.heatHot
            : heat > cfg.heatWarnThreshold ? Theme.heatWarn : Theme.heatOK
        heatBarFill.color = color
        heatValue.text = "\(Int(heat))"

        if let busted = world.bustedIn, world.over == nil {
            bustedLabel.text = String(format: "BUSTED IN %.1fs", busted)
            bustedLabel.fontColor = Int(time * 4) % 2 == 0 ? Theme.heatHot : Theme.text
        } else {
            bustedLabel.text = ""
        }

        scoreValue.text = "\(world.score.total)"
        deliveryLabel.text = String(format: "Delivery %.1fs", world.goal.elapsed)
        let last = world.goal.lastTime.map { String(format: "%.1fs", $0) } ?? "-"
        statsLabel.text = "Del \(world.goal.deliveries)  Last \(last)"
        let left = Int(world.timeLeft.rounded(.up))
        clockLabel.text = "Left \(left / 60):" + String(format: "%02d", left % 60)
        clockLabel.fontColor = left <= 20 ? Theme.heatHot : Theme.text

        soundGlyph.text = muted ? "×" : "♪"
        updateHint(hints)
    }

    private func updateHint(_ hints: Hints) {
        guard let text = hints.current else { hintBack.alpha = 0; return }
        if hintLabel.text != text {
            hintLabel.text = text
            let w = hintLabel.frame.width + 36
            let h: CGFloat = 34
            hintBack.path = CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
                                   cornerWidth: 10, cornerHeight: 10, transform: nil)
        }
        hintBack.position = CGPoint(x: size.width / 2, y: 30)
        let fadeIn = min(1.0, (Hints.showSeconds - hints.timer) / 0.3)
        let fadeOut = min(1.0, hints.timer / 0.4)
        hintBack.alpha = CGFloat(max(0, min(fadeIn, fadeOut)))
    }
}

// MARK: - Joystick

/// Floating virtual joystick, drawn where the touch began.
final class JoystickNode: SKNode {
    static let radius: CGFloat = 46
    private let base = SKShapeNode(circleOfRadius: JoystickNode.radius)
    private let knob = SKShapeNode(circleOfRadius: 20)

    override init() {
        super.init()
        zPosition = 90
        base.strokeColor = Theme.rgb(255, 255, 255, 0.35)
        base.fillColor = Theme.rgb(255, 255, 255, 0.06)
        base.lineWidth = 2
        knob.fillColor = Theme.rgb(255, 255, 255, 0.45)
        knob.strokeColor = .clear
        addChild(base)
        addChild(knob)
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    func begin(at p: CGPoint) {
        position = p
        knob.position = .zero
        isHidden = false
    }

    func move(to offset: CGVector) {
        let len = hypot(offset.dx, offset.dy)
        let k = len > JoystickNode.radius ? JoystickNode.radius / len : 1
        knob.position = CGPoint(x: offset.dx * k, y: offset.dy * k)
    }

    func end() { isHidden = true }
}
