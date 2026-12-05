# Please add these rules to your existing keep rules in order to suppress warnings.
# This is generated automatically by the Android Gradle plugin.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Oreamnos release rules (minify/shrink enabled in build.gradle.kts release type).
# Standard Flutter engine/plugin keeps.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
# Manifest receivers/services are kept by R8 automatically, but the
# notification plugin's action receivers are invoked from PendingIntents.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.firebase.** { *; }
-dontwarn com.google.android.gms.**
# Flutter engine references Play deferred-component APIs that this app does
# not use (no play core dependency); suppress the resulting R8 warnings.
-dontwarn com.google.android.play.core.**
-keep class androidx.lifecycle.** { *; }
-keep class androidx.work.** { *; }
# flutter_secure_storage / encrypted prefs
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-dontwarn com.it_nomads.fluttersecurestorage.**
# image / gallery / share plugins use reflection on platform channels
-keep class androidx.exifinterface.** { *; }
# dio / okhttp — keep networking paths out of obfuscation issues
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn retrofit2.**
# Keep generated JSON models (json_serializable uses reflection-free codegen,
# but guard against shrinking of646474 generic signatures)
-keepattributes Signature, InnerClasses, EnclosingMethod
-keepattributes *Annotation*
# ONNX Runtime Mobile (local PP-OCRv6 runner) — native entry classes must
# survive shrinking when R8 is enabled.
-keep class ai.onnxruntime.** { *; }
-keep class com.microsoft.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
