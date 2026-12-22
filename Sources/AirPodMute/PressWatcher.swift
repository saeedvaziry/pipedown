import Foundation
import os

let log = Logger(subsystem: "com.saeed.airpodmute", category: "app")

/// Detects AirPods mute presses that the app using the microphone could not handle.
///
/// macOS offers each press to the app that is recording. If that app has no mute support,
/// `audioaccessoryd` logs an error and drops the press. There is no public API for this,
/// so this class follows the system log for that one message.
///
/// Opening the microphone here to receive the press directly does not work: when two apps
/// record at the same time, macOS gives the press to neither. See `BannerBlocker`.
final class PressWatcher {
    static let message = "Mute Control: toggleInputMute returned with error"
    static let systemPredicate = #"process == "audioaccessoryd" AND eventMessage BEGINSWITH "\#(message)""#

    private let predicate: String
    private let onPress: () -> Void
    private var process: Process?
    private var buffer = Data()

    /// `onPress` is called on the main queue.
    init(predicate: String = PressWatcher.systemPredicate, onPress: @escaping () -> Void) {
        self.predicate = predicate
        self.onPress = onPress
    }

    var isRunning: Bool { process?.isRunning ?? false }

    /// Does nothing if already running. Starts again if the log process ended.
    func start() {
        if isRunning { return }
        stop()
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = ["stream", "--style", "ndjson", "--predicate", predicate]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        pipe.fileHandleForReading.readabilityHandler = { [weak self, weak process] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async {
                guard let self, let process, process === self.process else { return }
                self.receive(data)
            }
        }
        do {
            try process.run()
            self.process = process
            log.notice("Watching for presses")
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            log.error("Could not start the log stream: \(error.localizedDescription, privacy: .public)")
        }
    }

    func stop() {
        guard let process else { return }
        if process.isRunning { process.terminate() }
        self.process = nil
        buffer.removeAll()
        log.notice("Stopped watching")
    }

    private func receive(_ data: Data) {
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = Data(buffer[buffer.startIndex..<newline])
            buffer.removeSubrange(buffer.startIndex...newline)
            // The first line of output repeats the predicate and is not JSON.
            guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let text = event["eventMessage"] as? String, text.hasPrefix(Self.message) else { continue }
            log.notice("Press received")
            onPress()
        }
    }
}
