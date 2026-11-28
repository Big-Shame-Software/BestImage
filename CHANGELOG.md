# Changelog

All notable changes to BestImage are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and BestImage uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-11-28

**Breaking:** BestImage now needs macOS 27 to run and Xcode 27 to build. It also saves a scored copy of each image by default instead of renaming the original. To rename in place as before, choose BestImage > Settings… and turn off "Copy with score instead of renaming".

### Added
- Settings (BestImage > Settings…) for saved crops: save as PNG, optimized JPEG or PNG, or optimized PNG, and save next to the original or into a folder you choose.
- The Image Optimizer, a Big Shame Software gadget, makes the optimized crops. The About window credits it.
- Settings option "Copy with score instead of renaming" (on by default): leaves each original untouched and saves a score-named copy, made with APFS copy-on-write cloning so it uses no extra space, next to the original or in a folder you choose.
- Click a pixel in an edge preview in the crop window to move that edge onto it. Hovering shows the row or column and its colour before you click.

### Changed
- BestImage now needs macOS 27 and Xcode 27.
- Scoring saves a score-named copy by default. Renaming the originals is now a setting.

### Fixed
- The crop window no longer freezes while it builds the cutout preview, and moving the shadow slider cancels the previous analysis instead of starting another on top of it.
- The crop window uses far less memory on large images (about 1.9 GB at 150 megapixels, where the same slider moves could reach 6.5 GB).
- Find Trims now scans a reduced copy, so it takes about a minute on a 50-megapixel image instead of a quarter of an hour. It shows progress, has a Stop button, and stops its ImageMagick runs when you close the window.
- Find Trims could hang forever if ImageMagick wrote a lot of output to stderr.
- When the crop window found no background to cut out, a plain crop was saved with a name ending in -cutout. The Cut out background switch now shows as off in that case, and the name ends in -crop.

### Known issues
- Find Trims needs ImageMagick from Homebrew. Without it, the rest of the crop window still works.
- The app icon has no dark or tinted variants yet.

## [1.2.0] - 2026-11-11

### Added
- A Crop section, picked from the switch at the top of the window. Images dropped here are never scored or renamed.
- A crop window with Auto-Detect, zoom, and edge controls that read the pixel color along each edge.
- Cut out background: removes a white or transparent background and its drop shadow, with brushes to keep or remove areas by hand.
- Split into separate images: proposes one box per item on a sheet, such as several posters in one scan, and saves each box as its own image.
- Find Trims: suggests border trims at several fuzz levels using ImageMagick, when it is installed.

### Known issues
- Find Trims needs ImageMagick from Homebrew. Without it, the rest of the crop window still works.
- The app icon has no dark or tinted variants yet.

## [1.1.1] - 2026-11-11

The 1.1.0 About window said "Public domain" but skipped the N©! line our own styleguide asks for. We wrote the styleguide. This puts it right.

### Changed
- The About window and the app's Get Info copyright now show the Big Shame Software N©! line: "N©! Big Shame Software 2026. No rights reserved."

### Known issues
- The app icon has no dark or tinted variants yet.

## [1.1.0] - 2026-11-11

### Added
- An About window, under the BestImage menu, with the version, a short tagline and Big Shame Software attribution.
- Pixel art in the empty drop zone.

### Changed
- A new app icon: a pixel floppy disk on magenta, part of the Big Shame Software icon family.

## [1.0.0] - 2026-11-08

### Added
- First public release. Drop images to score them with Apple Vision's aesthetics score, rename them in place for sorting, and restore the original names.
