import AVFoundation
import MediaPlayer
import UIKit

/// tapedeck's Genius rules (docs/api.md "Events feed the Genius algorithm"):
/// play on start; finish at the natural end or once 90 % has played; skip only when the listener moves on
/// before 30 s. A listen past 30 s that is left early is neither (it is never a skip).
enum EventRules {
    static func onLeave(elapsed: Double, duration: Double?, finishSent: Bool) -> String? {
        if finishSent { return nil }
        if elapsed < 30 { return "skip" }
        if let d = duration, d > 0, elapsed >= 0.9 * d { return "finish" }
        return nil
    }
    /// A stream that runs out short of the length its header claims (YouTube's m4a says twice the real length) can be
    /// reported as failing in its last seconds: that is the song's end, not a problem.
    static func failedAtEnd(elapsed: Double, duration: Double?) -> Bool {
        guard let d = duration, d > 0 else { return false }
        return elapsed >= d - 5
    }
    /// AVPlayer plays a YouTube stream on past its real end (the header says twice the length; seen on the SE): once
    /// tapedeck's length has passed, the song is over.
    static func ranPastEnd(elapsed: Double, duration: Double?) -> Bool {
        guard let d = duration, d > 0 else { return false }
        return elapsed >= d + 0.25
    }
    static func reachedFinish(elapsed: Double, duration: Double?) -> Bool {
        guard let d = duration, d > 0 else { return false }
        return elapsed >= 0.9 * d
    }
}

enum RepeatMode { case off, all, one }

/// The play order, kept separate from AVPlayer so it can be tested. `index` is the current song.
struct PlayQueue {
    private(set) var items: [Track] = []
    private(set) var index = 0
    private(set) var original: [Track] = []   // order before shuffle
    private(set) var shuffled = false
    /// Video ids Autoplay added. Upcoming Autoplay songs always sit after the queue's own songs.
    private(set) var autoplay: Set<String> = []

    var current: Track? { items.indices.contains(index) ? items[index] : nil }
    var upcoming: [Track] { index + 1 < items.count ? Array(items[(index + 1)...]) : [] }
    var upcomingQueued: [Track] { upcoming.filter { !isAutoplay($0) } }
    var upcomingAutoplay: [Track] { upcoming.filter { isAutoplay($0) } }
    func isAutoplay(_ t: Track) -> Bool { t.videoId.map(autoplay.contains) ?? false }

    mutating func load(_ songs: [Track], startAt first: Track, shuffle: Bool) {
        original = songs
        shuffled = shuffle
        autoplay = []
        if shuffle { items = [first] + songs.filter { $0 != first }.shuffled(); index = 0 }
        else { items = songs; index = songs.firstIndex(of: first) ?? 0 }
    }
    mutating func insertNext(_ t: Track) { claim(t); items.insert(t, at: min(index + 1, items.count)); original.append(t) }
    mutating func append(_ t: Track) { claim(t); items.append(t); original.append(t); keepAutoplayLast() }
    /// Songs Autoplay picked, after everything else; ones already in the queue are skipped, and so is another upload
    /// of a queued song (YouTube Music offers those under new ids): same title and first artist.
    mutating func appendAutoplay(_ ts: [Track]) {
        func key(_ t: Track) -> String {
            func n(_ s: String) -> String {
                s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                    .unicodeScalars.filter(CharacterSet.alphanumerics.contains).map(String.init).joined()
            }
            return n(t.title) + "|" + n(t.artists?.first ?? "")
        }
        var ids = Set(items.compactMap { $0.videoId }), songs = Set(items.map(key))
        let fresh = ts.filter { t in
            guard let id = t.videoId, ids.insert(id).inserted else { return false }
            return songs.insert(key(t)).inserted
        }
        autoplay.formUnion(fresh.compactMap { $0.videoId })
        items += fresh
        original += fresh
    }
    /// Autoplay turned off: its songs that haven't played yet leave the queue.
    mutating func dropAutoplay() {
        let gone = upcomingAutoplay
        items = Array(items.prefix(index + 1)) + upcomingQueued
        original.removeAll { gone.contains($0) }
        autoplay = []
    }
    /// A song the user queues is theirs, even if Autoplay had it.
    private mutating func claim(_ t: Track) { if let id = t.videoId { autoplay.remove(id) } }
    private mutating func keepAutoplayLast() {
        guard index + 1 <= items.count else { return }
        items = Array(items.prefix(index + 1)) + upcomingQueued + upcomingAutoplay
    }
    mutating func moveUpcoming(from: Int, to: Int) {
        let a = index + 1 + from, b = index + 1 + to
        guard items.indices.contains(a), items.indices.contains(b) else { return }
        items.insert(items.remove(at: a), at: b)
    }
    mutating func removeUpcoming(at i: Int) {
        let a = index + 1 + i
        guard items.indices.contains(a) else { return }
        let t = items.remove(at: a)
        if let j = original.firstIndex(of: t) { original.remove(at: j) }
    }
    mutating func jump(toUpcoming i: Int) -> Bool {
        let a = index + 1 + i
        guard items.indices.contains(a) else { return false }
        index = a; return true
    }
    /// Shuffle keeps the current song and shuffles only what comes after; unshuffle restores the original order.
    mutating func setShuffle(_ on: Bool) {
        guard on != shuffled, let cur = current else { shuffled = on; return }
        shuffled = on
        if on { items = Array(items[...index]) + upcomingQueued.shuffled() + upcomingAutoplay }
        else if let i = original.firstIndex(of: cur) { items = original; index = i; keepAutoplayLast() }
    }
    /// Index of the song after this one, or nil at the end (repeat .one is handled by the caller).
    func nextIndex(repeatAll: Bool) -> Int? {
        if index + 1 < items.count { return index + 1 }
        return repeatAll && !items.isEmpty ? 0 : nil
    }
    mutating func go(to i: Int) { if items.indices.contains(i) { index = i } }
    mutating func back() { if index > 0 { index -= 1 } }
    mutating func setDuration(_ id: String, _ seconds: Double) {
        for i in items.indices where items[i].videoId == id { items[i].duration = seconds }
    }
    mutating func setLiked(_ id: String?, _ liked: Bool) {
        for i in items.indices where items[i].videoId == id { items[i].liked = liked }
    }
}

private struct EventBody: Encodable { let track: Track; let event: String }
private struct PrefetchBody: Encodable { let video_ids: [String] }
private struct DownloadItem: Encodable { let video_id: String }
private struct DownloadBody: Encodable { let items: [DownloadItem]; let label: String }

extension Notification.Name {
    static let playerChanged = Notification.Name("clickwheel.playerChanged")   // track, queue, play state, error
    static let playerTick = Notification.Name("clickwheel.playerTick")         // elapsed time
}

final class Player: NSObject {
    static let shared = Player()

    private(set) var q = PlayQueue()
    private(set) var problem: String?
    private(set) var context = ""                // "Genius Mix", an album title, "Search"…
    var repeatMode: RepeatMode = .off { didSet { changed() } }

    var current: Track? { q.current }
    var upcoming: [Track] { q.upcoming }
    var upcomingQueued: [Track] { q.upcomingQueued }
    var upcomingAutoplay: [Track] { q.upcomingAutoplay }
    var playingAutoplay: Bool { current.map(q.isAutoplay) ?? false }
    /// Keep playing similar songs when the queue runs out (on by default).
    var autoplayOn: Bool {
        get { UserDefaults.standard.object(forKey: "autoplay") as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: "autoplay")
            if newValue { topUpAutoplay(thenPlay: false) } else { q.dropAutoplay() }
            changed()
        }
    }
    private var fetchingAutoplay = false
    private var skipsInARow = 0               // streams that failed one after another (see StreamRules)
    private var recoveries = 0                // times this song was picked up again after the connection dropped
    private var recoveredAt = 0.0             // where it was picked up; 20 s further on the count starts again
    private(set) var sleep = SleepTimer()
    var shuffle: Bool { q.shuffled }
    var isPlaying: Bool { avp.timeControlStatus != .paused }
    var elapsed: Double { let s = avp.currentTime().seconds; return s.isFinite ? s : 0 }
    /// tapedeck's own duration first: the proxied stream has no known length, so AVPlayer estimates it from the
    /// bitrate and was off by 2x on the SE (5:29 shown for a 2:45 song; ffprobe of the stream said 165 s).
    var duration: Double? {
        if let d = current?.duration, d > 0 { return d }
        if let d = avp.currentItem?.duration.seconds, d.isFinite, d > 0 { return d }
        return nil
    }

    private let avp = AVPlayer()
    private var timeObserver: Any?
    private var statusObs: NSKeyValueObservation?
    private var finishSent = false
    private var artwork: MPMediaItemArtwork?

    override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        avp.automaticallyWaitsToMinimizeStalling = true
        timeObserver = avp.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] _ in
            self?.tick()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(itemEnded), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(itemFailedToEnd(_:)), name: .AVPlayerItemFailedToPlayToEndTime, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        setupRemote()
    }

    // MARK: queue

    /// Play `tracks` (songs only) from `start`, remembering where they came from.
    func play(_ tracks: [Track], start: Int, from context: String, shuffled: Bool = false) {
        let songs = tracks.filter { $0.isSong }
        guard !songs.isEmpty else { return }
        let first = tracks.indices.contains(start) && tracks[start].isSong ? tracks[start] : (shuffled ? songs.randomElement()! : songs[0])
        leaveCurrent()
        skipsInARow = 0
        self.context = context
        q.load(songs, startAt: first, shuffle: shuffled)
        startCurrent()
    }

    func playNext(_ t: Track) {
        guard t.isSong else { return }
        if current == nil { play([t], start: 0, from: "Up Next"); return }
        q.insertNext(t); prefetchUpcoming(); changed()
    }

    func addToQueue(_ t: Track) {
        guard t.isSong else { return }
        if current == nil { play([t], start: 0, from: "Up Next"); return }
        q.append(t); changed()
    }

    func moveUpcoming(from: Int, to: Int) { q.moveUpcoming(from: from, to: to); prefetchUpcoming(); changed() }
    func removeUpcoming(at i: Int) { q.removeUpcoming(at: i); changed() }
    func jumpToUpcoming(_ i: Int) {
        leaveCurrent()
        if q.jump(toUpcoming: i) { startCurrent() }
    }

    func toggleShuffle() { q.setShuffle(!q.shuffled); prefetchUpcoming(); changed() }
    func cycleRepeat() { repeatMode = repeatMode == .off ? .all : repeatMode == .all ? .one : .off }

    func next() {
        guard current != nil else { return }
        leaveCurrent()
        advance(natural: false)
    }

    func previous() {
        guard current != nil else { return }
        if elapsed > 3 || q.index == 0 { seek(to: 0); return }
        leaveCurrent()
        q.back()
        startCurrent()
    }

    func toggle() {
        dropExpiredSleep()
        isPlaying ? avp.pause() : avp.play()
        changed()
    }

    // MARK: sleep timer

    /// A timer that ran out while paused (the time observer is silent then) must not pause the next song.
    private func dropExpiredSleep() { if !isPlaying && sleep.expired() { sleep.cancel() } }
    func sleepAfter(minutes: Int) { sleep.set(minutes: minutes); changed() }
    func sleepAtSongEnd() { sleep.setSongEnd(); changed() }
    func sleepOff() { sleep.cancel(); changed() }
    func seek(to s: Double) { avp.seek(to: CMTime(seconds: s, preferredTimescale: 600)); updateNowPlaying() }

    // MARK: like / save

    func setLiked(_ t: Track, _ liked: Bool) {
        q.setLiked(t.videoId, liked)
        var tt = t; tt.liked = liked
        send(liked ? "like" : "unlike", tt)
        changed()
    }

    func toggleLike() { if let t = current { setLiked(t, !(t.liked ?? false)) } }

    func save(_ t: Track, _ done: @escaping (String) -> Void) {
        guard let id = t.videoId else { return }
        Tapedeck.shared.post("api/downloads", DownloadBody(items: [DownloadItem(video_id: id)], label: "clickwheel: \(t.title)")) { r in
            switch r { case .success: done("Saving to your library"); case .failure(let e): done(e.localizedDescription) }
        }
    }

    // MARK: internals

    private func advance(natural: Bool) {
        if natural && sleep.songEnded() {
            // The song is over and the sleep timer wanted that: stop here, ready to play it again from the start.
            avp.pause(); seek(to: 0)
            Toast.show("Sleep timer: stopped after the song")
            changed()
            return
        }
        if natural && repeatMode == .one { startCurrent(); return }
        if let i = q.nextIndex(repeatAll: repeatMode == .all) { q.go(to: i); startCurrent() }
        else if autoplayOn { topUpAutoplay(thenPlay: true) }
    }

    private func startCurrent() {
        dropExpiredSleep()
        guard let t = current, let id = t.videoId, let url = Tapedeck.shared.streamURL(id) else { return }
        problem = nil
        finishSent = false
        artwork = nil
        recoveries = 0
        let item = makeItem(url: url, track: t, id: id)
        #if CW_REMOTE
        debugNote("start \(t.title)")
        #endif
        avp.replaceCurrentItem(with: item)
        try? AVAudioSession.sharedInstance().setActive(true)
        avp.play()
        send("play", t)
        if (t.duration ?? 0) <= 0 { lookUpLength(id) }
        if q.upcoming.count <= 1 { topUpAutoplay(thenPlay: false) }  // so Up Next already shows what's coming
        prefetchUpcoming()
        loadArtwork(for: t)
        changed()
    }

    /// The stream for `t`, watched: playing resets the skip count; failing asks the server why (see `streamFailed`).
    private func makeItem(url: URL, track t: Track, id: String) -> AVPlayerItem {
        let item = AVPlayerItem(url: url)
        statusObs = item.observe(\.status) { [weak self] it, _ in
            if it.status == .readyToPlay { DispatchQueue.main.async { self?.skipsInARow = 0 }; return }
            guard it.status == .failed else { return }
            Tapedeck.shared.streamProblem(id) { msg in
                self?.streamFailed(t, item: it, serverSaid: msg, fallback: it.error?.localizedDescription ?? "Can't play this song")
            }
        }
        return item
    }

    /// The connection dropped (the server has no complaint): the same song again from where it stopped.
    private func resumeCurrent(at seconds: Double) {
        guard let t = current, let id = t.videoId, let url = Tapedeck.shared.streamURL(id) else { return }
        avp.replaceCurrentItem(with: makeItem(url: url, track: t, id: id))
        avp.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        avp.play()
        changed()
    }

    /// Recent plays come without a length (history rows have none) and AVPlayer's guess is twice too long: ask tapedeck.
    private func lookUpLength(_ id: String) {
        Tapedeck.shared.get("api/track/\(id)", [:], as: Track.self) { [weak self] r in
            guard let self = self, case .success(let t) = r, let d = t.duration, d > 0 else { return }
            self.q.setDuration(id, d)
            self.updateNowPlaying()
            self.changed()
        }
    }

    /// Called before the current song is replaced: skip (< 30 s) or finish (≥ 90 %).
    private func leaveCurrent() {
        guard let t = current else { return }
        if let ev = EventRules.onLeave(elapsed: elapsed, duration: duration, finishSent: finishSent) { send(ev, t) }
        finishSent = true
        avp.pause()
    }

    #if CW_REMOTE
    private(set) var debugLog: [String] = []
    func debugNote(_ s: String) { debugLog.append("\(String(format: "%.1f", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000))) \(s)"); if debugLog.count > 40 { debugLog.removeFirst() } }
    func debugState() -> String {
        let it = avp.currentItem
        return ["current=\(current?.title ?? "nil") id=\(current?.videoId ?? "nil")",
                "elapsed=\(elapsed) duration=\(duration.map { "\($0)" } ?? "nil") itemDuration=\(it?.duration.seconds ?? -1)",
                "rate=\(avp.rate) itemStatus=\(it?.status.rawValue ?? -1) timeControl=\(avp.timeControlStatus.rawValue) error=\(it?.error?.localizedDescription ?? "nil")",
                "upcoming=\(q.upcoming.map { $0.title })", "problem=\(problem ?? "nil")"].joined(separator: "\n") + "\n--\n" + debugLog.joined(separator: "\n")
    }
    #endif

    @objc private func itemEnded(_ n: Notification) {
        #if CW_REMOTE
        debugNote("didPlayToEnd current=\((n.object as? AVPlayerItem) === avp.currentItem)")
        #endif
        guard (n.object as? AVPlayerItem) === avp.currentItem, let t = current else { return }
        if !finishSent { send("finish", t); finishSent = true }
        advance(natural: true)
    }

    /// Failing in its last seconds is the end of the song (see `EventRules.failedAtEnd`); earlier, say why.
    @objc private func itemFailedToEnd(_ n: Notification) {
        #if CW_REMOTE
        debugNote("failedToPlayToEnd at \(elapsed) err=\(((n.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey]) as? Error)?.localizedDescription ?? "nil")")
        #endif
        guard let item = n.object as? AVPlayerItem, item === avp.currentItem, let t = current, let id = t.videoId else { return }
        if EventRules.failedAtEnd(elapsed: elapsed, duration: duration) { itemEnded(n); return }
        Tapedeck.shared.streamProblem(id) { [weak self] msg in
            self?.streamFailed(t, item: item, serverSaid: msg, fallback: "Can't play this song")
        }
    }

    /// `serverSaid` is tapedeck's own reason (nil: it had no complaint, so the connection dropped: try the same song
    /// again, twice). A song the server refuses is skipped with a short notice, not an alert (Cavelock, owner
    /// 2026-11-03). After three in a row, or with nothing to play next, it stops and says why on the player. No skip
    /// event is sent: the listener didn't skip anything, so Genius must not learn from it.
    private func streamFailed(_ t: Track, item: AVPlayerItem, serverSaid: String?, fallback: String) {
        // The listener already moved on, or this item was already handled (a drop can raise both the status and the
        // failed-to-end notification, and each asks the server why).
        guard current?.videoId == t.videoId, item === avp.currentItem else { return }
        if serverSaid == nil, recoveries < 2 { recoveries += 1; recoveredAt = elapsed; resumeCurrent(at: elapsed); return }
        let why = serverSaid ?? fallback
        let hasNext = q.nextIndex(repeatAll: repeatMode == .all) != nil || autoplayOn
        switch StreamRules.action(hasNext: hasNext, skippedInARow: skipsInARow) {
        case .skip:
            skipsInARow += 1
            Toast.show("Skipped “\(t.title)”. \(why)")
            finishSent = true
            avp.pause()
            advance(natural: false)
        case .stop:
            skipsInARow = 0
            problem = why
            Toast.show("Couldn't play “\(t.title)”. \(why)", seconds: 10)
            changed()
        }
    }

    /// Autoplay: when the queue is about to run out, ask tapedeck what to play after the last song (YouTube Music's
    /// Up Next re-ranked by Genius), leaving out everything already played or queued. `thenPlay`: the queue has
    /// ended, so start the first one.
    private func topUpAutoplay(thenPlay: Bool) {
        guard autoplayOn, repeatMode != .all, !fetchingAutoplay, let seed = q.items.last?.videoId else { return }
        fetchingAutoplay = true
        let exclude = q.items.compactMap { $0.videoId }.suffix(150).joined(separator: ",")
        Tapedeck.shared.get("api/autoplay/\(seed)", ["exclude": exclude, "limit": "10"], as: Tracks.self) { [weak self] r in
            guard let self = self else { return }
            self.fetchingAutoplay = false
            guard self.autoplayOn, case .success(let more) = r else { if thenPlay { self.nothingNext() }; return }
            let atEnd = self.q.nextIndex(repeatAll: false) == nil
            self.q.appendAutoplay(more.items.filter { $0.isSong })
            if thenPlay && atEnd, let i = self.q.nextIndex(repeatAll: false) { self.q.go(to: i); self.startCurrent() }
            else if thenPlay && atEnd { self.nothingNext() }
            else { self.prefetchUpcoming(); self.changed() }
        }
    }

    /// The queue ended and Autoplay found nothing: say so on the player instead of sitting silent.
    private func nothingNext() { problem = problem ?? "Couldn't find a next song"; changed() }

    private func tick() {
        if recoveries > 0, elapsed > recoveredAt + 20 { recoveries = 0 }
        if sleep.expired() {
            sleep.cancel()
            avp.pause()
            Toast.show("Sleep timer: paused")
            changed()
            return
        }
        if !finishSent, let t = current, EventRules.reachedFinish(elapsed: elapsed, duration: duration) {
            send("finish", t); finishSent = true
        }
        // tapedeck's length, never AVPlayer's: the item doesn't end by itself (see `EventRules.ranPastEnd`).
        if let t = current, EventRules.ranPastEnd(elapsed: elapsed, duration: t.duration) {
            #if CW_REMOTE
            debugNote("ran past \(t.duration ?? 0) at \(elapsed): ending it")
            #endif
            if !finishSent { send("finish", t); finishSent = true }
            avp.pause()
            advance(natural: true)
            return
        }
        NotificationCenter.default.post(name: .playerTick, object: nil)
        updateNowPlaying()
    }

    private func prefetchUpcoming() {
        let ids = upcoming.prefix(2).compactMap { $0.videoId }
        if !ids.isEmpty { Tapedeck.shared.post("api/prefetch", PrefetchBody(video_ids: ids)) }
    }

    private func send(_ event: String, _ t: Track) {
        Tapedeck.shared.post("api/events", EventBody(track: t, event: event)) { r in
            if case .failure(let e) = r { NSLog("clickwheel: event %@ failed: %@", event, e.localizedDescription) }
        }
    }

    private func changed() {
        NotificationCenter.default.post(name: .playerChanged, object: nil)
        updateNowPlaying()
    }

    @objc private func interrupted(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: raw) == .ended,
              let o = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
              AVAudioSession.InterruptionOptions(rawValue: o).contains(.shouldResume) else { return }
        avp.play()
        changed()
    }

    // MARK: lock screen

    private func loadArtwork(for t: Track) {
        ImageLoader.shared.load(Tapedeck.shared.coverURL(t.cover, size: 600)) { [weak self] img in
            guard let self = self, let img = img, self.current == t else { return }
            let square = img.squareCropped()
            self.artwork = MPMediaItemArtwork(boundsSize: square.size) { _ in square }
            self.updateNowPlaying()
        }
    }

    private func updateNowPlaying() {
        guard let t = current else { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil; return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: t.title,
            MPMediaItemPropertyArtist: t.artistLine,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let a = t.album { info[MPMediaItemPropertyAlbumTitle] = a }
        if let d = duration { info[MPMediaItemPropertyPlaybackDuration] = d }
        if let art = artwork { info[MPMediaItemPropertyArtwork] = art }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func setupRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in self?.dropExpiredSleep(); self?.avp.play(); self?.changed(); return .success }
        c.pauseCommand.addTarget { [weak self] _ in self?.avp.pause(); self?.changed(); return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in self?.next(); return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in self?.previous(); return .success }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            guard let e = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seek(to: e.positionTime); return .success
        }
    }
}
