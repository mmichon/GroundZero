// Port of G0.C / G0.H — Ground Zero v1.1 (c) 1999 Michael Michon.
// Coordinates are the Avigo LCD's: 160x240, origin top-left. One call to
// tick() is one pass of the original main loop (spawn + drawScreen/updateObjects).
// No SpriteKit in here; GameScene draws whatever state this leaves behind.

enum G0 {
    static let numExplosions = 20
    static let numMissiles = 10
    static let numAircraft = 6
    static let numClouds = 15
    static let numCities = 3
    static let explosionRadius = 8
    static let hitsPerLevel = 10
    static let aircraftPenalty = 2
    static let missileScore = 1
    static let niceTone = 7
    static let badTone = 5
    static let funkyNum = 10
    static let timerBomb = 65 // "about 5 sec"

    static let cityW = 64, cityH = 32
    static let aircraftW = 16, aircraftH = 8
    static let missileW = 8, missileH = 16
    static let cloudW = 16, cloudH = 16
    static let mushW = 24, mushH = 24
    static let menubarH = 14
    static let statsH = 6

    static let lcdW = LCD.width, lcdH = LCD.height
    static let cityTop = lcdH - cityH - statsH // 202
    static let userTop = menubarH + cloudH / 2 // 22
    static let userBottom = lcdH - cityH - statsH - cloudH / 2 // 194

    /// Ticks per second of the original loop (TIMER_BOMB 65 ≈ 5 s).
    static let tickHz = 13.0
}

/// random(n) from the Avigo SDK: 0..<n. Seedable so tests are repeatable.
struct G0Random {
    private var state: UInt64

    init(seed: UInt64 = UInt64.random(in: 1...UInt64.max)) { state = seed }

    mutating func callAsFunction(_ n: Int) -> Int {
        guard n > 0 else { return 0 }
        // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Int(z % UInt64(n))
    }
}

enum ExplosionType { case cloud, mush }

enum AircraftSprite { case planeR, planeL, chopR, chopL }

struct Explosion {
    var x = 0, y = 0
    var cr = 0          // animation frame
    var ours = false    // set off by the player (scores)
    var expanding = false
    var type = ExplosionType.cloud
}

struct Missile {
    var sx = 0, x = 0, y = 0, ox = 0, oy = 0, xs = 0, ys = 0
    var flying = false
}

struct Aircraft {
    var sprite = AircraftSprite.planeR
    var x = 0, y = 0, ox = 0, oy = 0
    var direction = 1
    var flying = false
}

/// Things the presentation layer reacts to with sound, haptics or drawing.
enum GameEvent: Equatable {
    case detonate                     // PenBeep on a player tap
    case missileKilled                // NICE_TONE
    case aircraftLost                 // BAD_TONE
    case cityHit(x: Int, y: Int)      // BAD_TONE + crater at the missile's x,y
    case newLevel(Int)                // rising tones, new skyline
    case gameOver
}

final class GameModel {
    enum Phase { case levelIntro, playing, gameOver }

    var explosions = [Explosion](repeating: Explosion(), count: G0.numExplosions)
    var missiles = [Missile](repeating: Missile(), count: G0.numMissiles)
    var aircraft = [Aircraft](repeating: Aircraft(), count: G0.numAircraft)

    var bombs = 0
    var score = 0
    var cityHits = 0
    var level = 1
    var expFreq = 45
    var freqAirCraft = 300
    var speed = 6
    var timer = 60
    var funkyCount = 0
    var otherFrame = false
    var phase = Phase.levelIntro
    /// Which of the three city bitmaps fill the skyline slots this level.
    var cities = [0, 0, 0]

    var gameIsOver: Bool { phase == .gameOver }

    private(set) var events: [GameEvent] = []
    var rng: G0Random

    init(rng: G0Random = G0Random()) {
        self.rng = rng
        newGame()
    }

    func drainEvents() -> [GameEvent] {
        defer { events.removeAll() }
        return events
    }

    // MARK: Game flow

    /// `newGame:` label in main().
    func newGame() {
        funkyCount = 0
        score = 0
        cityHits = 0
        level = 1
        expFreq = 45
        freqAirCraft = 300
        speed = 6
        timer = 60
        phase = .levelIntro
        newLevel()
    }

    func newLevel() {
        if expFreq > 30 { expFreq -= 5 }
        if freqAirCraft > 100 { freqAirCraft -= 5 }
        bombs = 20
        speed += 1
        cityHits = 0
        initObjects()
        cities = (0..<3).map { _ in rng(G0.numCities) }
        phase = .levelIntro
        events.append(.newLevel(level))
    }

    /// "Tap Screen" on the level card.
    func startLevel() {
        if phase == .levelIntro { phase = .playing }
    }

    func initObjects() {
        for c in explosions.indices { explosions[c].expanding = false }
        for c in missiles.indices { missiles[c] = Missile() }
        for c in aircraft.indices { aircraft[c].flying = false }
    }

    func gameOver() {
        guard phase != .gameOver else { return }
        phase = .gameOver
        events.append(.gameOver)
    }

    // MARK: Spawning

    func newExplosion(x: Int, y: Int, ours: Bool, type: ExplosionType) {
        for c in explosions.indices where !explosions[c].expanding {
            explosions[c] = Explosion(x: x, y: y, cr: 0, ours: ours, expanding: true, type: type)
            return
        }
    }

    func newMissile() {
        var sx = 0, ys = 0, xs = 0
        // Retry until the missile isn't falling straight down.
        while xs == 0 {
            sx = rng(G0.lcdW - 10) + 5
            let ex = rng(G0.lcdW - 10) + 5
            ys = rng(speed) + speed / 2
            xs = ys * (ex - sx) / (G0.lcdH - G0.cityH)
        }
        for c in missiles.indices where !missiles[c].flying {
            missiles[c] = Missile(sx: sx, x: sx, y: G0.menubarH, ox: sx, oy: G0.menubarH,
                                  xs: xs, ys: ys, flying: true)
            return
        }
    }

    func newAircraft(flyRight: Bool) {
        let isPlane = rng(2) == 1
        for c in aircraft.indices where !aircraft[c].flying {
            var a = Aircraft()
            a.flying = true
            a.y = G0.lcdH - (G0.cityH + G0.statsH + G0.aircraftH) - rng(50)
            a.oy = a.y
            if flyRight {
                a.x = -G0.aircraftW
                a.direction = 1
                a.sprite = isPlane ? .planeR : .chopR
            } else {
                a.x = G0.lcdW
                a.direction = -1
                a.sprite = isPlane ? .planeL : .chopL
            }
            a.ox = a.x
            aircraft[c] = a
            return
        }
    }

    // MARK: Input

    /// A tap on the game screen. Returns true if a detonator was used.
    @discardableResult
    func tap(x: Int, y: Int) -> Bool {
        guard phase == .playing, bombs > 0,
              x >= G0.cloudW / 2, y >= G0.userTop, y < G0.userBottom else { return false }
        bombs -= 1
        // v1.1 to-do "Fix off right screen user bombs": keep the cloud on screen.
        newExplosion(x: min(x, G0.lcdW - G0.cloudW / 2), y: y, ours: true, type: .cloud)
        events.append(.detonate)
        return true
    }

    /// The CALCULATOR-key easter egg (postcard cheat): ten presses unleash level 99.
    func funkyPress() {
        funkyCount += 1
    }

    // MARK: Main loop

    /// One iteration of the inner `while((key=GetKey(&x,&y))==0)` loop.
    func tick() {
        guard phase != .levelIntro else { return }

        timer += 1
        if rng(expFreq) == 5 || timer > G0.timerBomb {
            timer = 0
            newMissile()
        }
        if rng(freqAirCraft) == 12 {
            newAircraft(flyRight: rng(2) == 0)
        }
        if funkyCount >= G0.funkyNum {
            expFreq = 7
            freqAirCraft = 1
            bombs = 99
            cityHits = 0
            level = 99
        }

        // drawScreen()
        let oldLevel = level
        otherFrame.toggle()
        updateObjects()

        if !gameIsOver && level != oldLevel {
            newLevel()
        } else if bombs < 1 && !explosions.contains(where: { $0.expanding && $0.ours }) {
            // The original ended the game the instant the last detonator was used;
            // let the last cloud finish so it can still score.
            gameOver()
        }
    }

    func updateObjects() {
        for c in explosions.indices {
            // process explosion physics
            if explosions[c].expanding { explosions[c].cr += 1 }
            if explosions[c].expanding && explosions[c].cr >= G0.numClouds {
                explosions[c].expanding = false
            }
            guard explosions[c].expanding else { continue }
            let e = explosions[c]

            // explosion-aircraft collisions
            for d in aircraft.indices where aircraft[d].flying {
                let dx = e.x - (aircraft[d].x + G0.aircraftW / 2)
                let dy = e.y - (aircraft[d].y + G0.aircraftH / 2)
                if dx * dx + dy * dy < G0.aircraftW * G0.aircraftW {
                    newExplosion(x: aircraft[d].x + G0.aircraftW / 2, y: aircraft[d].y + G0.aircraftH / 2,
                                 ours: false, type: .cloud)
                    aircraft[d].flying = false
                    events.append(.aircraftLost)
                    if !gameIsOver { score -= G0.aircraftPenalty }
                }
            }

            // explosion-missile collisions
            for d in missiles.indices where missiles[d].flying {
                let dx = e.x - (missiles[d].x + G0.missileW / 2)
                let dy = e.y - (missiles[d].y + G0.missileH / 2)
                if dx * dx + dy * dy < G0.explosionRadius * G0.explosionRadius {
                    missiles[d] = Missile()
                    if e.ours && !gameIsOver {
                        events.append(.missileKilled)
                        score += G0.missileScore
                    }
                }
            }
        }

        for c in missiles.indices where missiles[c].flying {
            // process missile physics
            missiles[c].ox = missiles[c].x
            missiles[c].oy = missiles[c].y
            missiles[c].x += missiles[c].xs
            missiles[c].y += missiles[c].ys
            let m = missiles[c]

            // missile-city collisions
            if m.y > G0.cityTop {
                cityHits += 1
                events.append(.cityHit(x: m.x, y: m.y))
                if cityHits >= G0.hitsPerLevel { gameOver() }
                newExplosion(x: m.x + G0.missileW / 2, y: m.y + G0.missileH / 2, ours: false, type: .mush)
                missiles[c] = Missile()
                continue
            }

            // missile-aircraft collisions
            for d in aircraft.indices where aircraft[d].flying {
                let dx = (aircraft[d].x + G0.aircraftW / 2) - (m.x + G0.missileW / 2)
                let dy = (aircraft[d].y + G0.aircraftH / 2) - (m.y + G0.missileH / 2)
                if dx * dx + dy * dy < G0.aircraftW * G0.aircraftW {
                    missiles[c] = Missile()
                    aircraft[d].flying = false
                    newExplosion(x: aircraft[d].x + G0.aircraftW / 2, y: aircraft[d].y + G0.aircraftH / 2,
                                 ours: false, type: .cloud)
                    events.append(.aircraftLost)
                    if !gameIsOver { score -= G0.aircraftPenalty }
                    break
                }
            }
        }

        for c in aircraft.indices where aircraft[c].flying {
            // process aircraft physics
            aircraft[c].ox = aircraft[c].x
            aircraft[c].oy = aircraft[c].y
            aircraft[c].x += aircraft[c].direction
            // aircraft disappearing off the side of the screen
            if aircraft[c].x < -G0.aircraftW || aircraft[c].x > G0.lcdW {
                aircraft[c].flying = false
            }
        }

        // level changes due to score
        let earned = score / G0.hitsPerLevel + 1
        if earned > level && funkyCount < G0.funkyNum { level = earned }
    }
}
