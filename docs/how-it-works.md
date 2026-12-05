# How it works

`Rekordbox Cleanup.command` is a small bash wrapper around a JavaScript for Automation (JXA) script run by `/usr/bin/osascript`. Every Mac has JXA built in, so the script needs no Python or other installs. It uses Foundation (`NSXMLDocument`, `NSFileManager`) for parsing and file operations, and AppleScript's standard dialogs for the pop-ups.

## Why the XML export and not the rekordbox database

rekordbox 6 keeps its library in `master.db`, an encrypted SQLCipher database. Reading it means extra tools and a decryption key that changes between versions. The XML export (**File > Export Collection in xml format**) is an official, stable rekordbox feature, so the script uses that instead.

## Supported rekordbox versions

The XML export has had the same format since rekordbox 5, and rekordbox 7 still has the same menu item. The script reads only two attributes of each `TRACK`, `Location` and `Size`, and both appear in every version's export. Any rekordbox version that offers **File > Export Collection in xml format** works, including 5.x, 6.x and 7.x. The script runs on macOS only.

## Steps

1. **Read the collection.** Every `/DJ_PLAYLISTS/COLLECTION/TRACK` element is read. Its `Location` attribute (for example `file://localhost/Users/dj/Music/My%20Song.mp3`) is turned into a plain file path by removing `file://localhost` and decoding the `%` codes. Tracks whose location doesn't start with `file://localhost/` (Beatport, SoundCloud and other streaming tracks) are skipped.
2. **Scan the folder.** Every file under the chosen folder is listed, including sub-folders. Only regular audio files are kept (see the README for the formats). Hidden files and anything inside `not in rekordbox` are skipped.
3. **Compare.** A file is "in rekordbox" when its full path equals a collection path.
4. **Confirm.** The counts are shown, along with a list on request. Nothing has changed on disk at this point.
5. **Move.** Each file goes to `<folder>/not in rekordbox/<same sub-folders>/<same name>`.
6. **Log.** `moved list <date-time>.txt` is written inside `not in rekordbox`.

## Path matching details

- **Unicode:** macOS stores accented letters in file names in decomposed form (`e` plus an accent, NFD), while the XML uses the composed form (`é`, NFC). Both sides are converted to NFC before comparing.
- **Upper and lower case:** Mac disks are usually case-insensitive, so paths are compared in lowercase. On a case-sensitive disk this can only cause a file to be kept, never moved by mistake.
- **Special characters:** `&` is handled by the XML parser, and `%`, `#` and spaces by the `%`-decoding. If a location has invalid `%` codes, the raw text is used.

## Files renamed outside rekordbox

When a file is renamed in Finder after it was imported, rekordbox still points to the old name and shows the track as missing. Matching by path alone would move the renamed file.

To prevent that, each track's `Size` attribute (the file size in bytes) is read. If the file at the track's location no longer exists, its size is remembered. Any file in the folder that isn't in the collection but has exactly one of those sizes is treated as the renamed track and left where it is. These files are listed as "probably renamed" in the preview list and the moved list.

Exact byte sizes almost never collide between different audio files. When they do, the result is a file that isn't moved, which is the safe direction. A track that was renamed **and** re-encoded or re-tagged has a different size and will be moved. It can still be recovered from `not in rekordbox`, or relinked in rekordbox before exporting.

## Guarantees

- **No deletion:** the script contains no delete call. The only change it makes on disk is `moveItemAtPath:toPath:`.
- **No overwrite:** `moveItemAtPath:toPath:` refuses to replace an existing file, and the script also checks that the destination is free first. Clashes are skipped and listed under "NOT MOVED".
- **Sub-folders are kept** inside `not in rekordbox`, so two songs with the same name in different folders never clash.
- **Same disk:** `not in rekordbox` is inside the folder you chose, so each move is an instant rename on the same disk, never a copy.

## Stop conditions

| Condition | Result |
|---|---|
| The XML can't be parsed | Stop, nothing moved |
| The XML has no tracks | Stop, nothing moved |
| No audio files in the folder | Stop. This can also mean macOS blocked Terminal's access to the folder |
| Zero folder files match the collection | Stop, nothing moved (wrong folder or XML) |
| The XML is more than 24 hours old | Warning, the user picks Cancel or "Use it anyway" |
| The user presses Cancel at any pop-up | Stop, nothing moved |

## Test mode

With `RBC_TEST=1`, `RBC_XML=<file>` and `RBC_FOLDER=<folder>` set, the script skips all pop-ups, prints each message, and answers each one with its last button. `test.sh` uses this to check NFD names, `& # %` characters, case differences, hidden files, non-audio files, streaming tracks, the renamed-file match, the existing `not in rekordbox` folder, and that a same-name file already in `not in rekordbox` is never overwritten.
