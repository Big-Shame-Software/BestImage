---
title: Rename originals instead of copying
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Rename originals instead of copying

BestImage can put the score into each original file's name instead of saving a copy. You can put the names back, but only under the conditions below.

Heads up: with copying off, BestImage renames your files in place. It does not copy them first. Read [what Restore can and can't do](#what-restore-original-names-can-and-cant-do) before you start on files you care about.

## Before you start

- Work on a folder you can afford to experiment in the first time.
- Keep the BestImage window open and keep the images listed in it. Restore needs them listed.

## Turn off copying

1. Choose **BestImage > Settings…**.

   You should see the Settings window with a **Scored images** section.

2. Turn off **Copy with score instead of renaming**.

   You should see the **Save copies to** control disappear. The text above it explains: "Off renames each original in place."

3. Close Settings.

   You should see the **BestImage** window with the **Score** section.

4. Check the drop zone text.

   You should see "Files are renamed in place. Sort by Name descending to see the best scores first."

5. Drop images on the drop zone.

   You should see each row end at "Renamed", and the summary read, for example, "3 images renamed".

BestImage reads this setting once per batch of images. If you change it while scoring is running, the change applies from the next batch.

## Put the original names back

1. In the BestImage window, click **Restore Original Names**.

   You should see each renamed row change to "Original name restored", and the summary read, for example, "3 restored".

The button is greyed out while BestImage is scoring or restoring, and when nothing in the list was renamed.

## What Restore Original Names can and can't do

- It only applies to files BestImage renamed. Scored copies were never renamed, so Restore leaves them out.
- It only works while the files are still listed. **Clear Finished** removes rows from the list, and quitting BestImage empties it. After that the button cannot help.
- If you moved or renamed a file yourself after BestImage renamed it, Restore cannot find it. That row keeps its scored name and shows the reason below it, in gray.
- If a file with the original name now exists, Restore adds `__2` before the extension rather than overwrite it.

## If you lost the list

Each original name is still in the file name, after the `__`, unless the name was shortened (names over 255 bytes are cut at the end). For `1.742_score+0.742__IMG_0042.jpg`, the original was `IMG_0042.jpg`. Rename the file by hand to remove everything up to and including the `__`.

## If this didn't work

- A row has red text that ends "The file remains at" followed by a path. BestImage moved the file aside while it worked and couldn't finish. The file is at that path, in the same folder, with a name that starts with `.bestimage-` and ends in `.tmp`. Finder hides names that start with a dot. Press Command-Shift-Period in Finder to show them, then rename the file by hand. See [Troubleshooting](../troubleshooting.md).
- Scoring again on a renamed file replaces the old score at the front of its name. It does not add a second one.

## Where next

- [Reference](../reference.md#filename-scheme-for-scored-files) for the file name format.
- [Limitations](../limitations.md).
- [Troubleshooting](../troubleshooting.md).
