import AudioToolbox
import AVFAudio
import Foundation

/// Mute and unmute sounds. They play as normal audio, so alert volume does not change them.
final class MuteSounds {
    private let mute = MuteSounds.player(notes: [660, 440])
    private let unmute = MuteSounds.player(notes: [440, 660])

    func play(muted: Bool) {
        let player = muted ? mute : unmute
        player?.currentTime = 0
        player?.play()
    }

    /// Two short, soft notes as a WAV file in memory.
    private static func player(notes: [Double]) -> AVAudioPlayer? {
        let rate = 44_100.0, noteLength = 0.075, tail = 0.12
        let count = Int((noteLength * Double(notes.count) + tail) * rate)
        var samples = [Double](repeating: 0, count: count)
        for (index, frequency) in notes.enumerated() {
            let start = Int(Double(index) * noteLength * rate)
            for i in start..<count {
                let t = Double(i - start) / rate
                let envelope = min(t / 0.004, 1) * exp(-t * 28)
                samples[i] += 0.28 * envelope * (sin(2 * .pi * frequency * t) + 0.25 * sin(4 * .pi * frequency * t))
            }
        }
        // Fade out the end, so it does not click.
        for i in 0..<441 { samples[count - 1 - i] *= Double(i) / 441 }

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let size = UInt32(count * 2)
        data.append(contentsOf: "RIFF".utf8); append(36 + size); data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16)); append(UInt16(1)); append(UInt16(1)); append(UInt32(rate)); append(UInt32(rate) * 2)
        append(UInt16(2)); append(UInt16(16)); data.append(contentsOf: "data".utf8); append(size)
        for sample in samples { append(Int16(max(-1, min(1, sample)) * 32_767)) }

        let player = try? AVAudioPlayer(data: data)
        player?.prepareToPlay()
        return player
    }
}

/// Turns the Mac's alert volume off during a call, which silences the macOS "failed" chime.
///
/// The chime starts about 2 ms after the press, so it cannot be silenced on its own.
/// The old volume is saved to UserDefaults, so a crash during a call can be undone at the next launch.
final class AlertSilencer {
    private static let key = "savedAlertVolume"
    private var saved: Float? {
        get { UserDefaults.standard.object(forKey: Self.key) as? Float }
        set { UserDefaults.standard.set(newValue, forKey: Self.key) }
    }

    func start() {
        guard saved == nil, let volume = Self.volume(), volume > 0 else { return }
        saved = volume
        Self.setVolume(0)
        log.notice("Alert volume off, was \(volume)")
    }

    func stop() {
        guard let volume = saved else { return }
        // If it is not zero, the user changed it during the call. Keep that.
        if Self.volume() == 0 { Self.setVolume(volume) }
        saved = nil
        log.notice("Alert volume restored")
    }

    /// Alert volume, 0 to 1. Apple does not document this property ID.
    private static let property: AudioServicesPropertyID = 0x7373_766C // 'ssvl'

    private static func volume() -> Float? {
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioServicesGetProperty(property, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func setVolume(_ volume: Float) {
        var value: Float32 = volume
        let status = AudioServicesSetProperty(property, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
        if status != noErr { log.error("Could not set the alert volume: \(status)") }
    }
}
