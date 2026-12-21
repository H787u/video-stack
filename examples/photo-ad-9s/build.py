#!/usr/bin/env python3
"""One-command 9:16 photo ad builder.

  Piper voice -> Whisper word timings (ghost-editor) -> FFmpeg audio mix
  (music + SFX from the ghost-editor library) -> openfilm film render ->
  final-wrap (Remotion: corner watermark + burned word-by-word captions).

Usage:
  . /path/to/video-stack/tools/env.sh
  python3 build.py [--skip-film]

Reads ad.json in this folder. Outputs: audio/, build/, captions.json, out/<name>.mp4.
Only the Python standard library is used here; all heavy lifting is done by the
installed tools (piper, whisper, ffmpeg, node/openfilm, node/final-wrap).
"""
import argparse
import array
import json
import math
import os
import re
import shutil
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def find_stack():
    env = os.environ.get("VIDEO_STACK_DIR")
    if env and (Path(env) / "final-wrap" / "scripts" / "wrap.mjs").exists():
        return Path(env)
    if ROOT.parent.name == "examples" and len(ROOT.parents) > 1:
        guess = ROOT.parents[1]
        if (guess / "final-wrap" / "scripts" / "wrap.mjs").exists():
            return guess
    sys.exit("error: video-stack not found. Run:  . /path/to/video-stack/tools/env.sh   then retry.")


STACK = find_stack()

# Make the builder work even if tools/env.sh was not sourced (PATH + env only).
_extra = [
    STACK / ".venvs/piper/bin",
    STACK / ".venvs/ghost/bin",
    STACK / "tools/bin",
    STACK / "openfilm/node_modules/.bin",
    STACK / "bin",
]
os.environ["PATH"] = ":".join(str(p) for p in _extra) + ":" + os.environ.get("PATH", "")
os.environ.setdefault("WHISPER", str(STACK / ".venvs/ghost/bin/whisper"))
if (STACK / "tools/fonts/fonts.conf").exists():
    os.environ.setdefault("FONTCONFIG_FILE", str(STACK / "tools/fonts/fonts.conf"))

FFMPEG = shutil.which("ffmpeg") or str(STACK / "tools/bin/ffmpeg")
FFPROBE = shutil.which("ffprobe") or str(STACK / "tools/bin/ffprobe")
NODE = shutil.which("node") or "node"
PIPER = STACK / ".venvs/piper/bin/piper"


def run(cmd, cwd=None, capture=True):
    r = subprocess.run(
        [str(c) for c in cmd],
        cwd=str(cwd) if cwd else None,
        capture_output=capture,
        text=True,
    )
    if r.returncode != 0:
        err = ((r.stderr or "") + (r.stdout or ""))[-1500:] if capture else ""
        sys.exit(f"command failed (exit {r.returncode}): {' '.join(str(c) for c in cmd)}\n{err}")
    return r


def write_json(path, data):
    Path(path).write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


# ----------------------------------------------------------------- audio helpers
def read_wav_mono(path):
    with wave.open(str(path), "rb") as w:
        p = w.getparams()
        a = array.array("h")
        a.frombytes(w.readframes(w.getnframes()))
    if p.nchannels > 1:
        a = a[:: p.nchannels]
    return p.framerate, a


def write_wav_mono(path, rate, samples):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(samples.tobytes())


def trim_pcm(a, rate, thr=300, pad_s=0.03):
    first = next((i for i, v in enumerate(a) if abs(v) > thr), 0)
    last = next((i for i in range(len(a) - 1, -1, -1) if abs(a[i]) > thr), len(a) - 1)
    pad = int(rate * pad_s)
    return a[max(0, first - pad): min(len(a), last + pad)]


def ebur128(path):
    r = subprocess.run(
        [FFMPEG, "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True,
    )
    txt = r.stderr
    tail = txt[txt.rfind("Summary:"):] if "Summary:" in txt else txt
    def grab(pat):
        m = re.search(pat, tail)
        return float(m.group(1)) if m else None
    return {"I": grab(r"I:\s+(-?[\d.]+) LUFS"), "TP": grab(r"Peak:\s+(-?[\d.]+) dBFS"), "LRA": grab(r"LRA:\s+(-?[\d.]+) LU")}


def sfx_info(path):
    sr, a = read_wav_mono(path)
    n = len(a)
    peak_abs = max(abs(v) for v in a) or 1
    win = max(1, n // 200)
    env = [max(abs(v) for v in a[i:i + win]) for i in range(0, n, win)]
    pk = env.index(max(env))
    return {
        "dur": n / sr,
        "peak_t": round((pk + 0.5) * win / sr, 3),
        "peak_db": round(20 * math.log10(peak_abs / 32768.0), 2),
    }


def probe(path):
    r = run([FFPROBE, "-v", "error", "-show_entries",
             "stream=codec_type,codec_name,width,height,r_frame_rate,sample_rate,channels:format=duration,size",
             "-of", "json", path])
    return json.loads(r.stdout)


# ----------------------------------------------------------------- 1) voice
def stage_voice(ad):
    print("\n== 1/5 voice (Piper TTS)")
    audio = ROOT / "audio"
    lines_dir, stems = audio / "lines", audio / "stems"
    lines_dir.mkdir(parents=True, exist_ok=True)
    stems.mkdir(parents=True, exist_ok=True)
    voice = ad.get("voice", "en_US-ryan-high")
    model = STACK / "voices" / f"{voice}.onnx"
    if not model.exists():
        sys.exit(f"voice model missing: {model} (run install.sh, or add another Piper voice)")
    if not PIPER.exists():
        sys.exit(f"piper not installed: {PIPER} (run install.sh)")
    ls = str(ad.get("length_scale", 0.8))
    total = float(ad["duration"])
    gap_min = float(ad.get("min_gap", 0.15))
    tail_min = float(ad.get("tail_min", 0.15))
    lines = ad["lines"]
    offsets = ad.get("line_offsets") or [float(ad.get("lead", 0.12)) + i * (total / len(lines)) for i in range(len(lines))]

    clips = []
    for i, text in enumerate(lines, 1):
        raw = lines_dir / f"L{i}-raw.wav"
        r = subprocess.run(
            [str(PIPER), "-m", str(model), "-f", str(raw), "--length-scale", ls, "--sentence-silence", "0.03"],
            input=text.encode(), stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
        )
        if r.returncode != 0:
            sys.exit("piper failed: " + r.stderr.decode("utf-8", "ignore")[-400:])
        rate, a = read_wav_mono(raw)
        a = trim_pcm(a, rate)
        write_wav_mono(lines_dir / f"L{i}-trim.wav", rate, a)
        clips.append({"i": i, "text": text, "rate": rate, "pcm": a, "dur": len(a) / rate})
        print(f"  L{i}: {len(a) / rate:.2f}s  {text}")

    rate = clips[0]["rate"]
    timeline, prev_end = [], 0.0
    for c, off in zip(clips, offsets):
        start = max(float(off), prev_end + gap_min) if prev_end > 0 else max(0.0, float(off))
        end = start + c["dur"]
        timeline.append({"line": c["i"], "text": c["text"], "start": round(start, 3), "end": round(end, 3)})
        prev_end = end
    speech_end = round(timeline[-1]["end"], 3)
    limit = total - tail_min
    if speech_end > limit:
        sys.exit(
            f"voice is too long: speech ends at {speech_end:.2f}s, film is {total}s (limit {limit:.2f}s).\n"
            f"Lower \"length_scale\" in ad.json (now {ls}), shorten the lines, or move line_offsets earlier."
        )

    sil = lambda s: bytes(int(round(rate * s)) * 2)
    pcm = bytearray(sil(timeline[0]["start"])) if timeline else bytearray()
    cursor = timeline[0]["start"] if timeline else 0.0
    for c, ln in zip(clips, timeline):
        if ln["start"] > cursor:
            pcm += sil(ln["start"] - cursor)
        pcm += c["pcm"].tobytes()
        cursor = ln["start"] + c["dur"]
    total_bytes = int(round(total * rate)) * 2
    if len(pcm) < total_bytes:
        pcm += bytes(total_bytes - len(pcm))
    else:
        pcm = pcm[:total_bytes]
    raw_out = audio / "voice_raw.wav"
    with wave.open(str(raw_out), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(pcm))

    voice_wav = stems / "voice.wav"
    run([FFMPEG, "-y", "-v", "error", "-i", raw_out,
         "-af", "loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000", "-ac", "2", "-ar", "48000", voice_wav])
    write_json(audio / "timing.json", {
        "voice": voice, "length_scale": ls, "duration": total, "speech_end": speech_end, "lines": timeline,
    })
    print(f"  speech ends at {speech_end:.2f}s / {total:.2f}s  ->  {voice_wav.relative_to(ROOT)}")


# ----------------------------------------------------------------- 2) words
def _toks(word):
    return [t for t in re.split(r"-+", word.replace("—", "-").replace("–", "-")) if t]


def _norm(tok):
    return re.sub(r"[^a-z0-9']", "", tok.lower())


def stage_words(ad):
    print("\n== 2/5 word timings (Whisper via ghost-editor)")
    audio = ROOT / "audio"
    timing = json.loads((audio / "timing.json").read_text())
    tr = STACK / "ghost-editor/scripts/transcribe.py"
    if not tr.exists():
        sys.exit(f"ghost-editor is not installed ({tr} missing). Run install.sh.")
    wj = audio / "words.whisper.json"
    model = ad.get("whisper_model", "base.en")
    lang = ad.get("lang", "en")
    print(f"  whisper model {model} (first run downloads it into ~/.cache/whisper)...")
    run([sys.executable, tr, audio / "stems/voice.wav", "--out", wj, "--model", model, "--lang", lang])
    raw = json.loads(wj.read_text())
    whisper = [
        {"w": w["word"].strip(), "s": float(w["start"]), "e": float(w["end"])}
        for seg in raw.get("segments", [])
        for w in (seg.get("words") or [])
    ]

    out = []
    for li, (line, ln) in enumerate(zip(ad["lines"], timing["lines"]), 1):
        disp = line.split()
        sel = [w for w in whisper if w["s"] >= ln["start"] - 0.30 and w["s"] < ln["end"] + 0.08]
        pos, ok, spans = 0, True, []
        for dw in disp:
            first = last = None
            for pt in _toks(dw):
                if pos >= len(sel) or _norm(sel[pos]["w"]) != _norm(pt):
                    ok = False
                    break
                if first is None:
                    first = sel[pos]["s"]
                last = sel[pos]["e"]
                pos += 1
            if not ok:
                break
            spans.append([dw, first, last])
        if ok and pos != len(sel):
            ok = False
        if not ok:
            print(f"  line {li}: whisper text differs -> proportional timing inside the line")
            weights = [(dw, max(1, len(_norm(dw)))) for dw in disp]
            tot = sum(w for _, w in weights)
            cur, spans = ln["start"], []
            for dw, wt in weights:
                d = (ln["end"] - ln["start"]) * wt / tot
                spans.append([dw, round(cur, 3), round(cur + d, 3)])
                cur += d
        else:
            print(f"  line {li}: {len(spans)} words matched")
        out.extend({"w": dw, "s": round(s, 3), "e": round(e, 3)} for dw, s, e in spans)

    for i in range(1, len(out)):
        if out[i]["s"] < out[i - 1]["e"] - 0.02:
            out[i]["s"] = round(out[i - 1]["e"], 3)
        if out[i]["e"] <= out[i]["s"]:
            out[i]["e"] = round(out[i]["s"] + 0.12, 3)

    write_json(audio / "words.json", out)
    (ROOT / "captions.json").write_text(json.dumps(out, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"  {len(out)} caption words -> captions.json")


# ----------------------------------------------------------------- 3) mix
def stage_mix(ad):
    print("\n== 3/5 audio mix (FFmpeg: voice + music bed + SFX)")
    audio = ROOT / "audio"
    stems = audio / "stems"
    voice = stems / "voice.wav"
    dur = float(ad["duration"])
    v = ebur128(voice)
    inputs = ["-i", str(voice)]
    filters = []
    labels = ["[0:a]"]
    n_in = 1
    report = {"voice": v, "music": None, "sfx": []}

    music_name = ad.get("music")
    if music_name:
        mpath = Path(music_name)
        if not mpath.is_absolute():
            base = STACK / "ghost-editor/library/music"
            mpath = base / (music_name if music_name.endswith(".mp3") else music_name + ".mp3")
        if mpath.exists():
            ss = float(ad.get("music_ss", 0.0))
            raw_bed, bed = stems / "music_raw.wav", stems / "music_bed.wav"
            fade_out = max(0.0, dur - 1.1)
            run([FFMPEG, "-y", "-v", "error", "-ss", str(ss), "-t", str(dur), "-i", str(mpath),
                 "-af", f"afade=t=in:st=0:d=0.25,afade=t=out:st={fade_out:.2f}:d=1.1,aresample=48000",
                 "-ac", "2", "-ar", "48000", "-c:a", "pcm_s16le", raw_bed])
            m0 = ebur128(raw_bed)
            under = float(ad.get("music_under_voice_db", 18.0))
            gain = round((v["I"] - under) - m0["I"], 2)
            run([FFMPEG, "-y", "-v", "error", "-i", raw_bed, "-af", f"volume={gain}dB", "-c:a", "pcm_s16le", bed])
            m = ebur128(bed)
            inputs += ["-i", str(bed)]
            labels.append(f"[{n_in}:a]")
            n_in += 1
            report["music"] = {"file": str(mpath), "slice_start": ss, "raw_lufs": m0["I"], "gain_db": gain,
                               "bed_lufs": m["I"], "under_voice_db": under}
            print(f"  music: {mpath.name} from {ss}s, gain {gain:+.2f} dB -> {m['I']} LUFS ({under} dB under voice)")
        else:
            print(f"  music: {music_name} not found in ghost-editor/library/music (skipped)")
            report["music"] = "missing"

    sfx_dir = STACK / "ghost-editor/library/sfx"
    s_idx = 0
    for ev in ad.get("sfx") or []:
        hit, name, peak_db = float(ev[0]), str(ev[1]), float(ev[2])
        path = sfx_dir / (name if name.endswith(".wav") else name + ".wav")
        if not path.exists():
            print(f"  sfx: {name} not found (skipped; run ghost-editor/scripts/library_restore.py --licensed-only)")
            continue
        info = sfx_info(path)
        start = max(0.0, hit - info["peak_t"])
        gain = round(peak_db - info["peak_db"], 2)
        delay = int(round(start * 1000))
        inputs += ["-i", str(path)]
        filters.append(
            f"[{n_in}:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,"
            f"volume={gain}dB,adelay={delay}|{delay}[s{s_idx}]"
        )
        labels.append(f"[s{s_idx}]")
        n_in += 1
        s_idx += 1
        report["sfx"].append({"hit": hit, "name": name, "start": round(start, 3), "gain_db": gain})

    mix = audio / "mix.wav"
    if len(labels) == 1:
        run([FFMPEG, "-y", "-v", "error", "-i", voice, "-t", str(dur), "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", mix])
    else:
        graph = ";".join(filters) + (
            f";{''.join(labels)}amix=inputs={len(labels)}:normalize=0:dropout_transition=0,"
            f"atrim=0:{dur},alimiter=limit=0.89:attack=5:release=80:level=disabled,aresample=48000[mix]"
        )
        run([FFMPEG, "-y", "-v", "error", *inputs, "-filter_complex", graph, "-map", "[mix]",
             "-t", str(dur), "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", mix])
    fm = ebur128(mix)
    report["mix"] = fm
    report["sfx_count"] = s_idx
    write_json(audio / "mix-report.json", report)
    print(f"  mix: {fm['I']} LUFS, true peak {fm['TP']} dBTP, {s_idx} sfx -> {mix.relative_to(ROOT)}")


# ----------------------------------------------------------------- 4) film
def stage_film(ad, skip=False):
    print("\n== 4/5 film render (openfilm: 3 scenes, 1080x1920, 30 fps)")
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    film_mp4 = build / "film.mp4"

    src_fonts = STACK / "fonts"
    dst_fonts = ROOT / "film/assets/fonts"
    dst_fonts.mkdir(parents=True, exist_ok=True)
    for name in ("InterVariable.ttf", "BarlowCondensed-Black.ttf", "ArchivoBlack-Regular.ttf", "BebasNeue-Regular.ttf"):
        src = src_fonts / name
        if not src.exists():
            sys.exit(f"font missing: {src} (run install.sh)")
        if not (dst_fonts / name).exists():
            shutil.copy2(src, dst_fonts / name)

    logo = ROOT / ad.get("logo", "assets/logo.png")
    if logo.exists():
        dst_logo = ROOT / "film/assets/img/logo.png"
        if not dst_logo.exists() or dst_logo.stat().st_mtime < logo.stat().st_mtime:
            shutil.copy2(logo, dst_logo)

    if skip and film_mp4.exists():
        print(f"  reusing {film_mp4.relative_to(ROOT)} (--skip-film)")
        return film_mp4

    openfilm = STACK / "openfilm/node_modules/.bin/openfilm"
    if not openfilm.exists():
        sys.exit(f"openfilm is not installed ({openfilm} missing). Run install.sh.")
    print("  rendering with openfilm (first run downloads the browser)...")
    run([openfilm, "film", "render", "--out", film_mp4, "--workers", "2"], cwd=ROOT / "film", capture=False)
    info = probe(film_mp4)
    dur = float(info["format"]["duration"])
    print(f"  film: {dur:.2f}s -> {film_mp4.relative_to(ROOT)}")
    if abs(dur - float(ad["duration"])) > 0.05:
        print(f"  warn: film is {dur:.2f}s but ad.json duration is {ad['duration']}s (scenes vs duration mismatch)")
    return film_mp4


# ----------------------------------------------------------------- 5) wrap
def stage_wrap(ad, film_mp4):
    print("\n== 5/5 final wrap (Remotion final-wrap: watermark + burned captions)")
    build = ROOT / "build"
    out = ROOT / ad.get("out", f"out/{ad.get('name', 'ad')}.mp4")
    out.parent.mkdir(parents=True, exist_ok=True)
    muxed = build / "film-audio.mp4"
    run([FFMPEG, "-y", "-v", "error", "-i", film_mp4, "-i", ROOT / "audio/mix.wav",
         "-map", "0:v:0", "-map", "1:a:0", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
         "-shortest", "-movflags", "+faststart", muxed])

    wrap = STACK / "final-wrap/scripts/wrap.mjs"
    cmd = [
        NODE, wrap, "--in", muxed, "--out", out, "--no-hook", "--no-cta",
        "--captions", ROOT / "captions.json",
        "--caption-bottom", str(ad.get("caption_bottom", 410)),
        "--crf", str(ad.get("crf", 18)),
        "--concurrency", str(ad.get("concurrency", 2)),
    ]
    logo = ROOT / ad.get("logo", "assets/logo.png")
    if logo.exists():
        cmd += ["--logo", logo, "--logo-corner", ad.get("logo_corner", "top-right"),
                "--logo-opacity", str(ad.get("logo_opacity", 0.85))]
        if str(ad.get("brand", "")).strip():
            cmd += ["--brand", ad["brand"]]
    else:
        cmd += ["--no-logo"]
    print("  rendering with Remotion (first run downloads Chrome Headless Shell)...")
    run(cmd, cwd=STACK / "final-wrap")

    info = probe(out)
    loud = ebur128(out)
    streams = {s["codec_type"]: s for s in info.get("streams", [])}
    rep = {
        "output": str(out.relative_to(ROOT)),
        "duration_s": round(float(info["format"]["duration"]), 3),
        "size_mb": round(int(info["format"]["size"]) / 1048576, 2),
        "video": {k: streams.get("video", {}).get(k) for k in ("codec_name", "width", "height", "r_frame_rate")},
        "audio": {k: streams.get("audio", {}).get(k) for k in ("codec_name", "sample_rate", "channels")},
        "loudness": loud,
    }
    write_json(out.parent / "report.json", rep)
    print(
        f"\ndone: {out.relative_to(ROOT)}\n"
        f"  {rep['video']['width']}x{rep['video']['height']} {rep['video']['r_frame_rate']} fps "
        f"{rep['video']['codec_name']} + {rep['audio']['codec_name']} {rep['audio']['sample_rate']} Hz, "
        f"{rep['duration_s']}s, {rep['size_mb']} MB, {loud['I']} LUFS / {loud['TP']} dBTP"
    )


def main():
    ap = argparse.ArgumentParser(description="Build the 9:16 photo ad defined in ad.json")
    ap.add_argument("--skip-film", action="store_true", help="reuse build/film.mp4 from a previous openfilm render")
    args = ap.parse_args()
    ad = json.loads((ROOT / "ad.json").read_text(encoding="utf-8"))
    print(f"ad: {ad.get('name', 'ad')}  ({ad['duration']}s, {len(ad['lines'])} voice lines)  stack: {STACK}")
    stage_voice(ad)
    stage_words(ad)
    stage_mix(ad)
    film_mp4 = stage_film(ad, skip=args.skip_film)
    stage_wrap(ad, film_mp4)


if __name__ == "__main__":
    main()
