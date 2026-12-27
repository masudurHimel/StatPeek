<p align="center">
  <img src="docs/images/icon.png" width="128" alt="StatPeek icon: a white heartbeat line ending in a yellow dot, on red">
</p>

<h1 align="center">StatPeek</h1>

<p align="center">
  Your Mac's CPU, memory, GPU, storage, battery and network speed, behind <b>one</b> menu bar icon.<br>
  Free and open source. macOS 14 or later.
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
    <img src="docs/images/panel-light.png" width="348" alt="The StatPeek panel, with tiles for CPU, memory, GPU, storage and network speed">
  </picture>
</p>

Many system monitors add an item to the menu bar for every stat. On a laptop with a notch, that space runs out quickly. StatPeek uses one icon: click it to see everything, click away and it is gone.

> [!IMPORTANT]
> ## **StatPeek has no network access.**
> **No analytics. No telemetry. No accounts. No background requests.**
>
> This is not only a promise. **The app runs in the macOS sandbox without the network permission, so macOS itself refuses any connection it tries to make.** The build fails if that ever changes.
>
> The one exception is the **update check, which is off by default**. It lives in a separate helper. [See exactly what it does](#no-network-policy).

## Features

- **One icon.** Adding a stat makes the panel longer, never the menu bar.
- **Your choice of stats.** Turn each one on or off in Settings.
- **Tiles that fit themselves.** A row holds one or two tiles. A tile alone in its row takes the full width.
- **Your order.** Hold <kbd>⌘</kbd> and drag a tile to move it. The layout is remembered.
- **Quiet.** Nothing is measured in the background while the panel is closed.
- **Native.** Swift and SwiftUI, light and dark mode, no third-party code.

## Arrange the panel

Hold <kbd>⌘</kbd> and drag a tile. A blue mark shows where it will land.

| Drop it on | Result |
| --- | --- |
| The left or right side of a tile that is alone | They share the row |
| The top or bottom edge of a tile | It gets a new row there |
| The middle of a tile in a full row | The two trade places |

**Settings → Tile layout → Reset** puts everything back.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/custom-dark.png">
    <img src="docs/images/custom-light.png" width="300" alt="A rearranged panel: network speed on top, then CPU beside battery, then memory beside GPU">
  </picture>
  &nbsp;&nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
    <img src="docs/images/settings-light.png" width="300" alt="StatPeek settings: which stats to show, open at login, refresh rate, and updates">
  </picture>
</p>

## No-network policy

**StatPeek itself never goes online.** Even network speed comes from byte counters macOS already keeps on your Mac.

```mermaid
flowchart TB
    subgraph mac["Your Mac"]
        os["macOS counters<br/>CPU, memory, GPU, storage,<br/>battery, network bytes"]
        app["<b>StatPeek</b><br/>sandboxed<br/><b>no network permission</b>"]
        helper["StatPeekUpdater<br/>separate sandboxed helper"]
        os -->|read while the panel is open| app
        app -->|asks for the latest version,<br/>only if you want it to| helper
        helper -->|version number| app
    end
    web(("Internet"))
    helper -->|one request to the<br/>GitHub release page| web
    app -. blocked by macOS .-x web
```

**The update check runs only in these two cases:**

1. You click **Check now** in Settings.
2. You turn on **Check automatically**. It then runs once a day. **It is off by default.**

What happens then:

- The helper makes **one request** to this project's release page on GitHub and reads the version number from the answer.
- The call from the app to the helper **takes no arguments**, so the app cannot hand it anything about you or your Mac.
- GitHub sees your IP address, as it does when you visit the page yourself.
- **Nothing is downloaded or installed.** If there is a new version, the **Update** button opens the release page in your browser.

### Check it yourself

This should list `app-sandbox` and nothing about `network`:

```bash
codesign -d --entitlements - /Applications/StatPeek.app
```

This should print nothing, because StatPeek has no open connections:

```bash
lsof -nP -i -a -p "$(pgrep -x StatPeek)"
```

All of the networking code is in one short file: [Sources/StatPeekUpdater/main.swift](Sources/StatPeekUpdater/main.swift). Every build runs [Scripts/check-network-policy.sh](Scripts/check-network-policy.sh), which fails if the app gains a network permission or networking code.

## Install

1. Download the zip from the [latest release](https://github.com/masudurHimel/StatPeek/releases/latest) and unzip it.
2. Move `StatPeek.app` to `/Applications` and open it.

StatPeek asks for no permissions.

> [!NOTE]
> **macOS will probably warn you the first time.** StatPeek is not notarized by Apple, because that needs a paid developer account. To open it:
>
> 1. Click **Done** in the warning.
> 2. Open **System Settings → Privacy & Security**, scroll down to the message about StatPeek, and click **Open Anyway**.
>
> You only do this once. If you would rather not trust a download, [build it yourself](#build-from-source) with one command.

## What the numbers mean

| Stat | Where it comes from |
| --- | --- |
| CPU | Busy share of all cores since the last reading. The graph shows the last 40 readings taken while the panel was open. Below it is a bar for each core: teal for efficiency cores, indigo for performance cores |
| Memory | App, wired and compressed memory, the same parts Activity Monitor counts as used |
| GPU | Utilization reported by the graphics driver. Apple does not document this value, so the tile hides itself if it is missing |
| Storage | Free space on the startup disk, including space macOS can clear when needed |
| Battery | Charge and power state. Hidden on Macs without a battery |
| Network speed | Traffic on Wi-Fi and Ethernet since the last reading |

Temperature and fan control are left out on purpose: the sensors change with every chip and are costly to read.

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`). You do not need Xcode, and nothing else is downloaded.

```bash
git clone https://github.com/masudurHimel/StatPeek.git
cd StatPeek
bash Scripts/make-app.sh --install
```

Run the tests with `swift test`.

<details>
<summary>Project layout</summary>

```
Sources/StatPeek/             The app. No networking code allowed here
  StatusItemController.swift    The menu bar icon and its right-click menu
  Layout/TileLayout.swift       Rules for rows, pairs and moves
  Stats/                        Reads macOS counters, only while the panel is open
  Panel/                        The panel, its tiles and ⌘-drag
  Settings/                     Settings window and storage
  Updates/                      Asks the helper for the latest version
Sources/StatPeekUpdater/      The helper. The only networking code
Sources/UpdateProtocol/       What the two share: one call, no arguments
Scripts/                      Build, icon, screenshots, network policy check
Tests/                        swift test
```

</details>

## Contributing

Contributions are welcome, from a typo fix to a new tile. [CONTRIBUTING.md](CONTRIBUTING.md) has the ground rules; the main one is that **the app stays offline**.

Good places to start:

- Try StatPeek on a Mac mini, an iMac or an Intel Mac, and [report what looks wrong](https://github.com/masudurHimel/StatPeek/issues/new)
- Make tiles movable with the keyboard and VoiceOver
- Translate the app

**If StatPeek is useful to you, a ⭐ helps other people find it.**

## The Peek family

- [ClipPeek](https://github.com/masudurHimel/ClipPeek): clipboard history
- [DayPeek](https://github.com/masudurHimel/DayPeek): today's reminders
- [MonthPeek](https://github.com/masudurHimel/monthpeek): calendar

## License

[MIT](LICENSE)
