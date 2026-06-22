# R8/ProGuard keep rules for Conviqo release builds.
# These prevent R8 from stripping/renaming classes that plugins reach via
# reflection or JNI, which would otherwise crash only in the obfuscated release.

# --- Flutter engine & embedding ---
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# --- flutter_webrtc (native media via JNI) ---
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**

# --- Firebase / Google Play services (FCM, Auth, Google sign-in) ---
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# --- flutter_callkit_incoming (incoming-call screen, reflective receivers) ---
-keep class com.hiennv.flutter_callkit_incoming.** { *; }

# --- flutter_local_notifications (Gson + java.time desugaring) ---
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# --- Deferred components / Play Core (not used; silence R8 missing refs) ---
-dontwarn com.google.android.play.core.**

# Keep generic signatures and enclosing-method info needed for reflection-based
# JSON (de)serialization to keep working after shrinking.
-keepattributes InnerClasses,EnclosingMethod
