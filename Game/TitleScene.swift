import SpriteKit

/// The intro screen from main(): high score, typewriter "intelligence report",
/// sound toggle and the LAUNCH button.
final class TitleScene: SKScene {
    // txtIntro from G0.H, verbatim. ^ = new line, | = pause ~3 s and clear, + = start over.
    static let txtIntro = "************************^INITIATING INTELLIGENCE DOWNLOAD^STAND BY FOR FURTHER DETAILS^************************|INTELLIGENCE REPORT:^Switching to DefCon 1^Authorization granted for missile^defense system...|Mission Description:^You must defend the city against^nuclear attack by using mid-^air missile detonation devices.|For each city, you have 20^detonators. You must blow up^10 missiles, but the cities can^afford no more than 10 hits.|In certain cities, you must^also protect the low-flying^civilian aircraft. But don't blow^them up yourself!|Good luck, you'll need it...^^^*******END OF REPORT*******||G0 Coding: Michael Michon^Graphics: Greg Mills^Ideas: Greg Mills, Robert Casey,^ and Michael Michon|If you enjoyed this game,^please send a postcard to:^Mike Michon, 8651 W. Leland Ave.^Chicago, IL 60656 USA|If you do, you will get^a special cheat for the game!^Besides, postcards are cheap.^            :-)|Copyright 1999 Michael Michon^Contact michon@uiuc.edu^with your comments, or check^www.uiuc.edu/~michon/gzero|Shouts going out to Greg^Mills, Bob Casey, Gerard V.,^Ian Rowlings, Sam Rauch,^and all other Avigo developers!|^Thanks for playing!^Long live Avigo!|This app was developed^with the FreeWare SDK,^which rocks!^BTW, girlfriends suck!||+"

    private static let soundX = 14, soundY = 216, soundW = 24, soundH = 16
    private static let textX = 9, textY = 171
    private static let box = (x: 6, y: 169, w: 148, h: 34)
    private static let launch = (x: 43, y: 210, w: 73, h: 25)

    private let intro = Array(TitleScene.txtIntro)
    private let screen = PixelCanvas(width: LCD.width, height: LCD.height, fill: LCD.paper)
    private let node = SKSpriteNode()

    private var c = 0
    private var xPos = TitleScene.textX
    private var yPos = TitleScene.textY
    private var nextCharTime: TimeInterval = 0
    private var launching = false
    private var pendingClear = false
    private var dirty = true

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .fill
        backgroundColor = LCD.paperColor
        anchorPoint = .zero
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        let sprites = Sprites.shared
        screen.blit(sprites.title, sx: 0, sy: 0, w: LCD.width, h: LCD.height, dx: 0, dy: 0)
        PixelFont.drawBoldNumber(Prefs.highScore, into: screen, x: 92, y: 16, color: LCD.ink)
        drawSoundIcon()

        node.anchorPoint = .zero
        node.size = size
        node.position = .zero
        addChild(node)
        refresh()
    }

    private func drawSoundIcon() {
        let s = TitleScene.self
        screen.fill(x: s.soundX, y: s.soundY, w: s.soundW, h: s.soundH, LCD.paper)
        screen.blit(Sprites.shared.sheet, sx: Sound.shared.enabled ? 8 : 32, sy: 8,
                    w: s.soundW, h: s.soundH, dx: s.soundX, dy: s.soundY)
        dirty = true
    }

    private func clearTextBox() {
        let b = TitleScene.box
        screen.fill(x: b.x, y: b.y, w: b.w, h: b.h, LCD.ink)
        xPos = TitleScene.textX
        yPos = TitleScene.textY
        dirty = true
    }

    private func refresh() {
        guard dirty else { return }
        node.texture = screen.texture()
        dirty = false
    }

    // MARK: Typewriter

    override func update(_ currentTime: TimeInterval) {
        if nextCharTime == 0 { nextCharTime = currentTime + 0.5 }
        while !launching && currentTime >= nextCharTime {
            nextCharTime += typeNext()
            if currentTime - nextCharTime > 1 { nextCharTime = currentTime } // don't catch up after a stall
        }
        refresh()
    }

    /// Handles one character of txtIntro and returns the delay before the next (sleep(8) = 80 ms).
    private func typeNext() -> TimeInterval {
        defer { c += 1 }
        if pendingClear {
            clearTextBox()
            pendingClear = false
        }
        switch intro[c] {
        case "^":
            yPos += PixelFont.lineHeight
            xPos = TitleScene.textX
            return 0.08
        case "|":
            // 300 x Delay_10ms, then clear the box
            pendingClear = true
            return 3.0
        case "+":
            c = -1
            return 0.08
        default:
            let letter = String(intro[c])
            let w = PixelFont.width(letter)
            if xPos + w <= TitleScene.box.x + TitleScene.box.w - 2 {
                PixelFont.draw(letter, into: screen, x: xPos, y: yPos, color: LCD.paper)
                dirty = true
            }
            xPos += w + 1
            if letter != " " { Sound.shared.typeClick() }
            return 0.08
        }
    }

    // MARK: Buttons

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !launching, let t = touches.first else { return }
        let p = t.location(in: self)
        let x = Int(p.x), y = LCD.height - Int(p.y)

        let s = TitleScene.self
        if x >= s.soundX - 4, x < s.soundX + s.soundW + 4, y >= s.soundY - 4, y < s.soundY + s.soundH + 4 {
            Sound.shared.enabled.toggle()
            Prefs.hasSound = Sound.shared.enabled
            Sound.shared.hapticTap()
            drawSoundIcon()
            refresh()
            return
        }

        let l = s.launch
        if x >= l.x, x < l.x + l.w, y >= l.y, y < l.y + l.h {
            launching = true
            screen.invert(x: l.x, y: l.y, w: l.w, h: l.h) // InverseLCDArea(43,210,115,234)
            dirty = true
            refresh()
            Sound.shared.penBeep()
            Sound.shared.hapticTap()
            run(.wait(forDuration: 0.2)) { [weak self] in
                guard let self, let view = self.view else { return }
                view.presentScene(GameScene(size: self.size))
            }
        }
    }
}
