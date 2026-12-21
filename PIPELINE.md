# video-stack — خط إنتاج الفيديو الموحّد (PIPELINE)

حزمة واحدة قابلة للتركيب في أي مشروع. كل الأدوات وبيئاتها تعيش داخل مجلد الحزمة (`VIDEO_STACK_DIR`). لا نشر تلقائي، ولا تعديل على أي منشور أو منتج، ولا مفاتيح API داخل المستودع.

```
openfilm (مشاهد HTML/JS)
   + Piper TTS (تعليق صوتي)  +  Whisper (توقيت الكلمات)  +  FFmpeg (مزج موسيقى/مؤثرات من مكتبة ghost-editor)
        → final-wrap / Remotion (علامة مائية + خطاف + بطاقة CTA + ترجمة كلمة بكلمة)
```

## 1) التثبيت والتحقق

```bash
git clone https://github.com/H787u/video-stack.git video-stack && bash video-stack/install.sh
# أو في فولدر فارغ تمامًا:
curl -fsSL https://raw.githubusercontent.com/H787u/video-stack/main/install.sh | bash -s -- --dir ./video-stack
```

- `install.sh` idempotent: يعيد تشغيل نفسه بأمان ويكمل ما ينقص.
- خيارات: `--dir DIR`، `--skip-heavy` (تخطّي `ai-video-editor-template`)، `--skip-music` (تخطّي مكتبة ghost-editor)، `--skip-browsers` (تخطّي تنزيل المتصفحات المسبق).
- لا يعدّل شيئًا خارج مجلد الحزمة (سوى ذاكرة التنزيلات: `~/.cache/uv`, `~/.cache/ms-playwright`, `~/.cache/whisper`, `~/.npm`).
- بعد التثبيت:
  ```bash
  bash video-stack/bin/stack-doctor.sh     # فحص شامل: [ok] / [MISS] / [--] اختياري
  . video-stack/tools/env.sh               # إلزامي في كل شيل/سكربت
  ```
- `. tools/env.sh` يضبط: `VIDEO_STACK_DIR`، و`PATH` (`.venvs/ghost/bin`، `.venvs/piper/bin`، `tools/bin`، `tools/node|bun|uv`، `openfilm/node_modules/.bin`، `bin`)، و`FONTCONFIG_FILE=tools/fonts/fonts.conf`، و`WHISPER`، و`PIPER_VOICE` (افتراضي `en_US-ryan-high`).

## 2) هيكل المجلد بعد التثبيت

| المسار | المحتوى | في git؟ |
|---|---|---|
| `install.sh`, `bin/`, `tools/env.sh` | المثبّت وسكربتات المساعدة والبيئة | نعم |
| `final-wrap/` | طبقة Remotion للتغليف النهائي (`wrap.mjs`, `src/`) | نعم (عدا `node_modules`, `.remotion`, `public/source*`, `public/logo.png`, خط Inter) |
| `examples/photo-ad-9s/` | إعلان صور جاهز 9s مع `build.py` + `make_placeholders.py` | نعم (عدا الصور المؤقتة و`audio/`, `build/`, `out/`, `captions.json`, `film/assets/fonts/`) |
| `fonts/` | 4 خطوط TTF ينزّلها `install.sh` من Google Fonts: `InterVariable.ttf`, `BarlowCondensed-Black.ttf`, `ArchivoBlack-Regular.ttf`, `BebasNeue-Regular.ttf` | `OFL-NOTICE.md` فقط |
| `openfilm/` | مشروع npm فيه `openfilm@0.5.8` (`node_modules/.bin/openfilm`) | لا |
| `openfilm-src/` | مصدر openfilm (مرجع + مهاراته: `openfilm skill film`) عند commit `130fb86` | لا |
| `ghost-editor/` | ghost-editor عند commit `3f0fd7d` + `library/` (موسيقى/SFX/emoji من مصادرها المرخّصة) | لا |
| `code2video-templates/` | قوالب code2video عند `ac74e5f` + `node_modules` | لا |
| `ai-video-editor-template/` | عند `24cd545`: `pipeline/.venv` (vcut/whisperx) + `remotion/node_modules` | لا |
| `.venvs/piper/` | Piper TTS 1.9.2 | لا |
| `.venvs/ghost/` | Python: openai-whisper، torch (CPU)، numpy، opencv-headless، pillow، google-genai | لا |
| `voices/` | `en_US-ryan-high.onnx` + `.json` | لا |
| `tools/bin/` | ffmpeg + ffprobe (7.0.2-static) | لا |
| `tools/fonts/` | `fonts.conf` + cache (لـ fontconfig) | لا |
| `tools/tmp/` | سجلات التثبيت (`*.log`) | لا |

## 3) الأدوات: المصدر والتحقق

| الأداة | المصدر / الإصدار | مكان التشغيل | تحقق سريع |
|---|---|---|---|
| openfilm | npm `openfilm@0.5.8` + `openfilm/openfilm@130fb86` | `openfilm/` | `openfilm --version` |
| ghost-editor | `kurbaitaev/ghost-editor@3f0fd7d` (v0.5.0، 21 نمطًا) | `ghost-editor/` | `bash ghost-editor/scripts/doctor.sh` (ينقص فقط مفتاح Gemini الاختياري) |
| code2video-templates | `vargHQ/code2video-templates@ac74e5f` | `code2video-templates/` | `cd code2video-templates/agent-video-style-kit && bun render.ts --help` |
| ai-video-editor-template | `danbuica/ai-video-editor-template@24cd545` | `ai-video-editor-template/` | `cd ai-video-editor-template && uv run --project pipeline vcut --help` |
| final-wrap | Remotion `4.0.551` (React 19، TS 5.9) | `final-wrap/` | `cd final-wrap && npm run typecheck` |
| Piper | `piper-tts 1.9.2` + `en_US-ryan-high` (rhasspy/piper-voices) | `.venvs/piper/`, `voices/` | `piper -V` |
| Whisper | `openai-whisper` (النموذج الافتراضي `small.en` (~460MB)، ويمكن `base.en` (~140MB) يُنزَّل أول مرة إلى `~/.cache/whisper`) | `.venvs/ghost/bin/whisper` | `bash bin/words.sh clip.wav words.json` |
| FFmpeg | 7.0.2-static (`tools/bin/ffmpeg`, `ffprobe`) | `tools/bin/` | `ffmpeg -version` |
| Node / Bun / uv | Node ≥ 22.2 (هنا 24.22.1)، Bun 1.3.14، uv 0.14.0 | النظام أو `tools/{node,bun,uv}` | `node -v; bun -v; uv --version` |

المتصفحات: Playwright Chromium في `~/.cache/ms-playwright` (يستخدمه openfilm)، Chrome Headless Shell لـ Remotion داخل `final-wrap/node_modules/.remotion/`، وHyperFrames Chrome في `~/.cache/hyperframes/` (ghost-editor). إن فشل التنزيل المسبق ينزّلها كل منها تلقائيًا عند أول تشغيل. على Linux قد تحتاج مكتبات نظام (Debian/Ubuntu): `sudo apt-get install -y libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libasound2 libpango-1.0-0 libcairo2`.

## 4) openfilm — المشاهد الخام

الفيلم مجلد فيه `film.html` + صفحات HTML (كل صفحة تعرّف `window.film = { duration, ready, frame(t) }`؛ كل الصور دوال نقية في الزمن) + `assets/`.

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
cd my-film                                # مثال: examples/photo-ad-9s/film
openfilm film look 1                      # إطار معاينة (أول مرة ينزّل المتصفح)
openfilm film render --out out.mp4 --workers 2   # 1080×1920، 30 fps افتراضيًا
openfilm skill film                       # دليل الصيغة الكامل
```

`film.html` يجمع المشاهد بمجموعة `<section>` مع `<iframe src="hook.html" at="0">`: المدة الكلية = أقصى (`at` + `duration`)؛ مدة 3 مشاهد × 3s تعطي 9.0s. بدون GPU يعمل WebGL برمجيًا (SwiftShader) — أبطأ قليلًا لكنه يعمل.

## 5) ghost-editor — المونتاج السريع + المكتبة + التفريغ

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
bash "$VIDEO_STACK_DIR/ghost-editor/scripts/doctor.sh"       # يجب أن ينتهي بلا نقص حرج (Gemini key اختياري)
P="ghost-previews/<project>"
bash "$VIDEO_STACK_DIR/ghost-editor/scripts/prep.sh" <INPUT> "$P"
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/transcribe.py" "$P/assets/talk.mp4" --out "$P/build/words.whisper.json" --model small.en --lang en
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/face_track.py" "$P/assets/talk.mp4" --out "$P/build/face.json"
node "$VIDEO_STACK_DIR/ghost-editor/scripts/build.mjs" "$P"
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/approval_sheet.py" "$P" --mark-approved   # بعد موافقة المستخدم فقط
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/finals.py" render "$P" --out "$P/finals" --code R01 --style '<style>' --title '<title>'
python3 "$VIDEO_STACK_DIR/ghost-editor/scripts/finals.py" qa "$P" --out "$P/finals" --code R01 --style '<style>' --title '<title>'
```

- المكتبة: `install.sh` يشغّل `ghost-editor/scripts/library_restore.py --licensed-only` (موسيقى + Mixkit SFX + emoji من مصادرها الأصلية، لا تُخزَّن في git). لإعادة التنزيل: `.venvs/ghost/bin/python ghost-editor/scripts/library_restore.py --licensed-only`.
- مسارات المكتبة: `ghost-editor/library/music/*.mp3` و`ghost-editor/library/sfx/*.wav` (تستعملها أيضًا `examples/photo-ad-9s/build.py`).
- الرندر يستعمل HyperFrames عبر `npx -y hyperframes@<HF_VERSION>` (يُخزَّن في ذاكرة npx).
- `GEMINI_API_KEY` اختياري: يفعّل `broll_vision.py` / توليد B-roll؛ بدونه تبقى بقية الأدوات تعمل. ضعه كمتغير بيئة أو Secrets، لا في git.

## 6) الصوت: TTS، توقيت الكلمات، المزج

```bash
# TTS (Piper) → WAV mono 22.05kHz
bash "$VIDEO_STACK_DIR/bin/tts.sh" --text "Stop scrolling. Meet your next upgrade." --out voice.wav --length-scale 0.8
bash "$VIDEO_STACK_DIR/bin/tts.sh" --text-file script.txt --out voice.wav --sentence-silence 0.03

# توقيت الكلمات (Whisper) → JSON فيه segments[].words[] = {word, start, end}
bash "$VIDEO_STACK_DIR/bin/words.sh" voice.wav words.json --model small.en --lang en
```

- `--length-scale`: أقل من 1 = أسرع (جيد للإعلانات: 0.63–0.85)، 1 = افتراضي الصوت، أكبر = أبطأ.
- الصوت الافتراضي `en_US-ryan-high` فقط. لإضافة صوت Piper آخر: نزّل `<voice>.onnx` و`<voice>.onnx.json` من `https://huggingface.co/rhasspy/piper-voices` إلى `voices/` ثم `--voice <voice>` (أو `PIPER_VOICE=<voice>`).
- صيغة ملف الكلمات للترجمة المحروقة: `[{ "w": "Stop", "s": 0.12, "e": 0.41 }, ...]` (كلمات مفردة أو مركّبة بشرطة مثل `quick-release`، بالترتيب الزمني).
- المزج في FFmpeg: الصوت يُطبَّع إلى −16 LUFS؛ الموسيقى تُقص من `music_ss` مع fade in/out ثم تُخفَّض إلى 18 dB تحت الصوت (قابل للتعديل عبر `music_under_voice_db`)؛ المؤثرات تُحاذى بحيث تقع قمة الظرف عند لحظة الضربة؛ ثم `amix` + `alimiter` + `atrim`. انظر `examples/photo-ad-9s/build.py` (تطبيق مرجعي كامل).

## 7) final-wrap — طبقة التغليف النهائية (Remotion)

`final-wrap/scripts/wrap.mjs` يأخذ أي فيديو، ينسخه إلى `public/source.mp4`، يقرأ المدة بـ ffprobe، ثم يرندر `FinalWrap` (1080×1920، 30 fps، h264 + صوت المصدر):

| الطبقة | الخيارات | ملاحظات |
|---|---|---|
| علامة مائية/شعار | `--logo FILE`، `--logo-corner top-right` (افتراضي) أو `top-left`، `--logo-opacity 0.85`، `--brand "Your[Brand]"` | `top-right`: ثابتة طوال الفيديو؛ `top-left`: شعار متحرك أول الفيديو. بدون `--logo` لا شعار. `[ ]` = لون لايم |
| خطاف | `--hook "Text [lime]\nline"`، `--hook-seconds 2`، `--no-hook` (افتراضي: مطفأ) | كبسولة كبيرة أعلى الشاشة |
| بطاقة CTA | `--cta-title`، `--cta-text`، `--price`، `--url`، `--cta-seconds 2.6`، `--cta-footer "..."`، `--no-cta` (افتراضي: مطفأة) | تظهر في آخر `cta-seconds`؛ الرابط ينقسم لنطاق + مسار |
| الترجمة | `--captions words.json`، `--caption-bottom 410` | كلمات كبيرة بخط Inter 900 مع حد أسود، الكلمة المنطوقة باللايم؛ 1–3 كلمات لكل مقطع، والوقف ≥ 80ms يبدأ مقطعًا جديدًا |
| الجودة | `--crf 18`، `--concurrency 2` | |

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
# ترجمة + علامة مائية فقط (الأكثر استعمالًا):
bash "$VIDEO_STACK_DIR/bin/captions.sh" --in raw.mp4 --out wrapped.mp4 \
  --words words.json --logo logo.png --logo-corner top-right --logo-opacity 0.85

# تغليف كامل بخطاف وبطاقة نهاية:
bash "$VIDEO_STACK_DIR/bin/captions.sh" --in raw.mp4 --out wrapped.mp4 \
  --logo logo.png --brand "Your[Brand]" \
  --hook "Stop [scrolling]?" --hook-seconds 2 \
  --cta-title "Get yours\ntoday" --cta-text "One line about the product." \
  --price "$19 · Free shipping" --url shop.example.com/products/thing --cta-seconds 2.6
# أو مباشرة: node "$VIDEO_STACK_DIR/final-wrap/scripts/wrap.mjs" --help
```

- الألوان: كحلي `#1d2128`/`#131820`، لايم `#c6f432`/`#b8e60d`، وردي `#f0146a` (ثوابت في `src/FinalWrap.tsx` و`src/Captions.tsx`).
- الخط: Inter Variable (OFL) → `final-wrap/public/fonts/InterVariable.ttf` (ينزّله `install.sh` إلى `fonts/` ثم ينسخه).
- الاستوديو للمعاينة: `cd final-wrap && npm run studio` (بعد أن يوجد `public/source.mp4` من أول wrap).
- بعد الرندر تبقى نسخة من المصدر والشعار في `final-wrap/public/` (مستثناة من git)؛ يمكن حذفهما أو تركهما.
- ترخيص Remotion: مجاني للأفراد والشركات الصغيرة (≤ 3 موظفين) وغير الربحية؛ الشركات الأكبر تحتاج ترخيصًا من remotion.dev.

## 8) code2video-templates — عناوين/ترجمة فوق ڤيديو (Bun)

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
cd "$VIDEO_STACK_DIR/code2video-templates/agent-video-style-kit"
bun render.ts --help            # مثال كامل بلا معاملات: out/example-9x16.mp4 + out/example-16x9.mp4
bun render.ts --video clip.mp4 --title "3 tips for better hooks" --captions words.json --out out/clip.mp4
```

## 9) ai-video-editor-template — vcut + Remotion (اختياري/ثقيل)

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
cd "$VIDEO_STACK_DIR/ai-video-editor-template"
V="uv run --project pipeline vcut"
$V --help                       # الأوامر: setup, new, link, prepare, build, qa ...
$V setup                        # يُنشئ hardware.json (على CPU: x264)
$V new <name> && $V link <name> talking "<recording>"
$V prepare <name> && $V build <name> && $V qa <name>
npm --prefix remotion run dev   # استوديو Remotion للقالب
```

`install.sh` يثبّته بـ `UV_TORCH_BACKEND=cpu uv run --project pipeline vcut setup` (لتفادي حزم CUDA الكبيرة) + `npm --prefix remotion install`. لتخطّيه استعمل `--skip-heavy`.

## 10) المثال الجاهز: `examples/photo-ad-9s/` (إعلان 9 ثوانٍ)

```bash
. "$VIDEO_STACK_DIR/tools/env.sh"
bash "$VIDEO_STACK_DIR/bin/new-ad.sh" my-ad          # ينسخ المثال إلى ./my-ad
# عدّل: film/assets/img/photo1.jpg, photo2.jpg, photo3.jpg + assets/logo.png
# عدّل: ad.json (النص، التوقيتات، الموسيقى، SFX، الشعار، الإخراج) + النصوص في film/*.html
cd my-ad && python3 build.py                         # 5 مراحل، الناتج out/photo-ad-9s.mp4
```

بنية المثال: `film/film.html` (3 مشاهد: `hook.html` 0–3s، `feature.html` 3–6s، `cta.html` 6–9s) + `assets/ad.css` + `assets/ad.js` (دوال حركة نقية: slam / fadeUp / pop / ease) + `build.py` + `ad.json` + `make_placeholders.py`.

الصور المؤقتة: `install.sh` (عبر `.venvs/ghost/bin/python examples/photo-ad-9s/make_placeholders.py`) يولّد `film/assets/img/photo1.jpg`, `photo2.jpg`, `photo3.jpg` و`assets/logo.png` إن لم تكن موجودة (Pillow متوفر في `.venvs/ghost`)؛ استبدلها بصور المنتج والشعار الحقيقيين قبل أي نشر. `new-ad.sh` يعيد التوليد تلقائيًا إن نسخت المثال دون صور.

ماذا يفعل `build.py`:
1. **voice**: Piper لكل سطر (بعد trim للصمت) ثم جدولة حسب `line_offsets` (بداية كل سطر) مع `min_gap`؛ يرفض العمل إن تجاوز الكلام `duration - tail_min` ويطلب تخفيض `length_scale`؛ يطبّع الصوت إلى −16 LUFS (48k stereo) → `audio/stems/voice.wav`.
2. **words**: `ghost-editor/scripts/transcribe.py` (Whisper `small.en`) → `audio/words.whisper.json`، ثم محاذاة كلمات السكربت مع كلمات Whisper لكل سطر (ومحاذاة نسبية داخل السطر عند الاختلاف) → `captions.json` (`[{w,s,e}]`).
3. **mix**: موسيقى من `ghost-editor/library/music/<music>.mp3` (تُقص من `music_ss`، fade، 18 dB تحت الصوت) + SFX من `ghost-editor/library/sfx/` (قمة الظرف عند `hit`) → `audio/mix.wav` + `audio/mix-report.json`.
4. **film**: نسخ الخطوط إلى `film/assets/fonts/`، ثم `openfilm film render` (1080×1920، 30 fps) → `build/film.mp4` (`--skip-film` يعيد استعماله).
5. **wrap**: مزج الصوت مع الفيلم (AAC 192k) ثم `final-wrap` بعلامة مائية top-right + الترجمة المحروقة (`--no-hook --no-cta`) → `out/photo-ad-9s.mp4` + `out/report.json`.

`ad.json` — الحقول المهمة: `duration`, `lines`, `line_offsets`, `length_scale`, `lead`, `min_gap`, `tail_min`, `voice`, `whisper_model`, `lang`, `music`, `music_ss`, `music_under_voice_db`, `sfx` (قائمة `[hit_seconds, sfx_name, peak_dbfs]`)، `logo`, `brand`, `logo_corner`, `logo_opacity`, `caption_bottom`, `crf`, `concurrency`, `out`.

## 11) التحقق المنفّذ (اختبار تركيب من الصفر)

اختبار فعلي في فولدر فارغ (Linux x86_64؛ Node 24.22.1 وBun 1.3.14 وuv 0.14.0 على النظام، بلا ffmpeg في النظام):

- `bash install.sh` كامل: انتهى بنجاح (`EXIT=0`)، ثم `stack-doctor.sh`: **22 ok · 0 missing · 0 optional/notes**.
- المُثبَّت: ffmpeg 7.0.2-static → `tools/bin`؛ 4 خطوط TTF → `fonts/`؛ Piper 1.9.2 + `en_US-ryan-high` (116MB)؛ `.venvs/ghost` (whisper + torch 2.16.0+cpu + numpy/opencv/pillow/google-genai)؛ openfilm 0.5.8 + `openfilm-src@130fb86`؛ final-wrap (remotion 4.0.551 + `tsc --noEmit` نظيف)؛ `ghost-editor@3f0fd7d` + مكتبة (23 موسيقى، 78 SFX، 116 emoji)؛ `hyperframes@0.8.159`؛ `code2video-templates@ac74e5f` (agent-video-style-kit)؛ `ai-video-editor-template@24cd545` (vcut + remotion)؛ مستصفحات Remotion + Playwright Chromium؛ صور مؤقتة للمثال.
- إعادة تشغيل `bash install.sh --skip-music` فوق نفس المجلد (idempotency): نجحت أيضًا (22 ok · 0 missing).
- `new-ad.sh` ثم `python3 build.py` من نسخة التركيب: نجحت المراحل الخمس:
  - TTS: 3 أسطر، نهاية الكلام 8.11s / 9.0s؛ Whisper `small.en`: 23 كلمة (6+8+9 مطابقة)؛
  - المزج: صوت −16.0 LUFS، موسيقى `infinity.mp3` −33.9 LUFS (18 dB تحت الصوت)، 10 مؤثرات؛
  - openfilm: 270 إطارًا (9.0s، 1080×1920، 30 fps)؛
  - final-wrap: `out/photo-ad-9s.mp4` = 1080×1920، 30 fps، h264 + AAC 48kHz stereo، 9.003s، 2.73MB، −16.1 LUFS / −3.3 dBTP؛ الترجمة المحروقة والعلامة المائية ظهرت في الإطارات المفحوصة.
- مكتبة موسيقى `ghost-editor@3f0fd7d` الأصلية فيها 23 مقطعًا (منها `infinity` المستعمل في المثال)؛ القائمة الأوسع (54) كانت في نسخة محلية معدّلة وليست في المستودع الأصلي.
- لم يُختبر: macOS، GPU/CUDA، مفاتيح `GEMINI_API_KEY`/`ELEVENLABS_API_KEY`، أنماط ghost-editor (`build.mjs`/`finals.py`) على مشروع حقيقي، و`vcut prepare/build` على تسجيل حقيقي.

## 12) استكشاف الأخطاء

- `command not found: openfilm / piper / whisper / ffmpeg` → لم تُشغّل `. "$VIDEO_STACK_DIR/tools/env.sh"` في هذا الشيل/السكربت.
- `voice is too long ...` من `build.py` → خفّض `length_scale` (مثل 0.72) أو اختصر `lines` أو قدّم `line_offsets`.
- `whisper` يتأخر أول مرة → ينزّل النموذج إلى `~/.cache/whisper` (مرة واحدة).
- Chrome لا يقلع على Linux → ناقص مكتبات نظام (قائمة apt في §3) أو استعمل `tools/chrome-libs` إن وُجدت (يضبطها `env.sh` تلقائيًا).
- فشل تنزيل المتصفحات أثناء التثبيت → أعد `bash install.sh` (سيكمل الناقص) أو شغّل أول رندر وسينزّلها.
- إعادة تركيب نظيفة: احذف المجلدين `.venvs/` و`openfilm/`... أو الأفضل: استنساخ جديد ثم `bash install.sh`.

## 13) ما هو ناقص أو اختياري

- `GEMINI_API_KEY` (ghost-editor: فحص B-roll والصور) و`ELEVENLABS_API_KEY` (صوت بديل) — غير مطلوبين للتركيب ولا للرندر المحلي؛ يُضافان كمتغيرات بيئة/Secrets فقط.
- إضافات ghost-editor الاختيارية (LUTs، BiRefNet matte، audio QA، caption metrics) لها `setup_*.sh` منفصلة لم تُشغَّل؛ و`yt-dlp`/`tesseract` غير منصّبين.
- Piper: صوت إنجليزي واحد جاهز (`en_US-ryan-high`)؛ الأصوات الأخرى/العربية تُضاف يدويًا إلى `voices/`.
- `ai-video-editor-template` ثقيل: بيئته ~7 GB (whisperx + torch + مكتبات nvidia) + ~440 MB لتطبيق Remotion؛ استعمل `--skip-heavy` إن لم تحتجه. `vcut setup` يعمل، لكن `prepare/build` لم يُختبر على تسجيل حقيقي هنا.
- `code2video-templates`: `install.sh` يثبّت `agent-video-style-kit` فقط لأن `package.json` الجذري في المستودع الأصلي يشير إلى workspace باسم `sdk` غير موجود فيه (لذلك `bun install` من الجذر يفشل أصلًا).
- WebGL برمجي فقط على الأجهزة بلا GPU (openfilm/ghost-editor أبطأ قليلًا).
- macOS: مسارات ffmpeg/المتصفحات/المكتبات غير مختبرة فعليًا (Linux x86_64 هو المسار المُختبَر).
- الفيديوهات المولّدة تُحفظ محليًا فقط؛ النشر على المنصات ليس جزءًا من الحزمة.
