#!/usr/bin/env node
//
// Keep the OriginWidget extension's version in step with the app's.
//
// WHY THIS EXISTS. Apple's validator rejects a build whose app-extension version
// doesn't match its containing app:
//   "CFBundleVersion of an app extension must match its containing parent app."
// The two numbers live in different places and are bumped by different things:
//
//   app     → ios/Origin/Info.plist  CFBundleVersion / CFBundleShortVersionString
//             (EAS `autoIncrement` bumps CFBundleVersion here on every build)
//   widget  → ios/Origin.xcodeproj/project.pbxproj  CURRENT_PROJECT_VERSION /
//             MARKETING_VERSION (@bacons/apple-targets stamps these as LITERALS
//             at prebuild time; nothing ever bumps them again)
//
// So the widget goes stale the moment the app's build number moves, and the
// rejection lands after the whole archive + upload. This script re-stamps the
// pbxproj from the Info.plist, and runs automatically inside EAS builds via the
// `eas-build-post-install` hook in package.json — after the autoIncrement, before
// Xcode. Run it by hand (`npm run sync:widget-version`) after a manual bump so
// the committed pbxproj stays honest too.

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const IOS = path.resolve(__dirname, '..', 'ios');
const INFO_PLIST = path.join(IOS, 'Origin', 'Info.plist');
const PBXPROJ = path.join(IOS, 'Origin.xcodeproj', 'project.pbxproj');

// PlistBuddy over hand-parsing: the plist is the source of truth and may be
// XML or binary depending on what last wrote it.
function plistValue(key) {
  return execFileSync('/usr/libexec/PlistBuddy', ['-c', `Print :${key}`, INFO_PLIST], {
    encoding: 'utf8',
  }).trim();
}

function main() {
  if (!fs.existsSync(INFO_PLIST) || !fs.existsSync(PBXPROJ)) {
    console.log('[sync-widget-version] no native ios/ project — nothing to do.');
    return;
  }

  const build = plistValue('CFBundleVersion');
  const marketing = plistValue('CFBundleShortVersionString');
  if (!/^\d+$/.test(build)) {
    throw new Error(`[sync-widget-version] CFBundleVersion is not an integer: "${build}"`);
  }

  const before = fs.readFileSync(PBXPROJ, 'utf8');
  // Every target in this project ships as one unit (app + widget extension), so
  // they all carry the same version — no need to isolate the widget's blocks.
  const after = before
    .replace(/CURRENT_PROJECT_VERSION = [^;]+;/g, `CURRENT_PROJECT_VERSION = ${build};`)
    .replace(/MARKETING_VERSION = [^;]+;/g, `MARKETING_VERSION = ${marketing};`);

  if (after === before) {
    console.log(`[sync-widget-version] already in sync (${marketing} · build ${build}).`);
    return;
  }
  fs.writeFileSync(PBXPROJ, after);
  console.log(`[sync-widget-version] widget re-stamped to ${marketing} · build ${build}.`);
}

main();
