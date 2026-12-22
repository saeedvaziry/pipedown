import CoreAudio
import Foundation

/// Thin wrappers over the CoreAudio property API.
enum HAL {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static let input = kAudioObjectPropertyScopeInput

    static func address(
        _ selector: AudioObjectPropertySelector,
        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func ids(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> [AudioObjectID] {
        var address = address
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        let stride = MemoryLayout<AudioObjectID>.size
        var result = [AudioObjectID](repeating: 0, count: Int(size) / stride)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr else { return [] }
        return Array(result.prefix(Int(size) / stride))
    }

    static func get<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ initial: T) -> T? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    @discardableResult
    static func set<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var address = address
        var value = value
        return AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }

    static func isSettable(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        guard AudioObjectHasProperty(object, &address) else { return false }
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(object, &address, &settable) == noErr && settable.boolValue
    }

    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}

struct InputDevice {
    let id: AudioObjectID
    let uid: String
    let name: String

    init?(_ id: AudioObjectID) {
        guard id != kAudioObjectUnknown,
              !HAL.ids(id, HAL.address(kAudioDevicePropertyStreams, HAL.input)).isEmpty,
              let uid = HAL.string(id, kAudioDevicePropertyDeviceUID) else { return nil }
        self.id = id
        self.uid = uid
        self.name = HAL.string(id, kAudioObjectPropertyName) ?? "Microphone"
    }

    static func all() -> [InputDevice] {
        HAL.ids(HAL.system, HAL.address(kAudioHardwarePropertyDevices))
            .filter {
                HAL.get($0, HAL.address(kAudioDevicePropertyTransportType), UInt32(0)) != kAudioDeviceTransportTypeAggregate
            }
            .compactMap(InputDevice.init)
    }

    static func current() -> InputDevice? {
        HAL.get(HAL.system, HAL.address(kAudioHardwarePropertyDefaultInputDevice), AudioObjectID(0)).flatMap(InputDevice.init)
    }
}

enum MicUsage {
    /// Processes that listen all the time and are not a call.
    private static let ignored: Set<String> = ["com.apple.CoreSpeech", "com.apple.corespeechd"]

    /// Names of the other processes that are reading a microphone now.
    static func otherApps() -> [String] {
        HAL.ids(HAL.system, HAL.address(kAudioHardwarePropertyProcessObjectList)).compactMap { process in
            guard HAL.get(process, HAL.address(kAudioProcessPropertyIsRunningInput), UInt32(0)) == 1,
                  let pid = HAL.get(process, HAL.address(kAudioProcessPropertyPID), pid_t(0)),
                  pid != getpid() else { return nil }
            let bundle = HAL.string(process, kAudioProcessPropertyBundleID) ?? ""
            if ignored.contains(bundle) { return nil }
            return bundle.isEmpty ? "pid \(pid)" : bundle
        }
    }
}
