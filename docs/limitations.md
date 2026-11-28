---
title: Limitations
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Limitations

What BestImage 2.0.0 does not do, and what to do instead. Each limitation is stated once here. Other pages link to it.

## It needs macOS 27 and Xcode 27

BestImage 2.0.0 runs on macOS 27 and later, and building it needs Xcode 27 or later. Earlier macOS versions are not supported. See [Build](build.md).

## Source only, no prebuilt download

No prebuilt binaries are published. You build BestImage yourself with Xcode. The project uses ad hoc signing, so no Apple developer account is needed.

## It is ad hoc signed and not notarized

The project is signed ad hoc, and BestImage is not notarized by Apple. There is no Apple developer account behind it.

## With copying turned off, it renames files in place

When **Copy with score instead of renaming** is off, BestImage renames your originals without copying them first. The default is on, which leaves originals alone. See [Rename originals instead of copying](guide/rename-originals.md).

## Restore Original Names works only while files are listed

**Restore Original Names** applies to files BestImage renamed, and only while their rows are still in the window. **Clear Finished** and quitting BestImage empty the list. After that, each original name is still in the file name after the `__`, unless the name was shortened (names over 255 bytes are cut). Copies are never renamed, so Restore does not apply to them.

## The Score and Crop lists are not saved

Both lists last until you quit BestImage. Files on disk are not affected.

## A copy is a clone only on the same APFS volume

Copies are copy-on-write clones when the original and the copy are on the same APFS volume. On another disk, or one that is not APFS, BestImage makes an ordinary copy, and it does not say so. See [Troubleshooting](troubleshooting.md#a-scored-copy-takes-as-much-space-as-the-original).

## The score is Vision's single number

BestImage shows Apple Vision's aesthetics score, from -1 to +1, and nothing else about the image. It knows nothing about who is in the photo or why you kept it. Scoring happens on your Mac.

## Scoring does not move, delete or edit images

Scoring only adds a score to a name, either on a copy or on the original if renaming is on. It does not move, delete or change the pixels of an image.

## Cropping saves new files only

Cropping never replaces an existing file and never changes the original. Saved crops are named with `-crop`, `-cutout` or a number. There is no way to overwrite the original from BestImage.

## Cutting out a background works on white or transparent backgrounds

**Cut out background** removes a white or transparent background and its drop shadow. If the image has neither, the switch is greyed out and you can only crop. Brushes fix local mistakes. Moving **Shadow cutoff** discards your brush strokes.

## Find Trims needs ImageMagick from Homebrew

**Find Trims** runs ImageMagick, which BestImage does not include. Without it, the rest of the crop window still works. BestImage looks for `magick` at `/opt/homebrew/bin/magick`, `/usr/local/bin/magick` and `/usr/bin/magick`. Install it with `brew install imagemagick`.

## A chosen save folder must already exist

Folders you choose in Settings for scored copies or saved crops are never created for you. If the folder is missing, saving shows an error. See [Troubleshooting](troubleshooting.md#saving-shows-the-save-folder-and-a-path-then-isnt-there-choose-another-in-settings).

## The app icon has no dark or tinted variants

The BestImage icon has a single appearance. It has no dark or tinted variants yet.

