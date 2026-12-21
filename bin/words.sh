#!/usr/bin/env bash
# Whisper word-level timestamps (via ghost-editor/scripts/transcribe.py).
#   bash bin/words.sh <audio-or-video> <out.json> [--model small.en] [--lang en]
# Output JSON: { segments: [ { words: [ { word, start, end }, ... ] } ] }.
# First run downloads the Whisper model into ~/.cache/whisper (base.en ~140 MB, small.en ~460 MB).
set -euo pipefail
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$_HERE/../tools/env.sh"
usage() { sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; }
[ $# -ge 2 ] || { usage >&2; exit 1; }
IN="$1"; OUT="$2"; shift 2
MODEL="small.en"; LANG_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --model) [ $# -ge 2 ] || { echo "error: --model needs a value" >&2; exit 1; }; MODEL="$2"; shift 2 ;;
    --lang) [ $# -ge 2 ] || { echo "error: --lang needs a value" >&2; exit 1; }; LANG_ARGS=(--lang "$2"); shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done
[ -f "$IN" ] || { echo "error: input not found: $IN" >&2; exit 1; }
TR="$VIDEO_STACK_DIR/ghost-editor/scripts/transcribe.py"
[ -f "$TR" ] || { echo "error: ghost-editor is not installed ($TR missing). Run install.sh." >&2; exit 1; }
[ -x "$VIDEO_STACK_DIR/.venvs/ghost/bin/whisper" ] || { echo "error: whisper is not installed. Run install.sh." >&2; exit 1; }
mkdir -p "$(dirname "$OUT")"
export WHISPER="${WHISPER:-$VIDEO_STACK_DIR/.venvs/ghost/bin/whisper}"
python3 "$TR" "$IN" --out "$OUT" --model "$MODEL" "${LANG_ARGS[@]}"
echo "✓ words -> $OUT"
