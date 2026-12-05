import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Opt-in on-device generative vision. Off by default: the Dart flag in
// lib/config/constants.dart is false too, so shipping the runtime `.so`
// would only inflate every APK. Build with -PenableLocalVlm=true to restore.
val enableLocalVlm =
    project.findProperty("enableLocalVlm")?.toString()?.toBoolean() ?: false

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.najmi.oreamnos"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        // MainActivity gates GemmaVisionRunner wiring on this flag.
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.najmi.oreamnos"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("boolean", "ENABLE_LOCAL_VLM", enableLocalVlm.toString())
    }

    signingConfigs {
        // `android/key.properties` is git-ignored and only exists on a machine
        // set up for release signing (or in CI, where it is generated from
        // repository secrets). Registering the config unconditionally leaves
        // `storeFile` pointing at the project directory when the file is
        // missing, which breaks every local build.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]
                    ?.let { file(it as String) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            // Ship minified bytecode and stripped resources. proguard-rules.pro
            // already carries the plugin keeps; validate the full plugin
            // surface (secure storage, notifications, widgets, OCR, update).
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // Without a keystore the release build falls back to the debug key
            // so `flutter run --release` keeps working locally. CI verifies the
            // published APK is not debug-signed before it uploads a release.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    packaging {
        jniLibs {
            // The ONNX Runtime AAR bundles a .so for every ABI (~50 MB).
            // Only arm64 devices can run the opt-in PP-OCRv6 engine; keeping
            // the other ABIs' runtime libs would inflate the universal APK
            // by ~35 MB. Flutter/ML Kit libs keep all ABIs, so 32-bit devices
            // still install and use every other feature (and ML Kit OCR).
            excludes += listOf(
                "**/armeabi-v7a/libonnxruntime.so",
                "**/armeabi-v7a/libonnxruntime4j_jni.so",
                "**/x86/libonnxruntime.so",
                "**/x86/libonnxruntime4j_jni.so",
                "**/x86_64/libonnxruntime.so",
                "**/x86_64/libonnxruntime4j_jni.so",
                // LiteRT-LM is arm64-only for on-device vision too; the
                // universal APK must not carry the other ABIs' runtime libs.
                "**/armeabi-v7a/liblitert*.so",
                "**/x86/liblitert*.so",
                "**/x86_64/liblitert*.so",
            )
            if (!enableLocalVlm) {
                // The only remaining ABI would otherwise still ship a ~30 MB
                // native library for a feature that is disabled end-to-end.
                excludes += "**/arm64-v8a/liblitert*.so"
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // FileProvider + core utilities for the in-app update install flow.
    implementation("androidx.core:core:1.13.1")
    implementation("androidx.exifinterface:exifinterface:1.3.7")
    // Opt-in local PP-OCRv6 small OCR (oreamnos_local_ocr channel). The AAR
    // ships per-ABI JNI libraries; models are downloaded on first use.
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.22.0")
    // Opt-in on-device generative vision (oreamnos_gemma_vision channel).
    // The model itself is downloaded on first use, never bundled in the APK.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.18.0")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

    testImplementation("junit:junit:4.13.2")
}

flutter {
    source = "../.."
}
