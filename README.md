# AgentCode — AI Coding Agent for Android

AgentCode is a native Android app (Kotlin + Jetpack Compose + Material 3) that puts an
AI coding agent in your pocket — in the spirit of Antigravity mobile, the Claude app and
Qwen's coding assistants.

It talks to the **Kilo AI Gateway** (`https://ai-gateway.kilo.ai/api/v1`), an
OpenAI-compatible endpoint that gives you one key for hundreds of models
(Claude, GPT, Gemini, Grok, GLM and more). Because the gateway is OpenAI-compatible,
any other provider (OpenRouter, OpenAI, your own proxy…) can be used by simply changing
the Base URL in Settings.

---

## Features

| Area | What you get |
| --- | --- |
| Streaming chat | SSE token streaming, live Markdown rendering, syntax-highlighted code blocks with a copy button |
| Agent mode | A 4-stage pipeline — **Analyze → Plan → Implement → Review** — with collapsible step cards, per-step status, stop button and partial-output persistence |
| Voice input | Tap the mic and speak — on-device speech recognition feeds the transcript into the input box (no extra permissions) |
| Read aloud | Any assistant answer can be spoken with the system text-to-speech engine; tap the speaker again to stop |
| Message actions | Every message has Copy / Share; answers get **Regenerate**, and your own messages get **Edit & resend** (the conversation is trimmed and re-run) |
| HTML artifacts | HTML code blocks get a **Preview** button that renders them live in an embedded WebView (JavaScript on) — Claude-artifact style |
| Attachments | Photos (via the system photo picker, downscaled and sent as vision `image_url` parts) and text/code files (read into the prompt, capped at 256 KB) |
| History | All conversations, messages and attachments persisted locally (Room + SQLite), with search, pin, rename, delete and **share as Markdown** |
| Settings | Base URL, API key, model catalog fetched live from `/models`, temperature, max tokens, persona customization, connection test |
| Design | Dark-only Material 3 theme — deep navy surfaces, violet/cyan accents, adaptive launcher icon |

## Tech stack

- **Kotlin 2.0.21**, **Jetpack Compose (BOM 2024.09.00)**, Material 3
- **Room 2.6.1** (KSP) for persistence, **DataStore** for settings
- **OkHttp 4** with hand-rolled SSE parsing for streaming completions
- **kotlinx.serialization** for all API JSON
- No third-party UI libraries: the Markdown renderer and the syntax highlighter are
  custom, dependency-free implementations included in `md/`

## Project layout

```
AgentCode/
├── app/src/main/java/com/agentcode/app/
│   ├── AgentCodeApp.kt / MainActivity.kt / ServiceLocator
│   ├── ChatViewModel.kt / SettingsViewModel.kt
│   ├── core/        # persona + agent stage prompts, error mapping, media import
│   ├── data/        # Room DB (entities, DAOs), repositories, DataStore settings
│   ├── net/         # Kilo Gateway client: /models, /chat/completions SSE
│   ├── md/          # MarkdownParser + CodeHighlighter (dependency-free)
│   └── ui/          # theme, nav, chat screen, components, drawer, settings
└── app/src/main/res/  # adaptive icon, dark theme, strings
```

### How the agent pipeline works

For every task sent in Agent mode the app performs four sequential streaming calls:

1. **Analyze** — requirements, constraints, risks (no code, ≤120 words).
2. **Plan** — a numbered implementation plan.
3. **Implement** — the complete solution with full code blocks.
4. **Review** — findings, then a `## Summary` section with usage instructions.

Each stage receives the original task plus the previous stages' outputs (truncated).
Step results are persisted as messages (`stepId` + `stepStatus`), so closing the app
mid-run keeps the transcript, and stopping mid-generation saves the partial output.

---

## Requirements

- **Building via CI (recommended):** just push the source to your GitHub repo —
  `.github/workflows/build.yml` builds the APK automatically (see below). Nothing
  else is needed; GitHub-hosted runners provide JDK 17, the Android SDK and Gradle 8.9.
- **Building locally (optional):** JDK 17 + Gradle 8.9 installed on your machine
  (no `gradlew` / wrapper jar is committed — use your system Gradle), Android SDK 34.
- A phone or emulator on **Android 8.0 (API 26)+**
- A **Kilo API key** (see below)

## Getting a Kilo API key

1. Go to <https://kilo.ai> → **Get API Key** (sign up first if needed).
2. Create a key in the dashboard. The free tier includes default free models and BYOK.
3. In the app: open **Settings** (gear icon, top right) and paste the key.

The default Base URL is already `https://ai-gateway.kilo.ai/api/v1`.
Tap **Test Connection** in Settings — it fetches the model catalog and validates the
configured model. Then use **the model row → search dialog** to pick any model
(e.g. `anthropic/claude-sonnet-4.5`, `openai/gpt-5.4`, `google/gemini-3.1-pro`).

## Build & run

### CI build (GitHub Actions / BuildBox)

The included workflow `.github/workflows/build.yml` runs on every `push` and on
manual `workflow_dispatch`. It:

1. Sets up JDK 17 and a pinned **Gradle 8.9** (no wrapper jar is committed).
2. Runs **Setup Unified Signing Key**: if the `SIGNING_KEY_BASE64` secret exists it is
   decoded (`base64 -d`) to `~/.android/debug.keystore`, and `KEYSTORE_PATH`,
   `STORE_PASSWORD=android`, `KEY_ALIAS=androiddebugkey`, `KEY_PASSWORD=android`
   are exported. `signingConfigs.release` in `app/build.gradle.kts` picks these up
   automatically; without the secret the APK is signed with the standard debug key
   (still installable).
3. Builds `assembleRelease` with `versionCode = GITHUB_RUN_NUMBER`, so each CI build
   installs on top of previous ones without version conflicts.
4. Uploads the APK via `actions/upload-artifact@v4` as the **AgentCode-APK** artifact
   (`app-release.apk`).

If your tool (e.g. BuildBox) injects `SIGNING_KEY_BASE64` into GitHub Secrets, do
nothing — the workflow uses it automatically. If not, add any keystore yourself as a
base64 secret, or skip it entirely and get a debug-signed APK.

### Local build (optional)

```bash
# Requirements: JDK 17, Gradle 8.9+ installed, Android SDK with platform 34.
gradle assembleRelease      # APK at app/build/outputs/apk/release/app-release.apk
gradle installDebug         # debug build, install on a connected device
```

Or open the project in **Android Studio** (Ladybug or newer), let it sync, and press Run ▶.

## First-run checklist

1. Launch AgentCode → tap the gear icon.
2. Paste your Kilo API key → **Test Connection** → pick a model from the catalog.
3. Back on the chat screen, try the suggestion chips.
4. Flip to **Agent** mode for multi-step coding tasks and watch the pipeline run.
5. Tap the **mic** to dictate a message; tap the **speaker** on an answer to hear it read aloud; tap **Preview** on any HTML code block to render it; use the icon row under a message to copy, share, edit & resend, or regenerate; pin chats from the drawer's ⋮ menu.

## Troubleshooting

| Symptom | Meaning |
| --- | --- |
| 401 in the error banner | Invalid or missing API key — fix it in Settings |
| 402 | Out of credits — top up at kilo.ai |
| 429 | Rate limited — wait a few seconds |
| 404 on a model | Model not available to your account — pick another in Settings |
| Empty reply | Some models reject certain messages — retry or switch models |
| Images fail with 413 | Too many/large attachments — the app already downscales to 1280 px / JPEG 85 |

## Privacy

- The API key is stored locally on the device (DataStore, private storage).
- Conversations never leave the device except as requests to the configured gateway.
- No analytics, no tracking, no other permissions than `INTERNET`.

---

## دليل سريع بالعربية (Quick start in Arabic)

1. **بناء التطبيق:** ارفع مجلد المشروع إلى مستودع GitHub (كل الملفات في جذر المشروع كما هي، بما فيها مجلد `.github`)، وسيبدأ البناء تلقائيًا مع كل push، أو يدويًا من تبويب ‎Actions ← Build APK ← Run workflow‎.
2. عند انتهاء البناء، حمّل ملف ‎APK‎ من الـ artifact المسمى ‎AgentCode-APK‎ (ملف ‎app-release.apk‎ قابل للتثبيت مباشرة).
3. **التوقيع الموحّد:** أداة ‎BuildBox‎ ترسل سر ‎SIGNING_KEY_BASE64‎ إلى GitHub Secrets بضغطة زر، والـ workflow يفكّه ويوقّع به الـ APK تلقائيًا. بدون السر يُوقّع بمفتاح debug الافتراضي (يبقى قابلًا للتثبيت).
4. رقم الإصدار (`versionCode`) يُؤخذ من ‎GITHUB_RUN_NUMBER‎ تلقائيًا، فكل بناء جديد يثبّت فوق السابق دون تعارض.
5. **مفتاح الذكاء الاصطناعي:** سجّل في موقع <https://kilo.ai> وأنشئ ‎API Key‎، ثم داخل التطبيق اضغط أيقونة الترس (الإعدادات) والصق المفتاح في خانة ‎API key‎. لا يوجد مفتاح مدمج في السورس — يجب إدخاله من الإعدادات.
6. اضغط ‎Test Connection‎ للتأكد، ثم اختر الموديل من قائمة الموديلات (اضغط سطر ‎Model‎).
7. ارجع لشاشة المحادثة وابدأ. وضع ‎Chat‎ للأسئلة السريعة، ووضع ‎Agent‎ للمهام المعقدة: التحليل ← الخطة ← التنفيذ ← المراجعة.
8. مزايا إضافية بأسلوب ‎Claude/ChatGPT‎: زر الميكروفون للإدخال الصوتي (تعرّف صوتي على الجهاز بدون صلاحيات إضافية)، زر السماعة لقراءة الجواب بصوت (‎TTS‎)، زر إعادة التوليد ‎Regenerate‎، تعديل رسالتك وإعادة إرسالها، معاينة ‎HTML‎ مباشرة في ‎WebView‎، تثبيت المحادثات ‎Pin‎ في الأعلى، ومشاركة المحادثة كاملة كملف ‎Markdown‎.
