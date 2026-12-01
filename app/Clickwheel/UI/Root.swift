import UIKit

/// Three stacks (Genius, Search, Library) under a floating pill bar (MD Vinyl reference) and a mini player.
final class Root: UIViewController {
    static weak var shared: Root?
    private(set) var stacks: [UINavigationController] = []
    private(set) var selected = 0
    private let bar = UIView(), mini = MiniPlayer()
    private var tabButtons: [IconButton] = []
    private let tabSymbols = [("house", "house.fill"), ("magnifyingglass", "magnifyingglass"), ("rectangle.stack", "rectangle.stack.fill")]

    /// Space pages must leave at the bottom so nothing hides under the bar and mini player.
    static var bottomInset: CGFloat { Player.shared.current == nil ? 72 : 132 }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        Root.shared = self
        view.backgroundColor = Style.bg
        stacks = [GeniusPage(), SearchPage(), LibraryPage()].map { page in
            let nav = UINavigationController(rootViewController: page)
            nav.setNavigationBarHidden(true, animated: false)
            nav.interactivePopGestureRecognizer?.delegate = nil   // swipe back with the bar hidden
            return nav
        }
        for (i, nav) in stacks.enumerated() {
            addChild(nav)
            nav.view.frame = view.bounds
            nav.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            nav.view.isHidden = i != 0
            view.addSubview(nav.view)
            nav.didMove(toParent: self)
        }

        bar.backgroundColor = Style.raised
        bar.layer.cornerRadius = 22
        bar.layer.shadowColor = UIColor.black.cgColor
        bar.layer.shadowOpacity = 0.45
        bar.layer.shadowRadius = 12
        bar.layer.shadowOffset = CGSize(width: 0, height: 6)
        for (i, s) in tabSymbols.enumerated() {
            let b = IconButton(s.0, size: 19, color: Style.secondary)
            b.tag = i
            b.layer.cornerRadius = 18
            b.addTarget(self, action: #selector(tapTab(_:)), for: .touchUpInside)
            bar.addSubview(b)
            tabButtons.append(b)
        }
        view.addSubview(bar)

        mini.addTarget(self, action: #selector(openNowPlaying), for: .touchUpInside)
        view.addSubview(mini)
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: .playerChanged, object: nil)
        updateTabs()
        playerChanged()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let W = view.bounds.width, H = view.bounds.height
        bar.frame = CGRect(x: (W - 180) / 2, y: H - 56, width: 180, height: 44)
        for (i, b) in tabButtons.enumerated() { b.frame = CGRect(x: 6 + CGFloat(i) * 56, y: 4, width: 56, height: 36) }
        mini.frame = CGRect(x: 10, y: H - 56 - 60, width: W - 20, height: 52)
    }

    @objc private func tapTab(_ b: UIButton) { select(b.tag) }

    func select(_ i: Int) {
        if i == selected { stacks[i].popToRootViewController(animated: true); return }
        stacks[selected].view.isHidden = true
        selected = i
        stacks[i].view.isHidden = false
        updateTabs()
    }

    var currentStack: UINavigationController { stacks[selected] }

    private func updateTabs() {
        for (i, b) in tabButtons.enumerated() {
            let on = i == selected
            b.setSymbol(on ? tabSymbols[i].1 : tabSymbols[i].0, size: 19)
            b.tintColor = on ? Style.ink : Style.secondary
            b.backgroundColor = on ? Style.raisedOn : .clear
        }
    }

    @objc private func playerChanged() {
        mini.isHidden = Player.shared.current == nil
        mini.refresh()
        for nav in stacks { (nav.viewControllers as? [Page])?.forEach { $0.updateInsets() } }
    }

    @objc func openNowPlaying() {
        guard Player.shared.current != nil, presentedViewController == nil else { return }
        let np = NowPlayingScreen()
        np.modalPresentationStyle = .fullScreen
        present(np, animated: true)
    }

    /// Push a page on the visible stack (also used from the action sheet and Now Playing).
    func push(_ vc: UIViewController) {
        if presentedViewController != nil { dismiss(animated: true) }
        currentStack.pushViewController(vc, animated: true)
    }
}

/// Floating mini player: cover, title, artist, play/pause, next, a thin progress line.
final class MiniPlayer: UIControl {
    private let cover = CoverView(radius: 6), title = UILabel(), sub = UILabel()
    private let play = IconButton("pause.fill", size: 20), skip = IconButton("forward.fill", size: 18)
    private let track = UIView(), fill = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Style.raised
        layer.cornerRadius = 12
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.45
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 6)
        title.font = Style.font(14, .semibold); title.textColor = Style.ink
        sub.font = Style.font(12); sub.textColor = Style.secondary
        track.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        fill.backgroundColor = Style.ink
        track.addSubview(fill)
        play.addTarget(self, action: #selector(tapPlay), for: .touchUpInside)
        skip.addTarget(self, action: #selector(tapSkip), for: .touchUpInside)
        [cover, title, sub, play, skip, track].forEach(addSubview)
        [cover, title, sub, track].forEach { $0.isUserInteractionEnabled = false }
        NotificationCenter.default.addObserver(self, selector: #selector(tick), name: .playerTick, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        cover.frame = CGRect(x: 6, y: 6, width: 40, height: 40)
        skip.frame = CGRect(x: w - 44, y: 4, width: 40, height: 44)
        play.frame = CGRect(x: w - 84, y: 4, width: 40, height: 44)
        title.frame = CGRect(x: 56, y: 9, width: w - 56 - 90, height: 18)
        sub.frame = CGRect(x: 56, y: 27, width: w - 56 - 90, height: 16)
        track.frame = CGRect(x: 12, y: bounds.height - 3, width: w - 24, height: 2)
        tick()
    }

    func refresh() {
        let p = Player.shared
        guard let t = p.current else { return }
        cover.set(t.cover, size: 150)
        title.text = t.title
        sub.text = t.artistLine
        play.setSymbol(p.isPlaying ? "pause.fill" : "play.fill", size: 20)
        tick()
    }

    @objc private func tick() {
        let p = Player.shared
        let d = p.duration ?? 0
        fill.frame = CGRect(x: 0, y: 0, width: d > 0 ? track.bounds.width * CGFloat(min(1, p.elapsed / d)) : 0, height: 2)
    }

    @objc private func tapPlay() { Player.shared.toggle() }
    @objc private func tapSkip() { Player.shared.next() }
    override var isHighlighted: Bool { didSet { backgroundColor = isHighlighted ? Style.raisedOn : Style.raised } }
}
