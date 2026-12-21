import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing is driven by an optional key.properties file (see
// android/key.properties.example). If it's not present, release builds
// fall back to debug signing so the project still builds for anyone who
// hasn't been handed the upload keystore.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // ============================================================================
    // Application ID: be.quest.whistly — FINAL, chosen 2026-09-15.
    //
    // Play never allows changing a published app's applicationId. This value
    // must stay in sync with four other places:
    //   - `applicationId` in defaultConfig below
    //   - the Kotlin package + folder: android/app/src/main/kotlin/be/quest/whistly/
    //   - PRODUCT_BUNDLE_IDENTIFIER in ios/Runner.xcodeproj/project.pbxproj
    //   - PRODUCT_BUNDLE_IDENTIFIER in macos/Runner.xcodeproj/project.pbxproj
    //
    // NOTE: `flutter build` rewrites this file ("Upgrading build.gradle.kts").
    // It has already reverted this edit twice. Commit the file before building
    // so `git diff` shows what the tool changed.
    // ============================================================================
    namespace = "be.quest.whistly"

    // compileSdk pinned so CI and every machine build against the same SDK.
    // 36 is what five bundled plugins (google_mobile_ads, in_app_purchase_android,
    // package_info_plus, path_provider_android, webview_flutter_android) compile
    // against. Building on 35 only warns rather than failing, but compileSdk is
    // backward compatible — raising it changes no runtime behaviour and drops
    // no devices, so there is no reason to stay behind.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlin {
        compilerOptions {
            jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
        }
    }

    defaultConfig {
        applicationId = "be.quest.whistly"
        // UPGRADE.md Phase 1 — pinned so it only moves deliberately, not
        // silently with whatever Flutter version builds the app. 23 is
        // Google Mobile Ads' own floor; `flutter build` had previously
        // reverted an earlier pin of this back to `flutter.minSdkVersion`
        // (see git history), so re-check after any `flutter build` that
        // this line is still here.
        minSdk = 23
        // UPGRADE.md Phase 1 — Play has rejected new app uploads below
        // API 36 since 2026-08-31. This is the one mandatory line in
        // that document; raising targetSdk changes runtime behaviour
        // (Android enforces edge-to-edge from here on, non-optionally
        // from Android 16), which is why the rest of Phase 1 is a
        // SafeArea audit across every screen, not just this number.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Uses the "release" signing config (from android/key.properties) when
            // present, otherwise falls back to debug signing so `flutter build`
            // and `flutter run --release` keep working without a keystore.
            // TODO: Add your own signing config for the release build before shipping to Play.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

flutter {
    source = "../.."
}
