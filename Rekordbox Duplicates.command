#!/bin/bash
# Rekordbox Duplicates (rekordbox 5, 6 and 7: any version with File > Export Collection in xml format)
# Finds duplicate tracks in your rekordbox collection, keeps the one with the most plays and MOVES the
# others into a folder called "duplicates (low plays)" on your Desktop. It NEVER deletes anything.
clear
echo "Rekordbox Duplicates is running. Follow the pop-up windows."
echo
/usr/bin/osascript -l JavaScript - <<'JXA'
ObjC.import('Foundation');
ObjC.import('AppKit');
const app = Application.currentApplication();
app.includeStandardAdditions = true;
const fm = $.NSFileManager.defaultManager;
const env = ObjC.deepUnwrap($.NSProcessInfo.processInfo.environment);
const TEST = env.RBC_TEST === '1'; // used only by test-duplicates.sh: no pop-ups, auto-answers the last button
const DEST = 'duplicates (low plays)';
const CANCEL = 'Cancel';
const MAX_SECONDS_APART = 2; // same artist + title but a different length is a different edit (radio vs extended)
const norm = s => s.normalize('NFC').toLowerCase().replace(/\s+/g, ' ').trim();

function say(msg, buttons = ['OK'], icon = 'note') {
  if (TEST) { console.log('DIALOG: ' + msg.replace(/\n+/g, ' | ')); return buttons.includes(env.RBC_PICK) ? env.RBC_PICK : buttons[buttons.length - 1]; }
  const opts = { withTitle: 'Rekordbox Duplicates', buttons, defaultButton: buttons[buttons.length - 1], withIcon: icon };
  if (buttons.includes(CANCEL)) opts.cancelButton = CANCEL;
  return app.displayDialog(msg, opts).buttonReturned;
}
function stop(msg) { say(msg + '\n\nNothing was moved or deleted.', ['OK'], 'stop'); throw 'stopped'; }
const attr = (node, name) => { const a = node.attributeForName(name); return a.isNil() ? '' : a.stringValue.js; };
const each = (nodes, fn) => { for (let i = 0; i < nodes.count; i++) fn(nodes.objectAtIndex(i)); };

function readCollection(xmlPath) {
  const doc = $.NSXMLDocument.alloc.initWithContentsOfURLOptionsError($.NSURL.fileURLWithPath(xmlPath), 0, null);
  if (doc.isNil()) stop('That file could not be read. Pick the .xml file you exported from rekordbox.');

  // Playlist names per track, so the list shows which playlists a moved duplicate was used in.
  const inPlaylists = {};
  each(doc.nodesForXPathError('/DJ_PLAYLISTS/PLAYLISTS//NODE[@Type="1"]', null), pl => {
    let name = attr(pl, 'Name');
    for (let p = pl.parent; !p.isNil() && attr(p, 'Name') !== 'ROOT' && p.name.js === 'NODE'; p = p.parent) name = attr(p, 'Name') + '/' + name;
    const prefix = attr(pl, 'KeyType') === '1' ? 'loc:' : 'id:'; // playlists point at tracks by ID or by location
    each(pl.elementsForName('TRACK'), t => { const k = prefix + attr(t, 'Key'); (inPlaylists[k] = inPlaylists[k] || []).push(name); });
  });

  const nodes = doc.nodesForXPathError('/DJ_PLAYLISTS/COLLECTION/TRACK', null);
  if (nodes.isNil() || nodes.count === 0) stop('No tracks found in that file. In rekordbox use File > Export Collection in xml format, then try again.');
  const tracks = [];
  each(nodes, t => {
    const loc = attr(t, 'Location');
    if (!loc.startsWith('file://localhost/')) return; // streaming tracks have no local file
    const raw = loc.slice('file://localhost'.length);
    const decoded = $(raw).stringByRemovingPercentEncoding;
    const path = decoded.isNil() ? raw : decoded.js;
    if (!fm.fileExistsAtPath(path)) return; // a track rekordbox can't find must never be the one we keep
    tracks.push({
      path, artist: attr(t, 'Artist'), title: attr(t, 'Name'),
      secs: +attr(t, 'TotalTime') || 0, plays: +attr(t, 'PlayCount') || 0,
      bitrate: +attr(t, 'BitRate') || 0, size: +attr(t, 'Size') || 0,
      playlists: (inPlaylists['id:' + attr(t, 'TrackID')] || []).concat(inPlaylists['loc:' + loc] || []),
    });
  });
  return tracks;
}

function duplicateGroups(tracks) {
  const byName = {};
  for (const t of tracks) {
    if (!norm(t.title)) continue;
    const k = norm(t.artist) + '\n' + norm(t.title);
    (byName[k] = byName[k] || []).push(t);
  }
  const groups = [];
  for (const k in byName) {
    let cur = [];
    for (const t of byName[k].sort((a, b) => a.secs - b.secs)) {
      if (cur.length && t.secs - cur[0].secs > MAX_SECONDS_APART) { if (cur.length > 1) groups.push(cur); cur = []; }
      cur.push(t);
    }
    if (cur.length > 1) groups.push(cur);
  }
  // Best first, and the first one is kept: most plays, then in more playlists, then higher bitrate, then bigger file.
  for (const g of groups) g.sort((a, b) => b.plays - a.plays || b.playlists.length - a.playlists.length || b.bitrate - a.bitrate || b.size - a.size);
  return groups;
}

function main() {
  say('This tool finds duplicate tracks in your rekordbox collection (same artist, same title, same length).\n\nIn each group the track with the MOST PLAYS is the one to keep. You choose: get a list and sort them out yourself, or let it move the other copies into a folder called "' + DEST + '" on your Desktop.\n\nIt NEVER deletes anything.\n\nBefore you continue: open rekordbox and choose File > Export Collection in xml format. Save the file somewhere easy, like the Desktop.', [CANCEL, 'I did it, continue']);

  const xml = TEST ? env.RBC_XML : app.chooseFile({ withPrompt: 'Pick the rekordbox XML file you just exported', ofType: ['public.xml'] }).toString();
  const ageDays = (Date.now() - fm.attributesOfItemAtPathError(xml, null).fileModificationDate.timeIntervalSince1970 * 1000) / 86400000;
  if (ageDays > 1) say('This XML file is ' + Math.floor(ageDays) + ' day(s) old, so its play counts are out of date.\n\nBest: Cancel, export a fresh XML and run this again.', [CANCEL, 'Use it anyway']);

  const groups = duplicateGroups(readCollection(xml));
  if (groups.length === 0) { say('No duplicate tracks found. Nothing to move.'); return; }
  const toMove = [].concat(...groups.map(g => g.slice(1)));
  const inSets = toMove.filter(t => t.playlists.length).length;

  const desktop = TEST ? env.RBC_DEST : $.NSHomeDirectory().js + '/Desktop';
  const destRoot = desktop + '/' + DEST;
  const stamp = new Date().toISOString().slice(0, 19).replace(/:/g, '-');
  const line = (tag, t) => tag + '  ' + t.plays + ' plays  ' + t.artist + ' - ' + t.title + '\n      ' + t.path
    + (t.playlists.length ? '\n      in playlists: ' + t.playlists.join(', ') : '');
  const report = groups.map(g => [line('KEEP', g[0])].concat(g.slice(1).map(t => line('MOVE', t))).join('\n')).join('\n\n');

  const MANUAL = "I'll do it manually";
  if (say('Found ' + groups.length + ' duplicate group(s), with ' + toMove.length + ' extra copies.\n\nHow do you want to handle them?\n\n'
      + MANUAL + ': nothing is moved. You get a list on your Desktop of every duplicate, its play count and where the file is, and you sort them out yourself in rekordbox.\n\n'
      + 'Move them for me: the copies with fewer plays are moved to a folder on your Desktop (you can check the list first).',
      [CANCEL, 'Move them for me', MANUAL]) === MANUAL) {
    const listPath = desktop + '/rekordbox duplicates ' + stamp + '.txt';
    $('REKORDBOX DUPLICATES. Nothing was moved or deleted.\n\n'
      + 'Each group below is the same track in your collection more than once (same artist, same title, same length).\n'
      + 'KEEP = the copy with the most plays. MOVE = the copies this tool suggests you remove.\n'
      + 'To find one in rekordbox, type its title in the search box. Right-click a track and choose Show in Finder to see the file.\n\n'
      + report + '\n').writeToFileAtomicallyEncodingError(listPath, true, $.NSUTF8StringEncoding, null);
    if (!TEST) $.NSWorkspace.sharedWorkspace.openFile(listPath);
    say('The list is on your Desktop:\n"rekordbox duplicates ' + stamp + '.txt"\n\nNothing was moved or deleted.');
    return;
  }
  const preview = $.NSTemporaryDirectory().js + 'rekordbox-duplicates-preview.txt';
  $(report + '\n').writeToFileAtomicallyEncodingError(preview, true, $.NSUTF8StringEncoding, null);
  while (say('Duplicate groups found: ' + groups.length + '\nKept (most plays in each group): ' + groups.length + '\nWill be moved: ' + toMove.length
      + (inSets ? '\n\n' + inSets + ' of the tracks to move are in playlists. They will show as missing in those playlists. Press Show list to see which.' : '')
      + '\n\nThey will be moved to:\n' + destRoot + '\n\nNothing will be deleted. Press Show list to check every group first.', [CANCEL, 'Show list', 'Move them']) === 'Show list')
    $.NSWorkspace.sharedWorkspace.openFile(preview);

  const moved = [], failed = [];
  for (const t of toMove) {
    const dst = destRoot + t.path; // keeps the full original folder path, so same-named duplicates never clash
    if (fm.fileExistsAtPath(dst)) { failed.push(t.path + '  (already exists in "' + DEST + '")'); continue; }
    const err = Ref();
    if (fm.createDirectoryAtPathWithIntermediateDirectoriesAttributesError($(dst).stringByDeletingLastPathComponent, true, $(), err)
        && fm.moveItemAtPathToPathError(t.path, dst, err)) moved.push(t.path + '  ->  ' + dst);
    else failed.push(t.path + '  (' + (err[0] && !err[0].isNil() ? err[0].localizedDescription.js : 'unknown error') + ')');
  }

  if (moved.length) {
    const logPath = destRoot + '/moved list ' + stamp + '.txt';
    $('Rekordbox Duplicates. Nothing was deleted.\nTo put a track back, move it from "' + DEST + '" to the place shown on the left.\n\n'
      + 'MOVED (' + moved.length + '):\n' + moved.join('\n') + '\n\nNOT MOVED, left where they were (' + failed.length + '):\n' + failed.join('\n')
      + '\n\nALL DUPLICATE GROUPS:\n\n' + report + '\n').writeToFileAtomicallyEncodingError(logPath, true, $.NSUTF8StringEncoding, null);
  }

  say('Done. Moved ' + moved.length + ' duplicate(s) into "' + DEST + '" on your Desktop.'
    + (failed.length ? '\n\n' + failed.length + ' could not be moved and were left where they were. See the list.' : '')
    + '\n\nrekordbox will now show the moved tracks as missing. To remove them from rekordbox too: File > Display All Missing Files, select them and remove them from the collection.\n\nNothing was deleted. A list of every moved track is inside that folder.');
  if (!TEST && moved.length) $.NSWorkspace.sharedWorkspace.openFile(destRoot);
}

try { main(); } catch (e) {
  if (e !== 'stopped' && e.errorNumber !== -128) say('Something went wrong: ' + (e.message || e) + '\n\nNothing was deleted.', ['OK'], 'stop');
}
JXA
echo
echo "Finished. You can close this window."
