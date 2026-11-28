<p align="center"><img src="Sources/BSSImageOptimizer/Resources/ImageOptimizer@8x.png" alt="The Image Optimizer gadget icon: pixel art of a framed picture with a cyan sky and pink mountains, squeezed between two dark triangles pointing inward." width="128"></p>

# Gadgets: Drop-in Tools for Big Shame Apps

*Filed under: Graphics, Image Processing*

Gadgets is a Swift package of small background tools that any Big Shame Software app can drop in.

There's one gadget so far, an image optimizer, which turns any picture macOS can open into the smallest plain JPEG or PNG that still looks like the original. It's a library, not an app: source only, no prebuilt download, Swift only, no dependencies beyond macOS 15. The plural in the name is optimism.

## What it does

The one gadget is `BSSImageOptimizer`.

It reads **any image macOS can open** (HEIC, DNG and other RAW, JPEG XL, WebP, TIFF, PNG, JPEG, …) and writes the
**smallest plain JPEG or PNG** that still looks like the original, so Plex, browsers, TVs and old software all show it.

How it decides:

| Image | Output |
|---|---|
| Photograph | Progressive JPEG at the lowest quality that passes the check (binary search) |
| ≤ 256 colours | Lossless palette PNG (1/2/4/8-bit) |
| Flat art, UI, screenshots (≤ 32 768 colours) | Smallest of: palette PNG at 256/128/64/32 colours that passes the check, lossless PNG, JPEG |
| Transparency | PNG (palette if it passes, otherwise lossless RGBA) |
| Already a JPEG/PNG and nothing smaller is possible | The original bytes, untouched |

Every lossy candidate is decoded again and compared with the original: SSIM at full and half size, the worst
64 × 64 tile (catches local blockiness or ringing a plain average hides) and colour SSIM. Presets: `maximum`,
`high` (default), `balanced`.

**Apple Vision second opinion (the ladder).** Every lossy result that passes SSIM is also shown to Apple Vision
(image feature print + aesthetics score). Vision's distance jumps to an image-specific plateau for *any* lossy change,
even a q98 JPEG, then stays flat until real damage starts. So the limit is relative to each image: no further from the
original than that image as a q98 JPEG (× 1.5 + 0.005 for `high`), and no aesthetics drop beyond the q98 drop + 0.02.
If a result fails, the optimiser climbs: next JPEG quality (+4, up to q98), the next larger palette, then lossless PNG.
Both sides are scored from decoded pixels, never the original file, because Vision reads TIFF, WebP and RAW containers
differently from the same pixels in a PNG. On the 20-file sample it raised two JPEGs (an avatar q70 → q82, an AI
portrait q70 → q74) and one screenshot palette (64 → 127 colours), and cost about 5 % more time. `visionCheck = false`
or `--no-vision` turns it off; `swift run -c release vision-calibrate FILE…` prints the curve the limits came from.

Pixels are always made upright (EXIF orientation applied), converted to sRGB and stripped of metadata; PNGs carry
only a 13-byte `sRGB` chunk. The PNG writer is our own: it picks the smallest colour type and bit depth and tries
several filter/deflate strategies.

### Icon

`ImageOptimizerGadget.iconURL(scale:)` gives the gadget's pixel icon (32 × 32 at 1×, 2×, 4×, 8×), and
`ImageOptimizerGadget.credit` a one-line credit, for About windows and empty states. It is Big Shame pixel art
(styleguide §6–7): plum outline, three colours from the Media family. Draw it at whole-number scales with no smoothing.
`python3 Art/make-icon.py` rebuilds the SVG and PNGs from the grid in that script.

## What it doesn't do yet

- HEIC, JPEG XL and WebP are more efficient than JPEG, so converting them can make a file *bigger*.
  That is the price of universal. Use `--max` to bring size down if that matters.
- Very wide-gamut (Display P3) colours are mapped into sRGB.
- Memory: about 450 MB per 12-megapixel photo, about 1.2 GB for a 36-megapixel scan. Keep it to two at a time
  (the batch API does that).
- It is a library and a command-line tool. There is no app, and no prebuilt binary.

## Use

Use it from Swift code, or from the command line. Either way you start from a build of the package.

### From Swift

1. Import `BSSImageOptimizer`.
2. Make an `ImageOptimizer` with the options you want.
3. Call `optimizeFile(at:into:)` for one file, or `optimizeFiles(_:into:)` for many.

```swift
import BSSImageOptimizer

let optimizer = ImageOptimizer(options: .init(quality: .high, maxPixelSize: 3840))
let (result, url) = try optimizer.optimizeFile(at: input, into: outputFolder)
print(result.method, result.outputBytes, result.score as Any)

// Many files, two at a time, each written as soon as it is done:
await optimizer.optimizeFiles(urls, into: outputFolder) { outcome in … }
```

### From the command line

1. Build the package in release mode.
2. Run `bss-optimize` with an output folder, a quality and your files.

```
swift build -c release
.build/release/bss-optimize -o ~/Desktop/optimized --quality high --max 3840 *.heic
```

## Requirements

- macOS 15 or later
- Xcode 16 or later, or a Swift 6 toolchain, that builds the package

## Build

From the package folder, run:

```
swift build -c release
```

No prebuilt binaries are published.

## Versioning

Gadgets has no release number in this copy. The copy is identified by the sources fingerprint recorded in `GADGETS-VERSION`, and the file says it is a fixed-version copy.

## How to help

If the optimizer makes an image look worse, please open an issue with what kind of image it was and which preset you used. We don't take pull requests, so an issue is the way in. We'd rather know.

## Credits and thanks

- Similarity checks use SSIM; the second opinion is Apple's [Vision](https://developer.apple.com/documentation/vision) framework.
- Written mostly with Claude, with some consulting from ChatGPT and occasional help from Gemini or an on-device Qwen model. No Grok was used.

## Licence

N©! Big Shame Software 2026. Public domain, via [the Unlicense](LICENSE).

a Big Shame Software package
