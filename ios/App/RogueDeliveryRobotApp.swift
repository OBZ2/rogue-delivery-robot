import SwiftUI
import SpriteKit

@main
struct RogueDeliveryRobotApp: App {
    var body: some Scene {
        WindowGroup {
            GameContainer()
                .ignoresSafeArea()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}

struct GameContainer: View {
    @State private var scene: GameScene = {
        let scene = GameScene(size: CGSize(width: 874, height: 402))
        scene.scaleMode = .resizeFill  // scene size always matches the view; the scene lays itself out
        return scene
    }()

    var body: some View {
        ZStack {
            Color.black
            SpriteView(scene: scene, preferredFramesPerSecond: 60)
        }
    }
}
