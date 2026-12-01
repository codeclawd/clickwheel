import UIKit
import XCTest

/// Draws the app's screens at the SE's real size (320 x 568) into PNG files, so a change can be looked at without a
/// phone. Skipped unless a folder is given: `TEST_RUNNER_CW_SHOTS=<folder> xcodebuild test …`.
/// (The iOS 27 simulator can't launch this app: it needs the UIScene lifecycle, which the SE's iOS 13 build doesn't use.)
final class ScreenshotTests: XCTestCase {
    private var windows: [UIWindow] = []
    /// A screen put in a 320 x 568 window before it loads, so it lays out the way it does on the SE.
    private func screen<V: UIViewController>(_ vc: V) -> V {
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        w.rootViewController = vc
        w.isHidden = false
        windows.append(w)
        vc.loadViewIfNeeded()
        return vc
    }

    private func shot(_ name: String, _ vc: UIViewController) throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["CW_SHOTS"])
        let size = CGSize(width: 320, height: 568)
        vc.view.layoutIfNeeded()
        (vc.view.subviews.compactMap { $0 as? UITableView }.first)?.layoutIfNeeded()
        let png = UIGraphicsImageRenderer(size: size).pngData { ctx in vc.view.layer.render(in: ctx.cgContext) }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }

    private func track(_ id: String, _ title: String, _ artist: String) -> Track {
        try! JSONDecoder().decode(Track.self, from: Data(#"{"title":"\#(title)","video_id":"\#(id)","kind":"song","artists":["\#(artist)"],"artist_id":"UC\#(id)","album":"Currents","duration":214}"#.utf8))
    }
    private func other(_ kind: String, _ title: String, _ sub: String) -> Track {
        try! JSONDecoder().decode(Track.self, from: Data(#"{"title":"\#(title)","kind":"\#(kind)","artists":["\#(sub)"],"\#(kind)_id":"X1"}"#.utf8))
    }

    override func setUpWithError() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["CW_SHOTS"] == nil, "set TEST_RUNNER_CW_SHOTS to draw screens")
    }

    func testDrawScreens() throws {
        let songs = [track("a1", "The Less I Know The Better", "Tame Impala"), track("a2", "Borderline", "Tame Impala"), track("a3", "Let It Happen", "Tame Impala")]

        let search = screen(SearchPage())
        UserDefaults.standard.set(["tame impala", "dune", "heat"], forKey: "recentSearches")
        search.load()
        try shot("search-recent", search)
        search.items = SearchSections.build(SearchAll.sample(songs: songs, artists: [other("artist", "Tame Impala", "")], albums: [other("album", "Currents", "Tame Impala")]))
            .flatMap { [Item.header($0.title)] + Page.rows($0.items) }
        try shot("search-all", search)

        let lib = screen(LibraryPage())
        let now = Date()
        let items = songs.enumerated().map { RecentItem(track: $0.element, ts: now.timeIntervalSince1970 - Double($0.offset) * 40_000, ids: [$0.offset]) }
        lib.items = HistoryRules.sections(items).flatMap { day in
            [Item.header(day.heading)] + day.items.map { Item.recent($0.track, ago: HistoryRules.time($0.ts), ids: $0.ids) }
        }
        try shot("library-days", lib)

        let server = screen(ServerPage())
        try shot("server", server)

        Player.shared.play(songs, start: 0, from: "Search")
        let np = screen(NowPlayingScreen())
        try shot("nowplaying", np)

        let sheet = screen(Sheet(track: songs[0], from: "Search", inPlayer: true))
        try shot("sheet", sheet)

        Toast.show("Skipped “Borderline”. YouTube refused the audio", seconds: 60)
    }
}

private extension SearchAll {
    static func sample(songs: [Track], artists: [Track], albums: [Track]) -> SearchAll {
        func j(_ t: [Track]) -> String { String(data: try! JSONEncoder().encode(t), encoding: .utf8)! }
        return try! JSONDecoder().decode(SearchAll.self, from: Data(#"{"songs":\#(j(songs)),"artists":\#(j(artists)),"albums":\#(j(albums))}"#.utf8))
    }
}
