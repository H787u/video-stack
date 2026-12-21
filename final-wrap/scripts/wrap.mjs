#!/usr/bin/env node
// Final wrapping layer (Remotion FinalWrap): corner logo watermark, optional hook in the
// first seconds, optional CTA end card, and burned word-by-word captions. Works on any
// 9:16 video (1080x1920 is the design size; other ratios are covered/scaled).
//
//   node scripts/wrap.mjs --in clip.mp4 --out clip-final.mp4 \
//     --logo logo.png --logo-corner top-right --logo-opacity 0.85 \
//     --captions words.json --caption-bottom 410
//
//   node scripts/wrap.mjs --in raw.mp4 --out wrapped.mp4 --logo logo.png --brand "Your[Brand]" \
//     --hook "Stop [scrolling]?" --cta-title "Get yours\ntoday" --cta-text "One line about the product." \
//     --price "$19 · Free shipping" --url shop.example.com/products/thing --cta-seconds 2.6
//
// Flags: --in FILE (required)  --out FILE  --logo FILE  --brand TEXT ("[x]" = lime)
//        --hook TEXT ("[x]" = lime, "" or --no-hook = off)  --hook-seconds 2
//        --cta-title TEXT  --cta-text TEXT  --price TEXT  --url TEXT  --cta-seconds 2.6
//        --cta-footer TEXT ("" hides "Link in bio · Tap to shop")
//        --logo-corner top-right|top-left  --logo-opacity 0.85
//        --captions words.json  --caption-bottom 410
//        --no-logo  --no-hook  --no-cta  --crf 18  --concurrency 2
import { spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, extname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, "..");
const STACK = resolve(ROOT, "..");
const PUBLIC = join(ROOT, "public");
const BIN = (name) => join(ROOT, "node_modules", ".bin", name);

const DEFAULTS = {
  brand: "",
  hook: "",
  hookSeconds: 2,
  ctaTitle: "",
  ctaText: "",
  price: "",
  url: "",
  ctaSeconds: 2.6,
  ctaFooter: "Link in bio · Tap to shop",
  logoCorner: "top-right",
  logoOpacity: 0.85,
  captionBottom: 410,
  crf: "18",
  concurrency: "2",
};

function help() {
  console.log(`Usage: node scripts/wrap.mjs --in <video> [--out <mp4>] [options]

  --in FILE            source video (required)
  --out FILE           output mp4 (default: <in>-final.mp4)
  --logo FILE          logo image for the watermark / end card (no logo when omitted)
  --brand TEXT         brand word next to the logo; "[part]" paints that part lime
  --logo-corner X      top-right (default: static watermark all video) | top-left (animated badge)
  --logo-opacity N     constant opacity of the top-right watermark (default 0.85; 1 = solid)
  --hook TEXT          pill overlay for the first --hook-seconds; "[word]" = lime; "" = off (default off)
  --hook-seconds N     hook duration in seconds (default 2)
  --cta-title TEXT     end-card title (use \\n for a line break); "" hides the end card (default off)
  --cta-text TEXT      end-card line under the title
  --price TEXT         lime price pill
  --url TEXT           end-card URL (domain on top, path below)
  --cta-footer TEXT    small line at the bottom of the end card (default "Link in bio · Tap to shop")
  --cta-seconds N      end-card duration in seconds (default 2.6)
  --captions FILE      word-level captions JSON [{w, s, e}] burned in the lower-middle third
  --caption-bottom N   px from the bottom edge to the caption block (default 410)
  --no-hook / --no-cta / --no-logo   turn a layer off
  --crf N              x264 quality (default 18)
  --concurrency N      Remotion render tabs (default 2)`);
}

const argv = process.argv.slice(2);
const flags = {};
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a === "--help" || a === "-h") {
    help();
    process.exit(0);
  }
  if (a === "--no-hook") flags.hook = "";
  else if (a === "--no-cta") flags["cta-title"] = "";
  else if (a === "--no-logo") flags.noLogo = true;
  else if (a.startsWith("--")) {
    const key = a.slice(2);
    const val = argv[i + 1];
    if (val === undefined || val.startsWith("--")) {
      console.error(`Missing value for ${a}`);
      process.exit(1);
    }
    flags[key] = val;
    i++;
  } else {
    console.error(`Unknown argument: ${a}`);
    process.exit(1);
  }
}

if (!flags.in) {
  help();
  console.error("\nError: --in is required.");
  process.exit(1);
}

const input = resolve(flags.in);
if (!existsSync(input)) {
  console.error(`Input not found: ${input}`);
  process.exit(1);
}

const localFfprobe = join(STACK, "tools/bin/ffprobe");
const ffprobe = process.env.FFPROBE || (existsSync(localFfprobe) ? localFfprobe : "ffprobe");
const probe = spawnSync(
  ffprobe,
  ["-v", "error", "-show_entries", "stream=codec_type,width,height:format=duration", "-of", "json", input],
  { encoding: "utf8" },
);
if (probe.status !== 0) {
  console.error(`ffprobe failed: ${probe.stderr || probe.error}`);
  process.exit(1);
}
const info = JSON.parse(probe.stdout);
const duration = Number(info.format?.duration);
if (!Number.isFinite(duration) || duration <= 0) {
  console.error("Could not read the video duration.");
  process.exit(1);
}

mkdirSync(PUBLIC, { recursive: true });
const ext = extname(input).toLowerCase() || ".mp4";
const srcName = `source${ext}`;
copyFileSync(input, join(PUBLIC, srcName));

let useLogo = false;
if (!flags.noLogo && flags.logo) {
  const logoPath = resolve(flags.logo);
  if (existsSync(logoPath)) {
    copyFileSync(logoPath, join(PUBLIC, "logo.png"));
    useLogo = true;
  } else {
    console.warn(`! Logo not found (${logoPath}); rendering without logo.`);
  }
}

const text = (flag, fallback) => (flags[flag] !== undefined ? flags[flag] : fallback);
const num = (flag, fallback) => {
  const v = Number(flags[flag] ?? fallback);
  return Number.isFinite(v) && v > 0 ? v : fallback;
};
let captions = [];
if (flags.captions) {
  const capPath = resolve(flags.captions);
  if (!existsSync(capPath)) {
    console.error(`Captions file not found: ${capPath}`);
    process.exit(1);
  }
  captions = JSON.parse(readFileSync(capPath, "utf8"));
  if (!Array.isArray(captions)) {
    console.error("Captions file must hold a JSON array of {w, s, e}.");
    process.exit(1);
  }
}
const clamp01 = (v) => {
  const n = Number(v);
  return Number.isFinite(n) ? Math.min(1, Math.max(0, n)) : 1;
};
const props = {
  videoSrc: srcName,
  durationInSeconds: duration,
  logo: "logo.png",
  brand: text("brand", DEFAULTS.brand),
  hook: text("hook", DEFAULTS.hook),
  hookSeconds: num("hook-seconds", DEFAULTS.hookSeconds),
  ctaTitle: text("cta-title", DEFAULTS.ctaTitle),
  ctaText: text("cta-text", DEFAULTS.ctaText),
  price: text("price", DEFAULTS.price),
  url: text("url", DEFAULTS.url),
  ctaSeconds: num("cta-seconds", DEFAULTS.ctaSeconds),
  ctaFooter: text("cta-footer", DEFAULTS.ctaFooter),
  showLogo: useLogo,
  logoCorner: flags["logo-corner"] === "top-left" ? "top-left" : "top-right",
  logoOpacity: clamp01(text("logo-opacity", DEFAULTS.logoOpacity)),
  captions,
  captionBottom: num("caption-bottom", DEFAULTS.captionBottom),
};

const out = flags.out
  ? resolve(flags.out)
  : join(dirname(input), `${input.slice(0, input.length - extname(input).length)}-final.mp4`);
mkdirSync(dirname(out), { recursive: true });

const args = [
  BIN("remotion"),
  "render",
  "src/index.ts",
  "FinalWrap",
  out,
  `--props=${JSON.stringify(props)}`,
  "--codec=h264",
  `--crf=${flags.crf ?? DEFAULTS.crf}`,
  `--concurrency=${flags.concurrency ?? DEFAULTS.concurrency}`,
  "--overwrite",
];
if (process.env.REMOTION_BROWSER_EXECUTABLE) {
  args.push(`--browser-executable=${process.env.REMOTION_BROWSER_EXECUTABLE}`);
}

console.log(
  `FinalWrap: ${duration.toFixed(2)}s source · logo=${props.showLogo ? props.logoCorner + (props.logoCorner === "top-right" ? " @" + props.logoOpacity : "") : "off"} · hook=${props.hook ? props.hookSeconds + "s" : "off"} · cta=${props.ctaTitle ? props.ctaSeconds + "s" : "off"} · captions=${props.captions.length}`,
);
const r = spawnSync(args[0], args.slice(1), { stdio: "inherit", cwd: ROOT });
if (r.status !== 0) {
  console.error(`Render failed (exit ${r.status}).`);
  process.exit(r.status ?? 1);
}
console.log(`✓ ${out}`);
