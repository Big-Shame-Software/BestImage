---
title: Reference
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Reference

Every menu item, button, switch, picker, slider and setting in BestImage 2.0.0, in the order you meet them. Names are written as they appear on screen. For step-by-step instructions, use the [Quick Start](quick-start.md) and the guides instead.

On this page:

- [Menu bar](#menu-bar)
- [Main window](#main-window)
- [Score section](#score-section)
- [Crop section](#crop-section)
- [Crop window](#crop-window)
- [Settings](#settings)
- [Filename scheme for scored files](#filename-scheme-for-scored-files)
- [Filename scheme for saved crops](#filename-scheme-for-saved-crops)

## Menu bar

BestImage's own menu item is **About BestImage**. **Settings…** comes from macOS, and everything else in the menu bar is standard macOS.

### About BestImage

Where: BestImage menu.
What it does: opens the About BestImage window.

### Settings…

Where: BestImage menu.
What it does: opens the [Settings](#settings) window.

## Main window

The window is titled **BestImage**. Under the title and a one-line description is the section switch.

### Section

Where: top of the main window, a two-part switch.
What it does: switches between **Score** and **Crop**.
Default: **Score**.

## Score section

Where: main window, **Score** selected.

### Drop images here

Where: Score section, the large drop zone.
What it does: accepts image files dragged onto it. Each image is scored by Apple Vision, then copied or renamed according to Settings. The small text under the heading tells you which: "Each image is copied with its score, and the original stays as it is." or "Files are renamed in place."
While you drag, the heading reads "Release to score and copy", or "Release to score and rename" when copying is off.
Limitation: folders and files that are not images are skipped. The window shows "Skipped 1 unsupported item." when something was added and something was skipped. A file already in the list is ignored. If nothing new was added, it shows "No new supported image files were added."

### Choose Images…

Where: Score section, in the drop zone.
What it does: opens a file panel titled **Choose Images** where you can select several image files. The panel's confirm button reads **Score and Copy**, or **Score and Rename** when copying is off.

### Images

Where: Score section, heading of the results panel. It appears once you add images.
What it does: shows one row per image, with a summary on the right.

The summary reads "No images yet", "3 of 10 copied" while working, "3 images copied", "3 images renamed", "3 restored", or "2 copied • 1 failed". The word is "copied" if any image was copied, otherwise "renamed".

### Image row

Where: Score section, inside **Images**.
What it does: shows an icon, the file name, a status line and the score.

- The row shows the file's current name once it is finished, and the original name before that.
- The status line is one of: "Waiting", "Calculating Vision score", "Ready to copy", "Ready to rename", "Copied", "Renamed", "Original name restored" or "Cancelled".
- A row that failed to score, copy or rename shows the reason in red in place of the status line.
- A row whose restore failed keeps its scored name. The reason appears beneath it in the normal gray, not red.
- "Vision marked as utility" is added to the status line when Vision flags the image as a utility image.
- The score is signed with three decimals, from -1 to +1. Positive scores are green and negative scores are orange. The sign is always shown, so the color is not needed to read it.

### Show in Finder

Where: Score section, a magnifying glass at the right of a finished row.
What it does: opens Finder with the scored file selected. The tooltip reads "Show in Finder".

### Cancel Waiting

Where: Score section, bottom left of the results panel.
What it does: marks every image that is still waiting as Cancelled.
Default: greyed out unless at least one image is waiting.

### Restore Original Names

Where: Score section, bottom right of the results panel.
What it does: puts the original name back on every file BestImage renamed.
Default: greyed out while scoring or restoring, and when no renamed file is listed.
Limitation: does nothing for copies, and only works while the files are listed. See [Rename originals instead of copying](guide/rename-originals.md).

### Clear Finished

Where: Score section, bottom right of the results panel.
What it does: removes finished rows (copied, renamed, restored, failed or cancelled) from the list. Files on disk are not touched.
Default: greyed out when no row is finished.
Heads up: a renamed file cannot be restored after you clear its row.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/score-list-dark.png">
  <img src="images/score-list-light.png" alt="The Score section with a list of scored images. Each row shows the copy's name, its status and a signed score. The summary line, 6 images copied, sits above the list, and the Cancel Waiting, Restore Original Names and Clear Finished buttons sit beneath it." width="720">
</picture>

## Crop section

Where: main window, **Crop** selected. Nothing here is scored or renamed. The list is kept only while BestImage is running.

### Drop images to crop

Where: Crop section, the drop zone.
What it does: adds dropped image files to the Crop list. While you drag, the heading reads "Release to add for cropping". Files that are not images, and folders, are ignored.

### Choose Images…

Where: Crop section, in the drop zone.
What it does: opens the same file panel as in the Score section and adds the chosen images to the Crop list.
The panel's confirm button reads **Add**. Nothing in this section is scored or renamed.

### Crop…

Where: Crop section, at the right of each row.
What it does: opens the [crop window](#crop-window) on that image.

### Remove from list

Where: Crop section, the x at the far right of each row. This is its tooltip.
What it does: removes the row from the list. The file is not touched.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/crop-library-dark.png">
  <img src="images/crop-library-light.png" alt="The Crop section with a few images listed. Each row has a file name, a Crop… button and an x button to remove it from the list." width="720">
</picture>

## Crop window

Where: opens from **Crop…**. The window is titled **Crop**, opens at 1100 × 820 points, and can be resized down to 960 × 640. Its heading is "Crop & Cut Out", with the file name below.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/crop-window-dark.png">
  <img src="images/crop-window-light.png" alt="The crop window on a sample poster scan with Cut out background on, so the white margin shows as a green backdrop. The image and crop outline are on the left, the Split sheet, Suggested trims and Edges boxes in a sidebar on the right, controls along the bottom, and Cancel and Save Copy at the lower right." width="1100">
</picture>

### Image area

What it does: shows the image with the area outside the crop dimmed. In **Crop** tool mode, or while splitting, a white circle at each corner of the crop can be dragged. In **Restore** or **Erase** mode, dragging paints instead.

### Auto-Detect

Where: crop window, controls, first row.
What it does: fits the crop to the detected subject and clears brush strokes.
Default: greyed out until the first analysis finishes, and again while an analysis runs, including the short re-analysis after **Shadow cutoff** changes.

### Zoom out, Zoom in and the zoom slider

Where: crop window, controls, first row. The buttons are magnifying glasses with the tooltips "Zoom out" and "Zoom in".
What it does: zooms the main image from 1× to 8×. Each button changes zoom by a factor of 1.5. The slider sets it directly.

### Fit

Where: crop window, controls, first row.
What it does: sets zoom back to 1×, so the image fits the window.
Default: greyed out when the zoom is already 1×.

### Full Image

Where: crop window, controls, first row.
What it does: sets the crop to the whole image.

### Cut out background

Where: crop window, controls, first row, a switch.
What it does: shows and saves the image with a white or transparent background and its drop shadow removed.
Default: on.
Limitation: when no transparent or white edge is found, the status line reads "No transparent or white edge found, so only cropping is available." The switch is greyed out and off, **Backdrop** is greyed out, and the saved name ends in `-crop`.

### Backdrop

Where: crop window, controls, first row, a three-part switch: **White**, **Green**, **Black**.
What it does: sets the color shown behind the cutout and in the edge previews. It is for viewing only and is not saved.
Default: **Green**. Greyed out when **Cut out background** is off.

### Tool

Where: crop window, controls, second row, a three-part switch.
What it does: chooses what dragging on the image does.

- **Crop**: dragging a corner circle moves the crop.
- **Restore**: dragging paints back background the cutout removed.
- **Erase**: dragging removes pixels the cutout left behind.

Default: **Crop**.

### Brush

Where: crop window, controls, second row, a slider.
What it does: sets the brush size, from 4 to 120 screen points.
Default: 22. Greyed out in **Crop** tool mode.

### Reset Brushes

Where: crop window, controls, second row.
What it does: removes all brush strokes.
Default: greyed out until you have painted.

### Shadow cutoff

Where: crop window, controls, third row, a slider with its value beside it.
What it does: sets how much gray counts as shadow. Lower removes more. The range is 150 to 246.
Default: 214.
Heads up: moving it re-analyzes the image and discards brush strokes.

### Split into separate images

Where: crop window, sidebar, **Split sheet** box, a switch.
What it does: proposes one numbered box for each item on a sheet, such as several posters in one scan. Each box is saved as its own image.
Default: off.

When it is on, the box shows:

- A numbered button for each box. The selected box is the highlighted button and is drawn in yellow on the image.
- **Re-propose**: replaces the boxes with a fresh proposal.
- **Add Box**: adds a box in the middle of the image, 30% of the image's width and height.
- **Delete Box**: deletes the selected box. Greyed out when there are none.

### Background

Where: crop window, sidebar, **Suggested trims** box, a three-part switch: **Auto**, **White**, **Black**.
What it does: tells Find Trims what color to trim. **Auto** reads the corner pixels. If nothing trims, force **White** or **Black**.
Default: **Auto**.
Limitation: shown only when ImageMagick is installed. Otherwise the box shows "Fuzz-trim suggestions need ImageMagick. Install it with:" and the command `brew install imagemagick`.

### Find Trims

Where: crop window, sidebar, **Suggested trims** box.
What it does: scans the image (a reduced copy, if it is large) at 14 fuzz levels and lists one suggestion for each distinct crop. While it runs, the button reads **Scanning…** and the status line shows progress, such as "Fuzz 6% (7 of 14)".
Limitation: needs ImageMagick. See [Limitations](limitations.md).

### Stop

Where: crop window, sidebar, next to **Find Trims**, while a scan runs.
What it does: cancels the scan. The status line reads "Find Trims stopped."

### Suggestion card

Where: crop window, sidebar, under **Find Trims**.
What it does: clicking a card sets the crop to that trim. Each card shows the fuzz level, the size in pixels, and "Removes up to N%". A warning triangle appears above 25% and a red octagon above 40%. Their tooltips read "Removes more than 25% — check the result" and "Removes more than 40% — likely eating into the image".

### Edges

Where: crop window, sidebar, **Edges** box. Greyed out until the image has loaded.

- **Color meter** (top): shows the average color of the 1-pixel line along an edge, as R, G, B and a hex code, with the nearest named color. While the pointer is over a preview, it shows the row or column a click would move the edge to. Before any edge has been adjusted, it reads "Adjust an edge to read its color."
- **Edge previews**: eight zoomed patches labeled **Top Left**, **Top**, **Top Right**, **Left**, **Right**, **Bottom Left**, **Bottom** and **Bottom Right**. A red crosshair marks the crop line. Click a pixel to move that edge onto it. A corner preview moves both of its edges. The clicked pixel stays in the crop.
- **Zoom**: sets the preview zoom, 2× to 16×. Default 6×.
- **Step**: sets how far the minus and plus buttons move an edge: **1 px**, **5 px**, **10 px** or **25 px**. Default **1 px**.
- **Top**, **Bottom**, **Left**, **Right**: a minus button, a number field and a plus button each. The number is how many pixels the edge sits in from the image edge. Hold a button to repeat.

### Status line

Where: crop window, bottom left.
What it does: shows progress or an error. Errors are red. See [Troubleshooting](troubleshooting.md).

### Cancel

Where: crop window, bottom right.
What it does: closes the window without saving.
Shortcut: Escape.

### Save Copy

Where: crop window, bottom right.
What it does: saves the crop as a new image and closes the window. The new image is added to the Crop list.
Shortcut: Return.
Default: greyed out until the image has loaded, and while the window is working: saving, or analyzing, including the short re-analysis after **Shadow cutoff** changes.

While **Split into separate images** is on and there are two or more boxes, the button reads **Save N Copies**, where N is the number of boxes, and saves each box.

## Settings

Where: BestImage > Settings…

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/settings-dark.png">
  <img src="images/settings-light.png" alt="The Settings window with two sections. Scored images holds the Copy with score instead of renaming switch and the Save copies to picker. Saved crops holds the Format and Save to pickers with their explanations." width="480">
</picture>

### Copy with score instead of renaming

Where: Settings, **Scored images** section, a switch.
What it does: when on, BestImage leaves each original untouched and saves a copy named with its score. When off, it renames each original in place.
Default: on.
Heads up: copies share storage with the original on APFS until one is changed. On a disk that is not APFS, or across disks, the copy is an ordinary copy and takes full space.

### Save copies to

Where: Settings, **Scored images** section, a picker. Shown only while the switch above is on.
What it does: chooses **Next to the original** or **A folder you choose** for scored copies.
Default: **Next to the original**.

### Folder (scored copies)

Where: Settings, **Scored images** section. Shown when **Save copies to** is **A folder you choose**.
What it does: shows the chosen folder, or "None chosen". **Choose…** opens a folder panel with the message "Scored copies will go here." and the button **Use Folder**.
Limitation: the folder must already exist when you score. BestImage does not create it.

### Format

Where: Settings, **Saved crops** section, a picker.
What it does: chooses how crops are saved. A line below the picker explains the current choice.

- **PNG (lossless)**: exact pixels.
- **Optimized JPEG or PNG**: the smallest JPEG or PNG that still matches each crop, checked by SSIM and Apple Vision. Cutouts with transparency stay PNG. Takes a second or two per image.
- **Optimized PNG**: always PNG, as small as it can be while still matching.

Default: **PNG (lossless)**.

### Save to

Where: Settings, **Saved crops** section, a picker.
What it does: chooses **Next to the original** or **A folder you choose** for saved crops.
Default: **Next to the original**.

### Folder (saved crops)

Where: Settings, **Saved crops** section. Shown when **Save to** is **A folder you choose**.
What it does: shows the chosen folder, or "None chosen". **Choose…** opens a folder panel with the message "Saved crops will go here." and the button **Use Folder**.
Limitation: the folder must already exist. If it doesn't, saving shows an error.

Settings apply when you next score or save. BestImage reads the scoring settings once per batch.

## Filename scheme for scored files

A scored file is named:

```
<sort value>_score<score>__<original name>
```

Worked example: for an image `IMG_0042.jpg` that Vision scores at 0.742, the name is:

```
1.742_score+0.742__IMG_0042.jpg
```

- `1.742` is the sort value: the score plus 1, with three decimals. It is never negative, so names sort in score order in Finder.
- `+0.742` is the Apple Vision score, with a sign and three decimals.
- `IMG_0042.jpg` is the original name.
- Scores are clamped to the range -1 to 1 for naming.
- If the name is taken, BestImage adds `__2`, `__3` and so on immediately before the extension. It never overwrites a file.
- If the whole name would be longer than 255 bytes, the original name is shortened at the end, before the extension.
- An image that already has a score prefix has that prefix replaced, not doubled. With copying on, scoring a scored copy again in the same folder gives the same name if the score is the same, so BestImage adds `__2`.

## Filename scheme for saved crops

A saved crop is named after the original, without its extension and without any score prefix, plus a suffix:

- `-crop` when **Cut out background** is off (switched off by you).
- `-cutout` when it is on. When no background is found, the switch is off, so the name ends in `-crop`.
- When a split saves two or more boxes, a number is added: `-cutout-1`, `-cutout-2`. With one box, the name has no number.

The extension follows **Format**: `.png`, or `.jpg` or `.png` when the optimizer picks. If the name is taken, `__2`, `__3` and so on are added before the extension. A saved crop never replaces an existing file.

Worked example: cropping `poster.jpg` with **Cut out background** on and **Format** set to **PNG (lossless)** saves `poster-cutout.png`.
