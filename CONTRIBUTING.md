# Contributing to StatPeek

Thank you for helping. StatPeek is small on purpose, so the question for a new feature is "does this keep the app simple?" Bug fixes and polish are always welcome. For a larger change, please open an issue first so nobody's work is wasted.

## Ground rules

- **The app stays offline.** Networking code belongs only in `Sources/StatPeekUpdater`, and that helper does one thing: ask GitHub for the latest version. Pull requests that add analytics, a public IP lookup, or any other request will be declined.
- **No third-party dependencies.** The project builds with the Xcode Command Line Tools alone.
- **No new permissions.**
- **One menu bar icon.**
- **macOS 14 or later.**

## Set up

```bash
git clone https://github.com/masudurHimel/StatPeek.git
cd StatPeek
swift test
bash Scripts/make-app.sh
open build/StatPeek.app
```

Always run the built `.app`. `swift run` starts the program outside its sandbox and without its update helper.

## Make a change

1. Fork the repo and branch from the default branch.
2. Keep the row and move rules in `Layout/TileLayout.swift` free of UI code, and cover them with tests.
3. Run `swift test`. Then try the app: open the panel, ⌘-drag a tile, turn a stat off and on, and right-click the icon.
4. If you changed how something looks, run `bash Scripts/make-screenshots.sh` and commit the new images.
5. Leave `VERSION` alone. Releases are made separately.

## Release (maintainers)

Every push to the default branch runs the tests and builds the app. If `VERSION` names a version with no tag yet, the workflow also tags it and publishes a GitHub release. To ship:

1. Add a section for the new version to `CHANGELOG.md`.
2. Put the same version in `VERSION`.
3. Merge that pull request.
