import Foundation

final class LibraryStore {
    static let shared = LibraryStore()

    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private let favoritesKey = "litetube.favorites"
    private let historyKey = "litetube.history"
    private let channelsKey = "litetube.channels"
    private let recentSearchesKey = "litetube.recent_searches"
    private let settingsKey = "litetube.settings"
    private let watchedAuthorsKey = "litetube.watched_authors"

    private let maxHistory = 100
    private let maxRecentSearches = 15

    private init() {}

    // MARK: - Settings

    var settings: AppSettings {
        get {
            guard let data = defaults.data(forKey: settingsKey),
                  let value = try? decoder.decode(AppSettings.self, from: data) else {
                return .default
            }
            return value
        }
        set {
            if let data = try? encoder.encode(newValue) {
                defaults.set(data, forKey: settingsKey)
            }
        }
    }

    // MARK: - Favorites

    var favorites: [VideoSummary] {
        get { load([VideoSummary].self, forKey: favoritesKey) ?? [] }
        set { save(newValue, forKey: favoritesKey) }
    }

    func isFavorite(_ videoId: String) -> Bool {
        return favorites.contains { $0.videoId == videoId }
    }

    func toggleFavorite(_ video: VideoSummary) -> Bool {
        var list = favorites
        if let idx = list.firstIndex(where: { $0.videoId == video.videoId }) {
            list.remove(at: idx)
            favorites = list
            return false
        } else {
            list.insert(video, at: 0)
            favorites = list
            return true
        }
    }

    func removeFavorite(at index: Int) {
        var list = favorites
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        favorites = list
    }

    // MARK: - History

    var history: [VideoSummary] {
        get { load([VideoSummary].self, forKey: historyKey) ?? [] }
        set { save(newValue, forKey: historyKey) }
    }

    func addToHistory(_ video: VideoSummary) {
        var list = history
        list.removeAll { $0.videoId == video.videoId }
        list.insert(video, at: 0)
        if list.count > maxHistory {
            list = Array(list.prefix(maxHistory))
        }
        history = list

        if let author = video.author, !author.isEmpty {
            var counts = defaults.dictionary(forKey: watchedAuthorsKey) as? [String: Int] ?? [:]
            counts[author] = (counts[author] ?? 0) + 1
            defaults.set(counts, forKey: watchedAuthorsKey)
        }
    }

    func personalizedSeedQueries() -> [String] {
        var queries: [String] = []
        // 1. User's explicitly chosen topics
        for topic in settings.favoriteTopics {
            queries.append("\(topic) việt nam mới nhất")
        }
        // 2. Top watched creators from local history
        let counts = defaults.dictionary(forKey: watchedAuthorsKey) as? [String: Int] ?? [:]
        let topAuthors = counts.sorted { $0.value > $1.value }.prefix(3).map { $0.key }
        queries.append(contentsOf: topAuthors)
        // 3. Recent search queries
        queries.append(contentsOf: recentSearches.prefix(3))
        if queries.isEmpty {
            queries = ["nhạc trẻ việt nam hot", "giải trí việt nam mới nhất", "vlog hay việt nam"]
        }
        return queries
    }

    func removeHistory(at index: Int) {
        var list = history
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        history = list
    }

    func clearHistory() {
        defaults.removeObject(forKey: historyKey)
    }

    // MARK: - Channels

    var channels: [SavedChannel] {
        get { load([SavedChannel].self, forKey: channelsKey) ?? [] }
        set { save(newValue, forKey: channelsKey) }
    }

    func isChannelSaved(_ authorId: String) -> Bool {
        return channels.contains { $0.authorId == authorId }
    }

    func toggleChannel(authorId: String, author: String) -> Bool {
        var list = channels
        if let idx = list.firstIndex(where: { $0.authorId == authorId }) {
            list.remove(at: idx)
            channels = list
            return false
        } else {
            list.insert(SavedChannel(authorId: authorId, author: author), at: 0)
            channels = list
            return true
        }
    }

    func removeChannel(at index: Int) {
        var list = channels
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        channels = list
    }

    /// Imports Google Takeout `subscriptions.csv` (Channel Id, Channel Url, Channel Title).
    /// Returns the count of newly added channels.
    func importSubscriptionsCSV(_ csvText: String) -> Int {
        var existing = channels
        var existingIds = Set(existing.map { $0.authorId })
        var added = 0

        let lines = csvText.components(separatedBy: CharacterSet.newlines)
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let cols = parseCSVRow(line)
            guard cols.count >= 3 else { continue }
            let channelId = cols[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let channelTitle = cols[2].trimmingCharacters(in: .whitespacesAndNewlines)
            // Skip header row or invalid IDs (YouTube channel IDs start with "UC").
            guard channelId.hasPrefix("UC"), channelId.count >= 16, !channelTitle.isEmpty else { continue }
            if !existingIds.contains(channelId) {
                existingIds.insert(channelId)
                existing.append(SavedChannel(authorId: channelId, author: channelTitle))
                added += 1
            }
        }

        if added > 0 {
            channels = existing
        }
        return added
    }

    private func parseCSVRow(_ line: String) -> [String] {
        var result: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(line)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == "\"" {
                if inQuotes && i + 1 < chars.count && chars[i + 1] == "\"" {
                    field.append("\"")
                    i += 1
                } else {
                    inQuotes.toggle()
                }
            } else if ch == "," && !inQuotes {
                result.append(field)
                field = ""
            } else {
                field.append(ch)
            }
            i += 1
        }
        result.append(field)
        return result
    }

    // MARK: - Recent Searches

    var recentSearches: [String] {
        get { defaults.stringArray(forKey: recentSearchesKey) ?? [] }
        set { defaults.set(newValue, forKey: recentSearchesKey) }
    }

    func addRecentSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = recentSearches
        list.removeAll { $0.lowercased() == trimmed.lowercased() }
        list.insert(trimmed, at: 0)
        if list.count > maxRecentSearches {
            list = Array(list.prefix(maxRecentSearches))
        }
        recentSearches = list
    }

    func removeRecentSearch(at index: Int) {
        var list = recentSearches
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        recentSearches = list
    }

    // MARK: - Helpers

    private func load<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    private func save<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? encoder.encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}

/// Lightweight disk cache for instant 0ms feed startup (stale-while-revalidate).
final class FeedCache {
    static let shared = FeedCache()
    private let fm = FileManager.default
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let folderURL: URL

    private init() {
        let base = fm.urls(for: .cachesDirectory, in: .userDomainMask).first!
        folderURL = base.appendingPathComponent("litetube_feeds", isDirectory: true)
        try? fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }

    private func fileURL(for key: String) -> URL {
        let safe = key.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
        return folderURL.appendingPathComponent("\(safe).json")
    }

    func load(key: String) -> [VideoSummary]? {
        let url = fileURL(for: key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode([VideoSummary].self, from: data)
    }

    func save(_ videos: [VideoSummary], key: String) {
        let trimmed = Array(videos.prefix(40))
        if let data = try? encoder.encode(trimmed) {
            try? data.write(to: fileURL(for: key), options: .atomic)
        }
    }

    func clear() {
        try? fm.removeItem(at: folderURL)
        try? fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }
}
