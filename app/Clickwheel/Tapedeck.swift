import Foundation

// MARK: - Models (tapedeck docs/api.md "Track object"; every field but title/kind can be missing or null)

struct Track: Codable, Equatable {
    var title: String
    var artists: [String]?
    var duration: Double?
    var album: String?
    var videoId: String?
    var albumId: String?
    var artistId: String?
    var playlistId: String?
    var spotifyId: String?
    var kind: String
    var cover: String?
    var owned: Bool?
    var liked: Bool?

    enum CodingKeys: String, CodingKey {
        case title, artists, duration, album, kind, cover, owned, liked
        case videoId = "video_id", albumId = "album_id", artistId = "artist_id"
        case playlistId = "playlist_id", spotifyId = "spotify_id"
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        artists = try c.decodeIfPresent([String].self, forKey: .artists)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        album = try c.decodeIfPresent(String.self, forKey: .album)
        videoId = try c.decodeIfPresent(String.self, forKey: .videoId)
        albumId = try c.decodeIfPresent(String.self, forKey: .albumId)
        artistId = try c.decodeIfPresent(String.self, forKey: .artistId)
        playlistId = try c.decodeIfPresent(String.self, forKey: .playlistId)
        spotifyId = try c.decodeIfPresent(String.self, forKey: .spotifyId)
        cover = try c.decodeIfPresent(String.self, forKey: .cover)
        owned = try c.decodeIfPresent(Bool.self, forKey: .owned)
        liked = try c.decodeIfPresent(Bool.self, forKey: .liked)
        // tapedeck 0.2.0's "On Repeat" shelf sends songs without `kind`; infer it from the ids.
        kind = try c.decodeIfPresent(String.self, forKey: .kind)
            ?? (videoId != nil ? "song" : albumId != nil ? "album" : playlistId != nil ? "playlist" : artistId != nil ? "artist" : "song")
    }

    var artistLine: String { (artists ?? []).joined(separator: ", ") }
    var isSong: Bool { kind == "song" && videoId != nil }
}

/// Decodes a list of tracks one by one and drops only items that can't be read, so one odd item from the
/// server never blanks a whole screen.
private struct LenientTrack: Decodable { let track: Track?; init(from d: Decoder) { track = try? Track(from: d) } }
struct Tracks: Decodable {
    let items: [Track]
    init(from d: Decoder) throws { items = try d.singleValueContainer().decode([LenientTrack].self).compactMap { $0.track } }
}
extension KeyedDecodingContainer {
    func tracks(_ key: K) -> [Track] { ((try? decodeIfPresent([LenientTrack].self, forKey: key)) ?? nil)?.compactMap { $0.track } ?? [] }
}

struct Shelf: Codable { var id: String; var title: String; var subtitle: String?; var items: [Track]
    enum CodingKeys: String, CodingKey { case id, title, subtitle, items }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); title = try c.decode(String.self, forKey: .title)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle); items = c.tracks(.items)
    }
}
struct Feed: Codable { var generated: Double?; var coldStart: Bool?; var shelves: [Shelf]
    enum CodingKeys: String, CodingKey { case generated, shelves; case coldStart = "cold_start" } }
struct Album: Codable { var albumId: String?; var title: String; var year: String?; var artists: [String]?; var cover: String?; var tracks: [Track]
    enum CodingKeys: String, CodingKey { case title, year, artists, cover, tracks; case albumId = "album_id" }
    init(from d: Decoder) throws {  // year arrives as a string or a number
        let c = try d.container(keyedBy: CodingKeys.self)
        albumId = try c.decodeIfPresent(String.self, forKey: .albumId)
        title = try c.decode(String.self, forKey: .title)
        if let s = try? c.decodeIfPresent(String.self, forKey: .year) { year = s }
        else if let n = try? c.decodeIfPresent(Int.self, forKey: .year) { year = String(n) }
        artists = try c.decodeIfPresent([String].self, forKey: .artists)
        cover = try c.decodeIfPresent(String.self, forKey: .cover)
        tracks = c.tracks(.tracks)
    }
}
struct Artist: Codable { var name: String; var cover: String?; var songs: [Track]?; var albums: [Track]?; var singles: [Track]?
    enum CodingKeys: String, CodingKey { case name, cover, songs, albums, singles }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name); cover = try c.decodeIfPresent(String.self, forKey: .cover)
        songs = c.tracks(.songs); albums = c.tracks(.albums); singles = c.tracks(.singles)
    }
}
struct Playlist: Codable { var title: String?; var tracks: [Track]
    enum CodingKeys: String, CodingKey { case title, tracks }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title); tracks = c.tracks(.tracks)
    }
}
struct WhoAmI: Codable { var scope: String }

/// One row of /api/history (owner only): a flat event. `artist` is a single joined string.
struct HistoryEvent: Decodable {
    var id: Int?; var ts: Double; var event: String; var videoId: String?; var title: String?
    var artist: String?; var album: String?; var albumId: String?; var artistId: String?; var cover: String?
    enum CodingKeys: String, CodingKey {
        case id, ts, event, title, artist, album, cover
        case videoId = "video_id", albumId = "album_id", artistId = "artist_id"
    }
}

/// One Library > Recent row: the song, its latest play, and the ids of all its listening entries.
struct RecentItem { var track: Track; var ts: Double; var ids: [Int] }

/// Recently played: play events only, newest first, each song once. `ids` covers that song's plays, finishes and
/// skips (not likes or dislikes, which stay), so removing the row removes it from history for good.
func recentlyPlayed(_ events: [HistoryEvent]) -> [RecentItem] {
    var ids: [String: [Int]] = [:]
    for e in events where ["play", "finish", "skip"].contains(e.event) {
        if let v = e.videoId, let id = e.id { ids[v, default: []].append(id) }
    }
    var seen = Set<String>(), out: [RecentItem] = []
    for e in events.sorted(by: { $0.ts > $1.ts }) where e.event == "play" {
        guard let id = e.videoId, let title = e.title, !seen.contains(id) else { continue }
        seen.insert(id)
        let json: [String: Any?] = ["title": title, "video_id": id, "kind": "song", "album": e.album, "album_id": e.albumId,
                                    "artist_id": e.artistId, "cover": e.cover, "artists": e.artist.map { [$0] }]
        if let d = try? JSONSerialization.data(withJSONObject: json.compactMapValues { $0 }),
           let t = try? JSONDecoder().decode(Track.self, from: d) { out.append(RecentItem(track: t, ts: e.ts, ids: ids[id] ?? [])) }
    }
    return out
}

/// tapedeck /api/lyrics/{video_id}: timed when `synced` (t = seconds into the song), else plain lines.
struct Lyrics: Decodable, Equatable {
    struct Line: Decodable, Equatable { var t: Double?; var text: String }
    var source: String
    var synced: Bool
    var lines: [Line]

    /// The line being sung at `time`: the last one that has started. Lit 0.3 s early because the player ticks every 0.5 s.
    func index(at time: Double) -> Int? {
        guard synced else { return nil }
        return lines.lastIndex { ($0.t ?? .infinity) <= time + 0.3 }
    }
}

struct APIError: Codable { var error: String }

enum TapedeckError: LocalizedError {
    case notConnected, http(Int, String), decode(String)
    var errorDescription: String? {
        switch self {
        case .notConnected: return "not connected"
        case .http(let code, let msg): return msg.isEmpty ? "server error \(code)" : msg
        case .decode(let what): return "unexpected reply (\(what))"
        }
    }
}

// MARK: - Client. Completion handlers only (iOS 13: no Swift concurrency). Callbacks run on the main queue.

final class Tapedeck {
    static let shared = Tapedeck()
    var baseURL: URL?
    var token: String?
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 25
        // Memory only: cover and stream URLs carry the owner token in ?t=, so nothing token-bearing goes to disk.
        c.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 0, diskPath: nil)
        return URLSession(configuration: c)
    }()

    func url(_ path: String, _ query: [String: String] = [:], withToken: Bool = false) -> URL? {
        guard let base = baseURL, var comps = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false) else { return nil }
        var items = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        if withToken, let t = token { items.append(URLQueryItem(name: "t", value: t)) }
        if !items.isEmpty { comps.queryItems = items }
        // URLComponents leaves "+" unescaped in queries; a server reads it as a space.
        comps.percentEncodedQuery = comps.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return comps.url
    }

    /// Audio for AVPlayer, which can't set headers, so the token goes in `?t=`.
    func streamURL(_ videoId: String) -> URL? { url("api/stream/\(videoId)", withToken: true) }

    /// Covers always go through the server's proxy (Google never sees the phone).
    /// tapedeck 0.2.0 hands out YouTube thumbnails without ".jpg" (".../hq720"), which YouTube 404s; add it back.
    func coverURL(_ raw: String?, size: Int) -> URL? {
        guard var u = raw, !u.isEmpty else { return nil }
        if let parsed = URL(string: u), parsed.host?.hasSuffix("ytimg.com") == true, parsed.pathExtension.isEmpty { u += ".jpg" }
        return url("api/cover", ["u": u, "s": String(size)], withToken: true)
    }

    func get<T: Decodable>(_ path: String, _ query: [String: String] = [:], as: T.Type, _ done: @escaping (Result<T, Error>) -> Void) {
        guard let u = url(path, query) else { return DispatchQueue.main.async { done(.failure(TapedeckError.notConnected)) } }
        send(URLRequest(url: u), decode: { body in
            do { return try JSONDecoder().decode(T.self, from: body) } catch { throw TapedeckError.decode("\(T.self)") }
        }, done)
    }

    /// Lyrics for a song: `.success(nil)` when there are none, `.failure` when the lookup failed (worth retrying).
    /// Only timed lyrics are kept for the session; plain or missing ones are asked again, because the server
    /// retries those after an hour and may find timings.
    private var lyricsCache: [String: Lyrics] = [:]  // main queue only
    func lyrics(_ videoId: String, _ done: @escaping (Result<Lyrics?, Error>) -> Void) {
        if let hit = lyricsCache[videoId] { return DispatchQueue.main.async { done(.success(hit)) } }
        get("api/lyrics/\(videoId)", as: Lyrics.self) { [weak self] r in
            switch r {
            case .success(let l): if l.synced { self?.lyricsCache[videoId] = l }; done(.success(l))
            case .failure(TapedeckError.http(404, _)): done(.success(nil))
            case .failure(let e): done(.failure(e))
            }
        }
    }

    func delete(_ path: String, _ done: @escaping (Result<Data, Error>) -> Void) {
        guard let u = url(path) else { return DispatchQueue.main.async { done(.failure(TapedeckError.notConnected)) } }
        var r = URLRequest(url: u)
        r.httpMethod = "DELETE"
        send(r, decode: { $0 }, done)
    }

    func post<B: Encodable>(_ path: String, _ body: B, _ done: ((Result<Data, Error>) -> Void)? = nil) {
        guard let u = url(path) else { done?(.failure(TapedeckError.notConnected)); return }
        var r = URLRequest(url: u)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONEncoder().encode(body)
        send(r, decode: { $0 }) { done?($0) }
    }

    /// Sign in with a username and password (docs/api.md: `POST /api/login`); the reply's token is this device's session.
    /// The saved token is not sent with this request, and stays untouched while it runs.
    func login(username: String, password: String, _ done: @escaping (Result<LoginReply, Error>) -> Void) {
        struct Body: Encodable { let username: String; let password: String }
        guard let u = url("api/login") else { done(.failure(TapedeckError.notConnected)); return }
        var r = URLRequest(url: u)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONEncoder().encode(Body(username: username, password: password))
        send(r, decode: { body in
            do { return try JSONDecoder().decode(LoginReply.self, from: body) } catch { throw TapedeckError.decode("LoginReply") }
        }, authorized: false, done)
    }

    /// "Hide from Agents" (docs/api.md: `POST /api/private`, owner only): the server leaves this song or artist out of
    /// everything an agent can see.
    func hide(kind: String, key: String, ref: String? = nil, label: String?, _ done: @escaping (Result<Data, Error>) -> Void) {
        struct Body: Encodable { let kind: String; let key: String; let ref: String?; let label: String? }
        post("api/private", Body(kind: kind, key: key, ref: ref, label: label), done)
    }

    /// The server's own error text for a stream that AVPlayer refused (e.g. 502 "YouTube refused the audio").
    func streamProblem(_ videoId: String, _ done: @escaping (String?) -> Void) {
        guard let u = streamURL(videoId) else { return done(nil) }
        var r = URLRequest(url: u)
        r.setValue("bytes=0-1", forHTTPHeaderField: "Range")
        session.dataTask(with: r) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let msg = code >= 400 ? (data.flatMap { try? JSONDecoder().decode(APIError.self, from: $0) }?.error ?? "server error \(code)") : nil
            DispatchQueue.main.async { done(msg) }
        }.resume()
    }

    private func send<T>(_ req: URLRequest, decode: @escaping (Data) throws -> T, authorized: Bool = true, _ done: @escaping (Result<T, Error>) -> Void) {
        var r = req
        if authorized, let t = token { r.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        session.dataTask(with: r) { data, resp, err in
            let result: Result<T, Error>
            if let err = err { result = .failure(err) }
            else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let body = data ?? Data()
                if code >= 400 {
                    let msg = (try? JSONDecoder().decode(APIError.self, from: body))?.error ?? ""
                    result = .failure(TapedeckError.http(code, msg))
                } else {
                    result = Result { try decode(body) }
                }
            }
            DispatchQueue.main.async { done(result) }
        }.resume()
    }
}
