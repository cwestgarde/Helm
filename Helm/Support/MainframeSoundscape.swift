import AVFoundation

/// Synthesized mainframe power-on sounds — no bundled assets required.
@MainActor
final class MainframeSoundscape {
    static let shared = MainframeSoundscape()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100
    private var isPrepared = false

    private init() {}

    func playBootSequence() {
        prepareIfNeeded()
        guard !player.isPlaying else { return }
        player.stop()
        player.reset()
        do {
            if !engine.isRunning { try engine.start() }
            player.play()
            scheduleBootTimeline()
        } catch {
            // Silent fail — visuals still run
        }
    }

    func stop() {
        player.stop()
        if engine.isRunning { engine.stop() }
    }

    private func prepareIfNeeded() {
        guard !isPrepared else { return }
        engine.attach(player)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.85
        isPrepared = true
    }

    private func scheduleBootTimeline() {
        // Power hum + spin-up
        queue(buffer: tone(freq: 55, duration: 1.4, amp: 0.22), at: 0)
        queue(buffer: tone(freq: 90, duration: 1.0, amp: 0.14), at: 0.08)
        queue(buffer: tone(freq: 140, duration: 0.7, amp: 0.10), at: 0.18)

        // Obnoxious status beeps
        for (i, f) in [220.0, 330.0, 440.0, 554.0, 660.0, 880.0].enumerated() {
            queue(buffer: beep(freq: f, duration: 0.06, amp: 0.18), at: 0.45 + Double(i) * 0.07)
        }

        // Static burst — "handshake"
        queue(buffer: noise(duration: 0.18, amp: 0.12), at: 1.1)
        queue(buffer: noise(duration: 0.08, amp: 0.08), at: 1.35)

        // Matrix cascade chirps
        for i in 0..<24 {
            let f = 400.0 + Double(i) * 37.0
            queue(buffer: beep(freq: f, duration: 0.025, amp: 0.06), at: 1.5 + Double(i) * 0.04)
        }

        // Final "systems online" chord
        queue(buffer: tone(freq: 196, duration: 0.5, amp: 0.16), at: 3.2)
        queue(buffer: tone(freq: 392, duration: 0.5, amp: 0.12), at: 3.25)
        queue(buffer: tone(freq: 784, duration: 0.9, amp: 0.20), at: 3.3)

        // Power-down whoosh into app
        queue(buffer: sweep(start: 900, end: 80, duration: 0.55, amp: 0.14), at: 4.6)
    }

    private func queue(buffer: AVAudioPCMBuffer?, at seconds: Double) {
        guard let buffer else { return }
        let sampleTime = AVAudioFramePosition(seconds * sampleRate)
        let when = AVAudioTime(sampleTime: sampleTime, atRate: sampleRate)
        player.scheduleBuffer(buffer, at: when, options: [])
    }

    private func tone(freq: Double, duration: Double, amp: Float) -> AVAudioPCMBuffer? {
        makeBuffer(duration: duration) { t, d in
            let env = envelope(t, d, attack: 0.02, release: 0.12)
            return amp * Float(sin(2 * .pi * freq * t)) * env
        }
    }

    private func beep(freq: Double, duration: Double, amp: Float) -> AVAudioPCMBuffer? {
        makeBuffer(duration: duration) { t, d in
            let env = envelope(t, d, attack: 0.002, release: 0.04)
            return amp * Float(sin(2 * .pi * freq * t)) * env
        }
    }

    private func sweep(start: Double, end: Double, duration: Double, amp: Float) -> AVAudioPCMBuffer? {
        makeBuffer(duration: duration) { t, d in
            let progress = t / d
            let freq = start + (end - start) * progress
            let env = envelope(t, d, attack: 0.01, release: 0.2)
            return amp * Float(sin(2 * .pi * freq * t)) * env
        }
    }

    private func noise(duration: Double, amp: Float) -> AVAudioPCMBuffer? {
        makeBuffer(duration: duration) { t, d in
            let env = envelope(t, d, attack: 0.005, release: 0.06)
            return amp * Float.random(in: -1...1) * env
        }
    }

    private func envelope(_ t: Double, _ duration: Double, attack: Double, release: Double) -> Float {
        if t < attack { return Float(t / attack) }
        if t > duration - release { return Float((duration - t) / release) }
        return 1
    }

    private func makeBuffer(duration: Double,
                          sample: (Double, Double) -> Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buffer.frameLength = frames
        guard let ptr = buffer.floatChannelData?[0] else { return nil }
        let d = duration
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            ptr[i] = sample(t, d)
        }
        return buffer
    }
}
