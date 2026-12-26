# وكيل الذكاء | Smart Agent

تطبيق أندرويد عربي يحوّل نموذجاً لغوياً كبيراً (LLM) إلى **وكيل برمجي كامل** على هاتفك: يخطط، يكتب الكود، **ينفّذه فعلياً في بيئة حقيقية بأكثر من 30 لغة**، يقرأ الأخطاء ويصلحها ويعيد التنفيذ حتى ينجح — تماماً كالمهندسين الذكيين. إلى جانب ذلك: بحث حي في الويب وقراءة الصفحات، الطقس وأسعار الصرف، الحسابات وتحليل النصوص، مكتبة أكواد وبيئة تشغيل تفاعلية، وملاحظات محلية — مع بث مباشر للردود وواجهة Material 3 كاملة، ويعمل افتراضياً عبر **Kilo Gateway** (مفتاح واحد لمئات النماذج).

---

An Android app that turns any OpenAI-compatible LLM into a **full coding agent**: it plans, writes code, **actually executes it in a real sandbox across 30+ languages**, reads the errors, fixes them and re-runs until it works — just like advanced AI engineers. Plus: live web search and page reading, weather, currency rates, math, text analysis, a code library with an interactive playground, and local notes — with streaming responses, a full Material 3 interface (RTL Arabic first), and **Kilo Gateway** as the default provider (one key, hundreds of models including Claude, GPT, GLM and Gemini).

## التوثيق | Documentation

- [الشرح الكامل بالعربية](README_ar.md) — الإعداد والتشغيل والبناء والأسئلة الشائعة
- [English quick guide](README_en.md)

## نظرة سريعة | Quick start

```bash
flutter pub get
flutter create --platforms=android --project-name=smart_agent_app .
flutter run
```

ثم أدخل مفتاح Kilo (من app.kilo.ai) من داخل التطبيق (الإعدادات) وابدأ المحادثة.

Then add your Kilo API key (from app.kilo.ai) in the in-app settings and start chatting.

## الميزات الرئيسية | Highlights

| العربية | English |
| --- | --- |
| **وكيل برمجي كامل**: يخطط ويكتب وينفّذ ويصلح حتى ينجح | **Full coding agent**: plans, writes, executes and self-corrects |
| أداة تشغيل الكود الحي (run_code) بأكثر من 30 لغة دون مفتاح | Real code execution (run_code) in 30+ languages, keyless |
| دعم خادم Piston مخصص (300+ لغة) من الإعدادات | Optional self-hosted Piston server (300+ languages) |
| كتل كود ملونة نحوياً مع أزرار تشغيل/حفظ/نسخ | Syntax-highlighted code blocks with run/save/copy actions |
| مكتبة أكواد + بيئة تشغيل تفاعلية (Playground) | Code library + interactive playground |
| حلقة أدوات ذاتية حتى 14 خطوة مع حفظ سرد الخطوات | Autonomous tool loop up to 14 steps with kept narration |
| 11 أداة حقيقية: البحث الحي، قراءة الصفحات، الطقس، العملات... | 11 real tools: live search, page reading, weather, currency... |
| Kilo Gateway كمزود أساسي: مفتاح واحد لمئات النماذج | Kilo Gateway as default provider: one key, hundreds of models |
| بث مباشر للردود (SSE) مع رجوع تلقائي | Streaming responses with automatic fallback |
| دعم Kilo / OpenAI / OpenRouter / Groq / Gemini / DeepSeek / مخصص | Kilo / OpenAI / OpenRouter / Groq / Gemini / DeepSeek / custom |
| 4 شخصيات للوكيل (البرمجية الكاملة افتراضياً) | 4 agent personas (full coder by default) |
| ملاحظات وسجل محادثات محفوظة محلياً | Locally stored notes and chat history |
| تصدير المحادثة نصاً | Export conversation as text |
| وضع داكن وواجهة RTL كاملة | Dark mode and full RTL interface |

## كيف يعمل الوكيل البرمجي | How the coding agent works

1. يفهم المهمة ويحدد المدخلات والمخرجات.
2. يكتب الكود كاملاً بلغة مناسبة.
3. يشغّله فوراً عبر خدمة تنفيذ حقيقية (Wandbox افتراضياً دون مفتاح).
4. يقرأ stdout و stderr ورمز الخروج، فيصلح الأخطاء ويعيد التنفيذ تلقائياً.
5. يسلم الكود النهائي مع الشرح — ولا يدّعي أنه يعمل قبل أن يراه يعمل.

## البناء التلقائي | CI build

كل دفعة (push) إلى GitHub تشغّل [Build Android APK](.github/workflows/build.yml) وتنتج ملف APK جاهزاً للتثبيت من قسم Actions.

Every push triggers the GitHub Actions workflow and produces an installable APK artifact.

## الاختبارات | Tests

```bash
flutter test   # 121 اختبار وحدة وتكامل وواجهات
```
