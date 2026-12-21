#!/usr/bin/env bash
# Health check for the installed video-stack.
#   bash bin/stack-doctor.sh
# Exit code 0 when every core component is present.
set -u
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
. "$_HERE/tools/env.sh"
S="$VIDEO_STACK_DIR"
ok=0; miss=0; opt=0
row()  { printf '  %-7s %-22s %s\n' "$1" "$2" "$3"; }
pass() { row "[ok]" "$1" "$2"; ok=$((ok+1)); }
fail() { row "[MISS]" "$1" "$2"; miss=$((miss+1)); }
note() { row "[--]" "$1" "$2"; opt=$((opt+1)); }
has()  { command -v "$1" >/dev/null 2>&1; }

echo "video-stack doctor — $S"
echo "base tools"
if has ffmpeg; then
  pass ffmpeg "$(ffmpeg -version 2>/dev/null | head -1 | cut -d' ' -f1-3) ($(command -v ffmpeg))"
  if ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libx264; then
    pass "ffmpeg codecs" "libx264$(ffmpeg -hide_banner -filters 2>/dev/null | grep -q ' ass ' && echo ' + libass')"
  else
    fail "ffmpeg codecs" "ffmpeg lacks libx264 (use the static build from install.sh)"
  fi
else
  fail ffmpeg "not found (run install.sh)"
fi
has ffprobe && pass ffprobe "$(command -v ffprobe)" || fail ffprobe "not found"
has node && pass node "$(node -v) ($(command -v node))" || fail node "missing (needs >= 22.2)"
has npm && pass npm "$(npm -v)" || fail npm "missing (comes with Node.js)"
has bun && pass bun "$(bun --version)" || fail bun "missing (code2video-templates)"
has uv && pass uv "$(uv --version | cut -d' ' -f1-2)" || fail uv "missing"
has python3 && pass python3 "$(python3 --version 2>&1 | cut -d' ' -f1-2) ($(command -v python3))" || fail python3 "missing"

echo "packages"
if has openfilm; then pass openfilm "$(openfilm --version 2>/dev/null || echo present)"; else fail openfilm "missing (openfilm/ — run install.sh)"; fi
if [ -x "$S/final-wrap/node_modules/.bin/remotion" ]; then
  pass final-wrap "remotion $(grep -m1 '"version"' "$S/final-wrap/node_modules/remotion/package.json" 2>/dev/null | cut -d'"' -f4)"
else
  fail final-wrap "final-wrap/node_modules missing (cd final-wrap && npm ci)"
fi
if [ -s "$S/final-wrap/public/fonts/InterVariable.ttf" ]; then
  pass "final-wrap font" "InterVariable.ttf"
else
  fail "final-wrap font" "final-wrap/public/fonts/InterVariable.ttf missing (run install.sh)"
fi
if [ -x "$S/.venvs/piper/bin/piper" ]; then
  pass piper "$("$S/.venvs/piper/bin/piper" -V 2>&1 | head -1)"
else
  fail piper ".venvs/piper missing (run install.sh)"
fi
if [ -s "$S/voices/$PIPER_VOICE.onnx" ]; then
  pass "piper voice" "$PIPER_VOICE ($(du -h "$S/voices/$PIPER_VOICE.onnx" | cut -f1))"
else
  fail "piper voice" "voices/$PIPER_VOICE.onnx missing (run install.sh)"
fi
if [ -f "$S/ghost-editor/scripts/transcribe.py" ]; then
  pass ghost-editor "repo @ $(git -C "$S/ghost-editor" rev-parse --short HEAD 2>/dev/null || echo '?')"
  if has whisper; then
    pass whisper "$(command -v whisper)"
  else
    fail whisper ".venvs/ghost/bin/whisper missing"
  fi
  if "$S/.venvs/ghost/bin/python" -c 'import torch, numpy, cv2, PIL, google.genai' 2>/dev/null; then
    pass "ghost python" "torch $("$S/.venvs/ghost/bin/python" -c 'import torch;print(torch.__version__)') + numpy/opencv/pillow/genai"
  else
    fail "ghost python" "libs missing in .venvs/ghost (run install.sh)"
  fi
  nm="$(ls "$S/ghost-editor/library/music"/*.mp3 2>/dev/null | wc -l | tr -d ' ')"
  ns="$(ls "$S/ghost-editor/library/sfx"/*.wav 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$nm" -gt 0 ] && [ "$ns" -gt 0 ]; then
    pass "ghost library" "$nm music, $ns sfx"
  else
    note "ghost library" "music/SFX empty (optional; run: .venvs/ghost/bin/python ghost-editor/scripts/library_restore.py --licensed-only)"
  fi
else
  fail ghost-editor "ghost-editor/ missing (run install.sh)"
fi
if [ -d "$S/code2video-templates/agent-video-style-kit/node_modules" ]; then
  pass code2video "agent-video-style-kit @ $(git -C "$S/code2video-templates" rev-parse --short HEAD 2>/dev/null || echo '?')"
else
  fail code2video "code2video-templates/ not installed (run install.sh)"
fi
if [ -d "$S/ai-video-editor-template" ]; then
  if [ -x "$S/ai-video-editor-template/pipeline/.venv/bin/vcut" ] && [ -d "$S/ai-video-editor-template/remotion/node_modules" ]; then
    pass ai-video-editor "vcut + remotion @ $(git -C "$S/ai-video-editor-template" rev-parse --short HEAD 2>/dev/null || echo '?')"
  else
    note ai-video-editor "repo present, deps incomplete (re-run install.sh without --skip-heavy)"
  fi
else
  note ai-video-editor "not installed (optional; skipped with --skip-heavy)"
fi

echo "fonts & browsers"
nf=0
for _f in InterVariable.ttf BarlowCondensed-Black.ttf ArchivoBlack-Regular.ttf BebasNeue-Regular.ttf; do [ -s "$S/fonts/$_f" ] && nf=$((nf + 1)); done
if [ "$nf" -eq 4 ]; then
  pass fonts "4 TTF: InterVariable, BarlowCondensed-Black, ArchivoBlack-Regular, BebasNeue-Regular"
else
  fail fonts "only $nf/4 fonts in fonts/ (run install.sh)"
fi
rb="$(ls -d "$S/final-wrap/node_modules/.remotion/chrome-headless-shell"/* 2>/dev/null | head -1)"
if [ -n "$rb" ]; then pass "remotion browser" "downloaded"; else note "remotion browser" "not pre-downloaded (auto on first render)"; fi
pb="$(ls -d "${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"/chromium* 2>/dev/null | head -1)"
if [ -n "$pb" ]; then pass "playwright chromium" "$pb"; else note "playwright chromium" "not pre-downloaded (openfilm fetches it on first render)"; fi

echo
echo "summary: $ok ok · $miss missing · $opt optional/notes"
[ "$miss" -eq 0 ]
