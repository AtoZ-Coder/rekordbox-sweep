# How the duplicate finder works

`Rekordbox Duplicates.command` uses the same setup as the cleanup script: bash plus JXA, reading the XML export. It needs no installs and works with rekordbox 5, 6 and 7.

## Steps

1. **Read the collection.** For each `TRACK`, the script reads `Artist`, `Name`, `TotalTime` (seconds), `PlayCount`, `BitRate`, `Size`, `TrackID` and `Location`. It skips streaming tracks, and tracks whose file doesn't exist on disk, so a lost file can never be the "kept" copy.
2. **Read the playlists.** Every playlist `NODE` under `PLAYLISTS` (`Type="1"`) is read, with its folder path (for example `Sets/Friday`). Each playlist entry is linked to its track. rekordbox points playlist entries at a track either by `TrackID` (`KeyType="0"`) or by location (`KeyType="1"`), and both kinds are handled.
3. **Group.** Tracks are grouped by artist and title, compared in lowercase NFC with spaces collapsed. Within a group, they're sorted by length and split wherever the gap from the group's shortest track is more than 2 seconds. Only groups with 2 or more tracks are kept.
4. **Pick the keeper.** The tracks in a group are sorted by plays, then number of playlists, then bitrate, then file size, all highest first. The first one stays; the rest are moved.
5. **Manual or automatic.** A pop-up asks how to handle the duplicates. **I'll do it manually** is the default button. It writes the full report to `~/Desktop/rekordbox duplicates <date>.txt`, opens it, and stops without moving anything. **Move them for me** goes on to step 6.
6. **Confirm, move, log.** This works as in the cleanup script. Each file goes to `~/Desktop/duplicates (low plays)/<full original path>`. Keeping the full path means two duplicates with the same file name never clash, and it shows exactly where each file belongs.

## Guarantees

- Each duplicate group always keeps exactly one track. The script contains no delete call.
- A file is never overwritten: the script checks the destination first, and `moveItemAtPath:toPath:` refuses to replace an existing file anyway.
- Files on an external drive are copied to the Desktop and removed from the drive only once the copy has succeeded. That is how macOS moves files between disks.

## Known limits

- The script matches on artist + title + length, not on audio content. A duplicate imported with different tags, such as a misspelt artist or no title, isn't found, and files with completely different tags are never matched.
- Moving a track breaks its entries in playlists. The confirmation pop-up counts these, and the list names each playlist, so the DJ can re-add the kept copy to them.
- Hot cues, memory cues and beatgrids belong to each rekordbox track separately. The kept track keeps its own; the moved one's cues are lost once it's removed from rekordbox.
