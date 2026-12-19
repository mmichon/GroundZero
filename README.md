# Ground Zero

A Missile Command-style game for iPhone, ported from the version I wrote in C for the Avigo PDA in 1999. It uses the original sprites, rules and 160×240 one-bit screen.

<p>
  <img src="docs/title.png" width="300" alt="Title screen: the Ground Zero logo over a globe, with an intelligence report and a Launch button">
  <img src="docs/gameplay.png" width="300" alt="Gameplay: a missile falling toward a city skyline, with an explosion and two planes in the sky">
</p>

## How to play

Missiles are falling on the city. Tap the sky to set off a detonator, and any missile that flies into the blast is destroyed.

- **Bombs:** you get 20 detonators per city. Run out and the game ends.
- **Hits:** the tenth missile to hit the city ends the game.
- **Score:** each missile you destroy is worth 1 point. Every 10 points moves you to a new, faster city.
- **Aircraft:** you lose 2 points for each civilian plane or helicopter blown up, whether by you or by a missile.

Aim ahead of a missile rather than right at it, and try to catch several where their paths cross.

Tap the ⊗ in the corner to start over or quit, and the speaker on the title screen to turn sound on or off.

## Building

You need Xcode and an iPhone or simulator running iOS 17 or later. There are no dependencies.

1. Open `GroundZero.xcodeproj`.
2. To run on your own iPhone, choose your team under Signing & Capabilities.
3. Run the `GroundZero` scheme.

The project file is generated from `project.yml`. If you change that, run `xcodegen generate` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)).

Debug builds can play themselves: add the launch argument `-autopilot`.

## How it works

- `Game/GameModel.swift` is the port of the original game loop, with no drawing code. The unit tests in `Tests/` cover it.
- `Game/GameScene.swift` and `Game/TitleScene.swift` draw the game with SpriteKit and handle taps.
- `Game/PixelCanvas.swift` and `Game/PixelFont.swift` stand in for the Avigo LCD and its fonts.
- `Game/Sound.swift` imitates the buzzer with square waves, and adds haptics.
- `tools/convert_assets.py` converted the original bitmaps to PNGs.

## Credits

- Code: Michael Michon
- Graphics: Greg Mills
- Ideas: Greg Mills, Robert Casey and Michael Michon

Copyright 1999 Michael Michon.
