# Astralith Release ProGuard / R8 Keep Rules

# SQLCipher (both Zetetic v4 & legacy net.sqlcipher JNI bindings)
-keep class net.zetetic.database.sqlcipher.** { *; }
-keep class net.sqlcipher.** { *; }
-keep class com.davidmartos96.sqflite_sqlcipher.** { *; }
-dontwarn net.zetetic.database.sqlcipher.**
-dontwarn net.sqlcipher.**

# Flutter Secure Storage & Jetpack Security Crypto
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.it_nomads.fluttersecurestorage.**
-dontwarn androidx.security.crypto.**
-dontwarn com.google.crypto.tink.**

# Home Screen Widget, Local Auth, Google Sign-In & App Native Classes
-keep class es.antonborri.home_widget.** { *; }
-keep class io.flutter.plugins.localauth.** { *; }
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class com.google.android.gms.auth.** { *; }
-keep class com.astralith.astralith.** { *; }

# Keep Kotlin & Annotation metadata
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
