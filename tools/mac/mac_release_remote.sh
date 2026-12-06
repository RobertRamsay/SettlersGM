#!/usr/bin/env bash
# From Windows (Git Bash): brings the Mac's clone of this repo up to date with the committed
# main branch here, runs tools/mac/mac_release.sh there in a Terminal window of the logged-in
# session (codesign and notarytool need the unlocked login keychain, which plain SSH does not
# have; see mac_terminal_run.sh), and copies the release into the builds folder.
#
#   bash tools/mac/mac_release_remote.sh
#
# Sync: the Mac's ~/SettlersGM_build is a git clone, made from a bundle the first time. Later it
# gets a bundle of the commits it lacks and fast-forwards. Only committed work goes over. If the
# Mac's clone has commits that are not here, or is on another branch, it stops.
# Output: SettlersGM_V<xyz0>_MacOS_n.app.zip and .dmg copied to LOCAL_OUT (default: ../SettlersGM_Builds).
# Settings: MAC_HOST (default: mac), REMOTE_DIR (default: ~/SettlersGM_build), BRANCH (main).
set -eu

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
MAC_HOST="${MAC_HOST:-mac}"
REMOTE_DIR="${REMOTE_DIR:-~/SettlersGM_build}"
BRANCH="${BRANCH:-main}"
LOCAL_OUT="${LOCAL_OUT:-$REPO/../SettlersGM_Builds}"

fail() { echo "mac_release_remote: $*" >&2; exit 1; }
r() { ssh -o BatchMode=yes -o ConnectTimeout=15 "$MAC_HOST" "$@"; }

r true || fail "cannot reach $MAC_HOST over SSH"
[ -z "$(git -C "$REPO" status --porcelain --untracked-files=no)" ] \
    || echo "note: uncommitted changes here are not sent; the Mac builds the committed $BRANCH"

head="$(git -C "$REPO" rev-parse "$BRANCH")"
bundle="$(mktemp)"; trap 'rm -f "$bundle"' EXIT
if ! r "test -d $REMOTE_DIR/.git"; then
    echo "== First run: cloning into $MAC_HOST:$REMOTE_DIR"
    git -C "$REPO" bundle create -q "$bundle" "$BRANCH"
    scp -q "$bundle" "$MAC_HOST:/tmp/sgm_release.bundle"
    r "git clone -q -b $BRANCH /tmp/sgm_release.bundle $REMOTE_DIR && rm -f /tmp/sgm_release.bundle" \
        || fail "git clone on $MAC_HOST failed"
else
    echo "== Updating $MAC_HOST:$REMOTE_DIR to $BRANCH"
    mbranch="$(r "git -C $REMOTE_DIR branch --show-current")"
    [ "$mbranch" = "$BRANCH" ] || fail "$REMOTE_DIR on $MAC_HOST is on branch '$mbranch', not $BRANCH"
    mhead="$(r "git -C $REMOTE_DIR rev-parse HEAD")"
    if [ "$mhead" != "$head" ]; then
        git -C "$REPO" merge-base --is-ancestor "$mhead" "$head" \
            || fail "$REMOTE_DIR on $MAC_HOST is at $mhead, which is not in $BRANCH here: sort it out by hand"
        git -C "$REPO" bundle create -q "$bundle" "$BRANCH" "^$mhead"
        scp -q "$bundle" "$MAC_HOST:/tmp/sgm_release.bundle"
        r "cd $REMOTE_DIR && git pull -q --ff-only /tmp/sgm_release.bundle $BRANCH && rm -f /tmp/sgm_release.bundle" \
            || fail "git pull on $MAC_HOST failed (local changes there in the way?)"
    fi
fi
[ "$(r "git -C $REMOTE_DIR rev-parse HEAD")" = "$head" ] || fail "$MAC_HOST is not at $head after the update"

VER="$(r "sed -n -E 's/.*\"option_mac_version\":\"([^\"]+)\".*/\1/p' $REMOTE_DIR/options/mac/options_mac.yy")"
NAME="$(r "sed -n -E 's/.*\"option_mac_display_name\":\"([^\"]+)\".*/\1/p' $REMOTE_DIR/options/mac/options_mac.yy")"
[ -n "$VER" ] && [ -n "$NAME" ] || fail "no option_mac_version / display name on $MAC_HOST"
OUT="gamemakerstudio2/GM_MAC/SettlersGM/RELEASE_$VER"

echo "== Building $VER on $MAC_HOST"
bash "$REPO/tools/mac/mac_terminal_run.sh" --host "$MAC_HOST" --name sgm_mac_release --timeout 3600 -- \
    "cd $REMOTE_DIR && sh tools/mac/mac_release.sh" \
    || fail "the release on $MAC_HOST failed (log: $MAC_HOST:/tmp/sgm_mac_release.log)"

echo "== Copying ${NAME}_MacOS_n.app.zip and .dmg to $LOCAL_OUT"
mkdir -p "$LOCAL_OUT"
scp -q "$MAC_HOST:$OUT/${NAME}_MacOS_n.app.zip" "$MAC_HOST:$OUT/${NAME}_MacOS_n.dmg" "$LOCAL_OUT/"
ls -l "$LOCAL_OUT/${NAME}_MacOS_n".*
