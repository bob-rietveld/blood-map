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
# Built aside and swapped in, so a copy that is open keeps running.
work="$(mktemp -d ./.build.XXXXXX)"
trap 'rm -rf "$work"' EXIT
app="$work/Blood Map.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp icon.icns "$app/Contents/Resources/icon.icns"
blood build diskmap.main -o "$app/Contents/MacOS/diskmap"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Blood Map</string>
<key>CFBundleDisplayName</key><string>Blood Map</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleExecutable</key><string>diskmap</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3.2</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>ITSAppUsesNonExemptEncryption</key><false/>
<key>NSHighResolutionCapable</key><true/>
<key>LSEnvironment</key><dict><key>BLOOD_THREADS</key><string>20</string></dict>
</dict></plist>
P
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
  codesign --force --sign - "$app"
fi
if [ -e "$final" ]; then mv "$final" "$work/old.app"; fi
mv "$app" "$final"
