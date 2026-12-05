#!/bin/bash
# Self-check for Rekordbox Duplicates.command. Runs with no pop-ups on a fake library.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; M="$T/Music"; D="$T/Desktop"
mkdir -p "$M/dir1" "$M/dir2" "$D"
touch "$M/dir1/song.mp3" "$M/dir2/song.mp3" "$M/song copy.mp3" "$M/ext.mp3" "$M/long.mp3" "$M/t1.mp3" "$M/t2.mp3" "$M/unique.mp3"
U="file://localhost${M// /%20}"
cat > "$T/lib.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<DJ_PLAYLISTS Version="1.0.0"><PRODUCT Name="rekordbox" Version="6.8.5" Company="AlphaTheta"/>
<COLLECTION Entries="10">
<TRACK TrackID="1" Name="Song" Artist="A" TotalTime="300" PlayCount="10" Location="$U/dir1/song.mp3"/>
<TRACK TrackID="2" Name="Song" Artist="A" TotalTime="300" PlayCount="2" Location="$U/dir2/song.mp3"/>
<TRACK TrackID="3" Name="SONG" Artist="a " TotalTime="301" PlayCount="0" Location="$U/song%20copy.mp3"/>
<TRACK TrackID="4" Name="Song" Artist="A" TotalTime="300" PlayCount="99" Location="$U/missing.mp3"/>
<TRACK TrackID="5" Name="Song (Extended Mix)" Artist="A" TotalTime="300" PlayCount="0" Location="$U/ext.mp3"/>
<TRACK TrackID="6" Name="Song" Artist="A" TotalTime="360" PlayCount="0" Location="$U/long.mp3"/>
<TRACK TrackID="7" Name="Tune" Artist="B" TotalTime="200" PlayCount="0" Location="$U/t1.mp3"/>
<TRACK TrackID="8" Name="Tune" Artist="B" TotalTime="200" PlayCount="0" Location="$U/t2.mp3"/>
<TRACK TrackID="9" Name="Unique" Artist="C" TotalTime="200" PlayCount="5" Location="$U/unique.mp3"/>
<TRACK TrackID="10" Name="Song" Artist="A" TotalTime="300" PlayCount="50" Location="https://www.beatport.com/track/x/1"/>
</COLLECTION>
<PLAYLISTS><NODE Type="0" Name="ROOT" Count="2">
<NODE Type="0" Name="Sets" Count="1"><NODE Name="Friday" Type="1" KeyType="0" Entries="1"><TRACK Key="2"/></NODE></NODE>
<NODE Name="Warmup" Type="1" KeyType="1" Entries="1"><TRACK Key="$U/t2.mp3"/></NODE>
</NODE></PLAYLISTS>
</DJ_PLAYLISTS>
EOF
# 1) "I'll do it manually" (the default button): a list on the Desktop, nothing moved
RBC_TEST=1 RBC_XML="$T/lib.xml" RBC_DEST="$D" bash "$HERE/Rekordbox Duplicates.command"
fail=0
[ -e "$D/duplicates (low plays)" ] && { echo "FAIL manual mode moved files"; fail=1; }
grep -q "MOVE  2 plays  A - Song" "$D"/rekordbox\ duplicates*.txt && echo "ok   manual list written, nothing moved" || { echo "FAIL manual list"; fail=1; }
# 2) "Move them for me"
RBC_TEST=1 RBC_PICK="Move them for me" RBC_XML="$T/lib.xml" RBC_DEST="$D" bash "$HERE/Rekordbox Duplicates.command"

X="$D/duplicates (low plays)"
stays() { if [ -e "$M/$1" ]; then echo "ok   stays  $1"; else echo "FAIL moved $1"; fail=1; fi; }
moved() { if [ -e "$X$M/$1" ] && [ ! -e "$M/$1" ]; then echo "ok   moved  $1"; else echo "FAIL not moved $1"; fail=1; fi; }
stays dir1/song.mp3   # most plays (the missing track with 99 plays and the streaming one are ignored)
moved dir2/song.mp3   # fewer plays, same file name as the kept one in another folder
moved "song copy.mp3" # case, spaces and 1 second difference still count as the same track
stays ext.mp3         # different mix name
stays long.mp3        # different length
stays t2.mp3          # tie on plays: the one in a playlist is kept
moved t1.mp3
stays unique.mp3
[ "$(find "$T" -type f | wc -l)" -eq 11 ] || { echo "FAIL file count changed"; find "$T" -type f; fail=1; } # 8 songs + xml + manual list + log
grep -q "in playlists: Sets/Friday" "$X"/moved\ list*.txt || { echo "FAIL playlist path not in list"; fail=1; }
rm -rf "$T"
[ $fail -eq 0 ] && echo "ALL PASSED"
