// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import Foundation

/// Optional debug log, enabled with `--debug` or `defaults write com.cuizhe.swipesmith debug -bool true`.
enum Log {
    static var enabled = CommandLine.arguments.contains("--debug")
        || UserDefaults.standard.bool(forKey: Preferences.debugKey)
    static var url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/SwipeSmith.log")
    private static let queue = DispatchQueue(label: "com.cuizhe.swipesmith.log")
    private static let fileManager = FileManager.default
    /// Rotate to `<log>.1` once the current file would exceed this size, so a forgotten debug
    /// flag cannot grow the log without bound.
    static let maxBytes: Int64 = 1_000_000

    static func write(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        let line = "\(Date()) \(message())\n"
        let url = url
        queue.async {
            let data = Data(line.utf8)
            if let attributes = try? fileManager.attributesOfItem(atPath: url.path),
               let size = attributes[.size] as? NSNumber,
               size.int64Value + Int64(data.count) > maxBytes {
                let backup = url.appendingPathExtension("1")
                try? fileManager.removeItem(at: backup)
                try? fileManager.moveItem(at: url, to: backup)
            }
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? data.write(to: url)
            }
        }
    }
}
