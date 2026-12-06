import SpriteKit
import GameCore

/// Short-lived popups and particles, driven by game events. Lives in map
/// coordinates above the actors. SKActions handle the animation and cleanup.
final class EffectsLayer: SKNode {
    private let map: MapLayer
    private let heatPerDamage: Int

    init(map: MapLayer, heatPerDamage: Int) {
        self.map = map
        self.heatPerDamage = heatPerDamage
        super.init()
        zPosition = 50
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    func clear() { removeAllChildren() }

    func handle(_ event: GameEvent) {
        switch event {
        case let .damage(x, y, old, newArea):
            let pos = map.center(x, y)
            switch old {
            case .road:
                popup("ROAD WRECKED", at: pos, color: Theme.rgb(255, 170, 60), duration: 1.4)
                burst(at: pos, color: Theme.rgb(255, 150, 50), count: 16, speed: 110, size: 5)
            case .fence:
                popup("FENCE BROKEN", at: pos, color: Theme.fence)
                burst(at: pos, color: Theme.fence, count: 12, speed: 90)
            default:
                burst(at: pos, color: Theme.rgb(190, 170, 150), count: 7)
            }
            if newArea {
                popup("+\(heatPerDamage) HEAT", at: CGPoint(x: pos.x, y: pos.y + 18), color: Theme.heatHot)
            }
        case let .delivered(x, y, _, clean):
            let pos = map.center(x, y)
            burst(at: pos, color: Theme.goal, count: 22, speed: 130, life: 0.8, size: 5)
            if clean { burst(at: pos, color: Theme.heatOK, count: 10, speed: 100, life: 0.8) }
        case let .stun(x, y):
            let pos = map.center(x, y)
            popup("STUNNED!", at: pos, color: .white)
            burst(at: pos, color: .white, count: 8, speed: 80, life: 0.4, size: 3)
        default:
            break
        }
    }

    // MARK: Building blocks

    private func popup(_ text: String, at pos: CGPoint, color: SKColor, duration: TimeInterval = 1.1) {
        let label = SKLabelNode(fontNamed: Theme.fontBold)
        label.text = text
        label.fontSize = 14
        label.fontColor = color
        label.position = CGPoint(x: pos.x, y: pos.y + 10)
        label.zPosition = 2
        let shadow = SKLabelNode(fontNamed: Theme.fontBold)
        shadow.text = text
        shadow.fontSize = 14
        shadow.fontColor = .black
        shadow.position = CGPoint(x: 1, y: -1)
        shadow.zPosition = -1
        label.addChild(shadow)
        addChild(label)
        label.run(.sequence([
            .group([.moveBy(x: 0, y: 40, duration: duration), .sequence([
                .wait(forDuration: duration * 0.5), .fadeOut(withDuration: duration * 0.5),
            ])]),
            .removeFromParent(),
        ]))
    }

    private func burst(at pos: CGPoint, color: SKColor, count: Int, speed: CGFloat = 70,
                       life: TimeInterval = 0.55, size: CGFloat = 4) {
        for _ in 0..<count {
            let dot = SKShapeNode(circleOfRadius: size)
            dot.fillColor = color
            dot.strokeColor = .clear
            dot.position = pos
            addChild(dot)
            let angle = CGFloat.random(in: 0..<(2 * .pi))
            let v = CGFloat.random(in: speed * 0.4...speed)
            let t = life * Double.random(in: 0.7...1.2)
            dot.run(.sequence([
                .group([
                    .moveBy(x: cos(angle) * v * CGFloat(t) * 0.6, y: sin(angle) * v * CGFloat(t) * 0.6, duration: t),
                    .fadeOut(withDuration: t),
                    .scale(to: 0.2, duration: t),
                ]),
                .removeFromParent(),
            ]))
        }
    }
}
