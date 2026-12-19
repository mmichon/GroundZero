import SpriteKit
import SwiftUI

@main
struct GroundZeroApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(LCD.bezelColor).ignoresSafeArea()
                LCDView()
                    .aspectRatio(CGFloat(LCD.width) / CGFloat(LCD.height), contentMode: .fit)
                    .padding(.horizontal, 6)
            }
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Sound.shared.start()
            case .inactive, .background:
                LCDView.current?.pauseForBackground()
            @unknown default:
                break
            }
        }
    }
}

/// The 160x240 Avigo screen, scaled up with crisp pixels.
struct LCDView: UIViewRepresentable {
    static weak var skView: SKView?
    static var current: GameScene? { skView?.scene as? GameScene }

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.ignoresSiblingOrder = true
        view.preferredFramesPerSecond = 60
        view.backgroundColor = LCD.paperColor
        view.isMultipleTouchEnabled = true
        let size = CGSize(width: LCD.width, height: LCD.height)
        #if DEBUG
        if GameScene.autopilotEnabled {
            view.presentScene(GameScene(size: size))
            LCDView.skView = view
            return view
        }
        #endif
        view.presentScene(TitleScene(size: size))
        LCDView.skView = view
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {}
}
