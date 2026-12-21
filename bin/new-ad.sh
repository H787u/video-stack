#!/usr/bin/env bash
# Copy the starter photo ad (9s, 9:16) into a new folder.
#   bash bin/new-ad.sh <name> [parent-dir]
set -euo pipefail
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$_HERE/../tools/env.sh"
NAME="${1:-}"; PARENT="${2:-$PWD}"
[ -n "$NAME" ] || { echo "usage: bash bin/new-ad.sh <name> [parent-dir]" >&2; exit 1; }
case "$PARENT" in /*) ;; *) PARENT="$PWD/$PARENT" ;; esac
DEST="$PARENT/$NAME"
[ ! -e "$DEST" ] || { echo "error: $DEST already exists" >&2; exit 1; }
SRC="$VIDEO_STACK_DIR/examples/photo-ad-9s"
[ -d "$SRC" ] || { echo "error: example not found: $SRC" >&2; exit 1; }
mkdir -p "$PARENT"
cp -a "$SRC" "$DEST"
rm -rf "$DEST/out" "$DEST/audio" "$DEST/build" "$DEST/captions.json" "$DEST/film/.openfilm" "$DEST/film/assets/fonts"
# make sure placeholder photos + logo exist (install.sh normally creates them)
if [ ! -f "$DEST/film/assets/img/photo1.jpg" ] || [ ! -f "$DEST/assets/logo.png" ]; then
  [ -x "$VIDEO_STACK_DIR/.venvs/ghost/bin/python" ] && "$VIDEO_STACK_DIR/.venvs/ghost/bin/python" "$SRC/make_placeholders.py" "$DEST" >/dev/null 2>&1 || true
fi
cat <<EOF
Created $DEST
Next:
  1. Replace film/assets/img/photo1.jpg, photo2.jpg, photo3.jpg and assets/logo.png (keep the names).
  2. Edit ad.json: voiceover lines, line_offsets (when each line starts), music, sfx, logo, out.
  3. Edit the on-screen copy in film/hook.html, film/feature.html, film/cta.html
     (and film/assets/ad.css for colors; film/assets/ad.js holds the animation helpers).
  4. Build:
       . "$VIDEO_STACK_DIR/tools/env.sh"
       cd "$DEST" && python3 build.py
     Output: out/photo-ad-9s.mp4 (1080x1920, 30 fps, H.264 + AAC).
EOF
