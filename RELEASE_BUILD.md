# Release builds — obfuscation & size

## TL;DR

```bash
# Play Store (recommended — smallest download per device)
flutter build appbundle --release \
  --obfuscate --split-debug-info=build/symbols

# Direct-install APKs, one per CPU architecture
flutter build apk --release --split-per-abi \
  --obfuscate --split-debug-info=build/symbols
```

Keep the `build/symbols` directory in a safe place per release — it's the only
way to de-obfuscate a stack trace later (`flutter symbolize`).



## What's configured for you

`android/app/build.gradle.kts` (release build type):

- `isMinifyEnabled = true` — R8 shrinks & **obfuscates** Java/Kotlin/native code.
- `isShrinkResources = true` — drops unused resources.
- `proguardFiles(...)` — `proguard-android-optimize.txt` + our `proguard-rules.pro`.
- `bundle { abi/density/language splits }` — App Bundle ships per-device slices.

`android/app/proguard-rules.pro` keeps the classes that plugins reach via
reflection/JNI (Flutter engine, WebRTC, Firebase/GMS, CallKit, local
notifications) so the shrunk release doesn't crash.

## Reverse-engineering protection

- `--obfuscate` renames Dart symbols in the compiled AOT snapshot.
- R8 (`isMinifyEnabled`) obfuscates the Android/Java layer.
- `--split-debug-info` strips the symbol map out of the shipped binary.

> Note: no client-side measure makes an app *impossible* to reverse-engineer —
> the binary runs on the user's device. Obfuscation raises the cost
> significantly. Anything that must stay truly secret (signing keys, privileged
> API credentials) belongs on the backend, never in the app.

## iOS

Same Dart flags apply:

```bash
flutter build ipa --release --obfuscate --split-debug-info=build/symbols
```
