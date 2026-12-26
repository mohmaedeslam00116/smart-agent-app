package com.wakil.agent

object Templates {
    val list = listOf(
        "flutter" to "تطبيق Flutter (APK عبر GitHub)",
        "kotlin" to "تطبيق Kotlin أصلي (APK عبر GitHub)",
        "web" to "موقع ويب",
        "python" to "سكربت Python",
        "empty" to "مشروع فارغ"
    )

    fun nameOf(id: String): String = list.firstOrNull { it.first == id }?.second ?: id

    private fun slug(name: String): String {
        val s = name.lowercase().replace(Regex("[^a-z0-9]+"), "_").trim('_')
        return if (s.isBlank() || s.first().isDigit()) "my_app" else s
    }

    /** § is a placeholder for $ so Kotlin string templates don't eat template content. */
    private fun t(s: String): String = s.replace("§", "$")


    private fun xmlEscape(s: String): String = s
        .replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        .replace("\"", "&quot;").replace("'", "&apos;").replace("\n", " ")

    private fun htmlEscape(s: String): String = xmlEscape(s)

    private fun dartEscape(s: String): String = s
        .replace("\\", "\\\\").replace("'", "\\'")
        .replace("$", "\\" + "$").replace("§", "\\§")
        .replace("\n", " ")

    private fun yamlQuote(s: String): String =
        "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", " ") + "\""

    fun filesFor(template: String, projectName: String): Map<String, String> = when (template) {
        "flutter" -> flutter(projectName)
        "kotlin" -> kotlinApp(projectName)
        "web" -> web(projectName)
        "python" -> python(projectName)
        else -> mapOf(
            "README.md" to "# $projectName\n\nمشروع جديد. صف للوكيل ما تريد بناءه وسيبدأ.\n"
        )
    }

    private fun flutterWorkflow(): String = t("""
name: Build APK

on:
  push:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'

      - name: Setup Flutter
        uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Setup Unified Signing Key
        env:
          SIGNING_KEY_BASE64: §{{ secrets.SIGNING_KEY_BASE64 }}
        run: |
          if [ -n "§SIGNING_KEY_BASE64" ]; then
            mkdir -p ~/.android
            echo "§SIGNING_KEY_BASE64" | base64 -d > ~/.android/debug.keystore
            echo "KEYSTORE_PATH=§HOME/.android/debug.keystore" >> "§GITHUB_ENV"
            echo "STORE_PASSWORD=android" >> "§GITHUB_ENV"
            echo "KEY_ALIAS=androiddebugkey" >> "§GITHUB_ENV"
            echo "KEY_PASSWORD=android" >> "§GITHUB_ENV"
          fi

      - name: Generate Android platform
        run: |
          flutter create --platforms=android .
          rm -rf test

      - name: Apply signing and version
        run: |
          python3 - <<'PY'
          import os, re, pathlib
          p = pathlib.Path("android/app/build.gradle.kts")
          if not p.exists():
              p = pathlib.Path("android/app/build.gradle")
          s = p.read_text()
          run = os.environ.get("GITHUB_RUN_NUMBER", "1")
          s = re.sub(r"versionCode\s*=\s*[^\n]+", f"versionCode = {run}", s, count=1)
          s = re.sub(r"versionCode\s+(?!=)[^\n]+", f"versionCode {run}", s, count=1)
          if 'create("release")' not in s and p.suffix == ".kts":
              signing = '''
              signingConfigs {
                  create("release") {
                      val ksPath = System.getenv("KEYSTORE_PATH")
                      if (!ksPath.isNullOrBlank() && file(ksPath).exists()) {
                          storeFile = file(ksPath)
                          storePassword = System.getenv("STORE_PASSWORD") ?: "android"
                          keyAlias = System.getenv("KEY_ALIAS") ?: "androiddebugkey"
                          keyPassword = System.getenv("KEY_PASSWORD") ?: "android"
                      }
                  }
              }
          '''
              s = s.replace("buildTypes {", signing + "\n    buildTypes {", 1)
              s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = if (!System.getenv("KEYSTORE_PATH").isNullOrBlank()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
          p.write_text(s)
          print("patched", p)
          PY

      - name: Add INTERNET permission
        run: |
          python3 - <<'PY'
          import pathlib
          p = pathlib.Path("android/app/src/main/AndroidManifest.xml")
          s = p.read_text()
          if "android.permission.INTERNET" not in s:
              s = s.replace("<application",
                  '<uses-permission android:name="android.permission.INTERNET" />\n    <application', 1)
              p.write_text(s)
          print("manifest ok")
          PY

      - name: Build APK
        run: |
          flutter pub get
          flutter build apk --release

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: app-apk
          path: build/app/outputs/flutter-apk/app-release.apk
          retention-days: 30
""".trimIndent()) + "\n"

    private fun kotlinWorkflow(): String = t("""
name: Build APK

on:
  push:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'

      - name: Setup Unified Signing Key
        env:
          SIGNING_KEY_BASE64: §{{ secrets.SIGNING_KEY_BASE64 }}
        run: |
          if [ -n "§SIGNING_KEY_BASE64" ]; then
            mkdir -p ~/.android
            echo "§SIGNING_KEY_BASE64" | base64 -d > ~/.android/debug.keystore
            echo "KEYSTORE_PATH=§HOME/.android/debug.keystore" >> "§GITHUB_ENV"
            echo "STORE_PASSWORD=android" >> "§GITHUB_ENV"
            echo "KEY_ALIAS=androiddebugkey" >> "§GITHUB_ENV"
            echo "KEY_PASSWORD=android" >> "§GITHUB_ENV"
          fi

      - name: Install Gradle 8.9
        run: |
          curl -sL -o /tmp/gradle.zip https://services.gradle.org/distributions/gradle-8.9-bin.zip
          unzip -q /tmp/gradle.zip -d "§HOME"
          echo "§HOME/gradle-8.9/bin" >> "§GITHUB_PATH"

      - name: Install Android SDK 35
        run: |
          yes | "§ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses > /dev/null || true
          "§ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platforms;android-35" "build-tools;35.0.0"

      - name: Build release APK
        run: gradle :app:assembleRelease --stacktrace

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: app-apk
          path: app/build/outputs/apk/release/*.apk
          retention-days: 30
""".trimIndent()) + "\n"

    private fun flutter(projectName: String): Map<String, String> {
        val pkg = slug(projectName)
        return mapOf(
            "pubspec.yaml" to """
name: $pkg
description: ${yamlQuote(projectName)}
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.3.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
  uses-material-design: true
""".trimIndent() + "\n",
            "analysis_options.yaml" to "include: package:flutter_lints/flutter.yaml\n",
            "lib/main.dart" to t("""
import 'package:flutter/material.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '${dartEscape(projectName)}',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF84CC16),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomePage(),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _counter = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('${dartEscape(projectName)}')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('بداية مشروعك جاهزة 🚀', style: TextStyle(fontSize: 20)),
            const SizedBox(height: 12),
            Text('§_counter', style: Theme.of(context).textTheme.displayMedium),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _counter++),
        child: const Icon(Icons.add),
      ),
    );
  }
}
""".trimIndent()) + "\n",
            ".github/workflows/build.yml" to flutterWorkflow(),
            ".gitignore" to ".dart_tool/\nbuild/\nandroid/\nios/\n*.iml\n",
            "README.md" to "# $projectName\n\nتطبيق Flutter. البناء: ادفع المشروع إلى GitHub وسيبني GitHub Actions ملف APK من تبويب Actions.\n"
        )
    }

    private fun kotlinApp(projectName: String): Map<String, String> {
        val pkg = "com.example." + slug(projectName)
        val pkgPath = pkg.replace('.', '/')
        return mapOf(
            "settings.gradle.kts" to """
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "${slug(projectName)}"
include(":app")
""".trimIndent() + "\n",
            "build.gradle.kts" to """
plugins {
    id("com.android.application") version "8.7.3" apply false
    id("org.jetbrains.kotlin.android") version "2.0.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.0.21" apply false
}
""".trimIndent() + "\n",
            "gradle.properties" to "org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8\nandroid.useAndroidX=true\nkotlin.code.style=official\nandroid.nonTransitiveRClass=true\n",
            "app/build.gradle.kts" to t("""
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "$pkg"
    compileSdk = 35

    defaultConfig {
        applicationId = "$pkg"
        minSdk = 26
        targetSdk = 35
        versionCode = System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull() ?: 1
        versionName = "1.0"
    }

    signingConfigs {
        create("release") {
            val ksPath = System.getenv("KEYSTORE_PATH")
            if (!ksPath.isNullOrBlank() && file(ksPath).exists()) {
                storeFile = file(ksPath)
                storePassword = System.getenv("STORE_PASSWORD") ?: "android"
                keyAlias = System.getenv("KEY_ALIAS") ?: "androiddebugkey"
                keyPassword = System.getenv("KEY_PASSWORD") ?: "android"
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            val ksPath = System.getenv("KEYSTORE_PATH")
            signingConfig = if (!ksPath.isNullOrBlank() && file(ksPath).exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures { compose = true }
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}
""".trimIndent()) + "\n",
            "app/src/main/AndroidManifest.xml" to """
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <application
        android:allowBackup="true"
        android:icon="@android:drawable/sym_def_app_icon"
        android:label="${xmlEscape(projectName)}"
        android:supportsRtl="true"
        android:theme="@android:style/Theme.Material.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
""".trimIndent() + "\n",
            "app/src/main/java/$pkgPath/MainActivity.kt" to """
package $pkg

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                    Surface(modifier = Modifier.fillMaxSize()) { Home() }
                }
            }
        }
    }
}

@Composable
fun Home() {
    var counter by remember { mutableIntStateOf(0) }
    Column(
        modifier = Modifier.fillMaxSize().padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text("بداية مشروعك جاهزة 🚀", style = MaterialTheme.typography.headlineSmall)
        Text(counter.toString(), style = MaterialTheme.typography.displayMedium)
        Button(onClick = { counter++ }) { Text("زيادة") }
    }
}
""".trimIndent() + "\n",
            ".github/workflows/build.yml" to kotlinWorkflow(),
            ".gitignore" to "build/\napp/build/\n.gradle/\nlocal.properties\n*.iml\n",
            "README.md" to "# $projectName\n\nتطبيق Kotlin + Jetpack Compose. البناء: ادفع المشروع إلى GitHub وسيبني GitHub Actions ملف APK.\n"
        )
    }

    private fun web(projectName: String): Map<String, String> = mapOf(
        "index.html" to """
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${htmlEscape(projectName)}</title>
<link rel="stylesheet" href="style.css">
</head>
<body>
<main class="card">
  <h1>${htmlEscape(projectName)}</h1>
  <p>بداية موقعك جاهزة 🚀</p>
  <button id="btn">اضغطني</button>
  <p id="count">0</p>
</main>
<script src="script.js"></script>
</body>
</html>
""".trimIndent() + "\n",
        "style.css" to """
* { box-sizing: border-box; }
body {
  margin: 0; min-height: 100vh; display: grid; place-items: center;
  font-family: system-ui, sans-serif; background: #0b0f14; color: #e6edf3;
}
.card {
  background: #131a22; border: 1px solid #26313d; border-radius: 20px;
  padding: 32px; text-align: center; width: min(92vw, 420px);
}
button {
  background: #a3e635; color: #0b0f14; border: 0; border-radius: 12px;
  padding: 12px 24px; font-size: 17px; font-weight: 700; cursor: pointer;
}
""".trimIndent() + "\n",
        "script.js" to """
let count = 0;
document.getElementById('btn').addEventListener('click', () => {
  count++;
  document.getElementById('count').textContent = count;
});
""".trimIndent() + "\n",
        "README.md" to "# $projectName\n\nموقع ثابت: افتح index.html في المتصفح.\n"
    )

    private fun python(projectName: String): Map<String, String> = mapOf(
        "main.py" to """
# ${projectName.replace("\n", " ")}


def main() -> None:
    print("بداية مشروعك جاهزة 🚀")


if __name__ == "__main__":
    main()
""".trimIndent() + "\n",
        "requirements.txt" to "",
        "README.md" to "# $projectName\n\nالتشغيل: python main.py\n"
    )
}
