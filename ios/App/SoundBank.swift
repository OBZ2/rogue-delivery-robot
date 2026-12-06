import AVFoundation

/// Synthesized sound effects. No audio files; every sound is generated in code.
/// If the audio engine can't start, the bank goes silent instead of failing.
final class SoundBank {
    enum Name: String, CaseIterable {
        case breakTile, heat, fence, stun, delivered, deliveredClean, hot, tick, busted, timeUp
    }

    private static let rate = 22050.0
    private static let volume: Float = 0.6

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Name: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var lastPlayed: [Name: TimeInterval] = [:]
    private(set) var enabled = false
    var muted = false

    /// Minimum seconds between plays of the same sound (stops walking from spamming).
    private let cooldown: [Name: TimeInterval] = [.breakTile: 0.06, .heat: 0.1, .tick: 0.3]

    init() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: SoundBank.rate, channels: 1) else { return }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif

        for name in Name.allCases {
            if let buffer = SoundBank.makeBuffer(SoundBank.samples(for: name), format: format) {
                buffers[name] = buffer
            }
        }
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            node.volume = SoundBank.volume
            players.append(node)
        }
        do {
            try engine.start()
            enabled = true
        } catch {
            enabled = false
        }
    }

    func play(_ name: Name) {
        guard enabled, !muted, let buffer = buffers[name] else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now - (lastPlayed[name] ?? 0) < (cooldown[name] ?? 0) { return }
        lastPlayed[name] = now

        let node = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        node.stop()
        node.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        node.play()
    }

    // MARK: Synthesis

    private enum Wave { case sine, square, noise }

    /// One decaying tone. `slide` = Hz change over the tone's length.
    private static func tone(_ freq: Double, _ dur: Double, _ vol: Double = 0.5,
                             wave: Wave = .sine, slide: Double = 0) -> [Float] {
        let n = Int(rate * dur)
        var out = [Float](repeating: 0, count: n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            phase += 2 * .pi * (freq + slide * t) / rate
            let s: Double
            switch wave {
            case .sine: s = sin(phase)
            case .square: s = sin(phase) >= 0 ? 1 : -1
            case .noise: s = Double.random(in: -1...1)
            }
            out[i] = Float(vol * s * (1 - t))
        }
        return out
    }

    private static func seq(_ parts: [Float]...) -> [Float] { parts.flatMap { $0 } }

    /// Overlay two tones (sum, clipped).
    private static func mix(_ a: [Float], _ b: [Float]) -> [Float] {
        (0..<max(a.count, b.count)).map { i in
            let v = (i < a.count ? a[i] : 0) + (i < b.count ? b[i] : 0)
            return max(-1, min(1, v))
        }
    }

    private static func samples(for name: Name) -> [Float] {
        switch name {
        case .breakTile: return mix(tone(0, 0.09, 0.5, wave: .noise), tone(130, 0.1, 0.5))
        case .heat: return tone(240, 0.2, 0.3, wave: .square, slide: -140)
        case .fence: return mix(tone(0, 0.14, 0.6, wave: .noise), tone(90, 0.14, 0.5))
        case .stun: return mix(tone(210, 0.28, 0.35, wave: .square, slide: -130), tone(0, 0.06, 0.4, wave: .noise))
        case .delivered: return seq(tone(440, 0.09, 0.4), tone(523, 0.14, 0.4))
        case .deliveredClean: return seq(tone(523, 0.08, 0.4), tone(659, 0.08, 0.4), tone(784, 0.18, 0.45))
        case .hot: return seq(tone(600, 0.2, 0.3, wave: .square, slide: 300),
                              tone(900, 0.2, 0.3, wave: .square, slide: -300))
        case .tick: return tone(880, 0.06, 0.3, wave: .square)
        case .busted: return tone(420, 0.7, 0.45, wave: .square, slide: -340)
        case .timeUp: return seq(tone(784, 0.12, 0.4), tone(659, 0.12, 0.4), tone(523, 0.35, 0.45))
        }
    }

    private static func makeBuffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for (i, s) in samples.enumerated() { channel[i] = s }
        return buffer
    }
}
