// Metro config for the Origin mobile (Expo) app.
//
// Mobile is SELF-CONTAINED. It used to read the web app's pure-JS logic out of
// ../src through a `shared` symlink; that was forked into `mobile/core/` on
// June 29, 2026 and the symlink removed. The `shared/...` import specifier still
// exists, but babel.config.js now aliases it to ./core — so nothing here needs to
// watch ../src or follow symlinks, and the web frontend can be deleted without
// breaking the build.

const { getDefaultConfig } = require('expo/metro-config');
const path = require('path');

const projectRoot = __dirname;

const config = getDefaultConfig(projectRoot);

// Resolve dependencies only from the mobile project's node_modules.
config.resolver.nodeModulesPaths = [path.resolve(projectRoot, 'node_modules')];

// SDK 53 shipped an OLD Hermes (hermesc, LLVM 8.0.0svn) that did NOT support ES
// private class fields (`#x`). Metro's default `hermes-stable` transform profile
// leaves private syntax in (assuming Hermes handles it) → hermesc/runtime errors
// "private properties are not supported". Forcing the `default` profile makes
// Babel fully transpile private fields away before Hermes sees them. Kept on SDK
// 54 because it's bundle-only (no native rebuild) and the app is verified on it —
// revisit only with a full on-device pass, never right before a submission build.
config.transformer.unstable_transformProfile = 'default';

module.exports = config;
