import Foundation

/// PrefRec from G0.H (hasSound, highScore), kept in UserDefaults instead of AVPREF.
enum Prefs {
    private static let defaults = UserDefaults.standard

    static var hasSound: Bool {
        get { defaults.object(forKey: "hasSound") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "hasSound") }
    }

    static var highScore: Int {
        get { defaults.integer(forKey: "highScore") }
        set { defaults.set(newValue, forKey: "highScore") }
    }

    static func record(score: Int) {
        if score > highScore { highScore = score }
    }
}
