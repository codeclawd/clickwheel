import UIKit

enum Item {
    case track(Track, number: Int?)                       // song row, or album/artist/playlist row
    case shelf(String, [Track], seeAll: (() -> Void)?)   // horizontal cards
    case link(String, detail: String?, action: () -> Void)
    case recent(Track, ago: String, ids: [Int])   // ids: its history entries, for Remove (`ago`: what shows beside the artist)
    case header(String)                           // a section title ("Songs", "Today")
}

/// Base screen: optional back bar, a header, rows, a status line. Every page in the app is one of these.
class Page: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let pageTitle: String
    let table = UITableView(frame: .zero, style: .plain)
    private let status = StatusLabel()
    var items: [Item] = [] { didSet { table.reloadData(); updateStatus() } }
    var statusText: String? { didSet { updateStatus() } }
    var isRoot: Bool { navigationController?.viewControllers.first === self }

    init(title: String) { pageTitle = title; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError() }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    /// Subclasses return their header (large title, hero…). Built once in viewDidLoad.
    func makeHeader(width: CGFloat) -> UIView { Page.largeTitle(pageTitle, subtitle: nil, width: width) }
    func load() {}

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Style.bg
        table.frame = view.bounds
        table.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.indicatorStyle = .white
        table.dataSource = self
        table.delegate = self
        table.register(TrackCell.self, forCellReuseIdentifier: "track")
        table.contentInsetAdjustmentBehavior = .never
        view.addSubview(table)

        var header = makeHeader(width: view.bounds.width)
        if !isRoot {
            let wrap = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: header.bounds.height + 44))
            let back = IconButton("chevron.left", size: 19, weight: .medium)
            back.frame = CGRect(x: 8, y: 20, width: 44, height: 44)
            back.addTarget(self, action: #selector(goBack), for: .touchUpInside)
            header.frame.origin.y = 44
            wrap.addSubview(header)
            wrap.addSubview(back)
            header = wrap
        }
        table.tableHeaderView = header
        status.frame = CGRect(x: 30, y: header.bounds.height + 30, width: view.bounds.width - 60, height: 64)
        status.isHidden = true
        status.isUserInteractionEnabled = true
        status.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(retry)))
        table.addSubview(status)
        let refresh = UIRefreshControl()
        refresh.tintColor = Style.secondary
        refresh.addTarget(self, action: #selector(pulled(_:)), for: .valueChanged)
        table.refreshControl = refresh
        updateInsets()
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: .playerChanged, object: nil)
        load()
    }

    @objc func playerChanged() { table.reloadData() }
    /// Pull to refresh, or tap an error line: load again (the server may have restarted).
    @objc private func pulled(_ r: UIRefreshControl) { load(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { r.endRefreshing() } }
    @objc private func retry() { if failed { load() } }
    private var failed = false     // the playing row is shown in bold
    func updateInsets() { table.contentInset.bottom = Root.bottomInset; table.scrollIndicatorInsets.bottom = Root.bottomInset }
    private func updateStatus() { status.text = statusText; status.isHidden = statusText == nil || !items.isEmpty }
    @objc func goBack() { navigationController?.popViewController(animated: true) }

    /// Fill from an API result; errors and empty results become the status line.
    func show<T>(_ r: Result<T, Error>, empty: String, _ make: (T) -> [Item]) {
        switch r {
        case .success(let v): items = make(v); statusText = items.isEmpty ? empty : nil
        case .failure(let e): items = []; statusText = e.localizedDescription + "\nTap to try again"
        }
        if case .failure = r { failed = true } else { failed = false }
    }

    // MARK: shared builders

    static func largeTitle(_ title: String, subtitle: String?, width: CGFloat) -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: width, height: subtitle == nil ? 72 : 90))
        let t = UILabel(frame: CGRect(x: Style.side, y: 30, width: width - 2 * Style.side, height: 36))
        t.text = title; t.font = Style.font(28, .bold); t.textColor = Style.ink
        v.addSubview(t)
        if let s = subtitle {
            let l = UILabel(frame: CGRect(x: Style.side, y: 66, width: width - 2 * Style.side, height: 18))
            l.text = s; l.font = Style.font(13); l.textColor = Style.secondary
            v.addSubview(l)
        }
        return v
    }

    /// Cover + title + detail, then Play / Shuffle (album, playlist, artist, "see all").
    func hero(cover: String?, title: String, detail: String, round: Bool, width: CGFloat) -> (UIView, UILabel) {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: width, height: 196))
        let c = CoverView(radius: round ? 60 : 6)
        c.frame = CGRect(x: Style.side, y: 4, width: 120, height: 120)
        c.set(cover, size: 400)
        // Title (up to 2 lines) and detail (up to 2 lines) sit bottom-aligned beside the cover.
        let tw = width - Style.side * 2 - 134
        let t = UILabel(frame: CGRect(x: Style.side + 134, y: 4, width: tw, height: 50))
        t.text = title; t.font = Style.font(18, .bold); t.textColor = Style.ink; t.numberOfLines = 2
        t.frame.size.height = min(46, t.sizeThatFits(CGSize(width: tw, height: 46)).height)
        let d = UILabel(frame: CGRect(x: Style.side + 134, y: 0, width: tw, height: 34))
        d.text = detail; d.font = Style.font(13); d.textColor = Style.secondary; d.numberOfLines = 2
        d.frame.origin.y = 124 - 34
        t.frame.origin.y = d.frame.minY - 4 - t.frame.height
        let half = (width - Style.side * 2 - 10) / 2
        let play = Pill("Play", symbol: "play.fill"), shuf = Pill("Shuffle", symbol: "shuffle")
        play.frame = CGRect(x: Style.side, y: 142, width: half, height: 36)
        shuf.frame = CGRect(x: Style.side + half + 10, y: 142, width: half, height: 36)
        play.addTarget(self, action: #selector(playAll), for: .touchUpInside)
        shuf.addTarget(self, action: #selector(shuffleAll), for: .touchUpInside)
        [c, t, d, play, shuf].forEach(v.addSubview)
        return (v, d)
    }

    var songs: [Track] {
        items.compactMap {
            if case let .track(t, _) = $0, t.isSong { return t }
            if case let .recent(t, _, _) = $0 { return t }
            return nil
        }
    }
    @objc func playAll() { Player.shared.play(songs, start: 0, from: pageTitle) }
    @objc func shuffleAll() { Player.shared.play(songs, start: -1, from: pageTitle, shuffled: true) }

    // MARK: table

    func numberOfSections(in t: UITableView) -> Int { 1 }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { items.count }

    func tableView(_ t: UITableView, heightForRowAt ip: IndexPath) -> CGFloat {
        switch items[ip.row] {
        case .shelf: return ShelfView.height
        case .link(_, let d, _): return d == nil ? 52 : 60
        case .header: return 40
        case .track, .recent: return TrackCell.height
        }
    }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        switch items[ip.row] {
        case let .track(tr, n):
            let c = t.dequeueReusableCell(withIdentifier: "track", for: ip) as! TrackCell
            c.set(tr, number: n, round: tr.kind == "artist")
            c.onMore = { [weak self] in self?.present(Sheet(track: tr, from: self?.pageTitle ?? ""), animated: true) }
            c.more.isHidden = !tr.isSong
            return c
        case let .recent(tr, ago, _):
            let c = t.dequeueReusableCell(withIdentifier: "track", for: ip) as! TrackCell
            c.set(tr, detail: [tr.artistLine, ago].filter { !$0.isEmpty }.joined(separator: " · "))
            c.onMore = { [weak self] in self?.present(Sheet(track: tr, from: "Recently Played"), animated: true) }
            c.more.isHidden = false
            return c
        case let .shelf(title, list, seeAll):
            let c = UITableViewCell()
            c.backgroundColor = .clear
            c.selectionStyle = .none
            let s = ShelfView(frame: c.contentView.bounds)
            s.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            s.set(title: title, items: list)
            s.onSelect = { [weak self] tr, all in self?.open(tr, among: all, context: title) }
            s.onSeeAll = seeAll
            c.contentView.addSubview(s)
            return c
        case let .header(text):
            let c = UITableViewCell()
            c.backgroundColor = .clear
            c.selectionStyle = .none
            let l = UILabel(frame: CGRect(x: Style.side, y: 10, width: t.bounds.width - Style.side * 2, height: 24))
            l.autoresizingMask = [.flexibleWidth]
            l.text = text; l.font = Style.font(17, .bold); l.textColor = Style.ink
            c.contentView.addSubview(l)
            return c
        case let .link(text, detail, _):
            let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            c.backgroundColor = .clear
            c.textLabel?.text = text; c.textLabel?.font = Style.font(16); c.textLabel?.textColor = Style.ink
            c.detailTextLabel?.text = detail; c.detailTextLabel?.font = Style.font(13); c.detailTextLabel?.textColor = Style.secondary
            c.selectedBackgroundView = UIView(); c.selectedBackgroundView?.backgroundColor = Style.raised
            c.indentationLevel = 1; c.indentationWidth = Style.side - 15
            return c
        }
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        switch items[ip.row] {
        case let .track(tr, _): open(tr, among: songs, context: pageTitle)
        case let .recent(tr, _, _): open(tr, among: songs, context: "Recently Played")
        case let .link(_, _, action): action()
        case .shelf, .header: break
        }
    }

    /// Swipe left on a Recent row: Remove (pages that support it override `removeRecent`).
    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        guard case let .recent(_, _, ids) = items[ip.row], !ids.isEmpty, canRemoveRecent else { return nil }
        let remove = UIContextualAction(style: .destructive, title: "Remove") { [weak self] _, _, done in
            self?.removeRecent(ids: ids, row: ip.row)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [remove])
    }
    var canRemoveRecent: Bool { false }
    func removeRecent(ids: [Int], row: Int) {}

    /// Songs play (the list becomes the queue); everything else opens its page.
    func open(_ t: Track, among list: [Track], context: String) {
        switch t.kind {
        case "album": if let id = t.albumId { Root.shared?.push(AlbumPage(id: id, title: t.title, cover: t.cover)) }
        case "artist": if let id = t.artistId { Root.shared?.push(ArtistPage(id: id, title: t.title, cover: t.cover)) }
        case "playlist": if let id = t.playlistId { Root.shared?.push(PlaylistPage(id: id, title: t.title, cover: t.cover)) }
        default:
            let queue = list.filter { $0.isSong }
            Player.shared.play(queue.isEmpty ? [t] : queue, start: queue.firstIndex(of: t) ?? 0, from: context)
        }
    }

    static func rows(_ list: [Track], numbered: Bool = false) -> [Item] {
        list.enumerated().map { .track($0.element, number: numbered ? $0.offset + 1 : nil) }
    }
}

// MARK: - Genius (home)

final class GeniusPage: Page {
    init() { super.init(title: "Genius") }
    required init?(coder: NSCoder) { fatalError() }
    override func makeHeader(width: CGFloat) -> UIView { Page.largeTitle("Genius", subtitle: "Built from what you play", width: width) }
    override func load() {
        statusText = "Loading…"
        Tapedeck.shared.get("api/feed", as: Feed.self) { [weak self] r in
            self?.show(r, empty: "Nothing yet. Play a few songs and Genius fills in.") { feed in
                feed.shelves.filter { !$0.items.isEmpty }.map { s in
                    .shelf(s.title, s.items, seeAll: { [weak self] in
                        let ids = s.items.prefix(3).compactMap { $0.videoId }
                        if !ids.isEmpty { Tapedeck.shared.post("api/prefetch", ["video_ids": ids]) }
                        self?.navigationController?.pushViewController(ListPage(title: s.title, subtitle: s.subtitle, list: s.items), animated: true)
                    })
                }
            }
        }
    }
}

/// A shelf's "See all", or any plain list of tracks.
final class ListPage: Page {
    private let subtitle: String?, list: [Track]
    init(title: String, subtitle: String?, list: [Track]) { self.subtitle = subtitle; self.list = list; super.init(title: title) }
    required init?(coder: NSCoder) { fatalError() }
    override func makeHeader(width: CGFloat) -> UIView {
        let hasSongs = list.contains { $0.isSong }
        guard hasSongs else { return Page.largeTitle(pageTitle, subtitle: subtitle, width: width) }
        return hero(cover: list.first?.cover, title: pageTitle, detail: subtitle ?? "\(list.count) songs", round: false, width: width).0
    }
    override func load() { items = Page.rows(list) }
}

// MARK: - Album / playlist / artist

final class AlbumPage: Page {
    private let id: String, cover: String?
    private var detail: UILabel?
    init(id: String, title: String, cover: String?) { self.id = id; self.cover = cover; super.init(title: title) }
    required init?(coder: NSCoder) { fatalError() }
    override func makeHeader(width: CGFloat) -> UIView {
        let (v, d) = hero(cover: cover, title: pageTitle, detail: "Album", round: false, width: width)
        detail = d
        return v
    }
    override func load() {
        statusText = "Loading…"
        Tapedeck.shared.get("api/album/\(id)", as: Album.self) { [weak self] r in
            if case .success(let a) = r {
                let mins = Int(a.tracks.compactMap { $0.duration }.reduce(0, +) / 60)
                self?.detail?.text = [a.artists?.joined(separator: ", "), a.year, "\(a.tracks.count) songs", mins > 0 ? "\(mins) min" : nil].compactMap { $0 }.joined(separator: " · ")
                let ids = a.tracks.prefix(3).compactMap { $0.videoId }
                if !ids.isEmpty { Tapedeck.shared.post("api/prefetch", ["video_ids": ids]) }
            }
            self?.show(r, empty: "No songs on this album") { a in
                Page.rows(a.tracks.map { t in var t = t; if t.cover == nil { t.cover = a.cover }; if t.album == nil { t.album = a.title }; return t }, numbered: true)
            }
        }
    }
}

final class PlaylistPage: Page {
    private let id: String, cover: String?
    private var detail: UILabel?
    init(id: String, title: String, cover: String?) { self.id = id; self.cover = cover; super.init(title: title) }
    required init?(coder: NSCoder) { fatalError() }
    override func makeHeader(width: CGFloat) -> UIView {
        let (v, d) = hero(cover: cover, title: pageTitle, detail: "Playlist", round: false, width: width)
        detail = d
        return v
    }
    override func load() {
        statusText = "Loading…"
        Tapedeck.shared.get("api/playlist/\(id)", as: Playlist.self) { [weak self] r in
            if case .success(let p) = r { self?.detail?.text = "Playlist · \(p.tracks.count) songs" }
            self?.show(r, empty: "This playlist is empty") { Page.rows($0.tracks) }
        }
    }
}

final class ArtistPage: Page {
    private let id: String, cover: String?
    init(id: String, title: String, cover: String?) { self.id = id; self.cover = cover; super.init(title: title) }
    required init?(coder: NSCoder) { fatalError() }
    override func makeHeader(width: CGFloat) -> UIView { hero(cover: cover, title: pageTitle, detail: "Artist", round: true, width: width).0 }
    override func load() {
        statusText = "Loading…"
        Tapedeck.shared.get("api/artist/\(id)", as: Artist.self) { [weak self] r in
            self?.show(r, empty: "Nothing here") { a in
                var out = Page.rows(Array((a.songs ?? []).prefix(8)))
                if let al = a.albums, !al.isEmpty { out.append(.shelf("Albums", al, seeAll: nil)) }
                if let s = a.singles, !s.isEmpty { out.append(.shelf("Singles", s, seeAll: nil)) }
                return out
            }
        }
    }
}

// MARK: - Search

final class SearchPage: Page, UITextFieldDelegate {
    let field = UITextField()
    private var kind = "all"
    private var chips: [Pill] = []
    private var typedSerial = 0          // debounce: only the last keystroke in 0.4 s runs a search
    private static let recentKey = "recentSearches"
    private var recent: [String] {
        get { UserDefaults.standard.stringArray(forKey: SearchPage.recentKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: SearchPage.recentKey) }
    }

    init() { super.init(title: "Search") }
    required init?(coder: NSCoder) { fatalError() }

    override func makeHeader(width: CGFloat) -> UIView {
        let v = Page.largeTitle("Search", subtitle: nil, width: width)
        v.frame.size.height = 168
        let box = UIView(frame: CGRect(x: Style.side, y: 80, width: width - 2 * Style.side, height: 40))
        box.backgroundColor = Style.raised
        box.layer.cornerRadius = 10
        let glass = UIImageView(image: Style.symbol("magnifyingglass", 15))
        glass.tintColor = Style.secondary
        glass.frame = CGRect(x: 10, y: 0, width: 22, height: 40)
        glass.contentMode = .center
        field.frame = CGRect(x: 36, y: 0, width: box.bounds.width - 40, height: 40)
        field.font = Style.font(16)
        field.textColor = Style.ink
        field.tintColor = Style.ink
        field.attributedPlaceholder = NSAttributedString(string: "Songs, albums, artists", attributes: [.foregroundColor: Style.secondary])
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .search
        field.autocorrectionType = .no
        field.keyboardAppearance = .dark
        field.delegate = self
        field.addTarget(self, action: #selector(typed), for: .editingChanged)
        box.addSubview(glass); box.addSubview(field)
        v.addSubview(box)
        // Four equal chips: they fit the SE's 320 pt width whatever the labels measure.
        let names = ["All", "Songs", "Albums", "Artists"], gap: CGFloat = 8
        let cw = (width - 2 * Style.side - gap * CGFloat(names.count - 1)) / CGFloat(names.count)
        chips = names.enumerated().map { i, name in
            let c = Pill(name, height: 32)
            c.titleLabel?.font = Style.font(13, .semibold)
            c.contentEdgeInsets = .zero
            c.frame = CGRect(x: Style.side + CGFloat(i) * (cw + gap), y: 128, width: cw, height: 32)
            c.isOn = name == "All"
            c.addTarget(self, action: #selector(pick(_:)), for: .touchUpInside)
            v.addSubview(c)
            return c
        }
        return v
    }

    /// An empty box shows the last searches; a typed one searches again (pull to refresh).
    override func load() {
        if !(field.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty { run(); return }
        let terms = recent
        if terms.isEmpty { items = []; statusText = "Search tapedeck: everything on YouTube Music, no account"; return }
        statusText = nil
        items = [.header("Recent Searches")]
            + terms.map { term in Item.link(term, detail: nil, action: { [weak self] in self?.search(term) }) }
            + [.link("Clear Recent Searches", detail: nil, action: { [weak self] in self?.recent = []; self?.load() })]
    }

    private func search(_ term: String) {
        field.text = term
        field.resignFirstResponder()
        remember()
        run()
    }

    private func remember() { recent = RecentSearches.adding(field.text ?? "", to: recent) }

    @objc private func pick(_ c: Pill) {
        kind = (c.title(for: .normal) ?? "Songs").lowercased()
        chips.forEach { $0.isOn = $0 === c }
        run()
    }

    // Not DispatchWorkItem: built with Xcode 27's SDK, `DispatchWorkItem { }` binds a Dispatch overlay initializer that
    // iOS 13 doesn't have, and the app aborted on the first keystroke (found on the SE, 2026-11-27).
    @objc private func typed() {
        typedSerial += 1
        let mine = typedSerial
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self = self, self.typedSerial == mine else { return }
            self.run()
        }
    }

    func textFieldShouldReturn(_ tf: UITextField) -> Bool { typedSerial += 1; remember(); run(); tf.resignFirstResponder(); return true }

    /// Search results aren't a playlist: a song plays alone and Autoplay picks what matches it, instead of the other
    /// results (searching "The House" queued every other song called The House).
    override func open(_ t: Track, among list: [Track], context: String) {
        remember()   // a search you opened a result from counts, even if you never pressed Search
        super.open(t, among: t.isSong ? [t] : list, context: context)
    }
    func scrollViewWillBeginDragging(_ s: UIScrollView) { field.resignFirstResponder() }

    func run() {
        let q = (field.text ?? "").trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { items = []; load(); return }
        statusText = "Searching…"
        if items.isEmpty { table.reloadData() }
        let asked = (q, kind)
        func isCurrent(_ s: SearchPage) -> Bool { asked == ((s.field.text ?? "").trimmingCharacters(in: .whitespaces), s.kind) }
        let none = "No results for “\(q)”"
        if kind == "all" {
            // One call for all three lists (docs/api.md: kind=all, about 0.5 s against 1.3 s for three).
            Tapedeck.shared.get("api/search", ["q": q, "kind": "all", "limit": "10"], as: SearchAll.self) { [weak self] r in
                guard let self = self, isCurrent(self) else { return }
                if case .failure(TapedeckError.http(let code, _)) = r, code == 400 || code == 422 {
                    // A tapedeck that doesn't know "all" yet: songs only, rather than an error.
                    Tapedeck.shared.get("api/search", ["q": q, "kind": "songs", "limit": "25"], as: Tracks.self) { [weak self] r2 in
                        guard let self = self, isCurrent(self) else { return }
                        self.show(r2, empty: none) { Page.rows($0.items) }
                    }
                    return
                }
                self.show(r, empty: none) { all in SearchSections.build(all).flatMap { [Item.header($0.title)] + Page.rows($0.items) } }
            }
            return
        }
        Tapedeck.shared.get("api/search", ["q": q, "kind": kind, "limit": "25"], as: Tracks.self) { [weak self] r in
            guard let self = self, isCurrent(self) else { return }
            self.show(r, empty: none) { Page.rows($0.items) }
        }
    }
}

// MARK: - Library

final class LibraryPage: Page {
    private var which = "history"
    private var chips: [Pill] = []
    private let clear = UIButton(type: .system)
    init() { super.init(title: "Library") }
    required init?(coder: NSCoder) { fatalError() }

    override func makeHeader(width: CGFloat) -> UIView {
        let v = Page.largeTitle("Library", subtitle: nil, width: width)
        v.frame.size.height = 120
        var x = Style.side
        chips = [("Recent", "history"), ("Liked", "likes"), ("Saved", "library")].map { name, key in
            let c = Pill(name, height: 32)
            c.titleLabel?.font = Style.font(13, .semibold)
            c.sizeToFit()
            c.frame = CGRect(x: x, y: 78, width: c.bounds.width, height: 32)
            x += c.bounds.width + 8
            c.isOn = key == which
            c.accessibilityIdentifier = key
            c.addTarget(self, action: #selector(pick(_:)), for: .touchUpInside)
            v.addSubview(c)
            return c
        }
        clear.setTitle("Clear", for: .normal)
        clear.titleLabel?.font = Style.font(13)
        clear.setTitleColor(Style.secondary, for: .normal)
        clear.contentHorizontalAlignment = .right
        clear.frame = CGRect(x: width - 80, y: 78, width: 68, height: 32)
        clear.isHidden = which != "history"
        clear.addTarget(self, action: #selector(confirmClear), for: .touchUpInside)
        v.addSubview(clear)
        let server = UIButton(type: .system)
        server.setImage(Style.symbol("gear", 18), for: .normal)
        server.tintColor = Style.secondary
        server.frame = CGRect(x: width - 56, y: 30, width: 44, height: 36)
        server.addTarget(self, action: #selector(openServer), for: .touchUpInside)
        v.addSubview(server)
        return v
    }

    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); load() }

    @objc private func pick(_ c: Pill) {
        which = c.accessibilityIdentifier ?? "likes"
        chips.forEach { $0.isOn = $0 === c }
        clear.isHidden = which != "history"
        load()
    }

    override var canRemoveRecent: Bool { which == "history" }

    /// Remove one song from history: all its plays, finishes and skips (likes stay).
    override func removeRecent(ids: [Int], row: Int) {
        let group = DispatchGroup()
        var failed = false
        for id in ids {
            group.enter()
            Tapedeck.shared.delete("api/history/\(id)") { r in
                if case .failure(TapedeckError.http(404, _)) = r {} else if case .failure = r { failed = true }  // 404: already gone
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            if failed { self?.alert("Couldn't remove it", "Check the connection and try again.") }
            self?.load()
        }
    }

    func clearHistory() {
        Tapedeck.shared.delete("api/history") { [weak self] r in
            if case .failure(let e) = r { self?.alert("Couldn't clear history", e.localizedDescription) }
            else { Tapedeck.shared.get("api/feed", ["refresh": "1"], as: Feed.self) { _ in } }   // Genius starts again from what's left
            self?.load()
        }
    }

    @objc func confirmClear() {
        let a = UIAlertController(title: "Clear listening history?",
                                  message: "Your plays and skips are removed and Genius rebuilds from what's left. Liked songs stay.",
                                  preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Clear History", style: .destructive) { [weak self] _ in self?.clearHistory() })
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(a, animated: true)
    }

    private func alert(_ title: String, _ msg: String) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }

    @objc private func openServer() { navigationController?.pushViewController(ServerPage(), animated: true) }

    override func load() {
        let key = which
        if items.isEmpty { statusText = "Loading…" }
        if key == "history" {
            Tapedeck.shared.get("api/history", ["limit": "300"], as: [HistoryEvent].self) { [weak self] r in
                guard self?.which == key else { return }
                self?.show(r, empty: "Songs you play show up here") { evs in
                    // One heading per day; each row shows the time it was played.
                    HistoryRules.sections(recentlyPlayed(evs)).flatMap { day in
                        [Item.header(day.heading)] + day.items.map { Item.recent($0.track, ago: HistoryRules.time($0.ts), ids: $0.ids) }
                    }
                }
            }
            return
        }
        Tapedeck.shared.get("api/\(key)", key == "library" ? ["limit": "300"] : [:], as: Tracks.self) { [weak self] r in
            guard self?.which == key else { return }
            self?.show(r, empty: key == "likes" ? "Songs you like show up here" : "Songs you save to your library show up here") { Page.rows($0.items) }
        }
    }
}

// MARK: - Server

final class ServerPage: Page {
    private let urlField = UITextField(), tokenField = UITextField(), userField = UITextField(), passField = UITextField()
    private let note = UILabel()          // Connecting / Signing in / the result: in the header, next to the buttons
    private var keyboard: CGFloat = 0
    init() { super.init(title: "Server") }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardMoved(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        for f in [urlField, tokenField, userField, passField] { f.addTarget(self, action: #selector(fieldBegan(_:)), for: .editingDidBegin) }
    }

    /// The table doesn't move for the keyboard by itself: give it room, and bring the field being typed in into view.
    @objc private func keyboardMoved(_ n: Notification) {
        guard let end = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        keyboard = max(0, view.bounds.maxY - view.convert(end, from: nil).minY)
        updateInsets()
        if let f = [urlField, tokenField, userField, passField].first(where: { $0.isFirstResponder }) { fieldBegan(f) }
    }
    @objc private func fieldBegan(_ f: UITextField) {
        table.scrollRectToVisible(f.convert(f.bounds, to: table).insetBy(dx: 0, dy: -16), animated: true)
    }
    override func updateInsets() {
        table.contentInset.bottom = max(Root.bottomInset, keyboard)
        table.scrollIndicatorInsets.bottom = table.contentInset.bottom
    }
    private func say(_ s: String?) { note.text = s }

    override func makeHeader(width: CGFloat) -> UIView {
        let v = Page.largeTitle("Server", subtitle: "Your tapedeck", width: width)
        v.frame.size.height = 488
        func box(_ f: UITextField, _ place: String, y: CGFloat) {
            let b = UIView(frame: CGRect(x: Style.side, y: y, width: width - 2 * Style.side, height: 44))
            b.backgroundColor = Style.raised
            b.layer.cornerRadius = 10
            f.frame = b.bounds.insetBy(dx: 12, dy: 0)
            f.font = Style.font(16); f.textColor = Style.ink; f.tintColor = Style.ink
            f.autocapitalizationType = .none; f.autocorrectionType = .no; f.keyboardAppearance = .dark
            f.attributedPlaceholder = NSAttributedString(string: place, attributes: [.foregroundColor: Style.secondary])
            b.addSubview(f)
            v.addSubview(b)
        }
        box(urlField, "http://…:4540", y: 104)
        box(tokenField, Credentials.token == nil ? "Token" : "Token saved", y: 156)
        urlField.text = Credentials.serverURL
        urlField.keyboardType = .URL
        tokenField.isSecureTextEntry = true
        let go = Pill("Connect")
        go.frame = CGRect(x: Style.side, y: 208, width: 120, height: 36)
        go.addTarget(self, action: #selector(connect), for: .touchUpInside)
        v.addSubview(go)

        let or = UILabel(frame: CGRect(x: Style.side, y: 268, width: width - 2 * Style.side, height: 18))
        or.text = "Or sign in with a username"; or.font = Style.font(13); or.textColor = Style.secondary
        v.addSubview(or)
        box(userField, "Username", y: 292)
        box(passField, "Password", y: 344)
        passField.isSecureTextEntry = true
        passField.returnKeyType = .go
        passField.addTarget(self, action: #selector(signIn), for: .editingDidEndOnExit)
        let sign = Pill("Sign in")
        sign.frame = CGRect(x: Style.side, y: 396, width: 120, height: 36)
        sign.addTarget(self, action: #selector(signIn), for: .touchUpInside)
        v.addSubview(sign)
        note.frame = CGRect(x: Style.side, y: 442, width: width - 2 * Style.side, height: 40)
        note.numberOfLines = 2; note.font = Style.font(13); note.textColor = Style.secondary
        v.addSubview(note)
        return v
    }

    override func load() { check() }

    @objc private func connect() {
        view.endEditing(true)
        Credentials.serverURL = (urlField.text ?? "").trimmingCharacters(in: .whitespaces)
        if let t = tokenField.text, !t.isEmpty { Credentials.token = t; tokenField.text = "" }
        Credentials.apply()
        check()
    }

    /// `POST /api/login`: the reply's token replaces the saved one, then the server is checked.
    @objc private func signIn() {
        view.endEditing(true)
        let user = (userField.text ?? "").trimmingCharacters(in: .whitespaces), pass = passField.text ?? ""
        guard !user.isEmpty, !pass.isEmpty else { say("Enter a username and a password"); return }
        Credentials.serverURL = (urlField.text ?? "").trimmingCharacters(in: .whitespaces)
        Credentials.apply()
        say("Signing in…")
        Tapedeck.shared.login(username: user, password: pass) { [weak self] r in
            switch r {
            case .success(let reply):
                Credentials.token = reply.token
                Credentials.apply()
                self?.passField.text = ""
                self?.tokenField.attributedPlaceholder = NSAttributedString(string: "Token saved", attributes: [.foregroundColor: Style.secondary])
                self?.check()
            case .failure(let e): self?.say("Couldn't sign in: \(e.localizedDescription)")
            }
        }
    }

    private func check() {
        say("Checking…")
        Tapedeck.shared.get("api/whoami", as: WhoAmI.self) { [weak self] r in
            switch r {
            case .success(let w): self?.say(w.scope == "owner" ? "Connected" : "Connected with a limited token: likes and listening history need the owner token")
            case .failure(let e): self?.say("Not connected: \(e.localizedDescription)")
            }
        }
    }
}
