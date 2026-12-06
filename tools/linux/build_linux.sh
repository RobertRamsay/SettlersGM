#!/usr/bin/env bash
# Builds SettlersGM for Linux (x86_64) with GameMaker LTS 2026 Igor (VM),
# the way the Amiga Dev Machine's tools/linux/build_linux.sh does. Runs on
# Linux (an Ubuntu machine, VM or WSL):
#
#   bash tools/linux/build_linux.sh
#
# From Windows, tools/linux/linux_release_remote.sh syncs the Linux box's
# clone, runs this there over SSH and copies the zip back.
#
# Output: release/SettlersGM_V<xyz0>_linux.zip (the executable, assets and a
# START-HERE.txt). The name follows the Windows and Mac files: V1250 for 1.2.5.
#
# Needs python3, zip, ffmpeg, the GameMaker runtime with its Linux modules
# (GM_RUNTIME) and a GameMaker user folder holding licence.plist (GM_USER).
set -eu

[ "$(uname -s)" = Linux ] || { echo "This script runs on Linux (or in WSL / an Ubuntu VM)." >&2; exit 1; }

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RT="${GM_RUNTIME:-$(ls -d "$HOME/.local/share/GameMakerStudio2-LTS2026/Cache/runtimes/runtime-"* /opt/GameMakerStudio2-LTS2026/Cache/runtimes/runtime-* 2>/dev/null | sort | tail -1 || true)}"
GMUSER="${GM_USER:-$(ls -d "$HOME/.config/GameMakerStudio2-LTS2026"/*_* 2>/dev/null | grep -v unknownUser | head -1 || true)}"
IGOR="$RT/bin/igor/linux/x64/Igor"

VER="$(sed -n -E 's/.*"option_linux_version":"([0-9.]+)".*/\1/p' "$ROOT/options/linux/options_linux.yy")"
VER="${VER%.0}"
TAG="V$(printf '%s' "$VER" | tr -d .)0"          # 1.2.5 -> V1250, as the Windows and Mac names
OUT="${OUT_DIR:-$ROOT/release}"
BASE="SettlersGM_${TAG}_linux"

fail() { echo "build_linux: $*" >&2; exit 1; }
step() { echo; echo "==== $*"; }

[ -x "$IGOR" ] || fail "no Linux Igor at $IGOR (set GM_RUNTIME)"
[ -f "$GMUSER/licence.plist" ] || fail "no licence.plist in '$GMUSER' (set GM_USER)"
[ -n "$VER" ] || fail "no option_linux_version in options/linux/options_linux.yy"
# Igor converts the sounds with the system's ffmpeg on Linux (the Windows
# runtime brings its own). Without it, it hangs at "Converting snd_..." for ever.
command -v ffprobe >/dev/null 2>&1 && command -v ffmpeg >/dev/null 2>&1 \
    || fail "ffmpeg is required (sudo apt install ffmpeg)"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/sgm_linux.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT" "$WORK/src" "$WORK/tmp" "$WORK/cache" "$WORK/out"

step "copy project ($VER)"
for f in SettlersGM.yyp SettlersGM.resource_order datafiles objects options rooms scripts sounds sprites; do
    [ -e "$ROOT/$f" ] && cp -R "$ROOT/$f" "$WORK/src/"
done

step "Igor Linux Package"
RAW="$WORK/raw.zip"
LOG="$OUT/build_linux.log"
"$IGOR" -j=4 \
    --project="$WORK/src/SettlersGM.yyp" \
    --config=Default \
    --user="$GMUSER" \
    --runtimePath="$RT" \
    --temp="$WORK/tmp" \
    --cache="$WORK/cache" \
    --of="$WORK/out" \
    --tf="$RAW" \
    --runtime=VM \
    -- Linux Package > "$LOG" 2>&1 || true

if [ ! -f "$RAW" ]; then
    tail -60 "$LOG"
    fail "Linux build failed (log: $LOG)"
fi

step "stage package ($BASE.zip)"
STAGE="$WORK/pkg"
mkdir -p "$STAGE"
python3 -c '
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    for info in z.infolist():
        target = z.extract(info, sys.argv[2])
        mode = info.external_attr >> 16
        if mode:
            os.chmod(target, mode)
' "$RAW" "$STAGE"

BIN="$(find "$STAGE" -maxdepth 1 -type f -name 'SettlersGM' | head -1)"
[ -n "$BIN" ] || BIN="$(find "$STAGE" -maxdepth 1 -type f -perm -u+x ! -name '*.so' | head -1)"
[ -n "$BIN" ] || { ls -la "$STAGE"; fail "no executable in the package"; }
chmod +x "$BIN"

cat > "$STAGE/START-HERE.txt" <<EOF
SettlersGM $VER - Linux edition (x86_64)

Extract the whole ZIP into a folder and run ./$(basename "$BIN").

It needs a 64-bit Linux desktop with OpenGL, OpenAL (libopenal1) and
PulseAudio (libpulse0); most desktops have them already.

Saves and settings are kept in ~/.config (the SettlersGM folder).

Polytricity Ltd - https://polytricity.itch.io/settlers-gm
EOF

rm -f "$OUT/$BASE.zip"
(cd "$STAGE" && zip -qr -9 "$OUT/$BASE.zip" .)

step "Done"
ls -lh "$OUT/$BASE.zip"
