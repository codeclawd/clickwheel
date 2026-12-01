# AGENTS.md

Instructions for coding agents (Claude Code, Codex, Cursor and others) working in this repo. People should read [README.md](README.md) first.

## What this is

Clickwheel turns a jailbroken first-generation iPhone SE on iOS 13.3.1 into a music player. It has four parts:

| Part | Path | Runs on |
|---|---|---|
| Theme: word icons, one-column layout, Blue hour wallpaper | `theme/`, `device/*-prefs/`, `scripts/make_*.py` | built on the Mac, copied to the phone |
| SpringBoard tweaks | `tools/*.m` (prebuilt signed binaries next to them) | phone, inside SpringBoard |
| Music app, a client for [tapedeck](https://github.com/codeclawd/tapedeck) | `app/` | phone, `/Applications/Clickwheel.app` |
| `tdfwd`, a localhost relay through userspace `tailscaled` | `device/tdfwd/` | phone, a launchd job |

## Commands

| Task | Command | Needs a phone? |
|---|---|---|
| Unit tests | `scripts/test.sh` | no (simulator) |
| Build, sign and install the app | `scripts/install_app.sh` | yes |
| Same, away from home over Tailscale | `SE_ROUTE=tailnet SE_TAILNET_IP=... scripts/install_app.sh` | yes |
| Apply the theme | `scripts/apply.sh` | yes |
| Undo the theme | `scripts/revert.sh` | yes |
| Rebuild the README hero | `docs/hero/render.sh` | no |

The phone scripts read `SE_IP` (LAN address), `SE_KEY` (SSH key for root) and, for `SE_ROUTE=tailnet`, `SE_TAILNET_IP`. Tools needed on the Mac: Xcode, `xcodegen`, `ldid`, Python 3, Google Chrome (for `build_theme.py` and the hero).

`app/Clickwheel.xcodeproj` is generated from `app/project.yml`. Edit `project.yml`, never the project file.

## Rules for the app (`app/`)

- **iOS 13 only.** UIKit, no SwiftUI, no async/await, no Combine, no third-party dependencies.
- **Xcode 27 can't target iOS 13 directly.** Builds ask for 15.0 and pin the compiler and linker to `arm64-apple-ios13.0` (see `scripts/install_app.sh`). Keep both flags if you change the build.
- **A clean build can still crash on iOS 13.** Swift APIs in the newer SDK can bind symbols that iOS 13.3.1 doesn't export. Example: `DispatchWorkItem { }` binds a missing initializer, and the app aborts inside dyld the first time that line runs. `scripts/check_symbols.sh` asks the phone's own runtime about every Swift import and runs on each install. Two misses are known and tolerated; any new miss blocks the install.
- **Tests are host-less.** The iOS 27 simulator can't launch a UIKit app without the UIScene lifecycle, so `project.yml` compiles the app sources into the test bundle. Don't add `@testable import Clickwheel` and don't add a test host.
- **New logic gets a test that fails first.** Put pure rules in `app/Clickwheel/Rules.swift` (search sections, recent searches, history by day, stream-failure skipping, sleep timer) and test them in `app/ClickwheelTests/`. Prove the test fails against a stub before you make it pass.
- **Tokens never touch disk.** The tapedeck token lives in the Keychain (`Credentials.swift`). Stream and artwork URLs carry `?t=<token>`, so the API and image caches stay in memory. Don't add a disk cache for anything with a token in its URL.

## Rules for the phone

- **Delete, then copy.** iOS kills a re-signed binary that was written over an old file in place (exit 137). Every install script removes the old file first; keep it that way.
- **Daemons are C, not Python.** launchd on the SE SIGKILLs Python daemons. `tdfwd` is C for that reason.
- **Back up before you touch SpringBoard settings.** `apply.sh` refuses to run without the backup in `/var/root/backup-2026-11-03-clickwheel/`, and `revert.sh` restores from it. Don't weaken that check.
- **Atria keeps its own layout copy** in `_saveState` inside `me.lau.AtriaPrefs.plist`. Changing `IconState.plist` alone does nothing; change both.
- **Wallpaper files have a hash.** After writing `LockBackground*.cpbitmap`, remove `SBWallpaperImageHashDataKey` from `com.apple.springboard.plist`, or the wallpaper renders black. `scripts/make_wallpaper.py` does both.
- **`CWRemote.dylib` and `cwpost` can unlock the phone.** They exist for testing on a phone with no passcode. Don't install them on a phone someone carries with a passcode, and don't extend what they can do.

## Networking

The app always talks to `http://127.0.0.1:4540`, or to tapedeck's LAN address at home. Away from home the request goes:

`Clickwheel.app` → `tdfwd` on 127.0.0.1:4540 → SOCKS5 on 127.0.0.1:1055 → `tailscaled --tun=userspace-networking` → tailnet → relay host → tapedeck

`tdfwd` tries its upstreams in order, starting with the last one that worked. Its launchd plist has placeholders (`RELAY_TAILNET_IP`, `TAPEDECK_TAILNET_IP`) to fill in. `tailscaled` must run with shields-up off, or inbound SSH over the tailnet is dropped.

## Known issues (open)

- `Credentials.importProvisionFile()` takes a new server URL from `Documents/provision.json` and keeps the existing token. With `UIFileSharingEnabled` on, anyone with USB access could redirect the token. Fix: clear the token when the URL changes without a new token, and read the provision file from a folder file sharing can't reach.
- tapedeck serves plain HTTP. On home Wi-Fi the token travels unencrypted; over the tailnet, WireGuard encrypts it.

## Don't commit

Tailnet addresses, tokens, SSH keys, `provision.json`, the phone's backup folder, or build output (`app/build/`, `build-local/`). Third-party reference images (Pinterest, Mobbin) stay out of the repo.
