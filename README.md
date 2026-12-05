# rekordbox-sweep

Deleting a track in rekordbox removes it from the collection, but the audio file stays on your Mac. Over time, a music folder fills up with songs that are no longer in rekordbox.

This script finds those leftover files and **moves** them into a folder called `not in rekordbox`, so you can look through them and decide what to delete yourself.

**It never deletes anything.** It only moves files, never overwrites a file, and writes a list of every move so you can put songs back.

- Works with **rekordbox 5, 6 and 7 on macOS**: any version with **File > Export Collection in xml format**
- Nothing to install: it uses only tools built into macOS
- Two single-file scripts: one for leftover files, one for duplicate tracks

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

## Finding duplicate tracks

`Rekordbox Duplicates.command` finds tracks that are in your rekordbox collection more than once. In each group it **keeps the one with the most plays** and **moves** the others to a `duplicates (low plays)` folder on your Desktop. It never deletes anything.

Run it the same way as the cleanup script: export the XML, then type `bash ` in Terminal, drag in `Rekordbox Duplicates.command` and press **Enter**.

**What counts as a duplicate:** the same artist and the same title (upper/lower case and extra spaces ignored), with lengths no more than 2 seconds apart.
- "Song" and "Song (Extended Mix)" are different tracks.
- A 3:00 radio edit and a 6:00 version are different tracks.

**Which one is kept:** the most plays. On a tie: the one in more playlists, then the higher bitrate, then the bigger file. Tracks whose file rekordbox can't find are never picked as the one to keep.

**You choose how to handle them.** After the scan, a pop-up asks:
- **I'll do it manually** (the default, highlighted button): nothing is moved. A `rekordbox duplicates <date>.txt` list is saved to the Desktop and opened. It shows every duplicate group, the play count of each copy, where each file is, and which playlists it's in. The DJ then sorts them out himself in rekordbox.
- **Move them for me:** the script moves the copies with fewer plays, as described below.

**Before moving:** the pop-up shows how many tracks will move and how many of them are in playlists. **Show list** lists every group with KEEP/MOVE, play counts and playlist names.

**After moving:** rekordbox shows the moved tracks as missing. To remove them from the collection, use **File > Display All Missing Files**, select them, and remove them. That view also lists any tracks that were already missing, so check the selection. The `moved list … .txt` file in the duplicates folder shows where each file came from.

More detail: [docs/duplicates.md](docs/duplicates.md).

## For developers

`test.sh` builds a fake music folder and rekordbox XML in a temporary folder, runs the script with no pop-ups, and checks every file ended up in the right place:

```bash
./test.sh
```

`test-duplicates.sh` does the same for the duplicates script:

```bash
./test-duplicates.sh
```
