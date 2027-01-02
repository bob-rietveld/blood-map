#!/bin/sh
# Plays updates of the Blood Map.app in this folder, on copies in a folder of its own: a good one, and ones that
# have to be refused. Signs them with certificates made for this, in a keychain that is thrown away again.
set -eu
cd "$(dirname "$0")/.."
[ -d "Blood Map.app" ] || { echo "Run build.sh first." >&2; exit 1; }
work="$(mktemp -d /tmp/blood-map-update.XXXXXX)"
chain="$work/try.keychain-db"
server=""
plays=""
security list-keychains -d user | sed 's/^ *"//; s/"$//' > "$work/chains"
back() {
    for p in $plays $server; do kill "$p" 2>/dev/null || true; done
    set --
    while IFS= read -r c; do set -- "$@" "$c"; done < "$work/chains"
    security list-keychains -d user -s "$@"
    security delete-keychain "$chain" 2>/dev/null || true
    rm -rf "$work"
}
trap back EXIT
trap 'exit 1' INT TERM

security create-keychain -p try "$chain"
security unlock-keychain -p try "$chain"
certificate() {
    printf '[req]\ndistinguished_name=n\nx509_extensions=e\nprompt=no\n[n]\nCN=%s\n[e]\nbasicConstraints=critical,CA:false\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' "$1" > "$work/c.cnf"
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 2 -config "$work/c.cnf" -keyout "$work/k.pem" -out "$work/c.pem" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -inkey "$work/k.pem" -in "$work/c.pem" -out "$work/c.p12" -passout pass:try
    security import "$work/c.p12" -k "$chain" -P try -T /usr/bin/codesign >/dev/null
    /usr/bin/openssl x509 -in "$work/c.pem" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g'
}
ours="$(certificate 'Blood Map try, ours')"
other="$(certificate 'Blood Map try, somebody else')"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k try "$chain" >/dev/null 2>&1
# codesign says "no identity found" for a keychain that isn't in this list, also when it is named with --keychain.
set -- "$chain"
while IFS= read -r c; do set -- "$@" "$c"; done < "$work/chains"
security list-keychains -d user -s "$@"

sign() { codesign --force --sign "$1" --keychain "$chain" "$2" 2>/dev/null; }
version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$1/Contents/Info.plist"; }
now="$(version "Blood Map.app")"
PATH="$HOME/.blood/bin:$PATH" blood build diskmap.tryupdate.main -o "$work/tryupdate" >/dev/null

# offer CERTIFICATE VERSION-INSIDE VERSION-SAID: makes the release that the next copies find.
mkdir "$work/www" "$work/offer"
offer() {
    rm -rf "$work/offer"/* "$work/new"; mkdir "$work/new"
    cp -R "Blood Map.app" "$work/new/Blood Map.app"
    /usr/libexec/PlistBuddy -c "Set CFBundleShortVersionString $2" "$work/new/Blood Map.app/Contents/Info.plist"
    sign "$1" "$work/new/Blood Map.app"
    [ -z "${spoil:-}" ] || echo spoiled >> "$work/new/Blood Map.app/Contents/Resources/AppIcon.icns"
    ditto -c -k --keepParent "$work/new/Blood Map.app" "$work/offer/Blood-Map-$3.zip"
    printf '{"version":"%s","file":"Blood-Map-%s.zip","sha256":"%s","size":%s,"macos":"%s"}\n' "$3" "$3" \
        "$(shasum -a 256 "$work/offer/Blood-Map-$3.zip" | cut -c1-64)" "$(stat -f %z "$work/offer/Blood-Map-$3.zip")" "${macos:-15.0}" > "$work/offer/latest.json"
}
port=$((20000 + $$ % 20000))
/usr/bin/python3 -m http.server "$port" --bind 127.0.0.1 --directory "$work/www" >/dev/null 2>"$work/requests" &
server=$!
sleep 1

# play NAME CERTIFICATE EXPECTED-VERSION FETCHED: runs the update of a copy of this version once, without a window,
# and looks which version is there afterwards. FETCHED is what it has to ask the server for: nothing, note
# (latest.json) or both. A copy that never looked would seem to refuse everything. Each copy has a server
# folder of its own.
n=0
play() {
    n=$((n + 1))
    mkdir -p "$work/$n/apps"
    cp -R "$work/offer" "$work/www/$n"
    cp -R "Blood Map.app" "$work/$n/apps/Blood Map.app"
    sign "$2" "$work/$n/apps/Blood Map.app"
    look "$n" "$1" "$3" "$4" > "$work/$n/said" 2>&1 &
    plays="$plays $!"
}
look() {
    at="$work/$1"
    said="$("$work/tryupdate" "$at/apps/Blood Map.app" "http://127.0.0.1:$port/$1/latest.json" "$at/own" 2>&1 || true)"
    got="$(version "$at/apps/Blood Map.app")"
    left="$(ls -A "$at/apps" | grep -v '^Blood Map.app$' || true)"
    fetched=nothing
    if grep -q "GET /$1/latest.json .* 200 " "$work/requests"; then fetched=note; fi
    if grep -q "GET /$1/Blood-Map-.*zip .* 200 " "$work/requests"; then fetched=both; fi
    if [ "$got" = "$3" ] && [ -z "$left" ] && [ "$fetched" = "$4" ] && codesign --verify --deep --strict "$at/apps/Blood Map.app"; then echo "ok    $2: $got, fetched $fetched ($said)"
    else echo "WRONG $2: $got, not $3. Fetched $fetched, not $4. Beside it: ${left:-nothing}. It said: $said"; fi
}
offer "$ours" 99.0.0 99.0.0
play "a new version" "$ours" 99.0.0 both
play "a copy without a certificate" - "$now" nothing
offer "$ours" "$now" "$now"
play "the same version" "$ours" "$now" note
offer "$other" 99.0.0 99.0.0
play "signed by somebody else" "$ours" "$now" both
offer - 99.0.0 99.0.0
play "not signed with a certificate" "$ours" "$now" both
offer "$ours" "$now" 99.0.0
play "an old version that says it is new" "$ours" "$now" both
spoil=1; offer "$ours" 99.0.0 99.0.0; spoil=""
play "changed after signing" "$ours" "$now" both
offer "$ours" 99.0.0 99.0.0; echo more >> "$work/offer/Blood-Map-99.0.0.zip"
play "another file than was promised" "$ours" "$now" both
macos=99.0; offer "$ours" 99.0.0 99.0.0; macos=""
play "a version for a newer macOS" "$ours" "$now" note
for p in $plays; do wait "$p" || true; done
i=0
while [ "$i" -lt "$n" ]; do i=$((i + 1)); cat "$work/$i/said"; done
[ "$(cat "$work"/*/said | grep -c '^ok ')" = "$n" ]
