#!/usr/bin/env bash
# video-stack — one-command installer (Linux x86_64/arm64 and macOS, best effort).
# Installs a complete 9:16 video stack into this folder (or --dir DIR):
#   Node.js (>=22.2, local copy if missing), Bun, uv, static ffmpeg/ffprobe,
#   openfilm CLI (+ its source), Remotion final-wrap, ghost-editor (+ Python venv:
#   whisper/torch CPU/opencv/pillow/google-genai, music+SFX library, HyperFrames),
#   code2video-templates, ai-video-editor-template, Piper TTS (+ en_US-ryan-high
#   voice), OFL fonts, example placeholder images, Playwright/Remotion browsers (best effort).
# Idempotent: safe to re-run. Needs network. It never asks for or writes API keys.
#
# Usage:
#   git clone https://github.com/H787u/video-stack.git
#   bash video-stack/install.sh
#
# Options:
#   --dir DIR         install into DIR (fetches the repo there if it is empty/not the repo)
#   --skip-heavy      skip ai-video-editor-template (its venv + Remotion app are the biggest part)
#   --skip-music      skip ghost-editor music/SFX/emoji download
#   --skip-browsers   skip browser pre-download (they are fetched on first render instead)
#   -h, --help        this text
set -Eeuo pipefail

REPO_URL="https://github.com/H787u/video-stack.git"
TARBALL_URL="https://github.com/H787u/video-stack/archive/refs/heads/main.tar.gz"
NODE_VERSION="${NODE_VERSION:-v24.22.1}"
PIPER_VOICE="${PIPER_VOICE:-en_US-ryan-high}"
PIPER_VOICE_URL="https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/ryan/high"
INTER_URL="${INTER_URL:-https://raw.githubusercontent.com/google/fonts/main/ofl/inter/Inter%5Bopsz%2Cwght%5D.ttf}"
BARLOW_URL="https://raw.githubusercontent.com/google/fonts/main/ofl/barlowcondensed/BarlowCondensed-Black.ttf"
ARCHIVO_URL="https://raw.githubusercontent.com/google/fonts/main/ofl/archivoblack/ArchivoBlack-Regular.ttf"
BEBAS_URL="https://raw.githubusercontent.com/google/fonts/main/ofl/bebasneue/BebasNeue-Regular.ttf"
OPENFILM_VERSION="0.5.8"
PIN_OPENFILM="130fb86c01f44073d1cc4164e0d25df9cbb93776"
PIN_GHOST="3f0fd7dd32f78b1d75542fbc7d3ff9e673b5c130"
PIN_C2V="ac74e5f79aadfb2807596c3e17b3cf1b5dbc04e3"
PIN_AIVED="24cd5459c52300528d10d8b052e2802e8d63b525"

SKIP_HEAVY=0
SKIP_MUSIC=0
SKIP_BROWSERS=0
DIR_ARG=""

step() { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ok: %s\n' "$*"; }
warn() { printf '  warn: %s\n' "$*" >&2; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || die "--dir needs a path"; DIR_ARG="$2"; shift 2 ;;
    --dir=*) DIR_ARG="${1#*=}"; shift ;;
    --skip-heavy) SKIP_HEAVY=1; shift ;;
    --skip-music) SKIP_MUSIC=1; shift ;;
    --skip-browsers) SKIP_BROWSERS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -n "$DIR_ARG" ]; then
  STACK_DIR="$DIR_ARG"
elif [ -f "$SCRIPT_DIR/final-wrap/scripts/wrap.mjs" ] && [ -f "$SCRIPT_DIR/bin/stack-doctor.sh" ]; then
  STACK_DIR="$SCRIPT_DIR"
else
  STACK_DIR="$PWD/video-stack"
fi
mkdir -p "$STACK_DIR"
STACK_DIR="$(cd "$STACK_DIR" && pwd)"
SDIR="$STACK_DIR"

if [ ! -f "$SDIR/final-wrap/scripts/wrap.mjs" ]; then
  step "Fetching $REPO_URL into $SDIR"
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 "$TARBALL_URL" -o "$tmp/repo.tar.gz" || die "could not download $TARBALL_URL"
  tar -xzf "$tmp/repo.tar.gz" -C "$tmp"
  cp -a "$tmp"/video-stack-*/. "$SDIR/"
  rm -rf "$tmp"
fi
mkdir -p "$SDIR/tools/bin" "$SDIR/tools/tmp"
printf '\nvideo-stack installer\n  stack folder: %s\n' "$SDIR"

# Local installs take priority over system tools; nothing outside $SDIR is modified.
export PATH="$SDIR/.venvs/ghost/bin:$SDIR/.venvs/piper/bin:$SDIR/tools/bin:$SDIR/tools/node/bin:$SDIR/tools/bun/bin:$SDIR/tools/uv/bin:$SDIR/tools/uv:$SDIR/openfilm/node_modules/.bin:$SDIR/bin:$PATH"
export UV_NO_MODIFY_PATH=1
export BUN_INSTALL="$SDIR/tools/bun"
export BUN_INSTALL_CACHE_DIR="$SDIR/tools/bun/cache"
hash -r 2>/dev/null || true

# ---------------------------------------------------------------- prerequisites
OS="$(uname -s)"
ARCH_RAW="$(uname -m)"
case "$ARCH_RAW" in
  x86_64|amd64) ARCH="x64" ;;
  aarch64|arm64) ARCH="arm64" ;;
  *) ARCH="$ARCH_RAW" ;;
esac
for tool in curl git tar python3; do
  have "$tool" || die "missing required command: $tool (install it first)"
done
if [ "$OS" = "Linux" ]; then
  have xz || die "missing required command: xz (Debian/Ubuntu: sudo apt-get install -y xz-utils)"
fi

# ---------------------------------------------------------------- node / bun / uv
ensure_node() {
  if have node && node -e 'const v=process.versions.node.split(".").map(Number);process.exit(v[0]>22||(v[0]===22&&v[1]>=2)?0:1)' 2>/dev/null; then
    ok "node $(node -v) ($(command -v node))"; return
  fi
  [ "$OS" = "Linux" ] || die "Node.js >= 22.2 is required. Install it first (brew install node or nvm install 22), then re-run."
  step "Node.js $NODE_VERSION -> tools/node"
  local tarball="$SDIR/tools/node-$NODE_VERSION-linux-$ARCH.tar.xz"
  mkdir -p "$SDIR/tools/node"
  curl -fsSL --retry 3 "https://nodejs.org/dist/$NODE_VERSION/node-$NODE_VERSION-linux-$ARCH.tar.xz" -o "$tarball" || die "Node.js download failed"
  tar -xJf "$tarball" -C "$SDIR/tools/node" --strip-components=1
  rm -f "$tarball"
  hash -r 2>/dev/null || true
  have node || die "Node.js install failed"
  ok "node $(node -v) -> tools/node"
}

ensure_bun() {
  if have bun; then ok "bun $(bun --version) ($(command -v bun))"; return; fi
  step "Bun -> tools/bun"
  mkdir -p "$SDIR/tools/bun"
  curl -fsSL --retry 3 https://bun.sh/install | bash >"$SDIR/tools/tmp/bun-install.log" 2>&1 || die "bun install failed (see tools/tmp/bun-install.log)"
  hash -r 2>/dev/null || true
  have bun || die "bun not found after install (see tools/tmp/bun-install.log)"
  ok "bun $(bun --version) -> tools/bun"
}

ensure_uv() {
  if have uv; then ok "uv $(uv --version) ($(command -v uv))"; return; fi
  step "uv -> tools/uv"
  mkdir -p "$SDIR/tools/uv"
  curl -LsSf --retry 3 https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$SDIR/tools/uv" sh >"$SDIR/tools/tmp/uv-install.log" 2>&1 || die "uv install failed (see tools/tmp/uv-install.log)"
  hash -r 2>/dev/null || true
  have uv || die "uv not found after install (see tools/tmp/uv-install.log)"
  ok "uv $(uv --version) -> tools/uv"
}

# ---------------------------------------------------------------- ffmpeg
ensure_ffmpeg() {
  if [ -x "$SDIR/tools/bin/ffmpeg" ] && [ -x "$SDIR/tools/bin/ffprobe" ]; then
    ok "ffmpeg $("$SDIR/tools/bin/ffmpeg" -version 2>/dev/null | head -1 | cut -d' ' -f1-3) ($SDIR/tools/bin)"
    return
  fi
  step "ffmpeg + ffprobe (static build -> tools/bin)"
  mkdir -p "$SDIR/tools/bin"
  local tmp="$SDIR/tools/tmp/ffmpeg"
  rm -rf "$tmp"; mkdir -p "$tmp"
  if [ "$OS" = "Linux" ]; then
    local url=""
    case "$ARCH" in
      x64) url="https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-amd64-static.tar.xz" ;;
      arm64) url="https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-arm64-static.tar.xz" ;;
      *) warn "no known static ffmpeg build for Linux/$ARCH" ;;
    esac
    if [ -n "$url" ] && curl -fsSL --retry 3 "$url" -o "$tmp/ffmpeg.tar.xz"; then
      tar -xJf "$tmp/ffmpeg.tar.xz" -C "$tmp"
      cp "$tmp"/ffmpeg-*-static/ffmpeg "$tmp"/ffmpeg-*-static/ffprobe "$SDIR/tools/bin/"
      chmod +x "$SDIR/tools/bin/ffmpeg" "$SDIR/tools/bin/ffprobe"
    else
      warn "static ffmpeg download failed"
    fi
  elif [ "$OS" = "Darwin" ]; then
    if curl -fsSL --retry 3 "https://evermeet.cx/ffmpeg/getrelease/zip" -o "$tmp/ffmpeg.zip" \
      && curl -fsSL --retry 3 "https://evermeet.cx/ffmpeg/getrelease/ffprobe/zip" -o "$tmp/ffprobe.zip"; then
      unzip -q -o "$tmp/ffmpeg.zip" -d "$tmp" && unzip -q -o "$tmp/ffprobe.zip" -d "$tmp"
      cp "$tmp/ffmpeg" "$tmp/ffprobe" "$SDIR/tools/bin/" && chmod +x "$SDIR/tools/bin/ffmpeg" "$SDIR/tools/bin/ffprobe"
    else
      warn "static ffmpeg download failed"
    fi
  fi
  rm -rf "$tmp"
  if [ -x "$SDIR/tools/bin/ffmpeg" ] && [ -x "$SDIR/tools/bin/ffprobe" ]; then
    ok "ffmpeg $("$SDIR/tools/bin/ffmpeg" -version 2>/dev/null | head -1 | cut -d' ' -f1-3) -> tools/bin"
  elif have ffmpeg && have ffprobe; then
    warn "using system ffmpeg ($(command -v ffmpeg)) — it must include libx264, libvpx and libass"
    ok "ffmpeg (system)"
  else
    die "ffmpeg/ffprobe are not available"
  fi
}

# ---------------------------------------------------------------- git helpers
fetch_repo() {
  local slug="$1" dir="$2" pin="$3"
  if [ -d "$dir/.git" ] && git -C "$dir" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    ok "$(basename "$dir") present @ $(git -C "$dir" rev-parse --short HEAD)"
    return
  fi
  step "Fetching github.com/$slug @ $(printf '%s' "$pin" | cut -c1-7) -> ${dir#"$SDIR"/}"
  rm -rf "$dir"; mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" remote add origin "https://github.com/$slug.git"
  if git -C "$dir" fetch -q --depth 1 origin "$pin" 2>/dev/null && git -C "$dir" checkout -q FETCH_HEAD; then
    ok "$(basename "$dir") @ $(git -C "$dir" rev-parse --short HEAD)"
  else
    warn "pinned commit $(printf '%s' "$pin" | cut -c1-7) not fetchable; using the default branch instead"
    git -C "$dir" fetch -q --depth 1 origin HEAD || die "could not fetch https://github.com/$slug"
    git -C "$dir" checkout -q FETCH_HEAD
    ok "$(basename "$dir") @ $(git -C "$dir" rev-parse --short HEAD) (latest)"
  fi
}

make_venv() {
  local dir="$1"
  [ -x "$dir/bin/python" ] && return 0
  mkdir -p "$dir"
  uv venv "$dir" --python 3.12 >/dev/null 2>&1 || uv venv "$dir" >/dev/null
  [ -x "$dir/bin/python" ] || die "could not create Python venv at $dir"
}

# ---------------------------------------------------------------- fonts
install_fonts() {
  step "Fonts (4 OFL fonts from Google Fonts -> fonts/)"
  mkdir -p "$SDIR/fonts" "$SDIR/final-wrap/public/fonts"
  local missing=0 spec name url f
  for spec in \
    "InterVariable.ttf|$INTER_URL" \
    "BarlowCondensed-Black.ttf|$BARLOW_URL" \
    "ArchivoBlack-Regular.ttf|$ARCHIVO_URL" \
    "BebasNeue-Regular.ttf|$BEBAS_URL"; do
    name="${spec%%|*}"; url="${spec#*|}"
    f="$SDIR/fonts/$name"
    if [ ! -s "$f" ]; then
      if curl -fsSL --retry 3 "$url" -o "$f.part"; then
        mv "$f.part" "$f"
      else
        rm -f "$f.part"; missing=$((missing + 1)); warn "font download failed: $name"
      fi
    fi
  done
  if [ -s "$SDIR/fonts/InterVariable.ttf" ] && [ ! -s "$SDIR/final-wrap/public/fonts/InterVariable.ttf" ]; then
    cp -f "$SDIR/fonts/InterVariable.ttf" "$SDIR/final-wrap/public/fonts/InterVariable.ttf"
  fi
  if [ "$missing" = 0 ]; then
    ok "fonts: InterVariable + BarlowCondensed-Black + ArchivoBlack-Regular + BebasNeue-Regular -> fonts/"
  else
    warn "$missing font file(s) missing in fonts/ (needed by final-wrap and the example ad)"
  fi
  if [ "$OS" = "Linux" ]; then
    mkdir -p "$SDIR/tools/fonts/cache"
    cat > "$SDIR/tools/fonts/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <dir>$SDIR/fonts</dir>
  <dir>/usr/share/fonts</dir>
  <dir>/usr/local/share/fonts</dir>
  <cachedir>$SDIR/tools/fonts/cache</cachedir>
</fontconfig>
EOF
  fi
}

# ---------------------------------------------------------------- python venvs: piper + ghost
install_python_tools() {
  step "Piper TTS (venv .venvs/piper) + voice $PIPER_VOICE"
  make_venv "$SDIR/.venvs/piper"
  if [ ! -x "$SDIR/.venvs/piper/bin/piper" ]; then
    uv pip install -q --python "$SDIR/.venvs/piper/bin/python" piper-tts || die "piper-tts install failed"
  fi
  ok "piper $("$SDIR/.venvs/piper/bin/piper" -V 2>&1 | head -1)"
  mkdir -p "$SDIR/voices"
  local ext f
  for ext in onnx onnx.json; do
    f="$SDIR/voices/$PIPER_VOICE.$ext"
    if [ ! -s "$f" ]; then
      printf '  ... downloading %s.%s\n' "$PIPER_VOICE" "$ext"
      curl -fsSL --retry 3 "$PIPER_VOICE_URL/$PIPER_VOICE.$ext" -o "$f.part" || die "voice download failed: $PIPER_VOICE.$ext"
      mv "$f.part" "$f"
    fi
  done
  ok "voice $PIPER_VOICE -> voices/ ($(du -h "$SDIR/voices/$PIPER_VOICE.onnx" | cut -f1))"

  step "ghost-editor Python runtime (venv .venvs/ghost: whisper, torch CPU, opencv, pillow, google-genai)"
  make_venv "$SDIR/.venvs/ghost"
  local py="$SDIR/.venvs/ghost/bin/python"
  if [ ! -x "$SDIR/.venvs/ghost/bin/whisper" ]; then
    uv pip install -q --python "$py" torch --index-url https://download.pytorch.org/whl/cpu 2>/dev/null \
      || uv pip install -q --python "$py" torch
    uv pip install -q --python "$py" openai-whisper numpy opencv-python-headless pillow google-genai || die "ghost Python deps failed"
  fi
  "$py" -c 'import whisper, torch, numpy, cv2, PIL, google.genai' 2>/dev/null || die "ghost Python deps are incomplete"
  ok "whisper $(WHISPER="$SDIR/.venvs/ghost/bin/whisper" "$SDIR/.venvs/ghost/bin/whisper" --help >/dev/null 2>&1 && echo 'CLI ok') + torch $("$py" -c 'import torch;print(torch.__version__)')"
}

# ---------------------------------------------------------------- example ad placeholders
install_example_assets() {
  step "Example ad placeholder images -> examples/photo-ad-9s/"
  local py="$SDIR/.venvs/ghost/bin/python" gen="$SDIR/examples/photo-ad-9s/make_placeholders.py"
  if [ -x "$py" ] && [ -f "$gen" ]; then
    local out=""
    if out="$("$py" "$gen" "$SDIR/examples/photo-ad-9s" 2>&1)"; then
      ok "$out"
    else
      warn "placeholder generation failed: $(printf '%s' "$out" | tail -1)"
    fi
  else
    warn "skipped (ghost venv or make_placeholders.py missing)"
  fi
}

# ---------------------------------------------------------------- openfilm
install_openfilm() {
  step "openfilm CLI $OPENFILM_VERSION -> openfilm/"
  mkdir -p "$SDIR/openfilm"
  cat > "$SDIR/openfilm/package.json" <<JSON
{
  "name": "video-stack-openfilm",
  "private": true,
  "type": "module",
  "dependencies": {
    "openfilm": "$OPENFILM_VERSION"
  }
}
JSON
  if [ ! -x "$SDIR/openfilm/node_modules/.bin/openfilm" ]; then
    (cd "$SDIR/openfilm" && npm install --no-audit --no-fund --loglevel=error >/dev/null) || die "openfilm npm install failed"
  fi
  ok "openfilm $(cd "$SDIR/openfilm" && node_modules/.bin/openfilm --version 2>/dev/null)"
  fetch_repo "openfilm/openfilm" "$SDIR/openfilm-src" "$PIN_OPENFILM"
}

# ---------------------------------------------------------------- final-wrap
install_final_wrap() {
  step "final-wrap (Remotion final wrapping layer) -> final-wrap/"
  if [ ! -x "$SDIR/final-wrap/node_modules/.bin/remotion" ]; then
    (cd "$SDIR/final-wrap" && npm install --no-audit --no-fund --loglevel=error >/dev/null) || die "final-wrap npm install failed"
  fi
  [ -s "$SDIR/final-wrap/public/fonts/InterVariable.ttf" ] || die "final-wrap/public/fonts/InterVariable.ttf is missing (Inter font download failed)"
  (cd "$SDIR/final-wrap" && node_modules/.bin/tsc --noEmit) || die "final-wrap typecheck failed"
  ok "final-wrap: remotion $(node -p "require('$SDIR/final-wrap/node_modules/remotion/package.json').version") + tsc clean"
}

# ---------------------------------------------------------------- ghost-editor
install_ghost_editor() {
  fetch_repo "kurbaitaev/ghost-editor" "$SDIR/ghost-editor" "$PIN_GHOST"
  if [ "$SKIP_MUSIC" = 0 ]; then
    step "ghost-editor library (music + Mixkit SFX + emoji; licensed sources only)"
    if "$SDIR/.venvs/ghost/bin/python" "$SDIR/ghost-editor/scripts/library_restore.py" --licensed-only >"$SDIR/tools/tmp/library_restore.log" 2>&1; then
      ok "library: $(ls "$SDIR/ghost-editor/library/music"/*.mp3 2>/dev/null | wc -l | tr -d ' ') music, $(ls "$SDIR/ghost-editor/library/sfx"/*.wav 2>/dev/null | wc -l | tr -d ' ') sfx"
    else
      warn "library restore failed (log: tools/tmp/library_restore.log); music/SFX are optional for final-wrap"
    fi
  fi
  step "HyperFrames (ghost-editor renders with npx hyperframes)"
  local hfv="0.8.159"
  [ -f "$SDIR/ghost-editor/scripts/HF_VERSION" ] && hfv="$(tr -d '[:space:]' < "$SDIR/ghost-editor/scripts/HF_VERSION")"
  if (cd "$SDIR/ghost-editor" && npx -y "hyperframes@$hfv" --version >/dev/null 2>&1); then
    ok "hyperframes@$hfv cached (npx)"
  else
    warn "hyperframes@$hfv pre-fetch failed; ghost-editor will fetch it on first build"
  fi
}

# ---------------------------------------------------------------- code2video
install_code2video() {
  fetch_repo "vargHQ/code2video-templates" "$SDIR/code2video-templates" "$PIN_C2V"
  step "code2video-templates JS deps (bun)"
  # Only agent-video-style-kit is installed: the upstream root package.json lists an "sdk"
  # workspace that is not in the repository, so `bun install` at the root fails upstream.
  if [ -f "$SDIR/code2video-templates/agent-video-style-kit/package.json" ] && [ ! -d "$SDIR/code2video-templates/agent-video-style-kit/node_modules" ]; then
    (cd "$SDIR/code2video-templates/agent-video-style-kit" && bun install >"$SDIR/tools/tmp/bun-c2v-kit.log" 2>&1) || warn "bun install (agent-video-style-kit) failed (see tools/tmp/bun-c2v-kit.log)"
  fi
  [ -d "$SDIR/code2video-templates/agent-video-style-kit/node_modules" ] && ok "code2video-templates ready (agent-video-style-kit)" || die "code2video-templates deps missing"
}

# ---------------------------------------------------------------- ai-video-editor
install_ai_video_editor() {
  if [ "$SKIP_HEAVY" = 1 ]; then
    step "ai-video-editor-template: skipped (--skip-heavy)"
    return
  fi
  step "ai-video-editor-template (heavy: whisperx venv + Remotion app; skip with --skip-heavy)"
  fetch_repo "danbuica/ai-video-editor-template" "$SDIR/ai-video-editor-template" "$PIN_AIVED"
  if [ ! -x "$SDIR/ai-video-editor-template/pipeline/.venv/bin/vcut" ]; then
    (cd "$SDIR/ai-video-editor-template" && UV_TORCH_BACKEND=cpu uv run --project pipeline vcut setup >"$SDIR/tools/tmp/vcut-setup.log" 2>&1) \
      || die "vcut setup failed (see tools/tmp/vcut-setup.log)"
  fi
  if [ ! -d "$SDIR/ai-video-editor-template/remotion/node_modules" ]; then
    (cd "$SDIR/ai-video-editor-template" && npm --prefix remotion install --no-audit --no-fund --loglevel=error >/dev/null) \
      || warn "ai-video-editor-template remotion npm install failed"
  fi
  ok "ai-video-editor-template: vcut ready ($(cd "$SDIR/ai-video-editor-template" && pipeline/.venv/bin/vcut --help 2>&1 | head -1 | cut -c1-48))"
}

# ---------------------------------------------------------------- browsers
warm_browsers() {
  if [ "$SKIP_BROWSERS" = 1 ]; then
    step "Browsers: skipped (--skip-browsers)"
    return
  fi
  step "Browsers (Remotion Chrome Headless Shell + Playwright Chromium for openfilm)"
  if (cd "$SDIR/final-wrap" && npx remotion browser ensure >"$SDIR/tools/tmp/remotion-browser.log" 2>&1); then
    ok "Remotion browser ready"
  else
    warn "Remotion browser pre-download failed; it is retried on the first render (log: tools/tmp/remotion-browser.log)"
  fi
  if [ -f "$SDIR/openfilm/node_modules/playwright-core/cli.js" ] \
    && (cd "$SDIR/openfilm" && node node_modules/playwright-core/cli.js install chromium >"$SDIR/tools/tmp/playwright-browser.log" 2>&1); then
    ok "Playwright Chromium ready"
  else
    warn "Playwright Chromium pre-download failed; openfilm retries on first render (log: tools/tmp/playwright-browser.log)"
  fi
}

# ---------------------------------------------------------------- run
ensure_node
ensure_bun
ensure_uv
ensure_ffmpeg
install_fonts
install_python_tools
install_example_assets
install_openfilm
install_final_wrap
install_ghost_editor
install_code2video
install_ai_video_editor
warm_browsers

chmod +x "$SDIR/install.sh" "$SDIR/bin/"*.sh "$SDIR/examples/photo-ad-9s/"*.py 2>/dev/null || true

step "Health check (bin/stack-doctor.sh)"
bash "$SDIR/bin/stack-doctor.sh" || true

cat <<EOF

Install finished. Next:
  . "$SDIR/tools/env.sh"                 # load PATH / env in this shell
  bash "$SDIR/bin/new-ad.sh" my-ad       # copy the example ad
  cd my-ad && python3 build.py           # edit ad.json + film/*.html + photos first
  less "$SDIR/SKILL.md"; less "$SDIR/PIPELINE.md"
EOF
