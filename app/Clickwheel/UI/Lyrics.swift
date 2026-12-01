import UIKit

/// Apple Music-style lyrics, after Hideout's LyricsView: the sung line bright, the rest dimmed, following the song.
/// Tap a timed line to jump there. Plain lyrics are all bright and just scroll. Shown in place of the cover.
final class LyricsView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let status = StatusLabel()
    private let fade = CAGradientLayer()
    private var lyrics: Lyrics?
    private var current: Int?
    private var videoId: String?
    private var draggedAt: Date?
    private var heights: [CGFloat] = []  // measured, so scrollToRow lands exactly (estimates put the sung line off-centre)

    override init(frame: CGRect) {
        super.init(frame: frame)
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.showsVerticalScrollIndicator = false
        table.dataSource = self
        table.delegate = self
        table.register(LyricCell.self, forCellReuseIdentifier: "line")
        table.estimatedRowHeight = 0  // no estimates: every row's height is measured, so scrollToRow lands exactly
        status.textColor = Style.secondary
        [table, status].forEach(addSubview)
        // Lines fade out at the top and bottom edges.
        fade.colors = [UIColor.clear.cgColor, UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
        fade.locations = [0, 0.14, 0.86, 1]
        layer.mask = fade
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        table.frame = bounds
        status.frame = bounds.insetBy(dx: Style.side + 8, dy: 0)
        fade.frame = bounds
        // Room above the first line and below the last, so either can sit in the middle.
        table.contentInset = UIEdgeInsets(top: bounds.height * 0.3, left: 0, bottom: bounds.height * 0.45, right: 0)
    }

    /// Fetch lyrics for the current song (no-op if they're already for it).
    func load(for t: Track?) {
        guard let id = t?.videoId else { videoId = nil; return show(nil) }
        guard id != videoId else { return }
        videoId = id
        lyrics = nil
        current = nil
        table.reloadData()
        status.text = "Loading lyrics…"
        status.isHidden = false
        Tapedeck.shared.lyrics(id) { [weak self] r in
            guard let self = self, self.videoId == id else { return }  // the song changed meanwhile
            switch r {
            case .success(let l): self.show(l)
            case .failure:
                self.videoId = nil  // so the next refresh or toggle tries again
                self.show(nil)
                self.status.text = "Couldn't load lyrics"
            }
        }
    }

    private func show(_ l: Lyrics?) {
        lyrics = l
        current = nil
        heights = []
        status.text = "No lyrics for this song"
        status.isHidden = l != nil && !(l?.lines.isEmpty ?? true)
        table.reloadData()
        table.setContentOffset(CGPoint(x: 0, y: -table.contentInset.top), animated: false)
        tick(Player.shared.elapsed, jump: true)
    }

    /// Follow the song. `jump`: scroll without animation (first show, or opened mid-song).
    func tick(_ time: Double, jump: Bool = false) {
        guard let l = lyrics else { return }
        guard let i = l.index(at: time) else {  // before the first line (seeked back, repeat-one): nothing lit
            if let old = current {
                current = nil
                (table.cellForRow(at: IndexPath(row: old, section: 0)) as? LyricCell)?.lit = false
            }
            return
        }
        guard i != current else { return }
        let old = current
        current = i
        for row in [old, i].compactMap({ $0 }) {
            (table.cellForRow(at: IndexPath(row: row, section: 0)) as? LyricCell)?.lit = row == i
        }
        // Leave the list alone for a few seconds after the user scrolls it themselves.
        if let d = draggedAt, Date().timeIntervalSince(d) < 4 { return }
        let animate = !jump && !UIAccessibility.isReduceMotionEnabled
        table.scrollToRow(at: IndexPath(row: i, section: 0), at: .middle, animated: animate)
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int {
        guard let l = lyrics, !l.lines.isEmpty else { return 0 }
        return l.lines.count + 1  // + "Lyrics from …"
    }

    func tableView(_ t: UITableView, heightForRowAt ip: IndexPath) -> CGFloat {
        guard let l = lyrics else { return 0 }
        if heights.count != l.lines.count + 1 || t.bounds.width != measuredWidth {
            measuredWidth = t.bounds.width
            let w = t.bounds.width - (Style.side + 6) * 2
            heights = (l.lines.map { $0.text.isEmpty ? "♪" : $0.text } + ["Lyrics from \(l.source)"]).enumerated().map { i, s in
                let font = i == l.lines.count ? Style.font(12) : Style.font(22, .bold)
                let r = (s as NSString).boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                                     options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
                return ceil(r.height) + 14
            }
        }
        return heights[ip.row]
    }
    private var measuredWidth: CGFloat = 0

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = t.dequeueReusableCell(withIdentifier: "line", for: ip) as! LyricCell
        guard let l = lyrics else { return cell }
        if ip.row == l.lines.count {
            cell.set("Lyrics from \(l.source)", footer: true)
        } else {
            let text = l.lines[ip.row].text
            // A blank timed line is an instrumental gap; a blank plain line is a stanza break.
            cell.set(text.isEmpty ? (l.synced ? "♪" : " ") : text, footer: false)
            cell.lit = !l.synced || ip.row == current
        }
        return cell
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: false)
        guard let l = lyrics, l.synced, ip.row < l.lines.count, let time = l.lines[ip.row].t else { return }
        draggedAt = nil
        Player.shared.seek(to: time)
    }

    func scrollViewWillBeginDragging(_ s: UIScrollView) { draggedAt = Date() }
    func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate d: Bool) { draggedAt = Date() }
}

private final class LyricCell: UITableViewCell {
    private let label = UILabel()
    private var footer = false
    var lit = true { didSet { label.alpha = footer || lit ? 1 : 0.35 } }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: Style.side + 6),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -(Style.side + 6)),
            label.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 7),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -7),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(_ text: String, footer: Bool) {
        self.footer = footer
        label.text = text
        label.font = footer ? Style.font(12) : Style.font(22, .bold)
        label.textColor = footer ? Style.secondary : Style.ink
        // Persian/Arabic lyrics read right to left.
        label.textAlignment = footer ? .natural : (text.isRightToLeft ? .right : .left)
        lit = true
    }
}

private extension String {
    var isRightToLeft: Bool {
        guard let c = unicodeScalars.first(where: { CharacterSet.letters.contains($0) }) else { return false }
        return (0x0590...0x08FF).contains(c.value) || (0xFB1D...0xFEFF).contains(c.value)
    }
}
