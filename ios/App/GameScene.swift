import SpriteKit
import GameCore
#if canImport(UIKit)
import UIKit
#endif

/// Owns the world and ties input, rendering, sound and hints together.
/// The map is drawn in a scaled "canvas" (960x640 logical units) centered in the
/// view; HUD, cards and the joystick are drawn in screen space on top.
final class GameScene: SKScene {
    enum Mode { case title, playing, help }

    // Model
    private var world = World()
    private let hints = Hints()
    private let sounds = SoundBank()
    private var mode: Mode = .title

    // Layers
    private let canvas = SKNode()
    private var map: MapLayer
    private var effects: EffectsLayer
    private let vignette: SKSpriteNode
    private let hud = HUDLayer()
    private let card: CardLayer
    private let gameOver = GameOverLayer()
    private let joystick = JoystickNode()

    // Input
    private var joystickTouch: UITouch?
    private var joystickOrigin = CGPoint.zero
    private var heldDir: (dx: Int, dy: Int)?
    private var gameOverShownAt: TimeInterval?

    // Loop
    private var lastTime: TimeInterval = 0

    // Launch arguments (handy for automated screenshots): -skipTitle, -autoplay, -paths
    private let autoplay = CommandLine.arguments.contains("-autoplay")
    private var botTimer = 0.0
    private var botDir = (dx: 1, dy: 0)
    private let botRNG = GameRandom()  // separate from the game's seeded RNG

    override init(size: CGSize) {
        let config = Config()
        map = MapLayer(world: world)
        effects = EffectsLayer(map: map, heatPerDamage: Int(config.heatPerDamage))
        card = CardLayer(config: config)
        vignette = GameScene.makeVignette()
        super.init(size: size)
        backgroundColor = Theme.bg
        anchorPoint = .zero

        addChild(canvas)
        map.showPaths = CommandLine.arguments.contains("-paths")
        canvas.addChild(map)
        canvas.addChild(effects)
        vignette.zPosition = 60
        vignette.alpha = 0
        canvas.addChild(vignette)
        [hud, joystick, gameOver, card].forEach(addChild)

        card.show(title: "ROGUE DELIVERY ROBOT",
                  tagline: "Take shortcuts through the city. The city reacts.",
                  footer: "Tap to start", opaque: true)
        if CommandLine.arguments.contains("-skipTitle") || autoplay { startPlaying() }
        layoutAll()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = false
        layoutAll()
    }

    override func didChangeSize(_ oldSize: CGSize) { layoutAll() }

    // MARK: Layout

    private func layoutAll() {
        guard size.width > 0, size.height > 0 else { return }
        // Fit the map to the screen without stretching, centered.
        let s = min(size.width / Theme.mapWidth, size.height / Theme.mapHeight)
        canvas.setScale(s)
        canvas.position = CGPoint(x: (size.width - Theme.mapWidth * s) / 2,
                                  y: (size.height - Theme.mapHeight * s) / 2)

        let inset = view?.safeAreaInsets ?? .zero
        hud.layout(size: size, safe: (inset.left, inset.right, inset.top, inset.bottom))
        card.layout(size: size)
        gameOver.layout(size: size)
    }

    /// Soft red edge glow shown while heat is above the hot threshold.
    private static func makeVignette() -> SKSpriteNode {
        let size = CGSize(width: Theme.mapWidth, height: Theme.mapHeight)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(red: 0.88, green: 0.15, blue: 0.12, alpha: 0).cgColor,
                          UIColor(red: 0.88, green: 0.15, blue: 0.12, alpha: 0.85).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            ctx.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: size.height * 0.45,
                                             endCenter: center, endRadius: size.width * 0.58, options: [])
        }
        let node = SKSpriteNode(texture: SKTexture(image: image), size: size)
        node.anchorPoint = .zero
        return node
    }

    // MARK: Game flow

    private func startPlaying() {
        mode = .playing
        card.hide()
        hints.trigger("start", "Reach the gold circle. The arrow points the way.")
    }

    private func restart() {
        world = World()
        map.removeFromParent()
        effects.removeFromParent()
        map = MapLayer(world: world)
        map.showPaths = CommandLine.arguments.contains("-paths")
        effects = EffectsLayer(map: map, heatPerDamage: Int(world.config.heatPerDamage))
        canvas.addChild(map)
        canvas.addChild(effects)
        hints.dismiss()
        gameOver.hide()
        gameOverShownAt = nil
        heldDir = nil
        mode = .playing
    }

    private func toggleHelp() {
        if mode == .help {
            mode = .playing
            card.hide()
        } else if mode == .playing {
            mode = .help
            card.show(title: "HOW TO PLAY", tagline: nil, footer: "Tap to continue", opaque: false)
        }
    }

    // MARK: Per-frame loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(currentTime - lastTime, 0.1)
        lastTime = currentTime

        if mode == .playing {
            if autoplay { runBot(dt: dt) }
            if let d = heldDir { world.moveRobot(dx: d.dx, dy: d.dy) }
            world.update(dt)
            handle(world.popEvents())
            checkWorldHints()
            hints.update(dt)
        }

        map.sync(world: world, dt: dt, time: currentTime)
        updateVignette(time: currentTime)
        hud.update(world: world, hints: hints, muted: sounds.muted, time: currentTime)

        if world.over != nil {
            if gameOverShownAt == nil { gameOverShownAt = currentTime }
            gameOver.show(world: world)
        }
    }

    private func updateVignette(time: TimeInterval) {
        let cfg = world.config
        let heat = world.heat.value
        guard heat > cfg.heatHotThreshold, world.over == nil else { vignette.alpha = 0; return }
        let over = (heat - cfg.heatHotThreshold) / (cfg.heatMax - cfg.heatHotThreshold)
        let pulse = 0.65 + 0.35 * sin(time * 4.5)
        vignette.alpha = CGFloat((0.45 + 0.55 * over) * pulse)
    }

    // MARK: Events -> effects, sound, hints, haptics

    private func handle(_ events: [GameEvent]) {
        let cfg = world.config
        for event in events {
            effects.handle(event)
            switch event {
            case let .damage(_, _, old, newArea):
                sounds.play(old == .fence ? .fence : .breakTile)
                haptic(.light)
                if newArea {
                    sounds.play(.heat)
                    hints.trigger("damage", "You broke something! +\(Int(cfg.heatPerDamage)) heat. Tiles touching damage are free.")
                } else {
                    hints.trigger("damage", "You broke something! Damage is permanent.")
                }
                if old == .fence { hints.trigger("fence", "Fence broken. You're free, but it counts as damage.") }
            case .reroute:
                hints.trigger("reroute", "Cars can't drive on broken roads. Watch them reroute.")
            case .stun:
                sounds.play(.stun)
                haptic(.heavy)
                hints.trigger("stun", "A car hit you: stunned for a moment. Stay off busy roads.")
            case .hot:
                sounds.play(.hot)
                haptic(.warning)
                hints.trigger("hot", "Heat above \(Int(cfg.heatHotThreshold)): traffic is ramping up. Deliver cleanly to cool down.")
            case let .delivered(_, _, _, clean):
                sounds.play(clean ? .deliveredClean : .delivered)
                haptic(.success)
                hints.trigger("delivered", "Delivered! Clean deliveries pay a bonus and cool heat.")
            case .tick:
                sounds.play(.tick)
                hints.trigger("busted", "Heat is maxed! Stop breaking things or you're busted in \(Int(cfg.heatCaughtSeconds))s.")
            case let .over(reason):
                sounds.play(reason == .busted ? .busted : .timeUp)
                haptic(.error)
            }
        }
    }

    /// Hints driven by world state rather than events.
    private func checkWorldHints() {
        if hints.hasSeen("shortcut") || hints.hasSeen("damage") { return }
        guard let target = world.goal.target else { return }
        if world.robot.pos.manhattan(to: target) >= Hints.shortcutDistance {
            hints.trigger("shortcut", "Tip: cutting through a park or sidewalk is faster, but it breaks things.")
        }
    }

    private enum Haptic { case light, heavy, success, warning, error }

    private func haptic(_ kind: Haptic) {
        #if os(iOS)
        switch kind {
        case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .heavy: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        #endif
    }

    // MARK: Touch input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let loc = touch.location(in: self)

        switch mode {
        case .title:
            startPlaying()
            return
        case .help:
            toggleHelp()
            return
        case .playing:
            break
        }

        // Run finished: any tap restarts (after a short beat so it isn't accidental).
        if world.over != nil {
            if let shown = gameOverShownAt, lastTime - shown > 0.6 { restart() }
            return
        }

        // Buttons win over the joystick.
        for node in nodes(at: loc) {
            switch node.name {
            case HUDLayer.helpButton: toggleHelp(); return
            case HUDLayer.soundButton: sounds.muted.toggle(); return
            case HUDLayer.restartButton: restart(); return
            default: continue
            }
        }

        if joystickTouch == nil {
            joystickTouch = touch
            joystickOrigin = loc
            joystick.begin(at: loc)
            heldDir = nil
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = joystickTouch, touches.contains(touch) else { return }
        let loc = touch.location(in: self)
        let v = CGVector(dx: loc.x - joystickOrigin.x, dy: loc.y - joystickOrigin.y)
        joystick.move(to: v)
        if hypot(v.dx, v.dy) < 14 {
            heldDir = nil
        } else if abs(v.dx) > abs(v.dy) {
            heldDir = (v.dx > 0 ? 1 : -1, 0)
        } else {
            heldDir = (0, v.dy > 0 ? -1 : 1)  // screen up = world y decreasing
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { releaseJoystick(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { releaseJoystick(touches) }

    private func releaseJoystick(_ touches: Set<UITouch>) {
        guard let touch = joystickTouch, touches.contains(touch) else { return }
        joystickTouch = nil
        heldDir = nil
        joystick.end()
    }

    // MARK: Test bot (-autoplay)

    /// Greedy walker toward the target, with random wobble, for screenshots.
    private func runBot(dt: Double) {
        botTimer -= dt
        if botTimer <= 0 {
            botTimer = 0.25 + botRNG.double() * 0.5
            let r = world.robot.pos
            if let t = world.goal.target, botRNG.double() < 0.8 {
                if abs(t.x - r.x) > abs(t.y - r.y) {
                    botDir = (t.x > r.x ? 1 : -1, 0)
                } else {
                    botDir = (0, t.y > r.y ? 1 : -1)
                }
            } else {
                botDir = [(1, 0), (-1, 0), (0, 1), (0, -1)][Int(botRNG.double() * 4) % 4]
            }
        }
        heldDir = botDir
    }
}
