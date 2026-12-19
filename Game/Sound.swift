import AVFoundation
import UIKit

/// Square-wave beeper imitating the Avigo's piezo Buzzer(tone, delay) and PenBeep,
/// plus haptics for the touches the original never had.
final class Sound {
    static let shared = Sound()

    var enabled = Prefs.hasSound

    private struct Note { var freq: Double; var samples: Int; var volume: Float }

    private let engine = AVAudioEngine()
    private var sampleRate = 44_100.0
    private let lock = NSLock()
    private var queue: [Note] = []
    private var phase = 0.0
    private var position = 0
    private var started = false

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notify = UINotificationFeedbackGenerator()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        if sampleRate <= 0 { sampleRate = 44_100 }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        let node = AVAudioSourceNode(format: format) { [unowned self] _, _, frameCount, abl in
            let out = UnsafeMutableAudioBufferListPointer(abl)[0]
            let buf = out.mData!.assumingMemoryBound(to: Float.self)
            let n = Int(frameCount)
            guard self.lock.try() else {
                for i in 0..<n { buf[i] = 0 }
                return noErr
            }
            for i in 0..<n {
                guard let note = self.queue.first else { buf[i] = 0; continue }
                // short fade at each end so the square wave doesn't click
                let fade = min(1, Float(min(self.position, note.samples - self.position)) / 80)
                buf[i] = (self.phase < 0.5 ? note.volume : -note.volume) * fade
                self.phase += note.freq / self.sampleRate
                if self.phase >= 1 { self.phase -= 1 }
                self.position += 1
                if self.position >= note.samples {
                    self.position = 0
                    self.queue.removeFirst()
                }
            }
            self.lock.unlock()
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 1
        start()
    }

    func start() {
        guard !started else { return }
        do {
            try engine.start()
            started = true
        } catch {
            started = false
        }
    }

    func stop() {
        engine.pause()
        started = false
    }

    /// Avigo buzzer tones 1-7 mapped onto a C-major scale.
    private func freq(forTone tone: Int) -> Double {
        let scale = [523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 987.77]
        return scale[max(0, min(scale.count - 1, tone - 1))]
    }

    private func enqueue(_ notes: [(Double, Double)], volume: Float = 0.18, replace: Bool = false) {
        guard enabled else { return }
        start()
        lock.lock()
        if replace { queue.removeAll(); position = 0 }
        // Don't let a backlog build up when lots happens at once.
        let pending = queue.reduce(0) { $0 + $1.samples }
        if pending < Int(sampleRate * 0.25) {
            for (f, secs) in notes {
                queue.append(Note(freq: f, samples: Int(secs * sampleRate), volume: volume))
            }
        }
        lock.unlock()
    }

    // MARK: Game sounds

    func penBeep() { enqueue([(2200, 0.012)], volume: 0.08) }

    func typeClick() { enqueue([(1800, 0.008)], volume: 0.05) }

    func niceTone() { enqueue([(freq(forTone: G0.niceTone) * 2, 0.06)]) }

    func badTone() { enqueue([(freq(forTone: G0.badTone) / 2, 0.14)], volume: 0.2) }

    /// `for(tone=1;tone<8;tone++) Buzzer(tone,TONE_DELAY)` at the start of each level.
    func levelFanfare() {
        enqueue((1...7).map { (freq(forTone: $0), 0.07) }, replace: true)
    }

    func gameOverTone() {
        enqueue([(freq(forTone: 5) / 2, 0.15), (freq(forTone: 3) / 2, 0.15), (freq(forTone: 1) / 2, 0.35)],
                volume: 0.2, replace: true)
    }

    // MARK: Haptics (always on; they're silent)

    func hapticDetonate() { light.impactOccurred(intensity: 0.7) }
    func hapticKill() { rigid.impactOccurred(intensity: 0.5) }
    func hapticCityHit() { heavy.impactOccurred() }
    func hapticGameOver() { notify.notificationOccurred(.error) }
    func hapticTap() { light.impactOccurred(intensity: 0.4) }
}
