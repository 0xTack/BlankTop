<div align="center">

<img src="docs/assets/icon.png" width="104" alt="BlankTop">

# 留白 · BlankTop

**A menu bar switch that gets out of the way.**
Hide the status icons you don't need. Bring them back when you do.

[English](README.md) · [简体中文](README.zh-CN.md)

[![release](https://img.shields.io/github/v/release/0xTack/BlankTop?color=2f6f4e&label=release)](https://github.com/0xTack/BlankTop/releases/latest)
[![platform](https://img.shields.io/badge/platform-macOS%2027%20%7C%20Swift-2f6f4e)](https://0xtack.github.io/BlankTop/)
[![license](https://img.shields.io/github/license/0xTack/BlankTop?color=2f6f4e)](LICENSE)

<img src="docs/assets/hero.jpg" alt="Expanded and collapsed" width="820">

</div>

## Install

**macOS 27 required.** One line:

```bash
curl -fsSL https://0xtack.github.io/BlankTop/install.sh | sh
```

Or download the `.dmg` from [Releases](https://github.com/0xTack/BlankTop/releases/latest). Apple Silicon gets the latest build; Intel users get 1.2.0 (the last Intel release).

First run, grant **Accessibility** access — System Settings → Privacy & Security → Accessibility → 留白. Without it the app cannot read or hide menu bar icons.

Then hold `⌘`, drag the icons you want to hide to the **left** of the switch, and click it. Icons on the right stay visible. macOS remembers the order; there is no allowlist to maintain.

> ⚠️ It must live in `/Applications`. The system allowlist only applies to that directory — anywhere else and collapsing hides BlankTop's own switch too.

## What it does

macOS 27 gives you no way to hide *some* of the menu bar. BlankTop adds a switch:

- **Expanded** — dot on the right, green base, full menu bar
- **Collapsed** — dot on the left, gray base, everything left of the switch disappears

<img src="docs/assets/modes.jpg" alt="Three modes" width="840">

## Modes

Right-click → **Mode**.

| Mode | Menu bar | On click |
| --- | --- | --- |
| `manual` Switch | the switch | collapse / expand, never auto-closes |
| `box` Boring box | a switch | expands for 10 s, then a little hand reaches down and presses it back |
| `crazy` Chaos | ♞ | the switch widens, shoves neighbours aside, and a knight hops around; three dodges, grab it on the fourth, or it gives up after 10 s |

## Features

- **Concurrent scan** — re-reads every app's icon position on each toggle, 60+ apps in parallel, 20–30 ms warm
- **No daemon** — one ~320 KB menu bar process, no background service, no network, no telemetry
- **18 icon styles** — switch, chevron, eye, tray, moon, compress, and more, switchable from the right-click menu
- **Global hotkey** — `⌥⌘H` by default
- **Light sound design** — `Pop` on collapse, `Tink` on expand; adjustable, can be turned off
- **No third-party dependencies** — Swift plus a 50-line ObjC bridge; Command Line Tools are enough

## Configuration

`~/Library/Application Support/BlankTop/config.json`, created on first run.

```json
{
  "hotkey": "opt+cmd+h",
  "autoCollapseSeconds": 10,
  "icon": "toggle",
  "mode": "box",
  "expandMode": "allowlist",
  "sound": "tink",
  "soundVolume": 0.12
}
```

| Key | Meaning |
| --- | --- |
| `hotkey` | any combination of `opt` / `cmd` / `shift` / `ctrl`, keys a–z and 0–9 |
| `autoCollapseSeconds` | how long Boring box stays open, default `10` |
| `icon` | `toggle` `chevron` `chevronThin` `triangle` `toLine` `symbol` `eye` `dot` `bar` `sidebar` `tray` `archive` `moon` `stack` `compress` `doubleChevron` `halfCircle` `menubar` |
| `mode` | `manual` / `box` / `crazy` |
| `expandMode` | `allowlist` only rewrites the allowlist; `release` lifts the restriction and rebuilds the whole menu bar |
| `sound` | `tink` (`Pop` collapse, `Tink` expand) / `pop` / `purr` / `bottle` / `none` |
| `soundVolume` | 0–1, default `0.12` |

## Build

Command Line Tools only — no full Xcode, no developer account.

```bash
./build.sh      # build BlankTop.app
./package.sh    # build, install to /Applications, produce zip and dmg in dist/
```

`clang` compiles the ObjC bridge → `swiftc` compiles the Swift app → the bundle is assembled by hand → ad-hoc signed. About 5 seconds.

## How it works

macOS 27 renders the menu bar as a single window, which kills the old "push icon windows off screen" trick (Hidden Bar and Ice both broke on this version).

BlankTop uses the system's internal assessment-mode allowlist:

```
/System/Library/PrivateFrameworks/MenuBarClientCore.framework
  MBAssessmentModeConfiguration(allowedSystemItems:allowedBundleIdentifiers:)
  MBAssessmentModeAssertion.activate(configuration:completion:)
```

"Only these apps may show icons" — macOS hides and re-lays out the rest itself. Icon positions come from Accessibility's `AXExtrasMenuBar`, queried concurrently.

The private API usage comes from [Hidden Bar](https://github.com/dwarvesf/hidden) (MIT, © 2026 Dwarves Foundation); the shim keeps the original copyright notice.

## Known limitations

- The allowlist only applies to apps in `/Applications`, including third-party apps you want visible
- Hiding is per app: multiple icons from one app hide and show together
- Clock, Wi-Fi, Control Center and battery are protected as system items and always visible
- It depends on a private framework; an Apple change can break it
- Apps launched while collapsed stay hidden until the next expand

## Troubleshooting

```bash
log stream --predicate 'process == "BlankTop"' --level info
```

Look for `native visibility available`, `accessibility trusted`, `scan N items in Xms`, `collapsed, hid [...]`.

Tools in `dev/`:

```bash
./build/scan      # list every readable menu bar icon and its x position
./build/probe 5   # hide all third-party icons for 5 seconds
./build/hotkey    # send ⌥⌘H once
```

## Credits

- [Hidden Bar](https://github.com/dwarvesf/hidden) — the private API call pattern and the macOS 27 hide mechanism
- Icon and site visuals drawn in-house

## License

MIT © 2026 BlankTop contributors
