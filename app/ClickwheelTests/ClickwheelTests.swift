import XCTest

final class ClickwheelTests: XCTestCase {
    private func sample() throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "feed-sample", withExtension: "json"))
        return try Data(contentsOf: url)
    }

    /// A real /api/feed reply (trimmed) decodes, including artist items with no duration.
    func testFeedDecodes() throws {
        let feed = try JSONDecoder().decode(Feed.self, from: sample())
        XCTAssertEqual(feed.shelves.count, 3)
        let song = feed.shelves[0].items[0]
        XCTAssertTrue(song.isSong)
        XCTAssertEqual(song.videoId, "SD4yRDY9mek")
        XCTAssertEqual(song.duration, 237)
        let artist = feed.shelves[2].items[0]
        XCTAssertEqual(artist.kind, "artist")
        XCTAssertNil(artist.duration)
        XCTAssertFalse(artist.isSong)
    }

    /// Live tapedeck 0.2.0: "On Repeat" items come without `kind`; one odd item must not blank the whole feed.
    func testFeedToleratesQuirks() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "feed-quirks", withExtension: "json"))
        let feed = try JSONDecoder().decode(Feed.self, from: Data(contentsOf: url))
        let items = feed.shelves[0].items
        XCTAssertEqual(items.count, 2, "the undecodable item is dropped, the rest stay")
        XCTAssertEqual(items[0].kind, "song")
        XCTAssertTrue(items[0].isSong)
        XCTAssertEqual(items[1].kind, "album")
    }

    func testStreamAndCoverURLs() {
        let td = Tapedeck()
        td.baseURL = URL(string: "http://192.168.1.176:4540")
        td.token = "abc+def"
        XCTAssertEqual(td.streamURL("SD4yRDY9mek")?.absoluteString, "http://192.168.1.176:4540/api/stream/SD4yRDY9mek?t=abc%2Bdef")
        // tapedeck 0.2.0 gives ytimg thumbnails without .jpg; YouTube 404s those, so the client adds it.
        let c = td.coverURL("https://i.ytimg.com/vi/SD4yRDY9mek/hq720", size: 600)?.absoluteString ?? ""
        XCTAssertTrue(c.contains("hq720.jpg"), c)
        XCTAssertTrue(c.contains("s=600"))
        let g = td.coverURL("https://lh3.googleusercontent.com/x=w544-h544", size: 300)?.absoluteString ?? ""
        XCTAssertFalse(g.contains(".jpg"), g)
        XCTAssertNil(td.coverURL(nil, size: 300))
    }

    private func song(_ id: String) -> Track {
        try! JSONDecoder().decode(Track.self, from: Data(#"{"title":"\#(id)","video_id":"\#(id)","kind":"song"}"#.utf8))
    }

    /// Play next / queue / reorder / remove / shuffle keep the current song and the original order.
    func testPlayQueue() {
        let s = (1...5).map { song("s\($0)") }
        var q = PlayQueue()
        q.load(s, startAt: s[1], shuffle: false)
        XCTAssertEqual(q.current, s[1])
        XCTAssertEqual(q.upcoming.map { $0.title }, ["s3", "s4", "s5"])
        q.insertNext(song("x"))
        XCTAssertEqual(q.upcoming.first?.title, "x")
        q.append(song("y"))
        XCTAssertEqual(q.upcoming.last?.title, "y")
        q.moveUpcoming(from: 0, to: 2)                       // x moves after s4
        XCTAssertEqual(q.upcoming.map { $0.title }, ["s3", "s4", "x", "s5", "y"])
        q.removeUpcoming(at: 0)
        XCTAssertEqual(q.upcoming.map { $0.title }, ["s4", "x", "s5", "y"])
        q.setShuffle(true)
        XCTAssertEqual(q.current, s[1], "shuffle keeps the current song")
        XCTAssertEqual(Set(q.upcoming.map { $0.title }), ["s4", "x", "s5", "y"])
        q.setShuffle(false)
        XCTAssertEqual(q.current, s[1])
        XCTAssertFalse(q.upcoming.contains(s[2]), "a removed song stays removed after unshuffle")
        XCTAssertTrue(q.jump(toUpcoming: 1))
        XCTAssertNil(PlayQueue().nextIndex(repeatAll: true))
        var end = PlayQueue(); end.load([s[0]], startAt: s[0], shuffle: false)
        XCTAssertNil(end.nextIndex(repeatAll: false))
        XCTAssertEqual(end.nextIndex(repeatAll: true), 0)
    }

    /// Autoplay songs always come after the queue's own songs, are labelled, and go away when Autoplay is turned off.
    private func song(_ id: String, _ title: String, _ artists: [String]) -> Track {
        var t = song(id); t.title = title; t.artists = artists; return t
    }

    /// Hideout, 2026-11-03: YouTube Music offers other uploads of a queued song under new ids ("Dracula" came back).
    func testAutoplaySkipsAnotherUploadOfAQueuedSong() {
        var q = PlayQueue()
        let d = song("d1", "Dracula", ["Tame Impala"])
        q.load([d], startAt: d, shuffle: false)
        q.appendAutoplay([song("d2", "DRACULA", ["Tame Impala", "Someone"]), song("a1", "Borderline", ["Tame Impala"])])
        XCTAssertEqual(q.upcoming.map { $0.videoId }, ["a1"])
    }

    /// Recent plays carry no length (history rows have none); tapedeck's /api/track fills it in.
    func testSetDuration() {
        var q = PlayQueue()
        let r = song("r1")
        q.load([r], startAt: r, shuffle: false)
        q.setDuration("r1", 161)
        XCTAssertEqual(q.current?.duration, 161)
    }

    /// Measured on the SE (2026-11-03): AVPlayer keeps "playing" a YouTube stream past its real end (elapsed 170 s on a
    /// 162 s song, rate 1, no end notification) because the file's header says twice the length. tapedeck's length ends it.
    func testAStreamRunningPastItsLengthHasEnded() {
        XCTAssertTrue(EventRules.ranPastEnd(elapsed: 162.3, duration: 162))
        XCTAssertFalse(EventRules.ranPastEnd(elapsed: 161.9, duration: 162))
        XCTAssertFalse(EventRules.ranPastEnd(elapsed: 500, duration: nil))
    }

    /// A stream that fails in its last seconds has ended; earlier it is a real problem.
    func testFailureAtTheEndIsAnEnd() {
        XCTAssertTrue(EventRules.failedAtEnd(elapsed: 158, duration: 161))
        XCTAssertFalse(EventRules.failedAtEnd(elapsed: 60, duration: 161))
        XCTAssertFalse(EventRules.failedAtEnd(elapsed: 158, duration: nil))
    }

    func testAutoplayQueue() {
        let s = (1...3).map { song("s\($0)") }
        var q = PlayQueue()
        q.load(s, startAt: s[2], shuffle: false)            // last song of the queue is playing
        q.appendAutoplay([song("a1"), song("a2"), s[0]])    // s1 is already in the queue: not added twice
        XCTAssertEqual(q.upcoming.map { $0.title }, ["a1", "a2"])
        XCTAssertTrue(q.isAutoplay(song("a1")))
        XCTAssertFalse(q.isAutoplay(s[2]))
        q.append(song("mine"))                              // "Add to queue" goes before Autoplay
        XCTAssertEqual(q.upcoming.map { $0.title }, ["mine", "a1", "a2"])
        q.insertNext(song("next"))
        XCTAssertEqual(q.upcoming.map { $0.title }, ["next", "mine", "a1", "a2"])
        XCTAssertEqual(q.upcomingQueued.count, 2)
        XCTAssertEqual(q.upcomingAutoplay.map { $0.title }, ["a1", "a2"])
        q.setShuffle(true)
        XCTAssertEqual(q.upcomingAutoplay.map { $0.title }, ["a1", "a2"], "shuffle leaves Autoplay at the end")
        q.setShuffle(false)
        XCTAssertEqual(q.upcoming.suffix(2).map { $0.title }, ["a1", "a2"], "unshuffle keeps Autoplay last")
        XCTAssertEqual(Set(q.upcoming.prefix(2).map { $0.title }), ["next", "mine"])
        XCTAssertEqual(q.upcomingAutoplay.map { $0.title }, ["a1", "a2"])
        q.dropAutoplay()
        XCTAssertTrue(q.upcomingAutoplay.isEmpty)
        XCTAssertEqual(Set(q.upcoming.map { $0.title }), ["next", "mine"])
        q.load(s, startAt: s[0], shuffle: false)
        XCTAssertFalse(q.isAutoplay(song("a1")), "a new queue starts with no Autoplay")
    }

    /// Library > Recent: plays only, newest first, each song once (from /api/history's flat rows). Each row carries
    /// the ids of all that song's listening entries (plays, finishes, skips, not likes), so Remove takes it all out.
    func testRecentlyPlayed() throws {
        let json = #"""
        [{"id": 1, "ts": 100, "event": "play", "video_id": "a", "title": "A", "artist": "X"},
         {"id": 2, "ts": 300, "event": "play", "video_id": "b", "title": "B", "artist": "Y", "album": null},
         {"id": 3, "ts": 310, "event": "skip", "video_id": "b", "title": "B", "artist": "Y"},
         {"id": 4, "ts": 400, "event": "play", "video_id": "a", "title": "A", "artist": "X"},
         {"id": 5, "ts": 450, "event": "finish", "video_id": "a", "title": "A", "artist": "X"},
         {"id": 6, "ts": 500, "event": "like", "video_id": "c", "title": "C", "artist": "Z"},
         {"id": 7, "ts": 510, "event": "like", "video_id": "a", "title": "A", "artist": "X"}]
        """#
        let evs = try JSONDecoder().decode([HistoryEvent].self, from: Data(json.utf8))
        let r = recentlyPlayed(evs)
        XCTAssertEqual(r.map { $0.track.videoId }, ["a", "b"])
        XCTAssertEqual(r[0].ts, 400, "the latest play of a song wins")
        XCTAssertEqual(r[0].track.artists ?? [], ["X"])
        XCTAssertTrue(r[0].track.isSong)
        XCTAssertEqual(r[0].ids.sorted(), [1, 4, 5], "likes stay: their ids are not removed with the row")
        XCTAssertEqual(r[1].ids.sorted(), [2, 3])
    }

    /// tapedeck /api/lyrics: the sung line is the last one that has started; plain lyrics have no current line.
    func testLyrics() throws {
        let json = #"{"source":"LRCLIB","synced":true,"lines":[{"t":0.4,"text":"one"},{"t":3.7,"text":"two"},{"t":8,"text":""}]}"#
        let l = try JSONDecoder().decode(Lyrics.self, from: Data(json.utf8))
        XCTAssertNil(l.index(at: 0.0))
        XCTAssertEqual(l.index(at: 0.4), 0)
        XCTAssertEqual(l.index(at: 3.5), 1, "a line lights up a moment early: ticks come every 0.5 s")
        XCTAssertEqual(l.index(at: 100), 2)
        let p = try JSONDecoder().decode(Lyrics.self, from: Data(#"{"source":"Musixmatch","synced":false,"lines":[{"t":null,"text":"a"}]}"#.utf8))
        XCTAssertNil(p.index(at: 10))
        XCTAssertEqual(p.lines.first?.text, "a")
    }

    /// docs/api.md: skip only before 30 s; finish at >= 90 %; anything in between sends nothing.
    func testEventRules() {
        XCTAssertEqual(EventRules.onLeave(elapsed: 12, duration: 200, finishSent: false), "skip")
        XCTAssertNil(EventRules.onLeave(elapsed: 50, duration: 200, finishSent: false))
        XCTAssertEqual(EventRules.onLeave(elapsed: 185, duration: 200, finishSent: false), "finish")
        XCTAssertNil(EventRules.onLeave(elapsed: 185, duration: 200, finishSent: true))
        XCTAssertNil(EventRules.onLeave(elapsed: 50, duration: nil, finishSent: false))
        XCTAssertTrue(EventRules.reachedFinish(elapsed: 180, duration: 200))
        XCTAssertFalse(EventRules.reachedFinish(elapsed: 179, duration: 200))
    }

    // MARK: Cavelock port

    /// Cavelock RecentSearches: newest first, repeats move up, an extended search replaces the shorter one, capped at 8.
    func testRecentSearches() {
        XCTAssertEqual(RecentSearches.adding("dune", to: ["alien", "heat"]), ["dune", "alien", "heat"])
        XCTAssertEqual(RecentSearches.adding("ALIEN", to: ["dune", "alien", "heat"]), ["ALIEN", "dune", "heat"])
        XCTAssertEqual(RecentSearches.adding("blacklist", to: ["dune", "black"]), ["blacklist", "dune"])
        XCTAssertEqual(RecentSearches.adding("black", to: ["blacklist"]), ["black", "blacklist"], "an unrelated shorter term stays")
        XCTAssertEqual(RecentSearches.adding("  ", to: ["a1"]), ["a1"])
        XCTAssertEqual(RecentSearches.adding("x", to: ["a1"]), ["a1"], "one character is not a search")
        XCTAssertEqual(RecentSearches.adding("  big\nnate ", to: []), ["big nate"])
        let full = (1...8).map { "term\($0)" }
        let out = RecentSearches.adding("new one", to: full)
        XCTAssertEqual(out.count, 8)
        XCTAssertEqual(out.first, "new one")
        XCTAssertEqual(out.last, "term7")
    }

    /// kind=all: songs, artists, albums, each capped, empty ones left out.
    func testMergedSearchSections() throws {
        func item(_ kind: String, _ n: Int) -> String {
            let id = kind == "song" ? #","video_id":"v\#(n)""# : kind == "album" ? #","album_id":"MPRE\#(n)""# : #","artist_id":"UC\#(n)""#
            return #"{"title":"\#(kind)\#(n)","kind":"\#(kind)"\#(id)}"#
        }
        let songs = (1...12).map { item("song", $0) }.joined(separator: ",")
        let albums = (1...9).map { item("album", $0) }.joined(separator: ",")
        let all = try JSONDecoder().decode(SearchAll.self, from: Data(#"{"songs":[\#(songs)],"albums":[\#(albums)],"artists":[]}"#.utf8))
        let s = SearchSections.build(all)
        XCTAssertEqual(s.map { $0.title }, ["Songs", "Albums"], "no artists: no Artists header")
        XCTAssertEqual(s[0].items.count, 8)
        XCTAssertEqual(s[1].items.count, 5)
        let one = try JSONDecoder().decode(SearchAll.self, from: Data(#"{"songs":[],"albums":[],"artists":[\#(item("artist", 1)),\#(item("artist", 2))]}"#.utf8))
        XCTAssertEqual(SearchSections.build(one).map { $0.title }, ["Artists"])
        XCTAssertTrue(SearchSections.build(try JSONDecoder().decode(SearchAll.self, from: Data("{}".utf8))).isEmpty)
    }

    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; c.locale = Locale(identifier: "en_US"); return c }

    /// Library > Recent: one heading per day, Today / Yesterday / weekday and date; order within a day is kept.
    func testHistoryByDay() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)            // Tue 2023-11-14 22:13 UTC
        func ts(_ s: String) -> Double { let f = ISO8601DateFormatter(); return f.date(from: s)!.timeIntervalSince1970 }
        func item(_ id: String, _ t: Double) -> RecentItem { RecentItem(track: song(id), ts: t, ids: [1]) }
        let rows = [item("a", ts("2023-11-14T21:00:00Z")), item("b", ts("2023-11-14T08:30:00Z")),
                    item("c", ts("2023-11-13T23:50:00Z")), item("d", ts("2023-11-10T12:00:00Z"))]
        let days = HistoryRules.sections(rows, now: now, calendar: utc)
        XCTAssertEqual(days.map { $0.heading }, ["Today", "Yesterday", "Friday, Nov 10"])
        XCTAssertEqual(days[0].items.map { $0.track.videoId }, ["a", "b"])
        XCTAssertEqual(days[2].items.map { $0.track.videoId }, ["d"])
        XCTAssertEqual(HistoryRules.time(ts("2023-11-14T08:30:00Z"), calendar: utc).replacingOccurrences(of: "\u{202F}", with: " "), "8:30 AM")
        XCTAssertTrue(HistoryRules.sections([], now: now, calendar: utc).isEmpty)
    }

    /// Cavelock: a stream that won't play is skipped; three failures in a row, or nothing next, stops.
    func testStreamFailureRule() {
        XCTAssertEqual(StreamRules.action(hasNext: true, skippedInARow: 0), .skip)
        XCTAssertEqual(StreamRules.action(hasNext: true, skippedInARow: 2), .skip)
        XCTAssertEqual(StreamRules.action(hasNext: true, skippedInARow: 3), .stop)
        XCTAssertEqual(StreamRules.action(hasNext: false, skippedInARow: 0), .stop)
    }

    func testSleepTimer() {
        let now = Date(timeIntervalSince1970: 1000)
        var t = SleepTimer()
        XCTAssertFalse(t.isOn)
        XCTAssertFalse(t.expired(now: now))
        t.set(minutes: 15, now: now)
        XCTAssertTrue(t.isOn)
        XCTAssertFalse(t.expired(now: now.addingTimeInterval(899)))
        XCTAssertTrue(t.expired(now: now.addingTimeInterval(900)))
        XCTAssertEqual(t.label(now: now.addingTimeInterval(300)), "10 min left")
        XCTAssertEqual(t.label(now: now.addingTimeInterval(870)), "1 min left", "under a minute rounds up")
        XCTAssertFalse(t.songEnded(), "a minutes timer does not stop at a song end")
        t.cancel()
        XCTAssertFalse(t.isOn)
        t.setSongEnd()
        XCTAssertEqual(t.label(now: now), "End of this song")
        XCTAssertFalse(t.expired(now: now.addingTimeInterval(99999)))
        XCTAssertTrue(t.songEnded())
        XCTAssertFalse(t.isOn, "the song-end timer is spent once it fires")
        XCTAssertFalse(t.songEnded())
    }

    func testLoginReplyDecodes() throws {
        let r = try JSONDecoder().decode(LoginReply.self, from: Data(#"{"token":"abc123","account":"ak","username":"ak"}"#.utf8))
        XCTAssertEqual(r.token, "abc123")
    }
}
