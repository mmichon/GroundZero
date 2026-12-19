import XCTest
@testable import GroundZero

final class GameModelTests: XCTestCase {
    private func playingModel() -> GameModel {
        let m = GameModel(rng: G0Random(seed: 42))
        m.startLevel()
        m.initObjects()
        _ = m.drainEvents()
        // keep random spawns out of the way
        m.expFreq = 1_000_000
        m.freqAirCraft = 1_000_000
        m.timer = -1_000_000
        return m
    }

    private func place(_ m: GameModel, missileAt x: Int, _ y: Int, xs: Int = 0, ys: Int = 0) {
        m.missiles[0] = Missile(sx: x, x: x, y: y, ox: x, oy: y, xs: xs, ys: ys, flying: true)
    }

    func testNewGameStartsLevelOneLikeTheOriginal() {
        let m = GameModel(rng: G0Random(seed: 1))
        XCTAssertEqual(m.level, 1)
        XCTAssertEqual(m.bombs, 20)
        XCTAssertEqual(m.speed, 7)        // newGame sets 6, newLevel adds 1
        XCTAssertEqual(m.expFreq, 40)
        XCTAssertEqual(m.freqAirCraft, 295)
        XCTAssertEqual(m.phase, .levelIntro)
        XCTAssertEqual(m.drainEvents(), [.newLevel(1)])
    }

    func testNothingMovesUntilLevelCardIsTapped() {
        let m = GameModel(rng: G0Random(seed: 1))
        for _ in 0..<200 { m.tick() }
        XCTAssertFalse(m.missiles.contains { $0.flying })
    }

    func testMissileHittingCityCountsHitAndStartsMushroom() {
        let m = playingModel()
        place(m, missileAt: 50, 200, ys: 4)
        m.tick()
        XCTAssertEqual(m.cityHits, 1)
        XCTAssertFalse(m.missiles[0].flying)
        XCTAssertTrue(m.explosions.contains { $0.expanding && $0.type == .mush })
        XCTAssertTrue(m.drainEvents().contains(.cityHit(x: 50, y: 204)))
    }

    func testTenCityHitsEndsTheGame() {
        let m = playingModel()
        for i in 0..<10 {
            // spread out so each missile isn't swallowed by the previous mushroom cloud
            place(m, missileAt: 5 + i * 15, 200, ys: 4)
            m.tick()
        }
        XCTAssertEqual(m.phase, .gameOver)
        XCTAssertTrue(m.drainEvents().contains(.gameOver))
    }

    func testOurExplosionKillsMissileWithinRadius8() {
        let m = playingModel()
        place(m, missileAt: 76, 92) // centre (80, 100)
        XCTAssertTrue(m.tap(x: 80, y: 105)) // 5px away
        m.tick()
        XCTAssertFalse(m.missiles[0].flying)
        XCTAssertEqual(m.score, 1)
        XCTAssertEqual(m.bombs, 19)
    }

    func testExplosionMissesMissileOutsideRadius() {
        let m = playingModel()
        place(m, missileAt: 76, 92)
        m.tap(x: 80, y: 110) // 10px away
        m.tick()
        XCTAssertTrue(m.missiles[0].flying)
        XCTAssertEqual(m.score, 0)
    }

    func testBlowingUpAircraftCostsTwoPoints() {
        let m = playingModel()
        m.score = 5
        m.aircraft[0] = Aircraft(sprite: .planeR, x: 72, y: 150, ox: 72, oy: 150, direction: 1, flying: true)
        m.tap(x: 80, y: 160) // aircraft centre (80,154) -> 6px
        m.tick()
        XCTAssertFalse(m.aircraft[0].flying)
        XCTAssertEqual(m.score, 3)
        XCTAssertTrue(m.drainEvents().contains(.aircraftLost))
    }

    func testTenPointsAdvancesToLevelTwo() {
        let m = playingModel()
        m.score = 9
        m.bombs = 5
        m.expFreq = 40
        place(m, missileAt: 76, 92)
        m.tap(x: 80, y: 100)
        m.tick()
        XCTAssertEqual(m.level, 2)
        XCTAssertEqual(m.bombs, 20)
        XCTAssertEqual(m.speed, 8)
        XCTAssertEqual(m.expFreq, 35)
        XCTAssertEqual(m.phase, .levelIntro)
    }

    func testTapsOutsidePlayAreaAreIgnored() {
        let m = playingModel()
        XCTAssertFalse(m.tap(x: 80, y: G0.userTop - 1))
        XCTAssertFalse(m.tap(x: 80, y: G0.userBottom))
        XCTAssertFalse(m.tap(x: 3, y: 100))
        XCTAssertEqual(m.bombs, 20)
        XCTAssertTrue(m.tap(x: 80, y: G0.userTop))
    }

    func testRightEdgeTapStaysOnScreen() {
        let m = playingModel()
        m.tap(x: 159, y: 100)
        XCTAssertEqual(m.explosions.first { $0.expanding }?.x, G0.lcdW - G0.cloudW / 2)
    }

    func testGameWaitsForLastExplosionBeforeEndingOnBombs() {
        let m = playingModel()
        m.bombs = 1
        m.tap(x: 80, y: 100)
        XCTAssertEqual(m.bombs, 0)
        m.tick()
        XCTAssertEqual(m.phase, .playing)
        for _ in 0..<G0.numClouds { m.tick() }
        XCTAssertEqual(m.phase, .gameOver)
    }

    func testMissilesNeverFallStraightDown() {
        let m = playingModel()
        for _ in 0..<200 {
            m.initObjects()
            m.newMissile()
            XCTAssertNotEqual(m.missiles[0].xs, 0)
            XCTAssertGreaterThanOrEqual(m.missiles[0].ys, m.speed / 2)
        }
    }

    func testFunkyCheatUnleashesLevel99() {
        let m = playingModel()
        for _ in 0..<G0.funkyNum { m.funkyPress() }
        m.tick()
        XCTAssertEqual(m.level, 99)
        XCTAssertEqual(m.bombs, 99)
        XCTAssertEqual(m.phase, .playing)
    }

    func testIntroLinesFitTheTextBox() {
        let lines = TitleScene.txtIntro
            .replacingOccurrences(of: "|", with: "^")
            .replacingOccurrences(of: "+", with: "")
            .split(separator: "^")
        for line in lines {
            XCTAssertLessThanOrEqual(PixelFont.width(String(line)), 144, "too wide: \(line)")
        }
    }
}
