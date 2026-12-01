#if CW_REMOTE
import UIKit

/// Verification-only remote control (compiled only with -D CW_REMOTE; the build the owner keeps has none of this).
/// Post with `cwpost cw.<name>` on the phone. The search query comes from Documents/q.txt.
enum DebugRemote {
    static let names = ["genius", "search", "library", "seeall", "playfirst", "album", "artist", "np", "queue", "sheet", "close", "back", "next", "toggle", "shuffle", "lyrics", "playid", "token", "askclear", "doclear", "removefirst", "seekend", "state"]

    static func install() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        for n in names {
            CFNotificationCenterAddObserver(center, nil, { _, _, name, _, _ in
                guard let raw = name?.rawValue as String? else { return }
                DispatchQueue.main.async { DebugRemote.handle(String(raw.dropFirst(3))) }
            }, "cw.\(n)" as CFString, nil, .deliverImmediately)
        }
    }

    private static var top: UIViewController? {
        var v = UIApplication.shared.windows.first?.rootViewController
        while let p = v?.presentedViewController { v = p }
        return v
    }

    static func handle(_ cmd: String) {
        guard let root = Root.shared else { return }
        let page = root.currentStack.topViewController as? Page
        switch cmd {
        case "genius": root.dismiss(animated: false); root.select(0); root.currentStack.popToRootViewController(animated: false)
        case "library": root.dismiss(animated: false); root.select(2); root.currentStack.popToRootViewController(animated: false)
        case "search":
            root.dismiss(animated: false); root.select(1)
            root.currentStack.popToRootViewController(animated: false)
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let q = (try? String(contentsOf: docs.appendingPathComponent("q.txt"))) ?? "bon iver"
            if let s = root.currentStack.topViewController as? SearchPage { s.field.text = q.trimmingCharacters(in: .whitespacesAndNewlines); s.run() }
        case "seeall":   // first shelf's "See all"
            if let p = page, let first = p.items.first, case let .shelf(_, _, seeAll) = first { seeAll?() }
        case "playfirst":   // first song on the visible page (or in its first shelf)
            guard let p = page else { return }
            if let s = p.songs.first { p.open(s, among: p.songs, context: p.pageTitle) }
            else if let first = p.items.first, case let .shelf(title, list, _) = first, let s = list.first(where: { $0.isSong }) { p.open(s, among: list, context: title) }
        case "album", "artist":   // first album / artist row or card on the visible page
            guard let p = page else { return }
            let all = p.items.flatMap { item -> [Track] in
                if case let .track(t, _) = item { return [t] }
                if case let .shelf(_, l, _) = item { return l }
                return []
            }
            if let t = all.first(where: { $0.kind == cmd }) { p.open(t, among: [], context: p.pageTitle) }
            else if cmd == "album", let t = Player.shared.current, let id = t.albumId { root.push(AlbumPage(id: id, title: t.album ?? "Album", cover: t.cover)) }
        case "np": root.openNowPlaying()
        case "queue": (top as? NowPlayingScreen)?.openQueue()
        case "sheet": (top as? NowPlayingScreen)?.openMore()
        case "close": top?.dismiss(animated: false)
        case "back": root.currentStack.popViewController(animated: false)
        case "next": Player.shared.next()
        case "toggle": Player.shared.toggle()
        case "shuffle": Player.shared.toggleShuffle()
        case "lyrics": (top as? NowPlayingScreen)?.toggleLyrics()
        case "token":   // Documents/tok.txt → memory only (never the Keychain); relaunch restores the real token
            let f = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("tok.txt")
            if let t = try? String(contentsOf: f) { Tapedeck.shared.token = t.trimmingCharacters(in: .whitespacesAndNewlines) }
            try? FileManager.default.removeItem(at: f)
        case "askclear": (page as? LibraryPage)?.confirmClear()
        case "doclear": (page as? LibraryPage)?.clearHistory()
        case "removefirst":
            if let p = page as? LibraryPage, let i = p.items.firstIndex(where: { if case .recent = $0 { return true }; return false }),
               case let .recent(_, _, ids) = p.items[i] { p.removeRecent(ids: ids, row: i) }
        case "seekend":   // 3 s before tapedeck's length: what does the stream do at its real end?
            if let d = Player.shared.duration { Player.shared.seek(to: max(0, d - 3)) }
        case "state":     // Documents/state.txt: what the player and AVPlayer think
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try? Player.shared.debugState().write(to: docs.appendingPathComponent("state.txt"), atomically: true, encoding: .utf8)
        case "playid":   // the video id in Documents/q.txt
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            guard let id = (try? String(contentsOf: docs.appendingPathComponent("q.txt")))?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
            Tapedeck.shared.get("api/track/\(id)", as: Track.self) { r in
                if case .success(let t) = r { Player.shared.play([t], start: 0, from: "Remote"); root.openNowPlaying() }
            }
        default: break
        }
    }
}
#endif
