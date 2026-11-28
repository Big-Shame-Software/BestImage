---
title: Troubleshooting
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Troubleshooting

Something not doing what it should is the app's problem first, and these are the ones BestImage knows how to report. Each entry starts with the cheapest check.

*Written for BestImage 2.0.0 on macOS 27.*

Symptoms are grouped by where you see them: [scoring](#scoring), [crop window](#crop-window) and [Settings](#settings-and-folders).

## Scoring

### A row has red text and no score, such as "Apple Vision did not return an aesthetics score for this image."

Why it happens: the file could not be scored. The red text under the name is the reason. It says "Apple Vision did not return an aesthetics score for this image." or gives Vision's own reason. The red text takes the place of the status line.

Try this:

1. Open the file in Preview to check that macOS can read it.
2. Drop the file again. A failed row stays in the list, so click **Clear Finished** first, then add the file.
3. Try a copy of the file saved as JPEG or PNG.

Still stuck: open an issue on this repository. Say what kind of file it was and quote the red text.

### The window says "Skipped 1 unsupported item." or "No new supported image files were added."

Why it happens: BestImage only takes image files. Folders and other file types are skipped, and a file already in the list is ignored.

Try this:

1. Open the folder and drag the image files, not the folder.
2. If the file is already in the list, find its row. It is not added twice.
3. If the files are images, click **Choose Images…** and pick them in the panel.

Still stuck: open an issue and name the file type.

### A row has red text that ends "The file remains at" and a path

Why it happens: with **Copy with score instead of renaming** off, BestImage sometimes moves a file aside to a hidden temporary name while it renames a batch. It could not finish and could not move the file back.

Try this:

1. Read the path in the red text. It points into the same folder as the original.
2. In Finder, open that folder and press Command-Shift-Period to show hidden files.
3. Find the file whose name starts with `.bestimage-` and ends with `.tmp`.
4. Rename it by hand. The row in BestImage still shows the original name, so use that.

Still stuck: open an issue with the text of the message, leaving out any folder names you would rather not share.

### A row has other red text after a copy or rename

Why it happens: the system refused the rename or the copy. Examples are a folder you can't write to, or a file that was moved after you added it. The row's status is "Copy failed" or "Rename failed", and the red reason is shown in its place.

Try this:

1. Read the message in red under the name. It is the system's reason.
2. Check that the folder is one you can write to, and that the file is still there.
3. Click **Clear Finished** and add the file again.

Still stuck: open an issue with the message.

### A row says "A file with that name already exists, so the copy was not made."

Why it happens: BestImage picks a free name for each copy. It tried up to 20 more names and each one was taken at the moment of copying. It never overwrites.

Try this:

1. Click **Clear Finished**, then drop the image again. BestImage picks a free name again.
2. If another program is writing files with similar names into that folder, wait for it to finish first.

Still stuck: open an issue.

### A scored copy takes as much space as the original

Why it happens: copies are clones, which take no extra space, only on the same APFS volume. On another disk, or on a disk that is not APFS, BestImage makes an ordinary copy and does not tell you. See [Limitations](limitations.md).

Try this:

1. In Settings, check **Save copies to**. If it is **A folder you choose**, that folder may be on another disk. Choose **Next to the original** to use the same disk.
2. In Disk Utility, check whether the disk is APFS.

Still stuck: this is how copying works, so there is nothing to repair. A clone only costs space once you edit one of the files.

### Restore Original Names is greyed out

Why it happens: the button needs renamed files that are still listed, and it waits until scoring and restoring are finished.

Try this:

1. Wait for the progress bar to finish.
2. Check the summary. If it says "copied", the files are copies and were never renamed, so there is nothing to restore.
3. If you clicked **Clear Finished** or restarted BestImage, the files are no longer listed. Each original name is still in the file name after the `__`, unless the name was shortened (names over 255 bytes are cut at the end). See [Rename originals instead of copying](guide/rename-originals.md).

### A restore did not work and the row shows gray text under its scored name

Why it happens: BestImage could not find or rename the file. You may have moved, renamed or deleted it since. The row keeps its scored name, and the reason appears beneath it in gray, not red.

Try this:

1. Read the gray text under the name.
2. Check that the file is still in its folder in Finder under its scored name.
3. Rename it by hand, using the name after the `__`, unless the name was shortened.

Still stuck: open an issue with the message.

## Crop window

### The Suggested trims box says "Fuzz-trim suggestions need ImageMagick. Install it with:"

Why it happens: Find Trims runs ImageMagick, which BestImage does not include. It looks for `magick` at `/opt/homebrew/bin/magick`, `/usr/local/bin/magick` and `/usr/bin/magick`.

Try this:

1. In Terminal, run the command shown in the box.

   ```
   brew install imagemagick
   ```

2. Close the crop window and open it again from **Crop…**.

   You should see the **Background** switch and the **Find Trims** button.

Still stuck: if ImageMagick is installed somewhere else, BestImage does not look there. See [Limitations](limitations.md).

### Find Trims says "No trims found. Try another background."

Why it happens: BestImage keeps a trim even when it removes nothing, so this message usually means every ImageMagick run failed. A broken ImageMagick install shows up this way. BestImage skips a failed run and does not show its error.

Try this:

1. In Terminal, run `magick -version` to check that ImageMagick works.
2. If it does not, reinstall it with `brew reinstall imagemagick`, then click **Find Trims** again.
3. Set **Background** to **White** or **Black**, whichever matches the border, and click **Find Trims** again.
4. Use the **Edges** controls to trim by hand.

Still stuck: open an issue with the image type and size in pixels.

### Find Trims shows a red message such as "Could not read image dimensions."

Why it happens: BestImage could not prepare the image for the scan, before ImageMagick ran. The three messages are "Could not read image dimensions.", "Could not make a smaller copy to scan." and "Could not save the scan copy."

Try this:

1. Open the file in Preview to check that macOS can read it.
2. Save a copy as PNG or JPEG and crop that.
3. Use **Auto-Detect** or the **Edges** controls instead.

Still stuck: open an issue with the message.

### Find Trims is slow

Why it happens: it runs ImageMagick at 14 fuzz levels. It scans a reduced copy of large images, and the status line shows where it is, for example "Fuzz 6% (7 of 14)".

Try this:

1. Wait, or click **Stop**. The status line reads "Find Trims stopped."
2. Use **Auto-Detect** or the **Edges** controls instead.

### The window says "Could not open this image." or "Could not analyze this image."

Why it happens: macOS could not decode the file, or BestImage could not analyze it.

Try this:

1. Open the file in Preview to check that macOS can read it.
2. Save a copy as PNG or JPEG and crop that.

Still stuck: open an issue with the file type and size in pixels.

### Cut out background is greyed out

Why it happens: BestImage found no transparent or white edge. The status line reads "No transparent or white edge found, so only cropping is available."

Try this:

1. Crop with **Auto-Detect** or the **Edges** controls. Both still work.
2. If the background is near-white but not white, cropping is the way to remove it.

The saved file's name ends in `-crop`.

### The cutout removed too much, or left something behind

Why it happens: the detector went by color. A white subject on a white background, for example, looks like background.

Try this:

1. Move **Shadow cutoff** first. Lower removes more gray. This clears any brush strokes.
2. Under **Tool**, choose **Restore** to paint back what was removed, or **Erase** to remove what was left.
3. Click **Reset Brushes** to start the brushes over.

### Auto-Detect is greyed out

Why it happens: an analysis is running, either the first one or the short re-analysis after **Shadow cutoff** changes. The status line reads "Finding the subject…". **Save Copy** is greyed out for the same reason.

Try this:

1. Wait for the status line to change.
2. If it says "Could not analyze this image.", see the entry above.

### A split proposes the wrong boxes

Why it happens: the proposal looks for gaps between items. Items that touch, or have no clear gap between them, may be merged or split wrongly.

Try this:

1. Click **Re-propose**.
2. Select a box by its number and adjust it with the corners or the **Edges** controls.
3. Use **Add Box** and **Delete Box** to correct the count.

## Settings and folders

### Saving shows "Choose a save folder in Settings, or save next to the original."

Why it happens: a setting says **A folder you choose**, but no folder has been picked. This applies to **Save to** for crops and to **Save copies to** for scored copies.

Try this:

1. Choose **BestImage > Settings…**.
2. Click **Choose…** next to **Folder** and pick a folder. Or set the picker to **Next to the original**.
3. Try again.

### Saving shows "The save folder" and a path, then "isn't there. Choose another in Settings."

Why it happens: the folder you chose no longer exists. It may be on a drive that is not connected. BestImage does not create it.

Try this:

1. Connect the drive, or choose another folder in **BestImage > Settings…**.
2. Try again.

### The window says "Saved 1 of 3 images."

Why it happens: some of the images in a split could not be written. The ones that were written are in the Crop list.

Try this:

1. Check that the save folder has room and that you can write to it.
2. In the save folder, delete the files that did save, or note which boxes they were. They are also in the Crop list.
3. Click **Save N Copies** again.

Heads up: saving again saves every box, not only the ones that failed. Boxes that already saved come out again as duplicates with `__2` after the name. Existing files are never replaced, so delete the duplicates, or the earlier files, to keep one of each.

### The window says "Could not save the copy.", "The crop area is empty.", "Could not crop this image." or "No box has a valid area."

Why it happens: the crop was empty, or the file could not be written.

Try this:

1. Click **Full Image** to reset the crop, then adjust it again.
2. Check that the save folder has room and that you can write to it.
3. For a split, check that each box covers part of the image. Delete boxes you do not need.

Still stuck: open an issue with the message and what you did before it.

## Still stuck

Open an issue on this repository. Say what you dropped in and what you saw, and quote any red text. We don't take pull requests, so an issue is the way in.
