import SpriteKit

/// Colors and layout constants. Mirrors the color block in prototype/config.py.
enum Theme {
    static func rgb(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> SKColor {
        SKColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
    }

    // Map geometry (logical units; the canvas is scaled to fit the screen).
    static let tile: CGFloat = 32
    static let mapWidth: CGFloat = 30 * 32    // 960
    static let mapHeight: CGFloat = 20 * 32   // 640

    // Tiles
    static let bg = rgb(20, 20, 24)
    static let road = rgb(50, 50, 56)
    static let roadEdge = rgb(44, 44, 50)
    static let sidewalk = rgb(170, 170, 175)
    static let park = rgb(60, 150, 70)
    static let building = rgb(8, 8, 10)
    static let damaged = rgb(150, 55, 40)
    static let damagedMark = rgb(90, 30, 20)
    static let fence = rgb(225, 190, 40)

    // Actors
    static let robot = rgb(60, 210, 230)
    static let robotEdge = rgb(10, 60, 70)
    static let goal = rgb(255, 215, 60)
    static let goalEdge = rgb(60, 45, 0)
    static let car = rgb(235, 130, 40)
    static let carIdle = rgb(150, 100, 170)
    static let carEdge = rgb(30, 20, 10)

    // HUD
    static let hudBg = rgb(28, 28, 34, 0.82)
    static let text = rgb(230, 230, 235)
    static let dimText = rgb(150, 150, 160)
    static let heatOK = rgb(70, 190, 90)
    static let heatWarn = rgb(235, 200, 50)
    static let heatHot = rgb(225, 65, 55)

    static let font = "AvenirNext-DemiBold"
    static let fontBold = "AvenirNext-Bold"
}
