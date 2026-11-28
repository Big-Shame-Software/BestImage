---
title: Quick Start
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Score a folder of images

By the end you will have a scored copy of each image sitting next to the original, and you will have sorted them in Finder. It takes a few minutes.

*Written for BestImage 2.0.0 on macOS 27.*

## Before you start

- BestImage needs macOS 27. There is no prebuilt download: you build it from source with Xcode 27. See [Build](build.md).
- Pick a folder with a few images in it. By default BestImage leaves your originals alone and saves copies, so nothing in that folder is renamed.
- Scoring uses Apple Vision on your Mac. Nothing is uploaded.

## 1. Open BestImage

Open the BestImage app.

You should see a window titled **BestImage** with the **Score** section selected and a drop zone that says "Drop images here".


## 2. Add your images

Drag the images onto the drop zone. Or click **Choose Images…**, select the images, and click **Score and Copy**.

You should see each image appear in the **Images** list. Its status moves from "Waiting" to "Calculating Vision score" to "Copied".

## 3. Read the results

Look at the right-hand side of each row.

You should see a signed score with three decimals, such as +0.742. A higher score means Vision rates the image more highly. The summary above the list reads, for example, "3 images copied".

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/score-list-dark.png">
  <img src="images/score-list-light.png" alt="The BestImage window in the Score section after six sample images were scored. The Images list reads 6 images copied at the top right. Each row shows the copy's new name, such as 1.622_score+0.622__city-night.jpg, the status Copied, and the score +0.622 in green on the right." width="720">
</picture>

## 4. Find the scored copies

Click the magnifying glass at the right of a row. Its tooltip reads "Show in Finder".

You should see Finder open with the scored copy selected, in the same folder as the original. Its name starts with the score, for example `1.742_score+0.742__IMG_0042.jpg`.

## 5. Sort by score

In Finder, sort the folder by **Name**, descending.

You should see the highest-scoring copies at the top. The number before `_score` is the score plus 1, which is what makes name sorting put the best first.

## If this didn't work

When something goes wrong, the app should say why. These are the usual causes.

- A row has red text and no score: Vision gave no score for that file. See [Troubleshooting](troubleshooting.md).
- The window says "Skipped 1 unsupported item." You dropped a folder or a file that is not an image. Drop the images themselves.
- Nothing was copied where you expected: check **BestImage > Settings…**. Copies can go to a folder you chose. See [Reference](reference.md).

## Where next

- [Crop images](guide/crop-images.md) to trim, cut out or split an image.
- [Rename originals instead of copying](guide/rename-originals.md) if you want the files renamed in place.
- [Reference](reference.md) for every button and setting.
