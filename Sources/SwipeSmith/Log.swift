// Portions adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
import Foundation

/// Optional debug log, enabled with `--debug` or `defaults write com.cuizhe.swipesmith debug -bool true`.
enum Log {
    static var enabled = CommandLine.arguments.contains("--debug")
        || UserDefaults.standard.bool(forKey: "debug")
    static var url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/SwipeSmith.log")
    private static let queue = DispatchQueue(label: "com.cuizhe.swipesmith.log")

    static func write(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        let line = "\(Date()) \(message())\n"
        let url = url
        queue.async {
            if let handle = try? FileHandle(forWritingTo: url) {
                handle.seekToEndOfFile()
                handle.write(Data(line.utf8))
                try? handle.close()
            } else {
                try? Data(line.utf8).write(to: url)
            }
        }
    }
}
