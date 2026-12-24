# Astralith Release ProGuard / R8 Keep Rules (Safe Shrinking & Resource Optimization)

# SQLCipher (both Zetetic v4 & legacy net.sqlcipher JNI bindings)
-keep class net.zetetic.database.sqlcipher.** { *; }
-keep class net.sqlcipher.** { *; }
-keep class com.davidmartos96.sqflite_sqlcipher.** { *; }
-dontwarn net.zetetic.database.sqlcipher.**
-dontwarn net.sqlcipher.**

# Flutter Secure Storage & Jetpack Security Crypto / Tink
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.it_nomads.fluttersecurestorage.**
-dontwarn androidx.security.crypto.**
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# Google ML Kit (On-Device OCR Receipt Scanner & Barcode/QRIS Image Decoder)
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class com.google.android.libraries.vision.** { *; }
-keep class com.google.android.odml.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_barcode_scanning.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.internal.mlkit_**
-dontwarn com.google.android.libraries.vision.**

# Flutter Core Plugins, CameraX, Local Auth, Google Sign-In, Share & FileProvider
-keep class io.flutter.plugins.** { *; }
-keep class dev.fluttercommunity.** { *; }
-keep class androidx.camera.** { *; }
-keep class androidx.core.content.FileProvider { *; }
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }
-dontwarn androidx.camera.**
-dontwarn io.flutter.plugins.**

# Astralith Native Android Components (MainActivity, NotificationListener, NFC, Receivers)
-keep class com.astralith.astralith.** { *; }

# Keep Kotlin, Coroutines & Annotation Metadata
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-dontwarn kotlinx.coroutines.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn org.bouncycastle.**
