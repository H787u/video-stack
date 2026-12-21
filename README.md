# video-stack

حزمة أدوات فيديو عمودي (9:16) قابلة للتركيب بأمر واحد، للوكلاء وللمطوّرين: من كتابة النص إلى إعلان نهائي بترجمة محروقة وشعار وموسيقى ومؤثرات.

An installable vertical-video (9:16) production stack for coding agents: script → TTS → word timings → audio mix → openfilm scenes → Remotion final wrap (watermark, hook, CTA, burned captions). Everything installs inside one folder; nothing is installed globally.

## التثبيت / Install

```bash
git clone https://github.com/H787u/video-stack.git video-stack
bash video-stack/install.sh
```

أو مباشرة في فولدر فارغ (ينزّل المستودع ثم يثبّت):

```bash
curl -fsSL https://raw.githubusercontent.com/H787u/video-stack/main/install.sh | bash -s -- --dir ./video-stack
```

خيارات: `--skip-heavy` (تخطّي ai-video-editor-template)، `--skip-music` (تخطّي مكتبة الموسيقى/المؤثرات)، `--skip-browsers` (تخطّي تنزيل المتصفحات المسبق). السكربت idempotent: يمكن إعادة تشغيله بأمان. لا يطلب ولا يكتب أي مفاتيح API.

After install:

```bash
bash video-stack/bin/stack-doctor.sh     # health check
. video-stack/tools/env.sh               # adds everything to PATH for this shell
cat video-stack/SKILL.md                 # short agent guide (AR/EN)
cat video-stack/PIPELINE.md              # full reference
```

## ما الذي يثبّته `install.sh` (داخل مجلد الحزمة فقط)

| المكوّن | المكان | الغرض |
|---|---|---|
| Node.js ≥ 22.2 (نسخة محلية إن لزم)، Bun، uv | `tools/node`, `tools/bun`, `tools/uv` أو الموجود على النظام | تشغيل الأدوات |
| ffmpeg + ffprobe ثابتان | `tools/bin/` | مزج الصوت، القص، القياس (loudness) |
| openfilm CLI 0.5.8 + مصدره | `openfilm/`, `openfilm-src/` | مشاهد HTML/JS تُرسم إطارًا بإطار (1080×1920، 30fps) |
| final-wrap (Remotion 4.0.551) | `final-wrap/` | علامة مائية/شعار + خطاف + بطاقة CTA + ترجمة كلمة بكلمة + خط Inter |
| ghost-editor + بيئته (whisper، torch CPU، opencv، pillow، google-genai) | `ghost-editor/`, `.venvs/ghost/` | مونتاج سريع بأنماط جاهزة، تفريغ صوتي بتوقيت الكلمات، مكتبة موسيقى/مؤثرات |
| Piper TTS + صوت `en_US-ryan-high` | `.venvs/piper/`, `voices/` | تعليق صوتي محلي بلا مفاتيح |
| code2video-templates | `code2video-templates/` | قوالب فيديو كود (عناوين/ترجمة) عبر Bun |
| ai-video-editor-template | `ai-video-editor-template/` | vcut + Remotion (قص فيديو talking-head؛ الجزء الأثقل) |
| خطوط OFL + إعداد fontconfig | `fonts/`, `tools/fonts/` | Inter (variable)، Barlow Condensed Black، Archivo Black، Bebas Neue — تُنزَّل من Google Fonts |
| متصفحات Playwright/Remotion (مسبقًا إن أمكن) | `~/.cache/ms-playwright`, `final-wrap/node_modules/.remotion` | رندر بدون مفاتيح |

## الاستعمال السريع من مشروع جديد

```bash
. /path/to/video-stack/tools/env.sh     # في كل تيرمنال/سكربت

# 1) ابدأ من الإعلان الجاهز (9 ثوانٍ، 3 صور، 3 مشاهد)
bash "$VIDEO_STACK_DIR/bin/new-ad.sh" my-ad
# عدّل: my-ad/film/assets/img/photo*.jpg و my-ad/assets/logo.png، ثم my-ad/ad.json والنصوص في film/*.html
cd my-ad && python3 build.py            # → out/photo-ad-9s.mp4

# 2) أوامر مستقلة
bash "$VIDEO_STACK_DIR/bin/tts.sh" --text "Stop scrolling. Meet your next upgrade." --out voice.wav --length-scale 0.8
bash "$VIDEO_STACK_DIR/bin/words.sh" voice.wav words.json --model small.en --lang en
bash "$VIDEO_STACK_DIR/bin/captions.sh" --in film.mp4 --out final.mp4 \
  --words words.json --logo logo.png --logo-corner top-right --logo-opacity 0.85
```

تفاصيل كل أداة وخياراتها في [PIPELINE.md](PIPELINE.md)، ودليل قصير للوكلاء في [SKILL.md](SKILL.md).

## المتطلبات والملاحظات

- Linux x86_64/arm64 (المسار المُختبَر)، وmacOS يدعم معظم الخطوات (ملفات ffmpeg/المتصفحات قد تحتاج ضبطًا يدويًا).
- مساحة القرص: ~3–4 GB بدون `ai-video-editor-template`، ~8–10 GB معه (يمكن `--skip-heavy`).
- على Debian/Ubuntu قد تحتاج مكتبات نظام للمتصفح (Chrome Headless): `libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libasound2 libpango-1.0-0 libcairo2`.
- المفاتيح اختيارية ولا تُخزَّن في المستودع: `GEMINI_API_KEY` (فحص/توليد B-roll في ghost-editor) و`ELEVENLABS_API_KEY` (صوت بديل) — تُوضع كمتغيرات بيئة أو في Secrets.
- `final-wrap` يستعمل Remotion: مجاني للأفراد والشركات الصغيرة، والشركات الأكبر تحتاج ترخيص Remotion.

## الرخصة

الكود الموجود في هذا المستودع (install.sh، السكربتات، final-wrap، المثال) تحت MIT — انظر [LICENSE](LICENSE). الأدوات الخارجية التي ينزّلها `install.sh` تحتفظ برخصها الخاصة، والخطوط تحت SIL OFL 1.1 — انظر [fonts/OFL-NOTICE.md](fonts/OFL-NOTICE.md).
