#!/usr/bin/env bash
# Wrap a video with final-wrap: corner logo watermark + burned word-by-word captions.
#   bash bin/captions.sh --in film.mp4 --out final.mp4 \
#        [--words words.json] [--logo logo.png] [--logo-corner top-right] [--logo-opacity 0.85] \
#        [--caption-bottom 410] [--crf 18] [--concurrency 2]
# Defaults: no captions, no logo, no hook, no end card (captions-only wrap).
# Add --hook "Text [lime]" / --cta-title "..." / --cta-text / --price / --url / --logo to enable them.
# Any other flag is passed straight to final-wrap/scripts/wrap.mjs (see: node scripts/wrap.mjs --help).
set -euo pipefail
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$_HERE/../tools/env.sh"
WRAP="$VIDEO_STACK_DIR/final-wrap/scripts/wrap.mjs"
[ -f "$WRAP" ] || { echo "error: final-wrap not found ($WRAP). Run install.sh." >&2; exit 1; }
ARGS=(); HAS_LOGO=0; HAS_HOOK=0; HAS_CTA=0; HAS_WORDS=0
need() { [ $# -ge 2 ] || { echo "error: $1 needs a value" >&2; exit 1; }; }
while [ $# -gt 0 ]; do
  case "$1" in
    --words) need "$@"; ARGS+=(--captions "$2"); HAS_WORDS=1; shift 2 ;;
    --logo) need "$@"; ARGS+=(--logo "$2"); HAS_LOGO=1; shift 2 ;;
    --hook) need "$@"; ARGS+=(--hook "$2"); HAS_HOOK=1; shift 2 ;;
    --cta-title) need "$@"; ARGS+=(--cta-title "$2"); HAS_CTA=1; shift 2 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) ARGS+=("$1"); shift ;;
  esac
done
[ "$HAS_HOOK" = 1 ] || ARGS+=(--no-hook)
[ "$HAS_CTA" = 1 ] || ARGS+=(--no-cta)
[ "$HAS_LOGO" = 1 ] || ARGS+=(--no-logo)
[ "$HAS_WORDS" = 1 ] || echo "note: no --words file — wrapping without burned captions" >&2
exec node "$WRAP" "${ARGS[@]}"
