#!/bin/bash
# Rekordbox Cleanup (for rekordbox 6.8.5)
# Moves audio files that are NOT in your rekordbox collection into a folder
# called "not in rekordbox" inside the folder you pick. It NEVER deletes anything.
clear
echo "Rekordbox Cleanup is running. Follow the pop-up windows."
echo
/usr/bin/osascript -l JavaScript - <<'JXA'
ObjC.import('Foundation');
ObjC.import('AppKit');
const app = Application.currentApplication();
app.includeStandardAdditions = true;
const fm = $.NSFileManager.defaultManager;
const env = ObjC.deepUnwrap($.NSProcessInfo.processInfo.environment);
const TEST = env.RBC_TEST === '1'; // used only by test.sh: no pop-ups, auto-answers the last button
const DEST = 'not in rekordbox';
const CANCEL = 'Cancel';
const AUDIO = ['mp3', 'wav', 'aif', 'aiff', 'flac', 'm4a', 'aac', 'alac', 'ogg', 'mp4'];
// macOS stores names decomposed (NFD), rekordbox XML composed (NFC); Mac disks are usually case-insensitive.
const key = p => p.normalize('NFC').toLowerCase();

function say(msg, buttons = ['OK'], icon = 'note') {
  if (TEST) { console.log('DIALOG: ' + msg.replace(/\n+/g, ' | ')); return buttons[buttons.length - 1]; }
  const opts = { withTitle: 'Rekordbox Cleanup', buttons, defaultButton: buttons[buttons.length - 1], withIcon: icon };
  if (buttons.includes(CANCEL)) opts.cancelButton = CANCEL;
  return app.displayDialog(msg, opts).buttonReturned;
}
function stop(msg) { say(msg + '\n\nNothing was moved or deleted.', ['OK'], 'stop'); throw 'stopped'; }

function libraryPaths(xmlPath) {
  const doc = $.NSXMLDocument.alloc.initWithContentsOfURLOptionsError($.NSURL.fileURLWithPath(xmlPath), 0, null);
  if (doc.isNil()) stop('That file could not be read. Pick the .xml file you exported from rekordbox.');
  const nodes = doc.nodesForXPathError('/DJ_PLAYLISTS/COLLECTION/TRACK', null);
  if (nodes.isNil() || nodes.count === 0) stop('No tracks found in that file. In rekordbox use File > Export Collection in xml format, then try again.');
  const paths = new Set(), lostSizes = new Set();
  for (let i = 0; i < nodes.count; i++) {
    const track = nodes.objectAtIndex(i);
    const locAttr = track.attributeForName('Location');
    const loc = locAttr.isNil() ? '' : locAttr.stringValue.js;
    if (!loc.startsWith('file://localhost/')) continue; // streaming tracks (Beatport, SoundCloud...) have no local file
    const raw = loc.slice('file://localhost'.length);
    const decoded = $(raw).stringByRemovingPercentEncoding;
    const path = decoded.isNil() ? raw : decoded.js;
    paths.add(key(path));
    // rekordbox lost this file (e.g. renamed in Finder): remember its exact byte size to recognise it under the new name
    const sizeAttr = track.attributeForName('Size');
    if (!fm.fileExistsAtPath(path) && !sizeAttr.isNil() && +sizeAttr.stringValue.js > 0) lostSizes.add(+sizeAttr.stringValue.js);
  }
  return { paths, lostSizes };
}

const sizeOf = p => +fm.attributesOfItemAtPathError(p, null).fileSize;

function audioFiles(root) {
  const all = ObjC.deepUnwrap(fm.enumeratorAtPath(root).allObjects) || [];
  return all.filter(rel => {
    const parts = rel.split('/');
    if (key(parts[0]) === DEST) return false;            // already moved earlier
    if (parts.some(p => p.startsWith('.'))) return false; // hidden + "._" junk files on USB drives
    if (!AUDIO.includes(rel.split('.').pop().toLowerCase())) return false;
    const attrs = fm.attributesOfItemAtPathError(root + '/' + rel, null);
    return !attrs.isNil() && attrs.fileType.js === 'NSFileTypeRegular';
  });
}

function main() {
  say('This tool finds songs in a folder that are NOT in your rekordbox collection and moves them into a new folder called "' + DEST + '".\n\nIt NEVER deletes anything.\n\nBefore you continue: open rekordbox and choose File > Export Collection in xml format. Save the file somewhere easy, like the Desktop.', [CANCEL, 'I did it, continue']);

  const xml = TEST ? env.RBC_XML : app.chooseFile({ withPrompt: 'Step 1 of 2: Pick the rekordbox XML file you just exported', ofType: ['public.xml'] }).toString();
  const ageDays = (Date.now() - fm.attributesOfItemAtPathError(xml, null).fileModificationDate.timeIntervalSince1970 * 1000) / 86400000;
  if (ageDays > 1) say('This XML file is ' + Math.floor(ageDays) + ' day(s) old. Songs added to rekordbox since then would be moved by mistake.\n\nBest: Cancel, export a fresh XML and run this again.', [CANCEL, 'Use it anyway']);
  const lib = libraryPaths(xml);

  const folder = (TEST ? env.RBC_FOLDER : app.chooseFolder({ withPrompt: 'Step 2 of 2: Pick the music folder to check' }).toString()).replace(/\/+$/, '');
  const files = audioFiles(folder);
  if (files.length === 0) stop('No songs were found in that folder. If the folder does have songs, macOS may have blocked access: allow Terminal in System Settings > Privacy & Security > Files and Folders, then try again.');
  const notInLib = files.filter(rel => !lib.paths.has(key(folder + '/' + rel)));
  // Same size as a song rekordbox can't find = almost surely that song renamed outside rekordbox: leave it alone.
  const renamed = notInLib.filter(rel => lib.lostSizes.has(sizeOf(folder + '/' + rel)));
  const missing = notInLib.filter(rel => !renamed.includes(rel));
  const kept = files.length - notInLib.length;
  // Safety net: if nothing matches, the wrong folder or XML was picked and we would move everything.
  if (kept === 0) stop('None of the ' + files.length + ' songs in this folder are in your rekordbox collection.\n\nThat almost always means the wrong folder or the wrong XML file was picked.');
  const renamedNote = renamed.length ? '\nProbably renamed outside rekordbox (stay where they are, see the list): ' + renamed.length : '';
  if (missing.length === 0) { say('All ' + files.length + ' songs in this folder are in rekordbox. Nothing to move.' + renamedNote); return; }

  const destRoot = folder + '/' + DEST;
  const preview = $.NSTemporaryDirectory().js + 'rekordbox-cleanup-preview.txt';
  const renamedList = 'PROBABLY RENAMED OUTSIDE REKORDBOX, left where they are (' + renamed.length + '):\n' + renamed.join('\n');
  $('WILL BE MOVED (' + missing.length + '):\n' + missing.join('\n') + '\n\n' + renamedList + '\n').writeToFileAtomicallyEncodingError(preview, true, $.NSUTF8StringEncoding, null);
  while (say('Songs found: ' + files.length + '\nIn rekordbox (stay where they are): ' + kept + renamedNote + '\nNOT in rekordbox (will be moved): ' + missing.length + '\n\nThey will be moved to:\n' + destRoot + '\n\nNothing will be deleted. If the number to move looks too high, press Cancel.', [CANCEL, 'Show list', 'Move them']) === 'Show list')
    $.NSWorkspace.sharedWorkspace.openFile(preview);

  fm.createDirectoryAtPathWithIntermediateDirectoriesAttributesError(destRoot, true, $(), null);
  const moved = [], failed = [];
  for (const rel of missing) {
    const src = folder + '/' + rel, dst = destRoot + '/' + rel; // keeps the sub-folders, so names never clash
    if (fm.fileExistsAtPath(dst)) { failed.push(src + '  (a file with this name is already in "' + DEST + '")'); continue; }
    const err = Ref();
    if (fm.createDirectoryAtPathWithIntermediateDirectoriesAttributesError($(dst).stringByDeletingLastPathComponent, true, $(), err)
        && fm.moveItemAtPathToPathError(src, dst, err)) moved.push(src + '  ->  ' + dst);
    else failed.push(src + '  (' + (err[0] && !err[0].isNil() ? err[0].localizedDescription.js : 'unknown error') + ')');
  }

  const logPath = destRoot + '/moved list ' + new Date().toISOString().slice(0, 19).replace(/:/g, '-') + '.txt';
  const log = 'Rekordbox Cleanup. Nothing was deleted.\nTo put a song back, move it from "' + DEST + '" to the place shown on the left.\n\n'
    + 'MOVED (' + moved.length + '):\n' + moved.join('\n') + '\n\nNOT MOVED, left where they were (' + failed.length + '):\n' + failed.join('\n') + '\n\n' + renamedList + '\n';
  $(log).writeToFileAtomicallyEncodingError(logPath, true, $.NSUTF8StringEncoding, null);

  say('Done. Moved ' + moved.length + ' song(s) into "' + DEST + '".' + (failed.length ? '\n\n' + failed.length + ' song(s) could not be moved and were left where they were. See the list.' : '') + '\n\nNothing was deleted. A list of every moved song is inside that folder.');
  if (!TEST) $.NSWorkspace.sharedWorkspace.openFile(destRoot);
}

try { main(); } catch (e) {
  if (e !== 'stopped' && e.errorNumber !== -128) say('Something went wrong: ' + (e.message || e) + '\n\nNothing was deleted.', ['OK'], 'stop');
}
JXA
echo
echo "Finished. You can close this window."
