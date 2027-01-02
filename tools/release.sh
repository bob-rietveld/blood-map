#!/bin/sh
# Builds the app, signs it with a Developer ID certificate and packs it as Blood-Map-VERSION.zip in release/.
# It puts nothing online. latest.json tells installed copies about it: see update.blood.
#
# SIGNING_DIR names a folder with a *.keychain-db that holds the certificate, and the password of that keychain
# in the file keychain-password. Installed copies only accept updates signed by the same developer, so there is
# no release without it.
set -eu
cd "$(dirname "$0")/.."
version="$(plutil -extract mac.version raw -o - bk.json)"
for f in package.blood app/package.blood; do
  grep -q "^    version: \"$version\"$" "$f" || { echo "$f has another version than bk.json ($version)." >&2; exit 1; }
done
kept="${SIGNING_DIR:?names the folder with the signing keychain}"
developer=""
for chain in "$kept"/*.keychain-db; do
  developer="$(security find-identity -p codesigning "$chain" | awk '/"Developer ID Application: / { print $2; exit }')"
  [ -z "$developer" ] || break
done
[ -n "$developer" ] || { echo "No Developer ID Application certificate in $kept." >&2; exit 1; }

./build.sh
work="$(mktemp -d)"
security list-keychains -d user | sed 's/^ *"//; s/"$//' > "$work/chains"
back() {
  set --
  while IFS= read -r c; do set -- "$@" "$c"; done < "$work/chains"
  security list-keychains -d user -s "$@"
  rm -rf "$work"
}
trap back EXIT
trap 'exit 1' INT TERM
security unlock-keychain -p "$(cat "$kept/keychain-password")" "$chain"
# codesign finds no certificate in a keychain that isn't in this list, also when it is named.
set -- "$chain"
while IFS= read -r c; do set -- "$@" "$c"; done < "$work/chains"
security list-keychains -d user -s "$@"
app="$work/Blood Map.app"
ditto "Blood Map.app" "$app"
codesign --force --options runtime --timestamp --sign "$developer" --keychain "$chain" "$app"
codesign --verify --deep --strict "$app"
codesign -d -r- "$app" 2>/dev/null | grep -q '^designated => .*certificate ' || { echo "The signature has no certificate." >&2; exit 1; }
built="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
[ "$built" = "$version" ] || { echo "The app says it is $built, not $version." >&2; exit 1; }

rm -rf release; mkdir release
zip="release/Blood-Map-$version.zip"
ditto -c -k --keepParent "$app" "$zip"
macos="$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' "$app/Contents/Info.plist")"
sum="$(shasum -a 256 "$zip" | cut -c1-64)"
printf '{"version":"%s","file":"Blood-Map-%s.zip","sha256":"%s","size":%s,"macos":"%s"}\n' \
  "$version" "$version" "$sum" "$(stat -f %z "$zip")" "$macos" > release/latest.json
cat release/latest.json
echo "To publish it, once the owner has said yes:"
echo "  gh release create v$version $zip release/latest.json --target COMMIT --title 'Blood Map $version' --notes-file NOTES"
