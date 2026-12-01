import UIKit

/// Tokens from the approved B2 mockup (design/mockups/gen_app2.py) and its Mobbin references
/// (design/references/mobbin-app): one system font, white on near-black, no accent colour, no dividers.
enum Style {
    static let bg = UIColor(red: 0.071, green: 0.071, blue: 0.078, alpha: 1)        // #121214
    static let raised = UIColor(red: 0.137, green: 0.137, blue: 0.149, alpha: 1)    // #232326
    static let raisedOn = UIColor(red: 0.196, green: 0.196, blue: 0.212, alpha: 1)  // #323236
    static let ink = UIColor(red: 0.957, green: 0.957, blue: 0.961, alpha: 1)       // #F4F4F5
    static let secondary = UIColor(red: 0.557, green: 0.557, blue: 0.576, alpha: 1) // #8E8E93
    static let side: CGFloat = 18

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont { .systemFont(ofSize: size, weight: weight) }
    static func symbol(_ name: String, _ size: CGFloat, _ weight: UIImage.SymbolWeight = .regular) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight))
    }
    static func time(_ s: Double) -> String {
        guard s.isFinite, s >= 0 else { return "0:00" }
        let t = Int(s.rounded(.down))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
    static func detail(_ t: Track, showKind: Bool = false) -> String {
        var parts: [String] = []
        if showKind || !t.isSong { parts.append(t.kind.capitalized) }
        if !t.artistLine.isEmpty { parts.append(t.artistLine) }
        if t.isSong, let d = t.duration { parts.append(time(d)) }
        return parts.joined(separator: " · ")
    }
}

/// A cover loaded through tapedeck's /api/cover, square-cropped, with a quiet placeholder.
final class CoverView: UIImageView {
    private var token: String?
    init(radius: CGFloat = 4) {
        super.init(frame: .zero)
        contentMode = .scaleAspectFill
        clipsToBounds = true
        layer.cornerRadius = radius
        backgroundColor = Style.raised
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ cover: String?, size: Int = 300) {
        let key = (cover ?? "") + "\(size)"
        token = key
        image = nil
        ImageLoader.shared.load(Tapedeck.shared.coverURL(cover, size: size)) { [weak self] img in
            guard self?.token == key else { return }
            self?.image = img?.squareCropped()
        }
    }
}

/// Rounded pill button ("Play", "Shuffle", chips).
final class Pill: UIButton {
    var isOn = false { didSet { backgroundColor = isOn ? Style.ink : Style.raised; setTitleColor(isOn ? Style.bg : Style.ink, for: .normal); tintColor = isOn ? Style.bg : Style.ink } }
    init(_ title: String, symbol: String? = nil, height: CGFloat = 36) {
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        titleLabel?.font = Style.font(14, .semibold)
        setTitleColor(Style.ink, for: .normal)
        tintColor = Style.ink
        backgroundColor = Style.raised
        layer.cornerRadius = height / 2
        if let s = symbol {
            setImage(Style.symbol(s, 13, .semibold), for: .normal)
            imageEdgeInsets = UIEdgeInsets(top: 0, left: -4, bottom: 0, right: 4)
            titleEdgeInsets = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: -4)
        }
        contentEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
}

/// Plain icon button with a 44pt hit area.
final class IconButton: UIButton {
    init(_ symbol: String, size: CGFloat = 20, weight: UIImage.SymbolWeight = .regular, color: UIColor = Style.ink) {
        super.init(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        setImage(Style.symbol(symbol, size, weight), for: .normal)
        tintColor = color
    }
    required init?(coder: NSCoder) { fatalError() }
    func setSymbol(_ s: String, size: CGFloat, weight: UIImage.SymbolWeight = .regular) { setImage(Style.symbol(s, size, weight), for: .normal) }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.5 : 1 } }
}

/// Track / album / artist row: cover (or track number), title, detail, "…".
final class TrackCell: UITableViewCell {
    static let height: CGFloat = 60
    let cover = CoverView()
    private let number = UILabel(), title = UILabel(), sub = UILabel(), playing = UIImageView()
    let more = IconButton("ellipsis", size: 16, color: Style.secondary)
    var onMore: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectedBackgroundView = UIView()
        selectedBackgroundView?.backgroundColor = Style.raised
        title.font = Style.font(15, .medium)
        title.textColor = Style.ink
        sub.font = Style.font(13)
        sub.textColor = Style.secondary
        number.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        number.textColor = Style.secondary
        playing.image = Style.symbol("speaker.2.fill", 12)
        playing.tintColor = Style.ink
        playing.contentMode = .center
        more.addTarget(self, action: #selector(tapMore), for: .touchUpInside)
        [cover, number, title, sub, playing, more].forEach(contentView.addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(_ t: Track, number n: Int? = nil, round: Bool = false, detail: String? = nil) {
        let isCurrent = Player.shared.current?.videoId != nil && Player.shared.current?.videoId == t.videoId
        title.text = t.title
        title.font = Style.font(15, isCurrent ? .semibold : .medium)
        sub.text = detail ?? Style.detail(t)
        cover.isHidden = n != nil
        number.isHidden = n == nil
        number.text = n.map(String.init)
        if n == nil { cover.set(t.cover, size: 150) }
        cover.layer.cornerRadius = round ? 22 : 4
        playing.isHidden = !(isCurrent && n != nil)
        if isCurrent && n != nil { number.isHidden = true }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let h = contentView.bounds.height, w = contentView.bounds.width
        let x: CGFloat = cover.isHidden ? Style.side + 26 : Style.side + 56
        cover.frame = CGRect(x: Style.side, y: (h - 44) / 2, width: 44, height: 44)
        number.frame = CGRect(x: Style.side, y: 0, width: 24, height: h)
        playing.frame = number.frame
        more.frame = CGRect(x: w - 48, y: (h - 44) / 2, width: 44, height: 44)
        title.frame = CGRect(x: x, y: h / 2 - 19, width: w - x - 52, height: 20)
        sub.frame = CGRect(x: x, y: h / 2 + 2, width: w - x - 52, height: 17)
    }

    @objc private func tapMore() { onMore?() }
}

/// Square cover with two lines under it, for shelves.
final class CardCell: UICollectionViewCell {
    static let size = CGSize(width: 126, height: 170)
    let cover = CoverView(radius: 6)
    private let title = UILabel(), sub = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        title.font = Style.font(13, .medium); title.textColor = Style.ink
        sub.font = Style.font(12); sub.textColor = Style.secondary
        [cover, title, sub].forEach(contentView.addSubview)
        cover.frame = CGRect(x: 0, y: 0, width: 126, height: 126)
        title.frame = CGRect(x: 0, y: 133, width: 126, height: 17)
        sub.frame = CGRect(x: 0, y: 151, width: 126, height: 15)
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ t: Track) {
        cover.set(t.cover, size: 300)
        cover.layer.cornerRadius = t.kind == "artist" ? 63 : 6
        title.text = t.title
        sub.text = t.kind == "artist" ? "Artist" : (t.artistLine.isEmpty ? t.kind.capitalized : t.artistLine)
    }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
}

/// A titled horizontal shelf of cards, with an optional "See all".
final class ShelfView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    static let height: CGFloat = 220
    private let label = UILabel(), seeAll = UIButton(type: .system)
    private let collection: UICollectionView
    private var items: [Track] = []
    var onSelect: ((Track, [Track]) -> Void)?
    var onSeeAll: (() -> Void)?

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CardCell.size
        layout.minimumLineSpacing = 12
        layout.sectionInset = UIEdgeInsets(top: 0, left: Style.side, bottom: 0, right: Style.side)
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        label.font = Style.font(17, .semibold); label.textColor = Style.ink
        seeAll.setTitle("See all", for: .normal)
        seeAll.titleLabel?.font = Style.font(13)
        seeAll.setTitleColor(Style.secondary, for: .normal)
        seeAll.addTarget(self, action: #selector(tapSeeAll), for: .touchUpInside)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.register(CardCell.self, forCellWithReuseIdentifier: "card")
        collection.dataSource = self
        collection.delegate = self
        [label, seeAll, collection].forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(title: String, items: [Track]) {
        label.text = title
        self.items = items
        collection.reloadData()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = CGRect(x: Style.side, y: 14, width: bounds.width - 110, height: 22)
        seeAll.frame = CGRect(x: bounds.width - 88, y: 10, width: 76, height: 30)
        seeAll.contentHorizontalAlignment = .right
        collection.frame = CGRect(x: 0, y: 46, width: bounds.width, height: CardCell.size.height)
    }

    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { items.count }
    func collectionView(_ c: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "card", for: ip) as! CardCell
        cell.set(items[ip.item])
        return cell
    }
    func collectionView(_ c: UICollectionView, didSelectItemAt ip: IndexPath) { onSelect?(items[ip.item], items) }
    @objc private func tapSeeAll() { onSeeAll?() }
}

/// Empty / loading / error text that sits under a header.
final class StatusLabel: UILabel {
    init() {
        super.init(frame: .zero)
        font = Style.font(15); textColor = Style.secondary; numberOfLines = 0; textAlignment = .center
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// A short message over everything (a skipped song, a sleep timer that ran out). One at a time.
enum Toast {
    private static weak var current: UILabel?

    static func show(_ text: String, seconds: Double = 5) {
        DispatchQueue.main.async {
            guard let window = UIApplication.shared.windows.first(where: { $0.isKeyWindow }) ?? UIApplication.shared.windows.first else { return }
            current?.removeFromSuperview()
            let l = PaddedLabel()
            l.text = text
            l.numberOfLines = 3
            l.font = Style.font(13, .medium)
            l.textColor = Style.ink
            l.backgroundColor = Style.raisedOn
            l.layer.cornerRadius = 12
            l.clipsToBounds = true
            let w = window.bounds.width - 36
            let h = min(84, l.sizeThatFits(CGSize(width: w, height: 84)).height)
            l.frame = CGRect(x: 18, y: window.bounds.height - Root.bottomInset - 20 - h, width: w, height: h)
            l.alpha = 0
            window.addSubview(l)
            current = l
            UIView.animate(withDuration: 0.2) { l.alpha = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak l] in
                guard let l = l else { return }
                UIView.animate(withDuration: 0.3, animations: { l.alpha = 0 }) { _ in l.removeFromSuperview() }
            }
        }
    }
}

final class PaddedLabel: UILabel {
    private let pad = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: pad)) }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let s = super.sizeThatFits(CGSize(width: size.width - pad.left - pad.right, height: size.height))
        return CGSize(width: size.width, height: s.height + pad.top + pad.bottom)
    }
}

extension UIViewController {
    /// The screen on top right now (a sheet over the player counts), to present a picker from anywhere.
    static var top: UIViewController? {
        var v = UIApplication.shared.windows.first(where: { $0.isKeyWindow })?.rootViewController
        while let p = v?.presentedViewController { v = p }
        return v
    }
}
