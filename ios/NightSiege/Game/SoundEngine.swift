import AVFoundation

/// Synthesized sound, ported from the prototype's Web Audio tones. No audio files:
/// up to 12 short oscillator voices are mixed in a single AVAudioSourceNode.
final class SoundEngine {
    enum Wave {
        case sine, triangle, square, sawtooth
    }

    private struct Voice {
        var active = false
        var wave: Wave = .sine
        var phase = 0.0
        var startFrequency = 440.0
        var endFrequency = 440.0
        var duration = 0.1
        var elapsed = 0.0
        var volume = 0.1
        var pan = 0.0
        var rotor = false
    }

    private static let mutedKey = "night-siege-muted"
    private static let masterGain: Float = 0.3

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private var voices = [Voice](repeating: Voice(), count: 12)
    private let lock = NSLock()
    private var sampleRate = 44_100.0

    // The audio session and engine are only touched on this queue: starting them
    // can block for a moment, and that must not happen on the main thread.
    private let queue = DispatchQueue(label: "night-siege.audio")

    // Main-thread state.
    private var suspended = false
    private var starting = false
    private var waiting: [() -> Void] = []
    private(set) var isReady = false
    private(set) var muted: Bool

    init() {
        muted = UserDefaults.standard.bool(forKey: SoundEngine.mutedKey)
    }

    func setMuted(_ value: Bool) {
        muted = value
        UserDefaults.standard.set(value, forKey: SoundEngine.mutedKey)
        let volume: Float = value ? 0 : SoundEngine.masterGain
        queue.async { [weak self] in
            guard let self = self, self.source != nil else { return }
            self.engine.mainMixerNode.outputVolume = volume
        }
        if !value { prepare() }
    }

    /// Starts the audio engine if needed. Safe to call repeatedly. `completion`
    /// runs on the main thread once the engine has started (or failed to).
    func prepare(then completion: (() -> Void)? = nil) {
        if muted || suspended || isReady {
            completion?()
            return
        }
        if let completion = completion { waiting.append(completion) }
        guard !starting else { return }
        starting = true
        let volume: Float = SoundEngine.masterGain
        queue.async { [weak self] in
            guard let self = self else { return }
            var started = false
            do {
                let session = AVAudioSession.sharedInstance()
                // Playback (not ambient) so the game is audible with the Silent switch on,
                // matching the prototype; mixing keeps the player's own music running.
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try session.setActive(true)
                if self.source == nil { self.build(volume: volume) }
                if !self.engine.isRunning { try self.engine.start() }
                started = self.engine.isRunning
            } catch {
                // The game stays playable without sound.
            }
            DispatchQueue.main.async {
                self.starting = false
                self.isReady = started && !self.suspended && !self.muted
                if self.suspended {
                    self.queue.async { self.engine.pause() }
                }
                let callbacks = self.waiting
                self.waiting.removeAll()
                callbacks.forEach { $0() }
            }
        }
    }

    func suspend() {
        suspended = true
        isReady = false
        queue.async { [weak self] in
            self?.engine.pause()
        }
        lock.lock()
        for index in voices.indices { voices[index].active = false }
        lock.unlock()
    }

    func resume() {
        suspended = false
        prepare()
    }

    func play(_ event: SoundEvent) {
        guard !muted, isReady else { return }
        switch event {
        case .shot:
            tone(160, 0.09, .sawtooth, 0.28, end: 45)
        case .hit:
            tone(230, 0.08, .triangle, 0.25, end: 70)
        case .armor:
            tone(720, 0.13, .square, 0.09, end: 310)
        case .breach:
            tone(100, 0.45, .sawtooth, 0.32, end: 28)
        case .warning(let pan):
            tone(680, 0.12, .triangle, 0.25, pan: pan, end: 420)
        case .drone(let pan, let strength):
            // Two detuned motors beat together under a higher propeller whine.
            tone(145, 0.34, .sawtooth, 0.10 * strength, pan: pan, end: 145, rotor: true)
            tone(153, 0.34, .sawtooth, 0.08 * strength, pan: pan, end: 153, rotor: true)
            tone(580, 0.34, .triangle, 0.045 * strength, pan: pan, end: 565, rotor: true)
        case .clear:
            tone(440, 0.3, .sine, 0.16, end: 440)
            tone(660, 0.4, .sine, 0.12, end: 660)
        case .upgrade:
            tone(500, 0.2, .sine, 0.14, end: 900)
        }
    }

    // MARK: - Synthesis

    /// Runs on the audio queue.
    private func build(volume: Float) {
        let outputRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        sampleRate = outputRate > 0 ? outputRate : 44_100
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return }
        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard buffers.count >= 2,
                  let leftRaw = buffers[0].mData,
                  let rightRaw = buffers[1].mData else { return noErr }
            let left = leftRaw.assumingMemoryBound(to: Float.self)
            let right = rightRaw.assumingMemoryBound(to: Float.self)
            let frames = Int(frameCount)
            for frame in 0..<frames {
                left[frame] = 0
                right[frame] = 0
            }
            self?.render(left: left, right: right, frames: frames)
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = volume
        source = node
    }

    private func tone(_ frequency: Double, _ duration: Double, _ wave: Wave, _ volume: Double,
                      pan: Double = 0, end: Double, rotor: Bool = false) {
        lock.lock()
        defer { lock.unlock() }
        guard let slot = voices.firstIndex(where: { !$0.active }) else { return }
        var voice = Voice()
        voice.active = true
        voice.wave = wave
        voice.startFrequency = frequency
        voice.endFrequency = max(1, end)
        voice.duration = duration
        voice.volume = max(0.0011, volume)
        voice.pan = max(-1, min(1, pan))
        voice.rotor = rotor
        voices[slot] = voice
    }

    private func render(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        lock.lock()
        defer { lock.unlock() }
        let step = 1.0 / sampleRate
        for index in voices.indices where voices[index].active {
            var voice = voices[index]
            let angle = (voice.pan + 1) * Double.pi / 4
            let leftGain = Float(cos(angle))
            let rightGain = Float(sin(angle))
            let ratio = voice.endFrequency / voice.startFrequency
            for frame in 0..<frames {
                if voice.elapsed >= voice.duration {
                    voice.active = false
                    break
                }
                let progress = voice.elapsed / voice.duration
                let frequency = voice.startFrequency * pow(ratio, progress)
                voice.phase += frequency * step
                if voice.phase >= 1 { voice.phase -= 1 }

                let sample: Double
                switch voice.wave {
                case .sine: sample = sin(voice.phase * 2 * Double.pi)
                case .triangle: sample = 4 * abs(voice.phase - 0.5) - 1
                case .square: sample = voice.phase < 0.5 ? 1 : -1
                case .sawtooth: sample = 2 * voice.phase - 1
                }

                let output = Float(sample * SoundEngine.envelope(voice))
                left[frame] += output * leftGain
                right[frame] += output * rightGain
                voice.elapsed += step
            }
            voices[index] = voice
        }
    }

    private static func envelope(_ voice: Voice) -> Double {
        let time = voice.elapsed
        let duration = voice.duration
        if voice.rotor {
            // Soft attack, 40 Hz blade-pass pulses, short release.
            let attack = min(1, time / 0.025)
            let pulse = 0.775 + 0.225 * cos(2 * Double.pi * time / 0.025)
            let release = time > duration - 0.06 ? max(0, (duration - time) / 0.06) : 1
            return voice.volume * attack * pulse * release
        }
        // Exponential decay from full volume to near silence, as in the prototype.
        return voice.volume * pow(0.001 / voice.volume, time / duration)
    }
}
