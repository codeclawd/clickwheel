import UIKit

/// The "…" actions for a song (Spotify track-sheet reference): play next, add to queue, like, save,
/// go to album / artist, start radio, sleep timer (in the player), hide from agents.
final class Sheet: UIViewController {
    private let track: Track, from: String, inPlayer: Bool
    private let card = UIView(), dim = UIControl()
    private let note = UILabel()

    init(track: Track, from: String, inPlayer: Bool = false) {
        self.track = track; self.from = from; self.inPlayer = inPlayer
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }

    private var actions: [(String, String, () -> Void)] {
        var a: [(String, String, () -> Void)] = []
        let t = track
        if !inPlayer {
            a.append(("Play Next", "arrow.turn.down.right", { Player.shared.playNext(t) }))
            a.append(("Add to Queue", "text.append", { Player.shared.addToQueue(t) }))
        }
        let liked = (Player.shared.current?.videoId == t.videoId ? Player.shared.current?.liked : t.liked) ?? false
        a.append((liked ? "Remove from Liked" : "Like", liked ? "heart.slash" : "heart", { Player.shared.setLiked(t, !liked) }))
        a.append(("Save to Library", "arrow.down.circle", { [weak self] in
            Player.shared.save(t) { msg in self?.flash(msg) }
        }))
        if let id = t.albumId { a.append(("Go to Album", "square.stack", { Root.shared?.push(AlbumPage(id: id, title: t.album ?? "Album", cover: t.cover)) })) }
        if let id = t.artistId { a.append(("Go to Artist", "person", { Root.shared?.push(ArtistPage(id: id, title: t.artists?.first ?? "Artist", cover: nil)) })) }
        if let id = t.videoId {
            a.append(("Start Radio", "dot.radiowaves.left.and.right", {
                Tapedeck.shared.get("api/radio/\(id)", as: Tracks.self) { r in
                    if case .success(let more) = r { Player.shared.play([t] + more.items, start: 0, from: "\(t.title) Radio") }
                }
            }))
        }
        if inPlayer {
            let left = Player.shared.sleep.label()
            a.append((left.map { "Sleep Timer · \($0)" } ?? "Sleep Timer", "moon", { SleepPicker.show() }))
        }
        // "Hide from Agents": the song, or every song by the artist, leaves what agents can see (owner token only).
        if let id = t.videoId {
            let label = [t.title, t.artistLine].filter { !$0.isEmpty }.joined(separator: " — ")
            a.append((Sheet.hideSong, "eye.slash", { [weak self] in self?.hide(kind: "song", key: id, label: label, done: "Hidden from agents") }))
        }
        if let name = t.artists?.first, !name.isEmpty {
            a.append((Sheet.hideArtist, "eye.slash", { [weak self] in self?.hide(kind: "artist", key: name, ref: t.artistId, label: name, done: "\(name) hidden from agents") }))
        }
        return a
    }

    private static let hideSong = "Hide Song from Agents", hideArtist = "Hide Artist from Agents"
    /// These show their result on the sheet and close it a moment later.
    private static let staysOpen: Set<String> = ["Save to Library", hideSong, hideArtist]

    private func hide(kind: String, key: String, ref: String? = nil, label: String, done: String) {
        Tapedeck.shared.hide(kind: kind, key: key, ref: ref, label: label) { [weak self] r in
            switch r {
            case .success: self?.flash(done)
            case .failure(let e): self?.flash("Couldn't hide it: \(e.localizedDescription)")
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        dim.frame = view.bounds
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        dim.addTarget(self, action: #selector(close), for: .touchUpInside)
        view.addSubview(dim)

        let W = view.bounds.width
        let list = actions
        // Ten actions are taller than the SE's screen: the rows scroll inside the card.
        let h: CGFloat = min(76 + CGFloat(list.count) * 50 + 24, view.bounds.height - 40)
        card.frame = CGRect(x: 0, y: view.bounds.height - h, width: W, height: h + 20)
        card.backgroundColor = Style.raised
        card.layer.cornerRadius = 14
        view.addSubview(card)

        let art = CoverView()
        art.frame = CGRect(x: Style.side, y: 16, width: 44, height: 44)
        art.set(track.cover, size: 150)
        let title = UILabel(frame: CGRect(x: Style.side + 56, y: 18, width: W - Style.side * 2 - 56, height: 20))
        title.text = track.title; title.font = Style.font(15, .semibold); title.textColor = Style.ink
        let sub = UILabel(frame: CGRect(x: Style.side + 56, y: 39, width: W - Style.side * 2 - 56, height: 18))
        sub.text = [track.artistLine, track.album].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        sub.font = Style.font(13); sub.textColor = Style.secondary
        let line = UIView(frame: CGRect(x: 0, y: 74, width: W, height: 0.5))
        line.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        [art, title, sub, line].forEach(card.addSubview)

        let rows = UIScrollView(frame: CGRect(x: 0, y: 80, width: W, height: h + 20 - 80))
        rows.contentSize = CGSize(width: W, height: CGFloat(list.count) * 50 + 24)
        card.addSubview(rows)
        for (i, (name, symbol, _)) in list.enumerated() {
            let b = UIButton(type: .custom)
            b.frame = CGRect(x: 0, y: CGFloat(i) * 50, width: W, height: 50)
            b.setImage(Style.symbol(symbol, 18), for: .normal)
            b.tintColor = Style.ink
            b.setTitle(name, for: .normal)
            b.titleLabel?.font = Style.font(16)
            b.setTitleColor(Style.ink, for: .normal)
            b.contentHorizontalAlignment = .left
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: Style.side, bottom: 0, right: 0)
            b.imageView?.contentMode = .center
            b.imageView?.frame.size = CGSize(width: 24, height: 24)
            b.titleEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: -16)
            b.tag = i
            b.addTarget(self, action: #selector(tap(_:)), for: .touchUpInside)
            rows.addSubview(b)
        }
        note.frame = sub.frame
        note.backgroundColor = Style.raised
        note.font = Style.font(13); note.textColor = Style.ink; note.isHidden = true
        card.addSubview(note)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        card.transform = CGAffineTransform(translationX: 0, y: card.bounds.height)
        UIView.animate(withDuration: 0.28, delay: 0, options: .curveEaseOut) { self.card.transform = .identity }
    }

    @objc private func tap(_ b: UIButton) {
        let a = actions[b.tag]
        if Sheet.staysOpen.contains(a.0) { a.2(); return }      // stays open to show the result
        dismiss(animated: true) { a.2() }
    }

    private func flash(_ msg: String) {
        note.text = msg
        note.isHidden = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.dismiss(animated: true) }
    }

    @objc private func close() { dismiss(animated: true) }
}

/// Sleep timer choices (Cavelock: minutes or the end of the song); the Player does the stopping.
enum SleepPicker {
    static func show() {
        let p = Player.shared
        let a = UIAlertController(title: "Sleep Timer", message: p.sleep.label(), preferredStyle: .actionSheet)
        for (name, m) in [("15 minutes", 15), ("30 minutes", 30), ("45 minutes", 45), ("1 hour", 60)] {
            a.addAction(UIAlertAction(title: name, style: .default) { _ in Player.shared.sleepAfter(minutes: m) })
        }
        a.addAction(UIAlertAction(title: "End of this song", style: .default) { _ in Player.shared.sleepAtSongEnd() })
        if p.sleep.isOn { a.addAction(UIAlertAction(title: "Turn Off", style: .destructive) { _ in Player.shared.sleepOff() }) }
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        UIViewController.top?.present(a, animated: true)
    }
}
