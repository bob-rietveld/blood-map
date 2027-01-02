#!/bin/sh
# Builds "Blood Map.app" in this folder, or with "store" the sandboxed App Store version in store/.
set -eu
cd "$(dirname "$0")"
PATH="$HOME/.blood/bin:$PATH"
final="Blood Map.app"
id="local.blood.diskmap"
if [ "${1:-}" = store ]; then
  mkdir -p store
  final="store/Blood Map.app"
  id="${STORE_ID:-io.github.bob-rietveld.bloodmap}"
fi
# The BloodKit that app/package.blood names, in a clone of its own, or the one in the folder BLOODKIT.
rev="$(sed -n 's/.*copey02\/bloodkit", rev: "\([0-9a-f]*\)".*/\1/p' app/package.blood)"
kit="${BLOODKIT:-}"
if [ -z "$kit" ]; then
  kit="$PWD/.bloodkit"
  if [ ! -d "$kit/.git" ]; then git clone --quiet --filter=blob:none --no-checkout https://github.com/copey02/bloodkit "$kit"; fi
  if [ "$(git -C "$kit" rev-parse HEAD)" != "$rev" ] || [ ! -f "$kit/bin/bk" ]; then
    git -C "$kit" cat-file -e "$rev^{commit}" 2>/dev/null || git -C "$kit" fetch --quiet origin "$rev"
    git -C "$kit" checkout --quiet --force "$rev"
  fi
  # This revision names a property that only the macOS 27 SDK has. With an older SDK it is left out.
  controls="$kit/bloodkit/mac/appkit/canvas/controls.inc"
  if ! grep -q __MAC_OS_X_VERSION_MAX_ALLOWED "$controls"; then
    perl -pi -e 's/^(\s*gv\.effectIsInteractive = YES;)$/#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 270000\n$1\n#endif/' "$controls"
  fi
fi
# Built aside and swapped in, so a copy that is open keeps running.
work="$(mktemp -d ./.build.XXXXXX)"
trap 'rm -rf "$work"' EXIT
app="$work/Blood Map.app"
"$kit/bin/bk" build mac --bloodkit "$kit"
mv "build/Blood Map.app" "$app"
cp app/logo.png "$app/Contents/Resources/logo.png"
plutil -replace CFBundleIdentifier -string "$id" "$app/Contents/Info.plist"
if [ "${1:-}" = store ]; then
  # With an App Store profile in store/, sign with its certificate; otherwise only for trying out.
  profile=store/embedded.provisionprofile
  if [ -f "$profile" ] && [ -z "${STORE_ID:-}" ]; then
    # Apple refuses files that still carry the browser's download mark, so copy only the content.
    cat "$profile" > "$app/Contents/embedded.provisionprofile"
    team="$(security cms -D -i "$profile" | plutil -extract TeamIdentifier.0 raw -)"
    cp sandbox.entitlements "$work/store.entitlements"
    /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $team.$id" \
      -c "Add :com.apple.developer.team-identifier string $team" "$work/store.entitlements"
    codesign --force --options runtime --timestamp --entitlements "$work/store.entitlements" \
      --sign "3rd Party Mac Developer Application" "$app"
    productbuild --component "$app" /Applications --sign "3rd Party Mac Developer Installer" "store/Blood Map.pkg"
  else
    codesign --force --options runtime --entitlements sandbox.entitlements --sign - "$app"
  fi
else
  # Good enough for this Mac. Such a copy doesn't update itself; tools/release.sh signs the one for others.
  codesign --force --sign - "$app"
fi
if [ -e "$final" ]; then mv "$final" "$work/old.app"; fi
mv "$app" "$final"
