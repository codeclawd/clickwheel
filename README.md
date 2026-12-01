<p align="center"><img src="docs/hero.png" alt="clickwheel: an iPhone SE home screen of six words, a Now Playing screen and synced lyrics" width="100%"></p>

# clickwheel

I use a first-generation iPhone SE instead of a phone. It runs iOS 13.3.1, jailbroken, and it does one job: music.

This repo holds everything that makes it work:

- **The theme.** Home is six lowercase words in Newsreader Light over a blue grain field. No dock, no badges, no icons. The other apps live on later pages, also as words.
- **The app.** A native UIKit music player for [tapedeck](https://github.com/codeclawd/tapedeck), my self-hosted music server. It targets iOS 13, uses no dependencies and installs with `ldid`.
- **The network.** A small C relay, `tdfwd`, that lets the app reach tapedeck over Tailscale from any Wi-Fi, on an OS that Tailscale's App Store app stopped supporting.

## Screens

All captured on the phone itself.

<table>
  <tr>
    <td><img src="docs/screens/01-home.png" width="200" alt="Home screen of six words"></td>
    <td><img src="docs/screens/02-now-playing.png" width="200" alt="Now Playing over a blurred cover"></td>
    <td><img src="docs/screens/03-lyrics.png" width="200" alt="Timed lyrics"></td>
    <td><img src="docs/screens/04-genius.png" width="200" alt="Genius shelves"></td>
  </tr>
  <tr>
    <td><img src="docs/screens/05-album.png" width="200" alt="Album page"></td>
    <td><img src="docs/screens/06-up-next.png" width="200" alt="Up Next with Autoplay"></td>
    <td><img src="docs/screens/07-lock-screen.png" width="200" alt="Lock screen controls with artwork"></td>
    <td><img src="docs/screens/08-library.png" width="200" alt="Library, recently played"></td>
  </tr>
</table>

## What the app does

Genius shelves built from what you play. Search across songs, albums and artists, with recent searches. Album, artist and playlist pages. Now Playing over the blurred cover, with scrubbing, likes, shuffle, repeat and lyrics that follow the song (tap a line to jump to it). Up Next you can drag to reorder, plus Autoplay when the queue runs out. A sleep timer. Lock-screen controls with artwork. Library with liked, saved and recently played, grouped by day.

When a stream fails, the player skips it and tells you why. After three failures in a row it stops.

## How it fits together

```
iPhone SE (iOS 13.3.1)                                  home
┌──────────────────────────────────┐
│ Clickwheel.app                   │
│   └─ http://127.0.0.1:4540 ──┐   │
│ tdfwd (launchd)  <───────────┘   │
│   └─ SOCKS5 127.0.0.1:1055 ──┐   │
│ tailscaled (userspace) <─────┘   │ ──── tailnet ────> relay node ──> tapedeck
└──────────────────────────────────┘
```

Tailscale's iOS app needs iOS 15, so the SE runs the command-line `tailscaled` from a jailbreak package in userspace mode. That mode gives you a SOCKS5 proxy, not a network route, and neither `URLSession` nor `AVPlayer` can use a SOCKS proxy. `tdfwd` closes the gap. It listens on localhost, relays each connection through the proxy, and tries a list of upstream hosts in order, starting with the last one that worked. The app talks to `127.0.0.1` and never needs to know which network the phone is on.

I wrote `tdfwd` in C because launchd on the SE kills Python daemons.

## Repo layout

| Path | What it is |
|---|---|
| `theme/` | `Clickwheel.theme` (SnowBoard icon bundles) and `build_theme.py`, which renders each app name in headless Chrome |
| `app/` | The music app. `project.yml` for XcodeGen, sources and tests |
| `device/tdfwd/` | The relay: source, signed binary, launchd plist |
| `device/symcheck/` | Checks every Swift symbol the app imports against the phone's own runtime before install |
| `device/atria-prefs/`, `device/snowboard-prefs/` | Layout and theme settings |
| `tools/` | SpringBoard tweaks: `ZZClickwheelStatic` (stops the live Clock and Calendar icons drawing over the words) and `CWRemote` (a debug remote, see below) |
| `scripts/` | `apply.sh` and `revert.sh` for the look, `install_app.sh` for the app |
| `design/` | Wallpapers and their sources, the six rounds of mockups, fonts, icons |
| `docs/` | Screenshots and the hero image (`docs/hero/render.sh` rebuilds it) |

## Install

You need a jailbroken iPhone on iOS 13 with SnowBoard and Atria, root SSH, and on your Mac: Xcode, `xcodegen`, `ldid` and Python 3.

```sh
export SE_IP=192.168.1.x          # the phone on your Wi-Fi
export SE_KEY=~/.ssh/id_ed25519   # a key the phone's root account accepts

scripts/apply.sh        # theme, layout, wallpaper, tweaks
scripts/install_app.sh  # builds the app, signs it with ldid, installs it to /Applications
scripts/revert.sh       # puts every changed file back
```

For use away from home, install the `tailscaled` package on the phone, start it with `--tun=userspace-networking --socks5-server=localhost:1055`, and turn shields-up off. Then fill in your tailnet addresses in `device/tdfwd/io.clickwheel.tdfwd.plist` and load it with launchd. Point the app's server at `http://127.0.0.1:4540`.

`apply.sh` refuses to run until it finds a backup of the files it changes in `/var/root/backup-2026-11-03-clickwheel/` on the phone. Copy them there yourself first; `revert.sh` lists them and restores from that folder byte for byte.

## Things iOS 13 taught me

- Xcode 27 won't target anything below iOS 15. `install_app.sh` asks for 15.0 and pins the compiler and linker back to 13.0.
- Even then, one `DispatchWorkItem { }` compiled against a symbol iOS 13 doesn't have. The app ran fine until the first keystroke in Search, then crashed inside dyld. `symcheck` now catches that kind of bug before install.
- Copy a re-signed binary over the old one and iOS kills it on launch. Delete the old file first.
- The unlock animation hid the words for about 0.75 s. Turning on Reduce Motion makes them appear in the first frame.

## Note on `CWRemote`

`CWRemote.dylib` and `cwpost` let a Mac wake, unlock and screenshot the phone over USB for testing. They can unlock the phone, which is only acceptable on a phone with no passcode. Leave them out of `apply.sh` on any phone you carry.

## Credits

Wallpapers come from Wikimedia Commons photos under CC licences. `design/wallpapers/SOURCES.md` lists each author. The Blue hour field starts from *Night cold* by Fan D (CC BY 2.0). Fonts: Newsreader and IBM Plex Mono (SIL Open Font License), General Sans (Indian Type Foundry, Fontshare license). The font files stay under their own licenses, not GPL; see `design/fonts/README.md`. Icons in the mockups: Phosphor (MIT). Built on SnowBoard, Atria and Odyssey.

## License

GPL-3.0, the same as [tapedeck](https://github.com/codeclawd/tapedeck). Wallpaper photos keep their own CC licences (see `design/wallpapers/SOURCES.md`).

## For agents

[AGENTS.md](AGENTS.md) has the commands, the iOS 13 rules and the phone rules. Claude Code reads it through [CLAUDE.md](CLAUDE.md). Run `scripts/test.sh` for the unit tests; it needs no phone.
