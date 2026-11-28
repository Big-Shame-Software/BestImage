---
title: Crop images
verified_version: 2.0.0
verified_commit: v2.0.0
macos: "27"
status: draft
---

# Crop images

Cropping saves a new, trimmed image and never touches the original. The crop window has a lot on it, so this page goes one job at a time.

Nothing in the Crop section is scored or renamed. Scoring lives in the Score section. See the [Quick Start](../quick-start.md).

## Before you start

- Where the new image goes, and in what format, is set in **BestImage > Settings…** under **Saved crops**. The defaults are PNG, next to the original. See [Reference](../reference.md#settings).
- A saved crop never replaces an existing file. If the name is taken, it adds `__2`, `__3` and so on.
- The Crop list is not saved. Images you add are listed until you quit BestImage.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/crop-library-dark.png">
  <img src="../images/crop-library-light.png" alt="The Crop section of the BestImage window with a few images listed. Each row has the file name, a Crop… button, and a small x button that removes the row from the list." width="720">
</picture>

## Open an image in the crop window

1. In the BestImage window, click **Crop** in the switch at the top.

   You should see a drop zone that says "Drop images to crop".

2. Drag images onto it, or click **Choose Images…** and pick them.

   You should see the file names in a list.

3. Click **Crop…** next to an image.

   You should see a window titled **Crop** with the heading "Crop & Cut Out" and the file name under it. The status line at the bottom reads "Finding the subject…" and then describes what was found, for example "White background found. Cutout ready."

To take an image off the list, click the x next to it. Its tooltip reads "Remove from list". This does not delete the file.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/crop-window-dark.png">
  <img src="../images/crop-window-light.png" alt="The crop window open on a sample poster scan. The image fills the left side, with a white outline and four corner handles marking the crop. Cut out background is on, so the white margin shows as a green backdrop. A sidebar on the right holds the Split sheet, Suggested trims and Edges boxes. Controls run along the bottom, with Cancel and Save Copy at the lower right." width="1100">
</picture>

## Crop to the subject automatically

1. Click **Auto-Detect**.

   You should see the crop outline move to fit the subject. The button is greyed out until the first analysis finishes, and while any later analysis runs.

Auto-Detect also clears any brush strokes and puts the crop back to what it found.

## Set the edges by hand

You have four ways to move an edge. They all change the same crop.

- **Drag a corner.** Drag a white circle at a corner of the crop outline.
- **Use the edge rows.** Under **Edges**, each of **Top**, **Bottom**, **Left** and **Right** has a minus button, a number field and a plus button. The number is how many pixels that edge sits in from the image edge. Pick the step size with the **Step** control first (1, 5, 10 or 25 px).
- **Click a pixel.** See the next section.
- **Click Full Image.** The crop goes back to the whole image.

The smallest crop is 8 pixels on each side, or the whole image if it is smaller than that.

### Click a pixel to set an edge

Under **Edges** there are eight small previews, one for each edge and corner. Each shows a zoomed patch of the image with a red crosshair on the current crop line.

1. Move the pointer over a preview.

   You should see a yellow band over the row or column under the pointer. The color meter above the previews shows that row or column and its color.

2. Click the pixel you want.

   You should see that edge move onto the pixel. A corner preview moves both of its edges.

The clicked pixel stays inside the crop. Use the **Zoom** slider under the previews (2× to 16×) to make the pixels bigger.

## Zoom the image

Use the magnifying glass buttons or the slider beside them to zoom the main image. **Fit** returns to fitting the window. When zoomed in, scroll to move around.

## Cut out the background

Cut out background removes a white or transparent background and its drop shadow. It is on by default when the image has one.

1. Check the status line. It should say "Transparent background found. Cutout ready." or "White background found. Cutout ready."

   If it says "No transparent or white edge found, so only cropping is available.", the **Cut out background** switch is greyed out and off, and you can only crop.

2. Choose a **Backdrop** (**White**, **Green** or **Black**).

   You should see the color behind the cutout change. The backdrop is only for viewing. It is not saved into the image.

3. Drag the **Shadow cutoff** slider to the left to remove more gray.

   You should see the preview update after a moment. The number beside the slider is the current value.

4. Drag the slider to the right to remove less gray.

   You should see the preview update again.

Heads up: moving **Shadow cutoff** discards any brush strokes you have made. Set it first, then paint.

### Fix mistakes with the brushes

Sometimes the cutout removes too much, such as a white dress on a white poster, or leaves something behind.

1. Under **Tool**, choose **Restore** to paint back what was removed, or **Erase** to remove what was left.

   You should see the corner circles disappear, because dragging now paints. The circles stay visible if **Split into separate images** is on.

2. Set the size with the **Brush** slider.

   You should see the slider move. The slider is greyed out while **Tool** is **Crop**.

3. Drag over the image.

   You should see the preview update when you let go.

4. To go back, click **Reset Brushes**.

   You should see the painted changes disappear. The button is greyed out until you have painted something.

5. Choose **Crop** under **Tool** when you want the corner circles back.

## Split a sheet into separate images

Use this when one image holds several items, such as posters in one scan.

1. In the **Split sheet** box, turn on **Split into separate images**.

   You should see numbered boxes drawn over the image, with the selected one in yellow. The text "Adjust each numbered box, then save them all." appears.

2. Click a number to select that box, then adjust it with the corners or the edge rows.

3. Use **Re-propose** to start again from the app's guess, **Add Box** to add a box in the middle of the image, or **Delete Box** to remove the selected one.

4. Click **Save N Copies**, where N is the number of boxes.

   You should see the window close and the new images appear in the Crop list. With only one box, the button reads **Save Copy** and saves one image.

## Find trims with ImageMagick

Find Trims suggests border trims. It needs ImageMagick from Homebrew. Without it, the **Suggested trims** box tells you how to install it and the rest of the window still works. See [Limitations](../limitations.md).

1. In **Suggested trims**, choose a **Background**: **Auto**, **White** or **Black**.

   **Auto** reads the corner pixels. If nothing trims, force **White** or **Black**.

2. Click **Find Trims**.

   You should see the button read "Scanning…" and the status line count through fuzz levels, for example "Fuzz 6% (7 of 14)". Click **Stop** to cancel.

3. Click a suggestion card to use it.

   You should see the crop move, and the status line read "Using the fuzz 6% trim." Each card shows its size and how much it removes. A warning triangle means it removes more than 25%. A red octagon means more than 40%.

## Save the crop

1. Click **Save Copy**.

   You should see the window close and the new image appear in the Crop list. Saving with an optimized format can take a second or two per image.

2. Find the file. It is named after the original, with `-crop` added, or `-cutout` if **Cut out background** was on. For example, `poster-cutout.png`. If no background was found, the switch is off and the name ends in `-crop`. When a split saves two or more boxes, each gets a number: `poster-cutout-1.png`. One box gets no number.

To leave without saving, click **Cancel**.

## If this didn't work

- The status line shows a red message. See [Troubleshooting](../troubleshooting.md) for each one.
- The saved file is not where you looked. Check the **Saved crops** setting in **BestImage > Settings…**.

## Where next

- [Reference](../reference.md) for every control in the crop window.
- [Troubleshooting](../troubleshooting.md) for save errors and Find Trims.
- [Limitations](../limitations.md).
