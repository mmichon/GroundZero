import SpriteKit

/// Textures cut from g0sprites.bmp using the SPRITE(x,y) coordinates in G0.H.
final class Sprites {
    static let shared = Sprites()

    let sheet = PixelCanvas(named: "sprites")
    let title = PixelCanvas(named: "title")

    private(set) var aircraft: [AircraftSprite: SKTexture] = [:]
    private(set) var missile: SKTexture!
    private(set) var clouds: [SKTexture] = []
    private(set) var mush: [SKTexture] = []
    private(set) var soundOn: SKTexture!
    private(set) var soundOff: SKTexture!
    private(set) var menubar: SKTexture!

    /// S_CITY1..3 origins in the sheet.
    let cityOrigins = [(0, 24), (0, 800), (0, 832)]

    private init() {
        func tex(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> SKTexture {
            sheet.crop(x: x, y: y, w: w, h: h).texture()
        }

        aircraft = [
            .planeR: tex(0, 0, G0.aircraftW, G0.aircraftH),
            .planeL: tex(16, 0, G0.aircraftW, G0.aircraftH),
            .chopR: tex(32, 0, G0.aircraftW, G0.aircraftH),
            .chopL: tex(48, 0, G0.aircraftW, G0.aircraftH),
        ]
        missile = tex(0, 8, G0.missileW, G0.missileH)
        soundOn = tex(8, 8, 24, 16)
        soundOff = tex(32, 8, 24, 16)

        // clouds[] in G0.H: each of the four frames held for two ticks, then again.
        let c = (0..<4).map { tex($0 * 16, 56, G0.cloudW, G0.cloudH) }
        clouds = [0, 0, 1, 1, 2, 2, 3, 3, 0, 0, 1, 1, 2, 2, 3].map { c[$0] }

        // mush[] = S_BOMB0..14: two columns of 24x24 frames from y=864.
        mush = (0..<15).map { i in tex((i % 2) * 24, 864 + (i / 2) * 24, G0.mushW, G0.mushH) }

        // S_MENUBAR1..3 are the top rows of the intro strips.
        menubar = title.crop(x: 0, y: 0, w: LCD.width, h: G0.menubarH).texture()
    }
}
