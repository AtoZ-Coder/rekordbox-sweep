# rekordbox-sweep

Deleting a track in rekordbox removes it from the collection, but the audio file stays on your Mac. Over time, a music folder fills up with songs that are no longer in rekordbox.

This script finds those leftover files and **moves** them into a folder called `not in rekordbox`, so you can look through them and decide what to delete yourself.

**It never deletes anything.** It only moves files, never overwrites a file, and writes a list of every move so you can put songs back.

- Works with **rekordbox 5, 6 and 7 on macOS**: any version with **File > Export Collection in xml format**
- Nothing to install: it uses only tools built into macOS
- One file, used once, then thrown away

## How to use it

### 1. Export your rekordbox collection

In rekordbox, choose **File > Export Collection in xml format** and save the file to your Desktop.
Do this right before running the script, so it knows about your newest tracks.

### 2. Download the script

Click the green **Code** button on this page, then **Download ZIP**, and unzip it.

### 3. Run it from Terminal

> Don't double-click `Rekordbox Cleanup.command`. macOS will say the file "is damaged" and offer to move it to the Bin. It isn't damaged: macOS says this about every unsigned script downloaded from the internet or a chat app. Press **Cancel**.

1. Press **Cmd + Space**, type **Terminal**, press **Enter**.
2. In the Terminal window, type `bash` followed by one space.
3. Drag the `Rekordbox Cleanup.command` file into the Terminal window.
4. Press **Enter**.

If macOS asks whether Terminal may access your files, allow it.

### 4. Follow the pop-ups

1. Pick the XML file from step 1.
2. Pick your music folder.
3. Check the numbers. Press **Show list** to see exactly which files will be moved, then **Move them**.

### 5. Clean up

Open the `not in rekordbox` folder (it's inside the music folder you picked). Delete what you don't want; drag back anything you want to keep. The `moved list … .txt` file in that folder shows where each song came from.

## What it moves, and what it doesn't

| File | Result |
|---|---|
| Audio file whose path is in your rekordbox collection | Stays |
| Audio file not in your rekordbox collection | Moved to `not in rekordbox` |
| Audio file renamed in Finder after import (rekordbox shows it as missing) | Stays, and is listed as "probably renamed" |
| Artwork, `.asd` files, other non-audio files | Ignored |
| Hidden files, including the `._` files USB drives create | Ignored |
| Files already inside `not in rekordbox` | Ignored |

Audio formats checked: mp3, wav, aif, aiff, flac, m4a, aac, alac, ogg, mp4.

Tracks renamed **inside** rekordbox are not a problem. Renaming there only changes the title rekordbox shows; the script matches on the file's location, not the title.

## Safety checks

The script stops without moving anything if:

- **No song in the folder is in rekordbox.** This almost always means the wrong folder or the wrong XML file was picked.
- **The file isn't a rekordbox XML export,** or it contains no tracks.

It also warns before going further if the XML is more than a day old, and it always shows the numbers and a full list before moving.

More detail on how matching works: [docs/how-it-works.md](docs/how-it-works.md).

## For developers

`test.sh` builds a fake music folder and rekordbox XML in a temporary folder, runs the script with no pop-ups, and checks every file ended up in the right place:

```bash
./test.sh
```
