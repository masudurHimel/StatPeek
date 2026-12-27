# Changelog

This file follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and StatPeek uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-27

First release.

### Added
- One menu bar icon that opens a panel of stats. Right-click for Settings and Quit.
- Tiles for CPU, memory, GPU and storage, plus battery and network speed, which are off at first.
- A tile alone in its row takes the full width, and a row holds at most two tiles.
- ⌘-drag to move, pair or swap tiles. The layout is remembered, and Settings can reset it.
- Every value is there as soon as the panel opens, and nothing is measured in the background while it is closed.
- A bar for each CPU core, with efficiency and performance cores in different colors.
- The CPU graph remembers its trend when the panel closes, and after a restart.
- Settings for which stats to show, opening at login, and refreshing every 1, 2 or 5 seconds.
- An update check in a separate helper: on request, or once a day if turned on. It is off by default.
- The app is sandboxed without network permission, and every build checks that.
