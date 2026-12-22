import AVFAudio
import CoreAudio
import Foundation

/// Stops the macOS banner "Cannot Control Mic with AirPods".
///
/// The banner names the one app that is recording. When a second app records too, macOS
/// rejects the press without a banner, and still logs the error that `PressWatcher` needs.
/// So this opens the default microphone during a call. The audio is ignored.
final class BannerBlocker {
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProc: AudioDeviceIOProcID?

    static var isAllowed: Bool { AVAudioApplication.shared.recordPermission == .granted }

    static func requestPermission() {
        guard AVAudioApplication.shared.recordPermission == .undetermined else { return }
        AVAudioApplication.requestRecordPermission { granted in
            log.notice("Microphone permission: \(granted)")
        }
    }

    /// Does nothing if already running on the current input device.
    func start() {
        guard Self.isAllowed, let device = InputDevice.current() else { return stop() }
        if ioProc != nil, device.id == deviceID { return }
        stop()
        var newProc: AudioDeviceIOProcID?
        guard AudioDeviceCreateIOProcIDWithBlock(&newProc, device.id, nil, { _, _, _, _, _ in }) == noErr,
              let newProc else { return log.error("Could not open the microphone") }
        guard AudioDeviceStart(device.id, newProc) == noErr else {
            AudioDeviceDestroyIOProcID(device.id, newProc)
            return log.error("Could not start the microphone")
        }
        deviceID = device.id
        ioProc = newProc
        log.notice("Banner blocker on")
    }

    func stop() {
        guard let ioProc else { return }
        AudioDeviceStop(deviceID, ioProc)
        AudioDeviceDestroyIOProcID(deviceID, ioProc)
        self.ioProc = nil
        log.notice("Banner blocker off")
    }
}
