import CoreAudio
import Foundation

/// Mutes every input device at the hardware (HAL) level, so all apps get silence.
///
/// What was changed is saved to UserDefaults, so a crash while muted
/// can be undone at the next launch.
final class InputMuter: @unchecked Sendable {
    private let lock = NSLock()
    private let defaults = UserDefaults.standard
    private var muted = false
    /// UIDs of devices whose mute switch this app turned on.
    private var mutedUIDs: Set<String>
    /// Original volumes of devices that have no mute switch: UID → element → volume.
    private var volumes: [String: [String: Float]]

    init() {
        mutedUIDs = Set(defaults.stringArray(forKey: "mutedUIDs") ?? [])
        volumes = defaults.dictionary(forKey: "savedVolumes") as? [String: [String: Float]] ?? [:]
    }

    var isMuted: Bool { lock.withLock { muted } }

    /// Returns true if the current input device ended up in the requested state.
    @discardableResult
    func set(_ mute: Bool) -> Bool {
        lock.withLock {
            muted = mute
            return apply()
        }
    }

    /// Re-applies the state. Covers devices that were connected later or changed by another app.
    func refresh() {
        lock.withLock {
            if muted || !mutedUIDs.isEmpty || !volumes.isEmpty { apply() }
        }
    }

    @discardableResult
    private func apply() -> Bool {
        let devices = InputDevice.all()
        let current = InputDevice.current()
        for device in devices {
            if muted { silence(device) } else { restore(device, force: device.uid == current?.uid) }
        }
        defaults.set(mutedUIDs.sorted(), forKey: "mutedUIDs")
        defaults.set(volumes, forKey: "savedVolumes")
        guard let current else { return false }
        return Self.isSilent(current) == muted
    }

    private static let muteAddress = HAL.address(kAudioDevicePropertyMute, HAL.input)

    private static func volumeElements(_ device: InputDevice) -> [UInt32] {
        (0...8).filter { HAL.isSettable(device.id, HAL.address(kAudioDevicePropertyVolumeScalar, HAL.input, $0)) }
    }

    private static func volume(_ device: InputDevice, _ element: UInt32) -> Float? {
        HAL.get(device.id, HAL.address(kAudioDevicePropertyVolumeScalar, HAL.input, element), Float(0))
    }

    static func isSilent(_ device: InputDevice) -> Bool {
        if HAL.get(device.id, muteAddress, UInt32(0)) == 1 { return true }
        let elements = volumeElements(device)
        return !elements.isEmpty && elements.allSatisfy { volume(device, $0) == 0 }
    }

    private func silence(_ device: InputDevice) {
        if Self.isSilent(device) { return }
        if HAL.isSettable(device.id, Self.muteAddress),
           HAL.set(device.id, Self.muteAddress, UInt32(1)),
           HAL.get(device.id, Self.muteAddress, UInt32(0)) == 1 {
            mutedUIDs.insert(device.uid)
            return
        }
        // No working mute switch: set the input volume to zero instead.
        var saved = volumes[device.uid] ?? [:]
        for element in Self.volumeElements(device) {
            if let value = Self.volume(device, element), value > 0 { saved[String(element)] = value }
            HAL.set(device.id, HAL.address(kAudioDevicePropertyVolumeScalar, HAL.input, element), Float(0))
        }
        if !saved.isEmpty { volumes[device.uid] = saved }
    }

    /// `force` also clears a mute that something else set, so "unmuted" is true for the mic in use.
    private func restore(_ device: InputDevice, force: Bool) {
        if force || mutedUIDs.contains(device.uid) {
            if HAL.isSettable(device.id, Self.muteAddress) { HAL.set(device.id, Self.muteAddress, UInt32(0)) }
            mutedUIDs.remove(device.uid)
        }
        if let saved = volumes.removeValue(forKey: device.uid) {
            for (element, value) in saved {
                guard let element = UInt32(element) else { continue }
                HAL.set(device.id, HAL.address(kAudioDevicePropertyVolumeScalar, HAL.input, element), value)
            }
        }
    }
}
