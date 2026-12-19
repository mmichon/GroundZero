import SpriteKit

/// Draws GameModel the way drawScreen()/drawStats()/drawCity() did, and turns
/// screen taps into detonations.
final class GameScene: SKScene {
    private let model = GameModel()
    private let sprites = Sprites.shared
    private let tickInterval = 1.0 / G0.tickHz

    private var lastTime: TimeInterval = 0
    private var accumulator: TimeInterval = 0
    private var gameOverAt: TimeInterval?
    private var now: TimeInterval = 0

    private let cityCanvas = PixelCanvas(width: LCD.width, height: G0.cityH)
    private let cityNode = SKSpriteNode()
    private let statsNode = SKSpriteNode()
    private let overlayNode = SKSpriteNode()
    private var missileNodes: [SKSpriteNode] = []
    private var aircraftNodes: [SKSpriteNode] = []
    private var explosionNodes: [SKSpriteNode] = []
    private var lastStats = ""

    private var dialog: SKSpriteNode?
    private var dialogButtons: [(rect: CGRect, action: () -> Void)] = []

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .fill
        backgroundColor = LCD.paperColor
        anchorPoint = .zero
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true

        func lcdNode(_ texture: SKTexture?, size: CGSize, z: CGFloat) -> SKSpriteNode {
            let n = SKSpriteNode(texture: texture, size: size)
            n.anchorPoint = .zero
            n.zPosition = z
            addChild(n)
            return n
        }

        for n in [cityNode, statsNode, overlayNode] {
            n.anchorPoint = .zero
            addChild(n)
        }
        cityNode.zPosition = 1
        statsNode.zPosition = 6
        overlayNode.zPosition = 8

        let menubar = lcdNode(sprites.menubar, size: CGSize(width: LCD.width, height: G0.menubarH), z: 6)
        menubar.place(x: 0, y: 0)

        explosionNodes = (0..<G0.numExplosions).map { _ in
            lcdNode(nil, size: CGSize(width: G0.mushW, height: G0.mushH), z: 2)
        }
        missileNodes = (0..<G0.numMissiles).map { _ in
            lcdNode(sprites.missile, size: CGSize(width: G0.missileW, height: G0.missileH), z: 3)
        }
        aircraftNodes = (0..<G0.numAircraft).map { _ in
            lcdNode(nil, size: CGSize(width: G0.aircraftW, height: G0.aircraftH), z: 4)
        }

        handleEvents() // newGame() queued the level-1 card
        render(alpha: 0)
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        now = currentTime
        if lastTime == 0 { lastTime = currentTime }
        let dt = min(currentTime - lastTime, 0.25)
        lastTime = currentTime

        guard dialog == nil else { return }

        if model.phase != .levelIntro {
            accumulator += dt
            while accumulator >= tickInterval {
                accumulator -= tickInterval
                model.tick()
                handleEvents()
                if model.phase == .levelIntro { accumulator = 0; break }
            }
        }
        #if DEBUG
        autopilot()
        #endif
        render(alpha: model.phase == .levelIntro ? 1 : CGFloat(accumulator / tickInterval))
    }

    #if DEBUG
    /// `-autopilot` launch argument: plays by itself so gameplay can be checked headlessly.
    static let autopilotEnabled = ProcessInfo.processInfo.arguments.contains("-autopilot")
    private var nextAutoTap: TimeInterval = 0

    private func autopilot() {
        guard GameScene.autopilotEnabled, dialog == nil, now >= nextAutoTap else { return }
        // `-autopilotInterval 3` makes it sloppy enough to let missiles through
        let interval = UserDefaults.standard.double(forKey: "autopilotInterval")
        nextAutoTap = now + (interval > 0 ? interval : 0.7)
        if model.phase == .levelIntro {
            handleTap(x: 80, y: 100)
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-autopilotDialog"), model.score > 0 {
            showCloseDialog()
            return
        }
        // Aim a few ticks ahead of the lowest missile, like the strategy notes say.
        guard let m = model.missiles.filter({ $0.flying }).max(by: { $0.y < $1.y }) else { return }
        let x = m.x + G0.missileW / 2 + m.xs * 3, y = m.y + G0.missileH / 2 + m.ys * 3
        if y < G0.userBottom { handleTap(x: x, y: y) }
    }
    #endif

    private func handleEvents() {
        let sound = Sound.shared
        for event in model.drainEvents() {
            switch event {
            case .detonate:
                sound.penBeep()
                sound.hapticDetonate()
            case .missileKilled:
                sound.niceTone()
                sound.hapticKill()
            case .aircraftLost:
                sound.badTone()
            case let .cityHit(x, y):
                sound.badTone()
                sound.hapticCityHit()
                crater(x: x, y: y)
            case let .newLevel(n):
                drawCity()
                showText([("Level \(n)", 120), ("Tap Screen", 140)])
                sound.levelFanfare()
            case .gameOver:
                Prefs.record(score: model.score)
                gameOverAt = now
                showText([("GAME OVER", 120)])
                sound.gameOverTone()
                sound.hapticGameOver()
            }
        }
    }

    // MARK: Drawing

    /// drawCity(): three random skylines side by side (the third is clipped by the LCD edge).
    private func drawCity() {
        cityCanvas.fill(x: 0, y: 0, w: cityCanvas.width, h: cityCanvas.height, LCD.clear)
        for (slot, which) in model.cities.enumerated() {
            let o = sprites.cityOrigins[which]
            cityCanvas.blit(sprites.sheet, sx: o.0, sy: o.1, w: G0.cityW, h: G0.cityH, dx: slot * G0.cityW, dy: 0)
        }
        updateCity()
    }

    /// A missile hit: the mushroom cloud's ClearLCDArea bite plus the two
    /// FillCircle(…, 10, DRAW_WHITE) craters, all carved permanently into the skyline.
    private func crater(x: Int, y: Int) {
        let cy = y - G0.cityTop
        let mx = x + G0.missileW / 2, my = cy + G0.missileH / 2
        cityCanvas.fill(x: mx - G0.mushW / 2, y: my - G0.mushH / 2, w: G0.mushW, h: G0.mushH, LCD.clear)
        cityCanvas.fillCircle(cx: x, cy: cy + 12, r: 10, LCD.clear)
        cityCanvas.fillCircle(cx: x + G0.missileW, cy: cy + 12, r: 10, LCD.clear)
        updateCity()
    }

    private func updateCity() {
        cityNode.texture = cityCanvas.texture()
        cityNode.size = CGSize(width: cityCanvas.width, height: cityCanvas.height)
        cityNode.place(x: 0, y: CGFloat(G0.cityTop))
    }

    /// Big centred text drawn straight onto the "LCD" (PRPFONT14B). Nil clears it.
    private func showText(_ lines: [(String, Int)]?) {
        guard let lines else {
            overlayNode.isHidden = true
            return
        }
        let canvas = PixelCanvas(width: LCD.width, height: LCD.height)
        for (text, y) in lines {
            let w = PixelFont.width(text) * 2
            PixelFont.draw(text, into: canvas, x: (LCD.width - w) / 2, y: y, color: LCD.ink, scale: 2)
        }
        overlayNode.texture = canvas.texture()
        overlayNode.size = size
        overlayNode.position = .zero
        overlayNode.isHidden = false
    }

    /// drawStats(): the black bar along the bottom; bombs and hits flash when critical.
    private func drawStats() {
        let m = model
        let showBombs = m.bombs > 6 || m.otherFrame
        let showHits = m.cityHits < 7 || m.otherFrame
        let key = "\(m.score)|\(m.level)|\(m.bombs)|\(m.cityHits)|\(showBombs)|\(showHits)"
        guard key != lastStats else { return }
        lastStats = key

        let bar = PixelCanvas(width: LCD.width, height: G0.statsH, fill: LCD.ink)
        func text(_ s: String, _ x: Int) { PixelFont.draw(s, into: bar, x: x, y: 1, color: LCD.paper) }
        text("Score:", 2); text("\(m.score)", 2 + 24)
        text("Level:", 47); text("\(m.level)", 47 + 24)
        text("Bombs:", 84); if showBombs { text("\(m.bombs)", 84 + 26) }
        text("Hits:", 129); if showHits { text("\(m.cityHits)", 129 + 19) }

        statsNode.texture = bar.texture()
        statsNode.size = CGSize(width: bar.width, height: bar.height)
        statsNode.place(x: 0, y: CGFloat(LCD.height - G0.statsH))
    }

    private func render(alpha: CGFloat) {
        drawStats()

        for (i, e) in model.explosions.enumerated() {
            let node = explosionNodes[i]
            guard e.expanding, e.cr < G0.numClouds else { node.isHidden = true; continue }
            let (frames, w, h) = e.type == .cloud
                ? (sprites.clouds, G0.cloudW, G0.cloudH)
                : (sprites.mush, G0.mushW, G0.mushH)
            node.isHidden = false
            node.texture = frames[e.cr]
            node.size = CGSize(width: w, height: h)
            node.place(x: CGFloat(e.x - w / 2), y: CGFloat(e.y - h / 2))
        }

        for (i, m) in model.missiles.enumerated() {
            let node = missileNodes[i]
            node.isHidden = !m.flying
            guard m.flying else { continue }
            node.place(x: lerp(m.ox, m.x, alpha), y: lerp(m.oy, m.y, alpha))
        }

        for (i, a) in model.aircraft.enumerated() {
            let node = aircraftNodes[i]
            node.isHidden = !a.flying
            guard a.flying else { continue }
            node.texture = sprites.aircraft[a.sprite]
            node.place(x: lerp(a.ox, a.x, alpha), y: lerp(a.oy, a.y, alpha))
        }
    }

    private func lerp(_ a: Int, _ b: Int, _ t: CGFloat) -> CGFloat {
        CGFloat(a) + CGFloat(b - a) * min(max(t, 0), 1)
    }

    // MARK: Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            handleTap(x: Int(p.x), y: LCD.height - 1 - Int(p.y))
        }
    }

    private func handleTap(x: Int, y: Int) {
        if dialog != nil {
            let pt = CGPoint(x: x, y: y)
            if let hit = dialogButtons.first(where: { $0.rect.contains(pt) }) {
                Sound.shared.hapticTap()
                hit.action()
            }
            return
        }

        // Close box in the menubar (CLOSE_X1..X2, CLOSE_Y1..Y2, padded for fingers).
        if x >= 138, y < G0.menubarH + 4 {
            showCloseDialog()
            return
        }

        // Tapping the menubar title stands in for the CALCULATOR key cheat.
        if y < G0.menubarH {
            if model.phase == .playing { model.funkyPress() }
            return
        }

        switch model.phase {
        case .levelIntro:
            showText(nil)
            model.startLevel()
            accumulator = 0
        case .playing:
            if model.tap(x: x, y: y) {
                handleEvents()
                render(alpha: CGFloat(accumulator / tickInterval))
            }
        case .gameOver:
            if let at = gameOverAt, now - at > 1.5 { goToTitle() }
        }
    }

    private func goToTitle() {
        Prefs.record(score: model.score)
        view?.presentScene(TitleScene(size: size))
    }

    /// Called when the app leaves the foreground.
    func pauseForBackground() {
        if dialog == nil, model.phase == .playing { showCloseDialog() }
    }

    // MARK: The close-box MessageBox

    /// MessageBox("New Game? (Hit Yes for a new game, No to exit, or Cancel to continue.)", mfYesNoCancel)
    private func showCloseDialog() {
        let w = 144, h = 70, ox = (LCD.width - w) / 2, oy = 80
        let c = PixelCanvas(width: w, height: h, fill: LCD.paper)
        // double frame
        for (inset, color) in [(0, LCD.ink), (1, LCD.paper), (2, LCD.ink), (3, LCD.paper)] {
            c.fill(x: inset, y: inset, w: w - inset * 2, h: h - inset * 2, color)
        }
        let lines = ["New Game? (Hit Yes for a new", "game, No to exit, or Cancel", "to continue.)"]
        for (i, line) in lines.enumerated() {
            PixelFont.draw(line, into: c, x: (w - PixelFont.width(line)) / 2, y: 9 + i * PixelFont.lineHeight,
                           color: LCD.ink)
        }

        let labels: [(String, () -> Void)] = [
            ("Yes", { [weak self] in self?.dialogYes() }),
            ("No", { [weak self] in self?.goToTitle() }),
            ("Cancel", { [weak self] in self?.dismissDialog() }),
        ]
        let bw = 38, bh = 14, gap = 6, by = h - bh - 8
        var bx = (w - (bw * 3 + gap * 2)) / 2
        dialogButtons = []
        for (label, action) in labels {
            c.fill(x: bx + 1, y: by, w: bw - 2, h: bh, LCD.ink)
            c.fill(x: bx, y: by + 1, w: bw, h: bh - 2, LCD.ink)
            c.fill(x: bx + 1, y: by + 1, w: bw - 2, h: bh - 2, LCD.paper)
            PixelFont.draw(label, into: c, x: bx + (bw - PixelFont.width(label)) / 2, y: by + 4, color: LCD.ink)
            dialogButtons.append((CGRect(x: ox + bx - 2, y: oy + by - 4, width: bw + 4, height: bh + 8), action))
            bx += bw + gap
        }

        let node = SKSpriteNode(texture: c.texture(), size: CGSize(width: w, height: h))
        node.anchorPoint = .zero
        node.zPosition = 10
        node.place(x: CGFloat(ox), y: CGFloat(oy))
        addChild(node)
        dialog = node
    }

    private func dismissDialog() {
        dialog?.removeFromParent()
        dialog = nil
        dialogButtons = []
    }

    private func dialogYes() {
        Prefs.record(score: model.score)
        dismissDialog()
        gameOverAt = nil
        lastStats = ""
        model.newGame()
        accumulator = 0
        handleEvents()
        render(alpha: 0)
    }
}
