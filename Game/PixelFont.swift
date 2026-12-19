/// A tiny proportional bitmap font standing in for the Avigo's PRPFONT7N.
/// Caps are 5px tall (rows 0-4), lowercase x-height is 4, descenders use rows 5-6.
/// Each glyph is rows of '#' (ink) and '.' separated by '|'; width = row length.
enum PixelFont {
    static let lineHeight = 8

    private static let source: [Character: String] = [
        " ": "..|..|..|..|..",
        "A": ".#.|#.#|###|#.#|#.#", "B": "##.|#.#|##.|#.#|##.", "C": ".##|#..|#..|#..|.##",
        "D": "##.|#.#|#.#|#.#|##.", "E": "###|#..|##.|#..|###", "F": "###|#..|##.|#..|#..",
        "G": ".##|#..|#.#|#.#|.##", "H": "#.#|#.#|###|#.#|#.#", "I": "###|.#.|.#.|.#.|###",
        "J": "..#|..#|..#|#.#|.#.", "K": "#.#|#.#|##.|#.#|#.#", "L": "#..|#..|#..|#..|###",
        "M": "#...#|##.##|#.#.#|#...#|#...#", "N": "#..#|##.#|#.##|#..#|#..#",
        "O": ".#.|#.#|#.#|#.#|.#.", "P": "##.|#.#|##.|#..|#..", "Q": ".#.|#.#|#.#|#.#|.##",
        "R": "##.|#.#|##.|#.#|#.#", "S": ".##|#..|.#.|..#|##.", "T": "###|.#.|.#.|.#.|.#.",
        "U": "#.#|#.#|#.#|#.#|###", "V": "#.#|#.#|#.#|#.#|.#.", "W": "#...#|#...#|#.#.#|##.##|#...#",
        "X": "#.#|#.#|.#.|#.#|#.#", "Y": "#.#|#.#|.#.|.#.|.#.", "Z": "###|..#|.#.|#..|###",

        "a": "...|.##|#.#|#.#|.##", "b": "#..|##.|#.#|#.#|##.", "c": "...|.##|#..|#..|.##",
        "d": "..#|.##|#.#|#.#|.##", "e": "...|.#.|###|#..|.##", "f": "..#|.#.|###|.#.|.#.",
        "g": "...|.##|#.#|#.#|.##|..#|##.", "h": "#..|##.|#.#|#.#|#.#", "i": "#|.|#|#|#",
        "j": ".#|..|.#|.#|.#|.#|#.", "k": "#..|#.#|##.|##.|#.#", "l": "#|#|#|#|#",
        "m": ".....|####.|#.#.#|#.#.#|#.#.#", "n": "...|##.|#.#|#.#|#.#", "o": "...|.#.|#.#|#.#|.#.",
        "p": "...|##.|#.#|#.#|##.|#..|#..", "q": "...|.##|#.#|#.#|.##|..#|..#",
        "r": "...|#.#|##.|#..|#..", "s": "...|.##|##.|..#|##.", "t": ".#.|###|.#.|.#.|..#",
        "u": "...|#.#|#.#|#.#|.##", "v": "...|#.#|#.#|#.#|.#.", "w": ".....|#...#|#.#.#|#.#.#|.#.#.",
        "x": "...|#.#|.#.|#.#|#.#", "y": "...|#.#|#.#|#.#|.##|..#|##.", "z": "...|###|.##|##.|###",

        "0": "###|#.#|#.#|#.#|###", "1": ".#.|##.|.#.|.#.|###", "2": "##.|..#|.#.|#..|###",
        "3": "##.|..#|.#.|..#|##.", "4": "#.#|#.#|###|..#|..#", "5": "###|#..|##.|..#|##.",
        "6": ".##|#..|###|#.#|###", "7": "###|..#|.#.|.#.|.#.", "8": "###|#.#|###|#.#|###",
        "9": "###|#.#|###|..#|##.",

        ".": ".|.|.|.|#", ",": "..|..|..|.#|#.", ":": ".|#|.|#|.", ";": "..|.#|..|.#|#.",
        "!": "#|#|#|.|#", "?": "##.|..#|.#.|...|.#.", "'": "#|#|.|.|.", "\"": "#.#|#.#|...|...|...",
        "-": "...|...|###|...|...", "+": "...|.#.|###|.#.|...", "*": "...|#.#|.#.|#.#|...",
        "(": ".#|#.|#.|#.|.#", ")": "#.|.#|.#|.#|#.", "/": "..#|..#|.#.|#..|#..",
        "~": "....|.#.#|#.#.|....|....", "@": ".##.|#..#|#.##|#...|.##.",
        "#": ".#.#.|#####|.#.#.|#####|.#.#.", "=": "...|###|...|###|...",
    ]

    struct Glyph {
        let width: Int
        let rows: [[Bool]]
    }

    private static let glyphs: [Character: Glyph] = source.mapValues { s in
        let rows = s.split(separator: "|").map { $0.map { $0 == "#" } }
        return Glyph(width: rows[0].count, rows: rows)
    }

    private static let unknown = glyphs["?"]!

    static func glyph(_ c: Character) -> Glyph { glyphs[c] ?? unknown }

    /// Pixel width of a string at scale 1 (GetStringLength).
    static func width(_ text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        return text.reduce(0) { $0 + glyph($1).width + 1 } - 1
    }

    /// Draws text with its top-left at (x, y) (WriteString). `scale` magnifies
    /// each pixel, standing in for the bigger PRPFONT14B.
    static func draw(_ text: String, into canvas: PixelCanvas, x: Int, y: Int, color: RGBA, scale: Int = 1) {
        var cx = x
        for ch in text {
            let g = glyph(ch)
            for (ry, row) in g.rows.enumerated() {
                for (rx, on) in row.enumerated() where on {
                    canvas.fill(x: cx + rx * scale, y: y + ry * scale, w: scale, h: scale, color)
                }
            }
            cx += (g.width + 1) * scale
        }
    }

    /// Renders text into its own canvas, sized to fit (including descenders).
    static func render(_ text: String, color: RGBA = LCD.ink, scale: Int = 1) -> PixelCanvas {
        let canvas = PixelCanvas(width: max(1, width(text) * scale), height: 7 * scale)
        draw(text, into: canvas, x: 0, y: 0, color: color, scale: scale)
        return canvas
    }

    // MARK: Bold digits matching the title screen's "HIGH SCORE:" lettering (PRPFONT11B)

    private static let boldDigits: [[String]] = [
        [".####.", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
        ["..##..", ".###..", "..##..", "..##..", "..##..", "..##..", ".####."],
        [".####.", "##..##", "....##", "...##.", "..##..", ".##...", "######"],
        [".####.", "##..##", "....##", "..###.", "....##", "##..##", ".####."],
        ["...##.", "..###.", ".####.", "##.##.", "######", "...##.", "...##."],
        ["######", "##....", "#####.", "....##", "....##", "##..##", ".####."],
        ["..###.", ".##...", "##....", "#####.", "##..##", "##..##", ".####."],
        ["######", "....##", "...##.", "..##..", "..##..", "..##..", "..##.."],
        [".####.", "##..##", "##..##", ".####.", "##..##", "##..##", ".####."],
        [".####.", "##..##", "##..##", ".#####", "....##", "...##.", ".###.."],
    ]

    static func drawBoldNumber(_ n: Int, into canvas: PixelCanvas, x: Int, y: Int, color: RGBA) {
        var cx = x
        for ch in String(n) {
            guard let d = ch.wholeNumberValue else {
                draw(String(ch), into: canvas, x: cx, y: y + 1, color: color, scale: 1)
                cx += 4
                continue
            }
            for (ry, row) in boldDigits[d].enumerated() {
                for (rx, c) in row.enumerated() where c == "#" { canvas.set(cx + rx, y + ry, color) }
            }
            cx += 7
        }
    }
}
