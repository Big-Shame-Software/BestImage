---
title: Build
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Build BestImage

How to build BestImage 2.0.0 from source. No prebuilt binaries are published, so this is the only way to get the app.

## Requirements

- macOS 27 or later
- Xcode 27 or later
- Optional: [ImageMagick](https://imagemagick.org), for **Find Trims**. Install it with Homebrew.

```bash
brew install imagemagick
```

The project uses ad hoc signing, so no Apple developer account is needed.

## Build in Xcode

1. Open `BestImage.xcodeproj` in Xcode.
2. Choose **Product > Run**.

You should see BestImage open with the **Score** section selected.

## Build from Terminal

From the folder that holds `BestImage.xcodeproj`, run:

```bash
xcodebuild -project BestImage.xcodeproj -scheme BestImage -configuration Release build
```

You should see `** BUILD SUCCEEDED **` at the end of the output.

## Run the tests

Open the project in Xcode and choose **Product > Test**. The tests are in the `BestImageTests` target.

## Watch timings and memory in the crop window

Debug builds log the crop window's timings and memory by default. For a Release build, turn logging on first:

```bash
defaults write io.github.big-shame-software.BestImage debugLogging -bool YES
```

Then stream the log:

```bash
/usr/bin/log stream --level debug --predicate 'subsystem == "io.github.big-shame-software.BestImage"'
```

Paths are never logged in a Release build. To stop, run:

```bash
defaults delete io.github.big-shame-software.BestImage debugLogging
```

## Where next

- [Quick Start](quick-start.md)
- [Limitations](limitations.md)
- [Troubleshooting](troubleshooting.md)
