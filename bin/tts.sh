#!/usr/bin/env bash
# Piper TTS -> WAV (22.05 kHz mono s16).  Usage:
#   bash bin/tts.sh --text "Hello world" --out voice.wav [--voice en_US-ryan-high] [--length-scale 0.8] [--sentence-silence 0.03]
#   bash bin/tts.sh --text-file script.txt --out voice.wav
# --length-scale < 1 speaks faster, > 1 slower (default: model default ~1.0).
set -euo pipefail
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$_HERE/../tools/env.sh"
TEXT=""; TEXT_FILE=""; OUT="voice.wav"; VOICE="${PIPER_VOICE:-en_US-ryan-high}"; LS=""; SIL="0.03"
usage() { sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; }
need() { [ $# -ge 2 ] || { echo "error: $1 needs a value" >&2; exit 1; }; }
while [ $# -gt 0 ]; do
  case "$1" in
    --text) need "$@"; TEXT="$2"; shift 2 ;;
    --text-file) need "$@"; TEXT_FILE="$2"; shift 2 ;;
    --out|-o) need "$@"; OUT="$2"; shift 2 ;;
    --voice) need "$@"; VOICE="$2"; shift 2 ;;
    --length-scale) need "$@"; LS="$2"; shift 2 ;;
    --sentence-silence) need "$@"; SIL="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done
if [ -n "$TEXT_FILE" ]; then
  [ -f "$TEXT_FILE" ] || { echo "error: text file not found: $TEXT_FILE" >&2; exit 1; }
  TEXT="$(cat "$TEXT_FILE")"
fi
[ -n "$TEXT" ] || { echo "error: --text or --text-file is required" >&2; usage >&2; exit 1; }

MODEL="$VIDEO_STACK_DIR/voices/$VOICE.onnx"
if [ ! -f "$MODEL" ]; then
  echo "error: voice model not found: $MODEL" >&2
  echo "hint: $PIPER_VOICE is pre-downloaded. For another voice, download <voice>.onnx + <voice>.onnx.json from" >&2
  echo "      https://huggingface.co/rhasspy/piper-voices into $VIDEO_STACK_DIR/voices/ then pass --voice <voice>." >&2
  exit 1
fi
PIPER="$VIDEO_STACK_DIR/.venvs/piper/bin/piper"
[ -x "$PIPER" ] || { echo "error: piper is not installed ($PIPER). Run install.sh." >&2; exit 1; }

mkdir -p "$(dirname "$OUT")"
ARGS=(-m "$MODEL" -f "$OUT" --sentence-silence "$SIL")
[ -n "$LS" ] && ARGS+=(--length-scale "$LS")
LOG="${OUT}.piper.log"
if ! printf '%s\n' "$TEXT" | "$PIPER" "${ARGS[@]}" 2>"$LOG"; then
  echo "error: piper failed" >&2
  tail -5 "$LOG" >&2 || true
  rm -f "$LOG"
  exit 1
fi
grep -iE 'error|traceback|failed' "$LOG" >&2 || true
rm -f "$LOG"
DUR="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT" 2>/dev/null || echo '?')"
echo "✓ $OUT (${DUR}s, voice $VOICE${LS:+, length-scale $LS})"
