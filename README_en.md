# Smart Agent — Full Coding Agent for Android (Arabic-first)

A Flutter app that turns any OpenAI-compatible LLM into a **full coding agent**. The agent plans, writes code, **actually executes it in a real sandbox across 30+ languages** (Python, JavaScript, C, C++, Go, Rust, Java, SQL, Bash and more — keyless via Wandbox), reads stdout/stderr/exit codes, fixes errors and re-runs until it works — exactly like advanced AI engineers. It also searches the live web, reads pages, fetches weather and currency rates, calculates, analyzes text, keeps a code library with an interactive playground, and stores notes locally. **Kilo Gateway** is the default provider — one API key for 480+ models (Claude, GPT, GLM, Gemini, Grok and more).

The full documentation (setup, CI signing, troubleshooting) is available in [Arabic](README_ar.md). This file is a brief English summary.

## Features

- **Full coding agent**: a mandatory methodology for every coding task — understand → plan → write → **execute for real** → fix and re-run → deliver. It never claims code works before seeing it run.
- **Live code execution (`run_code`)**: real sandboxed execution through the free keyless Wandbox service in 30+ languages, with separated stdout/stderr, compile errors, exit codes and stdin support. Optional self-hosted [Piston](https://github.com/engineer-man/piston) server (300+ languages) configurable in settings.
- **Autonomous tool loop up to 14 steps** — enough room for full write/execute/fix cycles — with step narration preserved in the final answer.
- **Syntax-highlighted code blocks** (lightweight built-in highlighter, GitHub Dark palette, zero external packages) with **Run / Save / Copy** buttons on every block and an interactive output sheet.
- **Code library + Playground**: a dedicated tab for saved snippets (search, share, delete) plus a mini IDE — language picker, code editor, stdin input, run button, live output.
- **Live web search**: the agent searches DuckDuckGo by itself for anything beyond its knowledge, then reads the most relevant pages to build a sourced answer.
- **Streaming responses (SSE)** with automatic fallback to non-streaming when the provider does not support it; stopping mid-stream keeps the partial answer.
- **11 built-in tools** invoked automatically via Function Calling; tools can be disabled, with an auto-fallback for models that lack function calling.
- **Providers:** Kilo Gateway (default, `https://ai-gateway.kilo.ai/api/v1` — get a `kilo_pat_` key at [app.kilo.ai/profile](https://app.kilo.ai/profile)), OpenAI, OpenRouter, Groq, Gemini (OpenAI-compatible endpoint), DeepSeek, or any custom server (Ollama, LM Studio...). One-tap model listing and connection test, plus quick-pick chips for recommended Kilo models (`z-ai/glm-5.4` default, `kilo-auto/frontier`, `kilo-auto/free`...).
- **4 agent personas** (full coder — the default —, general, editor, researcher), custom system prompt, temperature control.
- **Chat history** (rename, delete, auto-titles) and **local notes** the agent itself can create and update from the conversation.
- **Conversation export** via the system share sheet.
- Markdown rendering with highlighted code blocks, tool-execution cards, dark mode, full RTL Arabic Material 3 UI.

## Getting started

Requirements: Flutter 3.24+ (stable), Android toolchain, an API key (easiest: a free Kilo personal access token from app.kilo.ai/profile).

```bash
flutter pub get
flutter create --platforms=android --project-name=smart_agent_app .   # generates android/ (not committed)
flutter run
```

Open the app → settings icon → the Kilo Gateway provider is preselected with the default base URL and model — paste your `kilo_pat_` key, hit "Test connection", and start chatting.

Try: *"Write a Python function that finds the first prime above one million, run it and verify the output"* — and watch the agent execute and self-correct real code.

## CI build

Every push runs [.github/workflows/build.yml](.github/workflows/build.yml): it regenerates the Android platform files, patches the manifest (Internet permission, Arabic app label, versioning), runs `flutter analyze`, `flutter test`, and uploads a signed release APK artifact (`smart-agent-apk`).

For consistent signing across builds, add a base64-encoded keystore as the `SIGNING_KEY_BASE64` repository secret (see the Arabic README for a `keytool` example).

## Tests

```bash
flutter test   # 121 unit, integration and widget tests
```

## Privacy

Your API key and data stay on the device; there is no middleman server, analytics, or tracking. Tool calls go directly to their public services (DuckDuckGo, Wikipedia, Open-Meteo, open.er-api.com) and chat requests go only to your chosen provider. Code execution goes to the public Wandbox service by default — point the app at your own Piston server in settings to keep code execution fully inside your infrastructure.
