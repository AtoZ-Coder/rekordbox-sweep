#!/bin/bash
# Self-check for Rekordbox Cleanup.command (for you, not the DJ). Runs with no pop-ups on a fake library.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; M="$T/Music"
mkdir -p "$M/House/Deep" "$M/not in rekordbox"
touch "$M/keep 1.mp3" "$M/House/Café Del Mar.mp3" "$M/House/Deep/R&B #1 100%.wav" "$M/House/UPPER.MP3" \
      "$M/gone 1.mp3" "$M/House/Deep/gone 2.flac" "$M/._keep 1.mp3" "$M/cover.jpg" "$M/not in rekordbox/old.mp3"
# Café written decomposed on disk (NFD) like macOS does; XML uses composed é (NFC) percent-encoded
printf '0123456789abc' > "$M/new name.mp3"   # renamed in Finder; XML still has the old name, same 13-byte size
printf '0123456789' > "$M/gone 3.mp3"
printf 'NEW' > "$M/clash.mp3"; printf 'OLD' > "$M/not in rekordbox/clash.mp3"   # same name already moved before: must not overwrite       # different size: must still be moved
mv "$M/House/Café Del Mar.mp3" "$M/House/$(printf 'Cafe\xcc\x81') Del Mar.mp3"
U="file://localhost${M// /%20}"
cat > "$T/lib.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<DJ_PLAYLISTS Version="1.0.0"><PRODUCT Name="rekordbox" Version="6.8.5" Company="AlphaTheta"/>
<COLLECTION Entries="5">
<TRACK TrackID="1" Name="a" Location="$U/keep%201.mp3"/>
<TRACK TrackID="2" Name="b" Location="$U/House/Caf%C3%A9%20Del%20Mar.mp3"/>
<TRACK TrackID="3" Name="c" Location="$U/House/Deep/R&amp;B%20%231%20100%25.wav"/>
<TRACK TrackID="4" Name="d" Location="$U/House/upper.mp3"/>
<TRACK TrackID="6" Name="Totally different title" Size="13" Location="$U/old%20name.mp3"/>
<TRACK TrackID="5" Name="e" Location="https://www.beatport.com/track/x/1"/>
</COLLECTION></DJ_PLAYLISTS>
EOF
RBC_TEST=1 RBC_XML="$T/lib.xml" RBC_FOLDER="$M" bash "$HERE/Rekordbox Cleanup.command"

fail=0
check() { if [ -e "$1" ]; then echo "ok   $1"; else echo "FAIL missing $1"; fail=1; fi; }
check "$M/keep 1.mp3"; check "$M/House/$(printf 'Cafe\xcc\x81') Del Mar.mp3"; check "$M/House/Deep/R&B #1 100%.wav"
check "$M/House/UPPER.MP3"; check "$M/._keep 1.mp3"; check "$M/cover.jpg"; check "$M/not in rekordbox/old.mp3"
check "$M/new name.mp3"; check "$M/not in rekordbox/gone 3.mp3"
check "$M/not in rekordbox/gone 1.mp3"; check "$M/not in rekordbox/House/Deep/gone 2.flac"
[ "$(cat "$M/clash.mp3")" = NEW ] && [ "$(cat "$M/not in rekordbox/clash.mp3")" = OLD ] || { echo "FAIL clash file overwritten"; fail=1; }
[ ! -e "$M/gone 1.mp3" ] || { echo "FAIL gone 1 not moved"; fail=1; }
[ "$(find "$T" -type f | wc -l)" -eq 15 ] || { echo "FAIL file count changed"; find "$T" -type f; fail=1; } # 13 songs/files + xml + log
rm -rf "$T"
[ $fail -eq 0 ] && echo "ALL PASSED"
