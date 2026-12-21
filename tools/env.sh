# video-stack environment — source this from any shell or script:
#   . /path/to/video-stack/tools/env.sh
# It only touches this shell process: PATH, FONTCONFIG_FILE and (optional)
# LD_LIBRARY_PATH for a local chrome-libs folder.
_VIDEO_STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
export VIDEO_STACK_DIR="$_VIDEO_STACK_DIR"

for _vs_dir in \
  "$VIDEO_STACK_DIR/.venvs/ghost/bin" \
  "$VIDEO_STACK_DIR/.venvs/piper/bin" \
  "$VIDEO_STACK_DIR/tools/bin" \
  "$VIDEO_STACK_DIR/tools/node/bin" \
  "$VIDEO_STACK_DIR/tools/bun/bin" \
  "$VIDEO_STACK_DIR/tools/uv/bin" \
  "$VIDEO_STACK_DIR/tools/uv" \
  "$VIDEO_STACK_DIR/openfilm/node_modules/.bin" \
  "$VIDEO_STACK_DIR/bin"; do
  if [ -d "$_vs_dir" ]; then
    case ":$PATH:" in
      *":$_vs_dir:"*) ;;
      *) PATH="$_vs_dir:$PATH" ;;
    esac
  fi
done
export PATH

if [ -f "$VIDEO_STACK_DIR/tools/fonts/fonts.conf" ]; then
  export FONTCONFIG_FILE="$VIDEO_STACK_DIR/tools/fonts/fonts.conf"
fi

# Optional: local Chrome shared libraries (only present if someone placed them in tools/chrome-libs).
if [ "$(uname -s)" = "Linux" ] && [ -d "$VIDEO_STACK_DIR/tools/chrome-libs/usr/lib/x86_64-linux-gnu" ]; then
  export LD_LIBRARY_PATH="$VIDEO_STACK_DIR/tools/chrome-libs/usr/lib/x86_64-linux-gnu:$VIDEO_STACK_DIR/tools/chrome-libs/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

export PIPER_VOICE="${PIPER_VOICE:-en_US-ryan-high}"
if [ -x "$VIDEO_STACK_DIR/.venvs/ghost/bin/whisper" ]; then
  export WHISPER="${WHISPER:-$VIDEO_STACK_DIR/.venvs/ghost/bin/whisper}"
fi

unset _VIDEO_STACK_DIR _vs_dir
