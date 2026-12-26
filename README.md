# وكيل Wakil 🤖

تطبيق أندرويد أصلي (Kotlin + Jetpack Compose) يعمل كوكيل برمجة AI على هاتفك، بتجربة قريبة من Antigravity Mobile وClaude Mobile، لكن بنماذج مجانية وبناء مجاني.

## ماذا يفعل؟
- صِف التطبيق بالعربي، فيخطط الوكيل (خطة + مهام حية) وينشئ/يعدّل مشروعًا كاملًا متعدد الملفات على الهاتف، بخطوات متعددة وبثّ مباشر.
- أوضاع صلاحيات: **تخطيط** (قراءة فقط) / **اعتماد** (مراجعة Diff لكل ملف قبل التطبيق) / **تلقائي**، مع نقطة استعادة (Checkpoint) قبل كل تعديل وتراجع بضغطة.
- محرر ملفات وبحث في الكود، وتبويب تغييرات يعرض Diff ملوّنًا منذ نقطة الاستعادة.
- قوالب جاهزة: Flutter وKotlin (مع workflow بناء APK) وموقع ويب وPython وفارغ، واستيراد/تصدير ZIP.
- ربط GitHub: إنشاء مستودع، دفع المشروع كـ commit واحد (Git Data API)، تشغيل GitHub Actions لبناء APK، متابعة الحالة، تنزيل الـ Artifact وتثبيت APK من داخل التطبيق. فحص أسرار قبل الدفع.

## النماذج (مجاني، بدون بطاقة)
- **Kilo Gateway** — ابدأ بدون حساب أو مفتاح (حد غير معلن، وقد تُستخدم البيانات للتدريب).
- **Gemini (AI Studio)** — مفتاح مجاني، الأفضل افتراضيًا: https://aistudio.google.com/apikey
- **OpenRouter :free**، **Groq**، **Z.ai GLM Flash**، **NVIDIA NIM**، وأي مزود **OpenAI-compatible** مخصص.
- المفاتيح تُحفظ مشفرة بـ Android Keystore على الهاتف فقط، ولا تُضمَّن في أي مشروع أو APK.

## البناء
ارفع هذا المشروع إلى GitHub (أو عبر BuildBox) وسيعمل `.github/workflows/build.yml` عند push أو يدويًا:
- يجهّز JDK 17 وGradle 8.9 (بدون gradlew) وAndroid SDK 35.
- خطوة **Setup Unified Signing Key** تفك سر `SIGNING_KEY_BASE64` إلى `~/.android/debug.keystore` وتمرر `KEYSTORE_PATH` و`STORE_PASSWORD` و`KEY_ALIAS` و`KEY_PASSWORD`، و`signingConfigs.release` يقرأها تلقائيًا (وإلا توقيع debug).
- `versionCode` من `GITHUB_RUN_NUMBER` حتى تتثبت التحديثات فوق النسخ السابقة.
- يرفع APK كـ Artifact باسم `wakil-apk` عبر `actions/upload-artifact@v4`.

الإصدارات مثبّتة على مجموعة مستقرة مجرّبة للبناء من أول مرة: AGP 8.7.3، Kotlin 2.0.21، Compose BOM 2024.12.01، compileSdk/targetSdk 35، minSdk 26.

## ملاحظة صادقة
لا يمكن نسخ نماذج Antigravity/Claude المدفوعة ولا سحاباتهم مجانًا؛ وكيل يقدّم نفس تجربة الاستخدام (خطة ← مهام ← Diff ← اعتماد ← بناء APK) بنماذج مجانية وبناء على GitHub Actions. الخطة الكاملة في `PLAN.md`.
