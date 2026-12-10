import Foundation

struct ScoreEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var level: Int
    var kills: Int
    var time: Int
    var date: Date
}

/// High scores kept on this device (UserDefaults), best first, capped at 100.
final class ScoreStore {
    private let key = "night-siege-scores-v1"
    private let defaults = UserDefaults.standard
    private(set) var entries: [ScoreEntry] = []

    init() {
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([ScoreEntry].self, from: data) {
            entries = Array(saved.sorted(by: ScoreStore.ranksHigher).prefix(100))
        }
    }

    /// Higher wave first, then more kills, then shorter survival time.
    static func ranksHigher(_ a: ScoreEntry, _ b: ScoreEntry) -> Bool {
        if a.level != b.level { return a.level > b.level }
        if a.kills != b.kills { return a.kills > b.kills }
        return a.time < b.time
    }

    func add(name: String, level: Int, kills: Int, time: Int) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20))
        guard !trimmed.isEmpty else { return }
        entries.append(ScoreEntry(name: trimmed, level: level, kills: kills, time: time, date: Date()))
        entries.sort(by: ScoreStore.ranksHigher)
        if entries.count > 100 { entries.removeLast(entries.count - 100) }
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: key)
        }
    }

    func top(_ count: Int) -> [ScoreEntry] {
        return Array(entries.prefix(count))
    }
}
