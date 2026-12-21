---
name: video-stack
description: Installable vertical-video (9:16) production stack for coding agents — openfilm HTML scenes, Remotion final-wrap (logo watermark, hook, CTA end card, burned word-by-word captions), Piper TTS, Whisper word timings, FFmpeg audio mix, ghost-editor, code2video-templates, ai-video-editor-template, plus a one-command 9s photo-ad example. Use when a project needs to make, caption or wrap a short vertical video/ad without publishing anything.
---

# video-stack (AR / EN)

## متى تستعمل الحزمة / When to use it
- عندما يطلب المستخدم إعلان فيديو عمودي (9:16) أو Reels/TikTok/Shorts من صور منتج أو مشاهد HTML.
- عندما تحتاج: تعليق صوتي محلي (Piper)، توقيت كلمات (Whisper)، مزج موسيقى/مؤثرات (FFmpeg + مكتبة ghost-editor)، طبقة نهائية (شعار + خطاف + CTA + ترجمة محروقة عبر final-wrap)، أو مونتاج/قوالب فيديو إضافية.
- لا تستعملها للنشر التلقائي: الحزمة تُنتج ملفات فيديو فقط، ولا تنشر ولا تعدّل أي منشور أو منتج.

## أين تُركّب / Where it lives
- ثبّتها في مجلد المشروع نفسه (مثل `<project>/video-stack/`) أو مرة واحدة في مكان مشترك — كل شيء (node_modules، venv، الأدوات، المكتبة) يبقى داخل مجلد الحزمة، وليس عالميًا.
- لا ترفع إلى git: `node_modules/`, `.venvs/`, `openfilm/`, `ghost-editor/`, `voices/*.onnx`، أي `.env` أو مفاتيح.
- التثبيت (idempotent، بلا مفاتيح API):

```bash
git clone https://github.com/H787u/video-stack.git video-stack && bash video-stack/install.sh
# خيارات: --dir DIR | --skip-heavy | --skip-music | --skip-browsers
. video-stack/tools/env.sh        # في كل تيرمنال أو سكربت: يضبط PATH و VIDEO_STACK_DIR
bash video-stack/bin/stack-doctor.sh
```

## الأوامر الأساسية / Core commands

```bash
# 0) التحقق
bash "$VIDEO_STACK_DIR/bin/stack-doctor.sh"

# 1) صنع إعلان كامل (9 ثوانٍ، 3 صور → TTS → whisper → mix → openfilm → final-wrap)
bash "$VIDEO_STACK_DIR/bin/new-ad.sh" my-ad
# عدّل my-ad/ad.json، my-ad/film/assets/img/photo{1,2,3}.jpg، my-ad/assets/logo.png، نصوص film/*.html
cd my-ad && python3 build.py            # → out/photo-ad-9s.mp4  (خيار: --skip-film لإعادة التغليف فقط)

# 2) TTS محلي (Piper)
bash "$VIDEO_STACK_DIR/bin/tts.sh" --text "Your line here." --out voice.wav --length-scale 0.8
bash "$VIDEO_STACK_DIR/bin/tts.sh" --text-file script.txt --out voice.wav --voice en_US-ryan-high

# 3) توقيت الكلمات (Whisper عبر ghost-editor)
bash "$VIDEO_STACK_DIR/bin/words.sh" voice.wav words.json --model small.en --lang en

# 4) final-wrap: ترجمة محروقة + علامة مائية (شعار اختياري) + خطاف/CTA اختياري
bash "$VIDEO_STACK_DIR/bin/captions.sh" --in film.mp4 --out final.mp4 \
  --words words.json --logo logo.png --logo-corner top-right --logo-opacity 0.85 \
  --caption-bottom 410 --crf 18 --concurrency 2
# مع خطاف وبطاقة نهاية (flags تُمرَّر إلى wrap.mjs):
bash "$VIDEO_STACK_DIR/bin/captions.sh" --in film.mp4 --out final.mp4 --logo logo.png --brand "Your[Brand]" \
  --hook "Stop [scrolling]?" --hook-seconds 2 \
  --cta-title "Get yours\ntoday" --cta-text "One line about the product." \
  --price "$19 · Free shipping" --url shop.example.com/products/thing --cta-seconds 2.6
# أو مباشرة:  node "$VIDEO_STACK_DIR/final-wrap/scripts/wrap.mjs" --help
```

## أدوات إضافية / Extra tools (كلها داخل الحزمة)

```bash
# openfilm: مشاهد HTML/JS (window.film = { duration, ready, frame(t) }) → mp4
cd my-film && openfilm film look 1 && openfilm film render --out ../out/film.mp4 --workers 2

# ghost-editor: 21 نمط مونتاج + تفريغ + مكتبة موسيقى/SFX
bash "$VIDEO_STACK_DIR/ghost-editor/scripts/doctor.sh"
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/transcribe.py" in.mp4 --out words.json --model small.en --lang en

# code2video-templates (Bun)
cd "$VIDEO_STACK_DIR/code2video-templates/agent-video-style-kit" && bun render.ts --help

# ai-video-editor-template (vcut + Remotion) — اختياري/ثقيل
cd "$VIDEO_STACK_DIR/ai-video-editor-template" && uv run --project pipeline vcut --help
```

## مفاتيح ومحاذير / Keys & guardrails
- بلا مفاتيح: Piper، Whisper، FFmpeg، openfilm، final-wrap، code2video تعمل كلها محليًا. `GEMINI_API_KEY` و`ELEVENLABS_API_KEY` اختياريان (B-roll vision / صوت بديل) — متغيرات بيئة أو Secrets فقط، أبدًا داخل المستودع.
- لا تنشر الفيديو تلقائيًا ولا تعدّل أي منشور/منتج إلا إذا طلب المستخدم صراحة.
- التفاصيل الكاملة لكل أداة وخياراتها: `PIPELINE.md` و`README.md`.
