#!/bin/bash
# Publishes a new version: every installed copy updates itself from it (see Updater.swift).
#
#   ./scripts/release.sh 1.2.0 "বই বেছে নেওয়ার অপশন"
#
# Needs the GitHub CLI, signed in once:  brew install gh && gh auth login
# Steps: sets the version, commits and tags it, pushes, builds the app, zips it and
# publishes the zip as the GitHub release "v<version>".
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?usage: scripts/release.sh <version> [notes]}"
NOTES="${2:-DailyHadith $VERSION}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "version must look like 1.2.0"; exit 1; }
command -v gh >/dev/null || { echo "GitHub CLI missing: brew install gh && gh auth login"; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Not signed in to GitHub: gh auth login"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commit or stash your changes first."; exit 1; }
[ "$(git branch --show-current)" = main ] || { echo "Release from main."; exit 1; }
git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null && { echo "v$VERSION already exists."; exit 1; }

sed -i '' "s/^VERSION=\"\${VERSION:-.*}\"/VERSION=\"\${VERSION:-$VERSION}\"/" scripts/build_app.sh
grep -q "VERSION:-$VERSION}" scripts/build_app.sh || { echo "could not set the version in build_app.sh"; exit 1; }
git commit -q -am "Release $VERSION"
git tag "v$VERSION"
git push -q origin main "v$VERSION"

VERSION="$VERSION" ./scripts/build_app.sh
ZIP="build/DailyHadith-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent build/DailyHadith.app "$ZIP"
gh release create "v$VERSION" "$ZIP" --title "DailyHadith $VERSION" --notes "$NOTES"
echo "Released $VERSION. Installed apps pick it up within a few hours, or at once with আপডেট দেখুন."
