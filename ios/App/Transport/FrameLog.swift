import Foundation

/// In-memory log. Frame dumps are paced to one per direction and data id per
/// second, with the number skipped reported on the next line.
final class FrameLog: ObservableObject {
    enum Level: Int, CaseIterable {
        case debug, info, warn, error
        var name: String { ["DEBUG", "INFO", "WARN", "ERROR"][rawValue] }
    }

    struct Entry: Identifiable {
        let id: Int
        let level: Level
        let text: String
    }

    @Published private(set) var entries: [Entry] = []
    /// Not published: it changes with every frame. The Log tab reads it when a
    /// new entry redraws the list.
    private(set) var frameCount = 0
    private var nextID = 0
    private var pacing: [String: (last: Date, skipped: Int)] = [:]
    private let limit = 1000
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    var text: String { entries.map(\.text).joined(separator: "\n") }

    func info(_ message: String) { append(message, .info, at: Date()) }
    func warn(_ message: String) { append(message, .warn, at: Date()) }
    func error(_ message: String) { append(message, .error, at: Date()) }
    func clear() { entries = [] }

    func frame(_ direction: String, _ bytes: [UInt8]) {
        frameCount += 1
        let now = Date()
        let key = "\(direction)\(bytes.count > 1 ? Int(bytes[1]) : -1)"
        var skipped = 0
        if let p = pacing[key] {
            if now.timeIntervalSince(p.last) < 1 {
                pacing[key] = (p.last, p.skipped + 1)
                return
            }
            skipped = p.skipped
        }
        pacing[key] = (now, 0)
        let hex = bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
        append("\(direction) \(hex)" + (skipped > 0 ? " (+\(skipped) more)" : ""), .debug, at: now)
    }

    private func append(_ message: String, _ level: Level, at date: Date) {
        entries.append(Entry(
            id: nextID, level: level,
            text: "\(formatter.string(from: date)) \(level.name.prefix(1)) \(message)"
        ))
        nextID += 1
        if entries.count > limit { entries.removeFirst(entries.count - limit) }
    }
}
