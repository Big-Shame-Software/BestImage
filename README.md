<p align="center"><img src=".github/big-shame-logo.png" alt="Big Shame Software" width="360"></p>

# BestImage: Score and Sort Images by Aesthetics

<p><img src=".github/brand/icon-512.png" alt="" width="96" align="right"></p>

*Filed under: Photography*

BestImage is a native macOS drag-and-drop utility that sorts image files by Apple Vision's image-aesthetics score.

Apple put a model in Vision that will tell you, on a scale from -1 to 1, how good it thinks a picture looks. BestImage asks it about every image you drop in and writes the answer into a copy's filename, so Finder can do the sorting. It saves a scored copy and leaves your originals alone, unless you ask it to rename them instead. I should mention up front that it's source only, so you'll need macOS 27 and Xcode 27 to build it. The scores are Apple's opinion. We wouldn't dare have one.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/score-list-dark.png">
  <img src="docs/images/score-list-light.png" alt="The BestImage window after six sample images were scored. Each row shows the scored copy's name, such as 1.622_score+0.622__city-night.jpg, the status Copied, and the score in green. The list header reads 6 images copied." width="720">
</picture>

## What it does

- Scores each image on your Mac with Apple Vision. Nothing is uploaded.
- Saves a copy of each image with its score at the front of the name, so sorting by name puts the highest scores first. Copies go next to the original or into a folder you choose in Settings. On the same APFS volume they're clones, which take no extra space until one is edited; on another disk, or one that isn't APFS, it makes an ordinary copy.
- Or renames the originals instead, if you turn off **Copy with score instead of renaming** in Settings.
- Re-scoring an image it already renamed replaces the old prefix instead of adding another.
- Puts the original names back with one click, when it renamed them.
- Crops images in a separate **Crop** section, which never scores or renames anything:
  - Auto-Detect fits the crop to the subject on a white or transparent background.
  - Cut out background removes a white or transparent background and its drop shadow.
  - Split into separate images saves each item on a sheet, such as several posters in one scan, as its own image.
  - Find Trims suggests border trims using ImageMagick, if it's installed.
  - Saves crops as PNG or as an optimized JPEG or PNG, next to the original or in a folder you choose in Settings.

## What it doesn't do yet

- With copying turned off, it renames files in place and doesn't copy them first.
- **Restore Original Names** only applies to renamed files, and only while they're still listed in the window. After that, each original name is still in its filename, after the `__`.
- Scoring doesn't move, delete or edit the pictures themselves. Cropping saves new files (`-crop`, `-cutout`, numbered when split) next to the original or in the folder set in Settings, and never replaces an existing file or changes the original.
- Find Trims doesn't work without ImageMagick.
- The score is Vision's single number. It knows nothing about who's in the photo or why you kept it.

## Use

1. Drop image files into the window, or click **Choose Images…**.
2. BestImage scores each image and saves a scored copy next to it, or in the folder set in Settings.
3. In Finder, sort by **Name** descending. The highest scores come first.
4. To rename the originals instead, choose **BestImage > Settings…** and turn off **Copy with score instead of renaming**. **Restore Original Names** then undoes renames while the files are still listed.

### Crop

1. Click **Crop** in the switch at the top of the window.
2. Drop image files into the window, or click **Choose Images…**.
3. Click **Crop…** next to an image.
4. Adjust the crop. Use the edge controls, or click a pixel in one of the **Edges** previews to move that edge onto it. Clicking a pixel keeps it in the crop.
5. Click **Save Copy** (or **Save N Copies** when splitting). The new image is added to the list.

The full guide, with every button and setting and a troubleshooting page, is in [docs](docs/index.md). Start with the [Quick Start](docs/quick-start.md).

### Filename format

`1.742_score+0.742__IMG_0042.jpg`

- `1.742` is the sign-safe sort value (Vision score plus 1).
- `+0.742` is the actual Apple Vision score.
- `IMG_0042.jpg` is the original filename.
- A collision adds `__2`, `__3`, and so on immediately before the extension.

The sort value is needed because macOS filename sorting does not order negative decimal text numerically. Scores are clamped to Vision's `-1...1` range for naming.

## Requirements

- macOS 27 or later
- Xcode 27 or later
- Optional: [ImageMagick](https://imagemagick.org), for **Find Trims** (`brew install imagemagick`)

## Build

Open `BestImage.xcodeproj` in Xcode and run, or from Terminal:

```bash
xcodebuild -project BestImage.xcodeproj -scheme BestImage -configuration Release build
```

The project uses ad hoc signing, so no Apple developer account is needed. No prebuilt binaries are published.

To watch the crop window's timings and memory while it runs (Debug builds log by default; for Release, set `debugLogging` first):

```bash
defaults write io.github.big-shame-software.BestImage debugLogging -bool YES
/usr/bin/log stream --level debug --predicate 'subsystem == "io.github.big-shame-software.BestImage"'
```

Paths are never logged in Release. To stop, run `defaults delete io.github.big-shame-software.BestImage debugLogging`.

## Versioning

BestImage uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## How to help

If a score, a rename or a restore does something you didn't expect, please open an issue on this repository and say what you dropped in and what you saw. We don't take pull requests, so an issue is the way in. We'd rather know.

## Credits and thanks

- The scoring is Apple's: the image-aesthetics request in the [Vision](https://developer.apple.com/documentation/vision) framework.
- Find Trims runs [ImageMagick](https://imagemagick.org) if you have it. It isn't bundled.
- This app was written mostly with Claude, with some consulting from ChatGPT and occasional help from Gemini or an on-device Qwen model. No Grok was used.
- The icon's SVG masters are in `.github/brand/`.

## Licence

N©! Big Shame Software 2026. Public domain, via [the Unlicense](LICENSE).

a Big Shame Software app
