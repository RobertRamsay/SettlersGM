#!/bin/sh
# Builds the macOS release of SettlersGM: a signed, notarised and stapled
# SettlersGM_V<xyz0>_MacOS_n.app.zip and .dmg, the files itch has always had
# for the Mac.
# Adapted from the Amiga Dev Machine's tools/mac/mac_release.sh.
#
#   sh tools/mac/mac_release.sh
#
# Runs on the Mac, from a Terminal window of the logged-in session (codesign
# and notarytool need the unlocked login keychain). From Windows, use
# tools/mac/mac_release_remote.sh, which does that for you.
#
# Steps: builds a copy of the project with Igor (VM, Mac), signs the app
# (Developer ID, hardened runtime, timestamp), notarises it and staples the
# ticket, then a DMG with an Applications link (signed, notarised, stapled).
# The name comes from option_mac_display_name (SettlersGM_V1250 for
# 1.2.5). Output: ~/gamemakerstudio2/GM_MAC/SettlersGM/RELEASE_<ver>.
#
# Before 1.2.5 the Mac build was signed but not notarised, so Gatekeeper
# turned it away ("Unnotarized Developer ID").
#
# Needs: GameMaker LTS 2026 signed in (its user folder has a licence), the
# Developer ID certificate in the keychain, and notarytool credentials saved
# as a keychain profile (never put the password on the command line):
#   xcrun notarytool store-credentials polytricity-notary --apple-id <id> --team-id 6N9SMK537V

set -e

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RT="${GM_RUNTIME:-/Users/Shared/GameMakerStudio2-LTS2026/Cache/runtimes/runtime-2026.1.1.30}"
GMUSER="${GM_USER:-$(ls -d "$HOME/Library/Application Support/GameMakerStudio2-LTS2026"/*_* 2>/dev/null | grep -v unknownUser | head -1)}"
IDENTITY="${SIGN_ID:-Developer ID Application: Robert Ramsay (6N9SMK537V)}"
PROFILE="${NOTARY_PROFILE:-polytricity-notary}"

VER=$(sed -n -E 's/.*"option_mac_version":"([^"]+)".*/\1/p' "$ROOT/options/mac/options_mac.yy")
APPNAME=$(sed -n -E 's/.*"option_mac_display_name":"([^"]+)".*/\1/p' "$ROOT/options/mac/options_mac.yy")
OUT="${OUT_DIR:-$HOME/gamemakerstudio2/GM_MAC/SettlersGM/RELEASE_$VER}"
BASE="${APPNAME}_MacOS_n"                 # the names itch has always had: SettlersGM_V1250_MacOS_n.dmg / .app.zip

fail() { echo "mac_release: $*" >&2; exit 1; }
step() { echo; echo "==== $*"; }

[ -n "$VER" ] && [ -n "$APPNAME" ] || fail "no option_mac_version / option_mac_display_name in options/mac/options_mac.yy"
[ -x "$RT/bin/igor/osx/x64/Igor" ] || fail "no Igor in $RT (set GM_RUNTIME)"
[ -f "$GMUSER/licence.plist" ] || fail "no GameMaker licence in '$GMUSER' (sign in to GameMaker, or set GM_USER)"
security find-identity -v -p codesigning | grep -q "$IDENTITY" || fail "signing identity not in the keychain: $IDENTITY"
security show-keychain-info login.keychain-db >/dev/null 2>&1 || fail "the login keychain is locked: run this from a Terminal window on the Mac, or from Windows with tools/mac/mac_release_remote.sh"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/sgm_release.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT" "$WORK/tmp" "$WORK/cache" "$WORK/out" "$WORK/gm"

step "build $VER ($APPNAME)"
cp -R "$ROOT" "$WORK/src"
rm -rf "$WORK/src/.git"
# App Oven puts the .app in <output dir>/GM_MAC/<project>; keep it in the work folder
sed -i '' -E "s|\"option_mac_output_dir\":\"[^\"]*\"|\"option_mac_output_dir\":\"$WORK/gm\"|" "$WORK/src/options/mac/options_mac.yy"
# Signing is done below, with the Developer ID: runtime 2026.1's App Oven
# signs with sandbox entitlements and then stops for want of a provisioning
# profile, so it gets no identity or team (as in the Amiga Dev Machine)
sed -i '' -E 's/"option_mac_signing_identity":"[^"]*"/"option_mac_signing_identity":""/; s/"option_mac_team_id":"[^"]*"/"option_mac_team_id":""/' "$WORK/src/options/mac/options_mac.yy"
cd "$WORK"
"$RT/bin/igor/osx/x64/Igor" -j=8 --project="$WORK/src/SettlersGM.yyp" --user="$GMUSER" \
    --runtimePath="$RT" --temp="$WORK/tmp" --cache="$WORK/cache" --of="$WORK/out" --tf="$APPNAME.zip" \
    --runtime=VM -- Mac PackageZip > "$OUT/${APPNAME}_build.log" 2>&1 || true
built=$(find "$WORK/gm" -maxdepth 3 -name "$APPNAME.app" -type d | head -1)
# Unsigned, App Oven ends with "Selected entitlements require explicit Signing
# Identifier" (exit 255) once the .app is complete: judge by the .app itself
if [ -z "$built" ] || [ ! -x "$built/Contents/MacOS/Mac_Runner" ] || [ ! -f "$built/Contents/Resources/game.ios" ]; then
    tail -40 "$OUT/${APPNAME}_build.log"
    fail "the GameMaker build failed (log: $OUT/${APPNAME}_build.log)"
fi
cd "$ROOT"
app="$WORK/$APPNAME.app"
mv "$built" "$app"

step "sign and notarise"
find "$app/Contents" \( -name '*.dylib' -o -name '*.so' \) -type f | while read -r lib; do
    codesign --force --options runtime --timestamp --sign "$IDENTITY" "$lib"
done
codesign --force --options runtime --timestamp --sign "$IDENTITY" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

notarize() {
    xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait > "$WORK/notary.log" 2>&1 || true
    cat "$WORK/notary.log"
    if ! grep -q "status: Accepted" "$WORK/notary.log"; then
        id=$(sed -n -E 's/^ *id: ([0-9a-f-]+).*/\1/p' "$WORK/notary.log" | head -1)
        [ -n "$id" ] && xcrun notarytool log "$id" --keychain-profile "$PROFILE"
        fail "notarisation of $(basename "$1") was not accepted"
    fi
}

ditto -c -k --keepParent "$app" "$WORK/upload.zip"
notarize "$WORK/upload.zip"
xcrun stapler staple "$app"
rm -f "$OUT/$BASE.app.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$OUT/$BASE.app.zip"

step "DMG"
mkdir -p "$WORK/dmg"
ditto "$app" "$WORK/dmg/$APPNAME.app"
ln -s /Applications "$WORK/dmg/Applications"
rm -f "$OUT/$BASE.dmg"
hdiutil create -volname "$APPNAME" -srcfolder "$WORK/dmg" -ov -format UDZO "$OUT/$BASE.dmg"
codesign --force --timestamp --sign "$IDENTITY" "$OUT/$BASE.dmg"
notarize "$OUT/$BASE.dmg"
xcrun stapler staple "$OUT/$BASE.dmg"

step "check"
spctl -a -vv -t exec "$app"
xcrun stapler validate "$app"
spctl -a -vv -t open --context context:primary-signature "$OUT/$BASE.dmg"
xcrun stapler validate "$OUT/$BASE.dmg"

step "Done"
ls -l "$OUT"
