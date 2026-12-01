import UIKit

/// Full-screen player over the blurred cover (Apple Music reference). Swipe down or the chevron closes it.
final class NowPlayingScreen: UIViewController {
    private let backdrop = UIImageView(), cover = CoverView(radius: 8)
    private let contextLabel = UILabel(), titleLabel = UILabel(), artistLabel = UILabel(), problem = UILabel()
    private let heart = IconButton("heart", size: 22)
    private let artistB = UIButton(type: .custom)
    private let scrub = UISlider(), elapsedL = UILabel(), remainL = UILabel()
    private let prev = IconButton("backward.fill", size: 28), play = UIButton(), nextB = IconButton("forward.fill", size: 28)
    private let shuffleB = IconButton("shuffle", size: 17, color: Style.secondary)
    private let repeatB = IconButton("repeat", size: 17, color: Style.secondary)
    private let queueB = IconButton("list.bullet", size: 18, color: Style.secondary)
    private let lyricsB = IconButton("quote.bubble", size: 18, color: Style.secondary)
    private let lyricsView = LyricsView()
    private var shadowHost = UIView()
    private var showLyrics: Bool {
        get { UserDefaults.standard.bool(forKey: "showLyrics") }
        set { UserDefaults.standard.set(newValue, forKey: "showLyrics") }
    }
    private var scrubbing = false
    private var coverFor: String?

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Style.bg
        let W = view.bounds.width
        backdrop.frame = view.bounds
        backdrop.contentMode = .scaleAspectFill
        backdrop.clipsToBounds = true
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
        blur.frame = view.bounds
        let shade = UIView(frame: view.bounds)
        shade.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        [backdrop, blur, shade].forEach(view.addSubview)

        let down = IconButton("chevron.down", size: 19, weight: .medium)
        down.frame = CGRect(x: 8, y: 20, width: 44, height: 44)
        down.addTarget(self, action: #selector(close), for: .touchUpInside)
        let more = IconButton("ellipsis", size: 18)
        more.frame = CGRect(x: W - 52, y: 20, width: 44, height: 44)
        more.addTarget(self, action: #selector(openMore), for: .touchUpInside)
        contextLabel.frame = CGRect(x: 60, y: 20, width: W - 120, height: 44)
        contextLabel.font = Style.font(13); contextLabel.textColor = Style.secondary; contextLabel.textAlignment = .center

        let side: CGFloat = 256
        cover.frame = CGRect(x: (W - side) / 2, y: 70, width: side, height: side)
        cover.layer.shadowColor = UIColor.black.cgColor
        shadowHost.frame = cover.frame
        shadowHost.layer.shadowColor = UIColor.black.cgColor
        shadowHost.layer.shadowOpacity = 0.55
        shadowHost.layer.shadowRadius = 20
        shadowHost.layer.shadowOffset = CGSize(width: 0, height: 12)
        shadowHost.layer.shadowPath = UIBezierPath(roundedRect: CGRect(origin: .zero, size: cover.bounds.size), cornerRadius: 8).cgPath

        titleLabel.frame = CGRect(x: Style.side, y: cover.frame.maxY + 18, width: W - Style.side * 2 - 48, height: 24)
        titleLabel.font = Style.font(19, .semibold); titleLabel.textColor = Style.ink
        artistLabel.frame = CGRect(x: Style.side, y: titleLabel.frame.maxY + 2, width: W - Style.side * 2 - 48, height: 20)
        artistLabel.font = Style.font(15); artistLabel.textColor = Style.secondary
        // A bigger tap area over the artist's name than its 20 pt label: it opens the artist's page.
        artistB.frame = CGRect(x: Style.side, y: artistLabel.frame.minY - 6, width: artistLabel.frame.width, height: 32)
        artistB.addTarget(self, action: #selector(openArtist), for: .touchUpInside)
        heart.frame = CGRect(x: W - Style.side - 40, y: titleLabel.frame.minY + 2, width: 44, height: 44)
        heart.addTarget(self, action: #selector(tapHeart), for: .touchUpInside)

        scrub.frame = CGRect(x: Style.side - 2, y: artistLabel.frame.maxY + 12, width: W - Style.side * 2 + 4, height: 24)
        scrub.minimumTrackTintColor = Style.ink
        scrub.maximumTrackTintColor = UIColor.white.withAlphaComponent(0.16)
        scrub.setThumbImage(NowPlayingScreen.dot(9), for: .normal)
        scrub.setThumbImage(NowPlayingScreen.dot(15), for: .highlighted)
        scrub.addTarget(self, action: #selector(scrubStart), for: .touchDown)
        scrub.addTarget(self, action: #selector(scrubMove), for: .valueChanged)
        scrub.addTarget(self, action: #selector(scrubEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        for l in [elapsedL, remainL] { l.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular); l.textColor = Style.secondary }
        elapsedL.frame = CGRect(x: Style.side, y: scrub.frame.maxY, width: 80, height: 14)
        remainL.frame = CGRect(x: W - Style.side - 80, y: scrub.frame.maxY, width: 80, height: 14)
        remainL.textAlignment = .right
        problem.frame = CGRect(x: Style.side, y: scrub.frame.minY - 2, width: W - Style.side * 2, height: 40)
        problem.font = Style.font(13); problem.textColor = Style.ink; problem.numberOfLines = 2

        let cy = elapsedL.frame.maxY + 34
        play.frame = CGRect(x: (W - 62) / 2, y: cy - 31, width: 62, height: 62)
        play.backgroundColor = Style.ink
        play.layer.cornerRadius = 31
        play.tintColor = Style.bg
        play.addTarget(self, action: #selector(tapPlay), for: .touchUpInside)
        prev.frame = CGRect(x: W / 2 - 31 - 84, y: cy - 22, width: 56, height: 44)
        nextB.frame = CGRect(x: W / 2 + 31 + 28, y: cy - 22, width: 56, height: 44)
        prev.addTarget(self, action: #selector(tapPrev), for: .touchUpInside)
        nextB.addTarget(self, action: #selector(tapNext), for: .touchUpInside)

        // Lyrics take the cover's place, down to just above the title.
        lyricsView.frame = CGRect(x: 0, y: 64, width: W, height: titleLabel.frame.minY - 64 - 6)

        let uy = min(view.bounds.height - 50, cy + 44)
        lyricsB.frame = CGRect(x: 22, y: uy, width: 44, height: 40)
        shuffleB.frame = CGRect(x: W * 0.37 - 22, y: uy, width: 44, height: 40)
        repeatB.frame = CGRect(x: W * 0.63 - 22, y: uy, width: 44, height: 40)
        queueB.frame = CGRect(x: W - 66, y: uy, width: 44, height: 40)
        lyricsB.addTarget(self, action: #selector(toggleLyrics), for: .touchUpInside)
        shuffleB.addTarget(self, action: #selector(tapShuffle), for: .touchUpInside)
        repeatB.addTarget(self, action: #selector(tapRepeat), for: .touchUpInside)
        queueB.addTarget(self, action: #selector(openQueue), for: .touchUpInside)

        [down, contextLabel, more, shadowHost, cover, lyricsView, titleLabel, artistLabel, artistB, heart, scrub, elapsedL, remainL, problem, prev, play, nextB, shuffleB, repeatB, queueB, lyricsB].forEach(view.addSubview)
        applyLyricsMode(animated: false)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        view.addGestureRecognizer(pan)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .playerChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(tick), name: .playerTick, object: nil)
        refresh()
    }

    static func dot(_ d: CGFloat) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: d, height: d)).image { ctx in
            Style.ink.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: d, height: d))
        }
    }

    @objc private func refresh() {
        let p = Player.shared
        guard let t = p.current else { dismiss(animated: true); return }
        contextLabel.text = p.playingAutoplay ? "Autoplay" : p.context
        titleLabel.text = t.title
        artistLabel.text = t.artistLine
        artistB.isEnabled = t.artistId != nil
        heart.setSymbol((t.liked ?? false) ? "heart.fill" : "heart", size: 22)
        play.setImage(Style.symbol(p.isPlaying ? "pause.fill" : "play.fill", 24, .semibold), for: .normal)
        shuffleB.tintColor = p.shuffle ? Style.ink : Style.secondary
        repeatB.setSymbol(p.repeatMode == .one ? "repeat.1" : "repeat", size: 17)
        repeatB.tintColor = p.repeatMode == .off ? Style.secondary : Style.ink
        if showLyrics { lyricsView.load(for: t) }
        problem.text = p.problem.map { "Can't play this song: \($0)" }
        problem.isHidden = p.problem == nil
        [scrub, elapsedL, remainL].forEach { $0.isHidden = p.problem != nil }
        if coverFor != t.cover {
            coverFor = t.cover
            cover.set(t.cover, size: 600)
            ImageLoader.shared.load(Tapedeck.shared.coverURL(t.cover, size: 600)) { [weak self] img in
                guard self?.coverFor == t.cover else { return }
                self?.backdrop.image = img?.squareCropped()
            }
        }
        tick()
    }

    @objc private func tick() {
        guard !scrubbing else { return }
        let p = Player.shared
        let d = p.duration ?? 0
        let e = d > 0 ? min(p.elapsed, d) : p.elapsed
        scrub.maximumValue = Float(max(d, 1))
        scrub.value = Float(e)
        elapsedL.text = Style.time(e)
        remainL.text = d > 0 ? "-" + Style.time(d - e) : ""
        if showLyrics { lyricsView.tick(e) }
    }

    @objc func toggleLyrics() {
        showLyrics.toggle()
        applyLyricsMode(animated: true)
    }

    /// Lyrics on: the cover gives way to the lyrics; the title, scrubber and controls stay put.
    private func applyLyricsMode(animated: Bool) {
        let on = showLyrics
        if on { lyricsView.load(for: Player.shared.current) }
        lyricsB.tintColor = on ? Style.ink : Style.secondary
        let apply = {
            self.cover.alpha = on ? 0 : 1
            self.shadowHost.alpha = on ? 0 : 1
            self.lyricsView.alpha = on ? 1 : 0
        }
        if animated && !UIAccessibility.isReduceMotionEnabled { UIView.animate(withDuration: 0.25, animations: apply) } else { apply() }
        if on { lyricsView.tick(Player.shared.elapsed, jump: true) }
    }

    @objc private func scrubStart() { scrubbing = true }
    @objc private func scrubMove() {
        let d = Double(scrub.maximumValue), e = Double(scrub.value)
        elapsedL.text = Style.time(e)
        remainL.text = "-" + Style.time(d - e)
    }
    @objc private func scrubEnd() { scrubbing = false; Player.shared.seek(to: Double(scrub.value)) }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        let dy = g.translation(in: view).y
        switch g.state {
        case .changed: view.transform = CGAffineTransform(translationX: 0, y: max(0, dy))
        case .ended, .cancelled:
            if dy > 120 || g.velocity(in: view).y > 900 { close() }
            else { UIView.animate(withDuration: 0.25) { self.view.transform = .identity } }
        default: break
        }
    }

    @objc private func close() { dismiss(animated: true) }
    @objc private func openArtist() {
        guard let t = Player.shared.current, let id = t.artistId else { return }
        dismiss(animated: true) { Root.shared?.push(ArtistPage(id: id, title: t.artists?.first ?? "Artist", cover: nil)) }
    }
    @objc private func tapPlay() { Player.shared.toggle() }
    @objc private func tapPrev() { Player.shared.previous() }
    @objc private func tapNext() { Player.shared.next() }
    @objc private func tapHeart() { Player.shared.toggleLike() }
    @objc private func tapShuffle() { Player.shared.toggleShuffle() }
    @objc private func tapRepeat() { Player.shared.cycleRepeat() }
    @objc func openQueue() { present(QueueScreen(), animated: true) }
    @objc func openMore() {
        guard let t = Player.shared.current else { return }
        present(Sheet(track: t, from: Player.shared.context, inPlayer: true), animated: true)
    }
}

/// Up next: the current song, then the queue. Drag to reorder, swipe to remove, tap to play (Spotify / Apple Music references).
final class QueueScreen: UIViewController, UITableViewDataSource, UITableViewDelegate, UITableViewDragDelegate, UITableViewDropDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let shuffleP = Pill("Shuffle", symbol: "shuffle", height: 32), repeatP = Pill("Repeat", symbol: "repeat", height: 32)
    private let autoplayP = Pill("Autoplay", symbol: "wand.and.stars", height: 32)  // "infinity" is iOS 14+

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Style.bg
        let W = view.bounds.width
        let title = UILabel(frame: CGRect(x: Style.side, y: 22, width: W - 100, height: 30))
        title.text = "Up Next"; title.font = Style.font(22, .bold); title.textColor = Style.ink
        let done = UIButton(type: .system)
        done.setTitle("Done", for: .normal)
        done.titleLabel?.font = Style.font(16, .semibold)
        done.tintColor = Style.ink
        done.frame = CGRect(x: W - 78, y: 18, width: 64, height: 38)
        done.addTarget(self, action: #selector(close), for: .touchUpInside)
        let third = (W - Style.side * 2 - 16) / 3
        for (i, p) in [shuffleP, repeatP, autoplayP].enumerated() {
            p.frame = CGRect(x: Style.side + CGFloat(i) * (third + 8), y: 64, width: third, height: 32)
            p.contentEdgeInsets = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
            p.titleLabel?.adjustsFontSizeToFitWidth = true
        }
        shuffleP.addTarget(self, action: #selector(tapShuffle), for: .touchUpInside)
        repeatP.addTarget(self, action: #selector(tapRepeat), for: .touchUpInside)
        autoplayP.addTarget(self, action: #selector(tapAutoplay), for: .touchUpInside)
        table.frame = CGRect(x: 0, y: 106, width: W, height: view.bounds.height - 106)
        table.autoresizingMask = [.flexibleHeight]
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.dataSource = self
        table.delegate = self
        table.register(TrackCell.self, forCellReuseIdentifier: "track")
        // Drag to reorder (no edit-mode red circles), swipe left to remove: Spotify's queue.
        table.dragInteractionEnabled = true
        table.dragDelegate = self
        table.dropDelegate = self
        [title, done, shuffleP, repeatP, autoplayP, table].forEach(view.addSubview)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: .playerChanged, object: nil)
        reload()
    }

    @objc private func reload() {
        let p = Player.shared
        shuffleP.isOn = p.shuffle
        repeatP.isOn = p.repeatMode != .off
        repeatP.setTitle(p.repeatMode == .one ? "Repeat 1" : "Repeat", for: .normal)
        autoplayP.isOn = p.autoplayOn
        queued = p.upcomingQueued
        auto = p.upcomingAutoplay
        table.reloadData()
    }

    // Snapshots, so a row index always means the same song while the table shows it.
    private var queued: [Track] = [], auto: [Track] = []
    /// Index into Player.upcoming (queued songs first, then Autoplay's).
    private func upcomingIndex(_ ip: IndexPath) -> Int { ip.section == 1 ? ip.row : queued.count + ip.row }
    @objc private func tapAutoplay() { Player.shared.autoplayOn.toggle() }

    @objc private func close() { dismiss(animated: true) }
    @objc private func tapShuffle() { Player.shared.toggleShuffle() }
    @objc private func tapRepeat() { Player.shared.cycleRepeat() }

    func numberOfSections(in t: UITableView) -> Int { 3 }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int {
        s == 0 ? (Player.shared.current == nil ? 0 : 1) : s == 1 ? queued.count : auto.count
    }
    func tableView(_ t: UITableView, heightForRowAt ip: IndexPath) -> CGFloat { TrackCell.height }
    func tableView(_ t: UITableView, heightForHeaderInSection s: Int) -> CGFloat {
        (s == 1 && queued.isEmpty) || (s == 2 && auto.isEmpty) ? 0 : 36
    }
    func tableView(_ t: UITableView, viewForHeaderInSection s: Int) -> UIView? {
        let v = UIView()
        v.backgroundColor = Style.bg
        let l = UILabel(frame: CGRect(x: Style.side, y: 10, width: 280, height: 20))
        l.font = Style.font(15, .semibold); l.textColor = Style.ink
        l.text = s == 0 ? "Now Playing" : s == 2 ? "Autoplay"
            : (Player.shared.context.isEmpty ? "Playing next" : "Playing next from \(Player.shared.context)")
        l.textColor = s == 2 ? Style.secondary : Style.ink
        v.addSubview(l)
        return v
    }
    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: "track", for: ip) as! TrackCell
        let tr = ip.section == 0 ? Player.shared.current! : ip.section == 1 ? queued[ip.row] : auto[ip.row]
        c.set(tr)
        c.more.isHidden = true
        return c
    }
    func tableView(_ t: UITableView, canMoveRowAt ip: IndexPath) -> Bool { ip.section == 1 }
    func tableView(_ t: UITableView, moveRowAt s: IndexPath, to d: IndexPath) { Player.shared.moveUpcoming(from: s.row, to: d.row) }
    func tableView(_ t: UITableView, targetIndexPathForMoveFromRowAt s: IndexPath, toProposedIndexPath p: IndexPath) -> IndexPath {
        // Only your own queue reorders; Autoplay stays after it.
        p.section == 1 ? p : IndexPath(row: p.section == 0 ? 0 : max(queued.count - 1, 0), section: 1)
    }
    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        guard ip.section > 0 else { return nil }
        let i = upcomingIndex(ip)
        let remove = UIContextualAction(style: .destructive, title: "Remove") { _, _, done in Player.shared.removeUpcoming(at: i); done(true) }
        return UISwipeActionsConfiguration(actions: [remove])
    }
    func tableView(_ t: UITableView, itemsForBeginning s: UIDragSession, at ip: IndexPath) -> [UIDragItem] {
        guard ip.section == 1 else { return [] }
        return [UIDragItem(itemProvider: NSItemProvider())]
    }
    func tableView(_ t: UITableView, dropSessionDidUpdate s: UIDropSession, withDestinationIndexPath ip: IndexPath?) -> UITableViewDropProposal {
        s.localDragSession != nil ? UITableViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath) : UITableViewDropProposal(operation: .forbidden)
    }
    func tableView(_ t: UITableView, performDropWith c: UITableViewDropCoordinator) {}
    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        if ip.section > 0 { Player.shared.jumpToUpcoming(upcomingIndex(ip)) }
    }
}
