#!/usr/bin/env bash
# From Windows (Git Bash): brings the Linux box's clone of this repo up to date with the
# committed main branch here, runs tools/linux/build_linux.sh there over SSH, and copies the
# zip into the builds folder.
#
#   bash tools/linux/linux_release_remote.sh
#
# Sync as tools/mac/mac_release_remote.sh: a clone made from a git bundle the first time,
# fast-forwarded from bundles after that. Only committed work goes over.
# Output: SettlersGM_V<xyz0>_linux.zip copied to LOCAL_OUT (default: ../SettlersGM_Builds).
# Settings: LINUX_HOST (default: linux), REMOTE_DIR (default: ~/SettlersGM_build), BRANCH (main).
set -eu

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
HOST="${LINUX_HOST:-linux}"
REMOTE_DIR="${REMOTE_DIR:-~/SettlersGM_build}"
BRANCH="${BRANCH:-main}"
LOCAL_OUT="${LOCAL_OUT:-$REPO/../SettlersGM_Builds}"

fail() { echo "linux_release_remote: $*" >&2; exit 1; }
r() { ssh -o BatchMode=yes -o ConnectTimeout=15 "$HOST" "$@"; }

r true || fail "cannot reach $HOST over SSH"
[ -z "$(git -C "$REPO" status --porcelain --untracked-files=no)" ] \
    || echo "note: uncommitted changes here are not sent; $HOST builds the committed $BRANCH"

head="$(git -C "$REPO" rev-parse "$BRANCH")"
bundle="$(mktemp)"; trap 'rm -f "$bundle"' EXIT
if ! r "test -d $REMOTE_DIR/.git"; then
    echo "== First run: cloning into $HOST:$REMOTE_DIR"
    git -C "$REPO" bundle create -q "$bundle" "$BRANCH"
    scp -q "$bundle" "$HOST:/tmp/sgm_release.bundle"
    r "git clone -q -b $BRANCH /tmp/sgm_release.bundle $REMOTE_DIR && rm -f /tmp/sgm_release.bundle" \
        || fail "git clone on $HOST failed"
else
    echo "== Updating $HOST:$REMOTE_DIR to $BRANCH"
    mbranch="$(r "git -C $REMOTE_DIR branch --show-current")"
    [ "$mbranch" = "$BRANCH" ] || fail "$REMOTE_DIR on $HOST is on branch '$mbranch', not $BRANCH"
    mhead="$(r "git -C $REMOTE_DIR rev-parse HEAD")"
    if [ "$mhead" != "$head" ]; then
        git -C "$REPO" merge-base --is-ancestor "$mhead" "$head" \
            || fail "$REMOTE_DIR on $HOST is at $mhead, which is not in $BRANCH here: sort it out by hand"
        git -C "$REPO" bundle create -q "$bundle" "$BRANCH" "^$mhead"
        scp -q "$bundle" "$HOST:/tmp/sgm_release.bundle"
        r "cd $REMOTE_DIR && git pull -q --ff-only /tmp/sgm_release.bundle $BRANCH && rm -f /tmp/sgm_release.bundle" \
            || fail "git pull on $HOST failed (local changes there in the way?)"
    fi
fi
[ "$(r "git -C $REMOTE_DIR rev-parse HEAD")" = "$head" ] || fail "$HOST is not at $head after the update"

echo "== Building on $HOST"
r "cd $REMOTE_DIR && bash tools/linux/build_linux.sh" || fail "the Linux build on $HOST failed"

echo "== Copying the zip to $LOCAL_OUT"
mkdir -p "$LOCAL_OUT"
zip="$(r "ls -t $REMOTE_DIR/release/SettlersGM_V*_linux.zip | head -1")"
scp -q "$HOST:$zip" "$LOCAL_OUT/"
ls -l "$LOCAL_OUT/$(basename "$zip")"
