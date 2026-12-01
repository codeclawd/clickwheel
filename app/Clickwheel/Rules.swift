import Foundation

// Pure rules ported from the Cavelock (Hideout) client so they can be tested without a screen.

/// The last few searches, newest first.
enum RecentSearches {
    static let limit = 8
    /// Puts `term` first. A search that only extends an older one ("black" then "blacklist") replaces it, repeats
    /// move to the front, a blank or one-letter term is ignored, and the list is capped.
    static func adding(_ term: String, to list: [String]) -> [String] {
        let clean = term.split(whereSeparator: { $0.isNewline }).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        guard clean.count > 1 else { return list }
        var out = list.filter { old in
            old.caseInsensitiveCompare(clean) != .orderedSame && !clean.lowercased().hasPrefix(old.lowercased())
        }
        out.insert(clean, at: 0)
        return Array(out.prefix(limit))
    }
}

/// `/api/search?kind=all`: one upstream search, three lists.
struct SearchAll: Decodable {
    var songs: [Track]; var albums: [Track]; var artists: [Track]
    enum CodingKeys: String, CodingKey { case songs, albums, artists }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        songs = c.tracks(.songs); albums = c.tracks(.albums); artists = c.tracks(.artists)
    }
}

enum SearchSections {
    struct Section: Equatable { let title: String; let items: [Track] }
    /// Songs, then Artists, then Albums, each capped so one kind can't push the others off the screen; empty ones are left out.
    static func build(_ a: SearchAll) -> [Section] {
        [("Songs", a.songs, 8), ("Artists", a.artists, 3), ("Albums", a.albums, 5)]
            .filter { !$0.1.isEmpty }
            .map { Section(title: $0.0, items: Array($0.1.prefix($0.2))) }
    }
}

enum HistoryRules {
    struct Day { let heading: String; let items: [RecentItem] }
    /// One heading per day, newest day first, newest play first within it.
    static func sections(_ items: [RecentItem], now: Date = Date(), calendar: Calendar = .current) -> [Day] {
        var out: [(day: Date, items: [RecentItem])] = []
        for i in items.sorted(by: { $0.ts > $1.ts }) {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: i.ts))
            if out.last?.day == day { out[out.count - 1].items.append(i) } else { out.append((day, [i])) }
        }
        return out.map { Day(heading: heading($0.day.timeIntervalSince1970, now: now, calendar: calendar), items: $0.items) }
    }

    /// "Today", "Yesterday", then the weekday and date ("Friday, Nov 10").
    static func heading(_ ts: Double, now: Date = Date(), calendar: Calendar = .current) -> String {
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: ts))
        let today = calendar.startOfDay(for: now)
        if day == today { return "Today" }
        if day == calendar.date(byAdding: .day, value: -1, to: today) { return "Yesterday" }
        return format(day, "EEEEMMMd", calendar)
    }

    /// The time of day a song was played, in the phone's own style (12 or 24 hour).
    static func time(_ ts: Double, calendar: Calendar = .current) -> String {
        format(Date(timeIntervalSince1970: ts), "jmm", calendar)
    }

    private static func format(_ d: Date, _ template: String, _ calendar: Calendar) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = calendar.locale ?? Locale.current
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }
}

/// A stream that won't play is skipped with a notice; after three in a row, or with nothing next, the player stops.
enum StreamRules {
    enum Action: Equatable { case skip, stop }
    static let maxSkipsInARow = 3
    static func action(hasNext: Bool, skippedInARow: Int) -> Action {
        hasNext && skippedInARow < maxSkipsInARow ? .skip : .stop
    }
}

struct SleepTimer: Equatable {
    private(set) var endsAt: Date?
    private(set) var atSongEnd = false
    var isOn: Bool { endsAt != nil || atSongEnd }
    mutating func set(minutes: Int, now: Date = Date()) { endsAt = now.addingTimeInterval(Double(minutes) * 60); atSongEnd = false }
    mutating func setSongEnd() { endsAt = nil; atSongEnd = true }
    mutating func cancel() { endsAt = nil; atSongEnd = false }
    func expired(now: Date = Date()) -> Bool { endsAt.map { now >= $0 } ?? false }
    /// The song ended: true when the timer wants playback to stop here (and clears it).
    mutating func songEnded() -> Bool {
        defer { atSongEnd = false }
        return atSongEnd
    }
    func label(now: Date = Date()) -> String? {
        if atSongEnd { return "End of this song" }
        guard let end = endsAt else { return nil }
        return "\(max(1, Int((end.timeIntervalSince(now) / 60).rounded(.up)))) min left"
    }
}

/// `POST /api/login` → `{token, account, username}`.
struct LoginReply: Decodable { var token: String }
