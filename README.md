# Conviqo

**Conviqo** is a cross-platform, real-time chat client built with Flutter. It offers
1:1 and group messaging, media/file sharing, 1:1 voice & video calling (WebRTC), push
notifications, and Google sign-in — all backed by a separate server that the app talks
to over REST and STOMP-over-WebSocket.

> **Developer:** Shivam Kushwah

---

## Table of contents

- [Features](#features)
- [Getting started (how to use)](#getting-started-how-to-use)
- [Push notifications & Firebase (FCM) setup](#push-notifications--firebase-fcm-setup)
- [Specifications & requirements](#specifications--requirements)
- [Architecture](#architecture)
  - [Frontend (this repo)](#frontend-this-repo)
  - [Backend (separate repo)](#backend-separate-repo)
  - [How frontend & backend connect](#how-frontend--backend-connect)
- [Backend repository](#backend-repository)
- [Disclaimer](#disclaimer)

---

## Features

- 📨 **Real-time messaging** — 1:1 and group chats over STOMP/WebSocket, with an
  offline outbox so messages queue and send when connectivity returns.
- 👥 **Groups** — create groups, view group info, manage members.
- 📎 **Media & files** — image picker, file picker, in-app media viewer, cached
  network images, and authenticated downloads.
- 📞 **Voice & video calls** — 1:1 P2P calling via WebRTC (Google STUN), with a
  native incoming-call screen (CallKit on iOS / full-screen intent on Android).
- 🔔 **Push notifications** — Firebase Cloud Messaging, plus local notifications for
  foreground and data-only messages.
- 🔐 **Authentication** — email/password (with email verification & password reset)
  and Google sign-in; JWT access tokens with transparent refresh.
- 🎨 **Theming** — light/dark themes, custom chat wallpapers, and the Fredoka font.
- 🚫 **People management** — contacts, contact details, and blocking.

---

## Getting started (how to use)

### 1. Prerequisites

Make sure the [Flutter SDK](https://docs.flutter.dev/get-started/install) is installed
and `flutter doctor` passes for your target platform.

```bash
flutter --version   # Dart SDK >= 3.9.2
```

### 2. Clone & install dependencies

```bash
git clone <this-repo-url>
cd conviqo
flutter pub get
```

### 3. Configure the backend host (required)

The real backend URL is **not** committed to this repo. Create your local secrets file
from the template and fill in your backend host:

```bash
cp lib/core/config/app_secrets.example.dart lib/core/config/app_secrets.dart
```

Then edit `lib/core/config/app_secrets.dart`:

```dart
class AppSecrets {
  AppSecrets._();

  static const String remoteHost = 'your-backend.example.com'; // your deployed host
  static const String localHost  = '192.168.x.x';              // your machine on LAN
  static const String localPort  = '8080';
}
```

> `app_secrets.dart` is gitignored, so your real URL never reaches GitHub. Toggle
> `useRemoteServer` in `lib/core/config/app_config.dart` to switch between the remote
> host and your local dev server.

### 4. (Optional) Firebase for push & Google sign-in

Push notifications and Google sign-in require Firebase configuration. The app **builds
and runs without it** — those features simply no-op until configured. See the full,
step-by-step guide in [Push notifications & Firebase (FCM) setup](#push-notifications--firebase-fcm-setup)
below.

### 5. Run

```bash
flutter run                 # run on a connected device/emulator
flutter run -d chrome       # run in the browser
```

For release builds (signing, etc.), see [`RELEASE_BUILD.md`](RELEASE_BUILD.md).

### 6. Tests

```bash
flutter test
```

---

## Push notifications & Firebase (FCM) setup

This section is **fully self-contained** — everything you need to enable push
notifications (and, by extension, Google sign-in, which uses the same Firebase project)
is here. Follow it start to finish.

### How it works (what's already built in the app)

The push notification client is **already written and wired**, and it is *guarded*: the
app builds and runs **without** any Firebase configuration. When config is missing, push
simply no-ops and you'll see this in the logs:

```
[fcm] Firebase not configured — push disabled
```

When config is present, the flow is:

1. **`FcmService.init()`** (called from `main.dart`) initializes Firebase, registers the
   background message handler, and sets up local notifications.
2. **`FcmService.start()`** (called from `app.dart` on login) requests notification
   permission, fetches the FCM token, and registers it with the backend via
   `POST /api/devices`. It also listens for token refresh and re-registers automatically.
3. **`FcmService.stop()`** (on logout) unregisters the device via `DELETE /api/devices/{token}`.
4. **Incoming messages:**
   - *Foreground* → shown via `flutter_local_notifications` (the OS won't show them itself).
   - *Background / terminated* → handled by `firebaseBackgroundHandler` (a top-level
     `@pragma('vm:entry-point')` function).
   - *Data type `CALL` / `CALL_END`* → routed to the native incoming-call UI (CallKit /
     Android full-screen intent) instead of a normal notification.
5. **Tapping a notification** deep-links to the conversation (`/chat/{conversationId}`),
   using the `conversationId` in the message's `data` map.

> **Server side:** the backend sends a push only to conversation members who are
> **offline** (not connected over WebSocket), not muted, and have notifications enabled.
> The backend needs its **own** `firebase-service-account.json` (Firebase Admin SDK) to
> *send* pushes — that credential is separate from the client's `google-services.json`
> and lives with the backend, never in this app.

### What's already configured in this repo

So you don't redo work that's already done:

- ✅ `firebase_core`, `firebase_messaging`, `firebase_auth`, `google_sign_in`, and
  `flutter_local_notifications` dependencies are in `pubspec.yaml`.
- ✅ The Google Services Gradle plugin is **already applied**:
  - `android/settings.gradle.kts` → `id("com.google.gms.google-services") version "4.4.2" apply false`
  - `android/app/build.gradle.kts` → `id("com.google.gms.google-services")`
- ✅ Android `applicationId` / `namespace` = `com.example.conviqo`.
- ✅ `google-services.json` is **gitignored** (so it never reaches GitHub).

**The only thing missing is your own Firebase project + its config file(s).**

### Step 1 — Create a Firebase project

1. Go to the [Firebase Console](https://console.firebase.google.com/).
2. Click **Add project**, give it a name (e.g. `conviqo`), and finish the wizard.
   - You can reuse the same project your backend uses for the Admin SDK.

### Step 2 — Register the Android app

1. In your Firebase project: **Add app → Android**.
2. **Android package name:** `com.example.conviqo`
   - This must match `applicationId` in `android/app/build.gradle.kts`. If you rename the
     package, change it in Firebase **and** in `build.gradle.kts` together.
3. (Optional) Add an app nickname and your debug SHA-1 (required later for Google sign-in
   — see Step 6).
4. Download **`google-services.json`**.
5. Place it at **exactly** this path:

   ```
   android/app/google-services.json
   ```

> The Gradle plugin is already wired, so once this file is in place, Android push works
> after a rebuild — no further Gradle edits required.

### Step 3 — (Recommended) Use the FlutterFire CLI

Instead of manually wiring each platform, the FlutterFire CLI generates everything
(`lib/firebase_options.dart` + native config) in one command:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

If you use it, update `Firebase.initializeApp()` in
`lib/features/notifications/fcm_service.dart` to:

```dart
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

> If you **don't** use the CLI, leave `Firebase.initializeApp()` as-is — on Android it
> picks up `google-services.json` automatically.

### Step 4 — iOS setup (optional, for iOS push)

1. In Firebase: **Add app → iOS**, using your iOS bundle identifier.
2. Download **`GoogleService-Info.plist`** and add it to `ios/Runner` (via Xcode so it's
   added to the target).
3. In Xcode, enable the **Push Notifications** and **Background Modes → Remote
   notifications** capabilities.
4. Create an **APNs authentication key** (Apple Developer portal) and upload it in
   **Firebase → Project settings → Cloud Messaging**.

> Android-only is perfectly fine to start with; iOS can be added later.

### Step 5 — Android 13+ notification permission

The app requests notification permission at runtime (`FirebaseMessaging.requestPermission()`).
On Android 13+ (API 33+) make sure the `POST_NOTIFICATIONS` permission is present in
`android/app/src/main/AndroidManifest.xml` (Flutter/Firebase plugins typically add this,
but verify if notifications don't appear):

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
```

### Step 6 — (Optional) Enable Google sign-in

Google sign-in uses the **same** Firebase project:

1. In **Firebase → Authentication → Sign-in method**, enable **Google**.
2. For Android, add your app's **SHA-1** (and SHA-256) fingerprints in
   **Project settings → Your apps**, then **re-download `google-services.json`** (the new
   one contains the OAuth client). Get your debug SHA-1 with:

   ```bash
   cd android && ./gradlew signingReport
   ```

3. The app exchanges the Google credential for a Firebase ID token and sends it to the
   backend at `POST /api/auth/google`.

### Step 7 — Run and verify

```bash
flutter run
```

On login you should see in the logs:

```
[fcm] Firebase initialized
[fcm] permission: authorized
[fcm] token: <first 20 chars>…
[fcm] token registered with backend ✓
```

**To test an actual push:** pushes only fire to **offline** recipients (the
skip-online rule). So:

1. Sign in on **two** accounts/devices.
2. **Background or close** the receiving device's app (so it's not WebSocket-connected).
3. Send a message from the other account.
4. The OS shows a notification → tapping it opens the conversation.

### Troubleshooting

| Symptom | Likely cause / fix |
|---------|--------------------|
| `[fcm] Firebase not configured — push disabled` | `google-services.json` missing or in the wrong path. Must be `android/app/google-services.json`. |
| `[fcm] token: NULL` | Google Play services unavailable (use a Play-enabled emulator/device) or permission denied. |
| `[fcm] token register FAILED` | Backend `/api/devices` unreachable or auth token invalid — check the backend host in `app_secrets.dart`. |
| Notification never arrives | Recipient is **online** (skip-online rule), muted, or has notifications disabled. Background the app and retry. |
| Google sign-in fails | SHA-1 not added in Firebase, or `google-services.json` not re-downloaded after adding it, or the Google provider isn't enabled. |

---

## Specifications & requirements

### Tooling

| Tool | Version / Notes |
|------|-----------------|
| Flutter SDK | with Dart SDK `>= 3.9.2` |
| Android | min SDK 21 (Android 5.0+) |
| iOS | CallKit support; camera/mic permissions required for calls |
| Firebase project | optional — needed only for FCM push & Google sign-in |

### Tech stack

| Layer | Technology |
|-------|------------|
| Framework | **Flutter** (Material 3) |
| Language | **Dart** |
| State management | **Provider** |
| Routing | **go_router** |
| Networking (REST) | **Dio** (with auth + token-refresh interceptors) |
| Real-time | **STOMP over WebSocket** (`stomp_dart_client`) |
| Voice/Video | **flutter_webrtc** + **flutter_callkit_incoming** + **permission_handler** |
| Push | **firebase_messaging** + **flutter_local_notifications** |
| Auth | **firebase_auth** + **google_sign_in** + JWT (backend-issued) |
| Secure storage | **flutter_secure_storage** |
| Local DB / cache | **sqflite**, **cached_network_image** |
| Media / files | **image_picker**, **file_picker**, **open_filex**, **path_provider** |
| Serialization | **json_serializable** / **json_annotation** (via `build_runner`) |

### Platforms

Android, iOS, Web, Windows, macOS, and Linux targets are present. Calls and push
notifications are primarily designed for Android & iOS.

---

## Architecture

Conviqo follows a **feature-first** structure. Cross-cutting concerns live under
`lib/core`, real-time plumbing under `lib/realtime`, and each product area is a
self-contained feature with its own `data` / `domain` / `state` / `presentation`
layers under `lib/features`.

### Frontend (this repo)

```
lib/
├── main.dart                  # App bootstrap (DI, Firebase guard, providers)
├── app.dart                   # Root MaterialApp + router wiring
│
├── core/                      # Cross-cutting infrastructure
│   ├── config/                # AppConfig + gitignored AppSecrets (backend host)
│   ├── network/               # DioClient, API envelope, exceptions
│   ├── storage/               # Secure token storage, call-auth cache
│   ├── db/                    # Local SQLite store
│   ├── router/                # go_router route table
│   ├── theme/                 # Colors, theme + chat-prefs controllers
│   ├── models/                # Shared models (User, Page, LoadStatus)
│   ├── utils/                 # Helpers (file URLs, time formatting)
│   └── widgets/               # Shared widgets (avatars, shell, state views)
│
├── realtime/                  # STOMP client + real-time event models
│
└── features/                  # One folder per product area
    ├── auth/                  # Login, register, verify email, reset password, Google
    ├── conversations/         # Conversation list
    ├── chat/                  # Messages, message bubbles, offline outbox
    ├── groups/                # Group creation & info
    ├── people/                # Contacts, blocking
    ├── call/                  # WebRTC call screen, call log, CallKit
    ├── files/                 # File repo, media viewer, attachment opener
    ├── notifications/         # FCM + local notifications, device registration
    ├── profile/ settings/     # Profile editing, settings, wallpaper, about
    └── splash/ alerts/        # Splash, alerts
```

**Layering within a feature**

```
presentation  →  state (Provider)  →  data (repository)  →  core/network (DioClient)
                                    →  realtime (STOMP)        ↘ REST / WebSocket → backend
```

- **presentation** — screens & widgets, listen to providers.
- **state** — `ChangeNotifier` providers holding UI state and orchestrating calls.
- **data** — repositories that translate domain operations into REST/STOMP calls.
- **domain** — plain models for the feature.

**Networking contract**

- All REST traffic goes through `DioClient`, which attaches a `Bearer` access token and
  an `X-Request-Id`, unwraps the backend's `{ success, data, error }` envelope, and
  transparently refreshes the token on `401` before retrying.
- Tokens are persisted in `flutter_secure_storage`.

### Backend (separate repo)

The backend is a **separate server application** (not in this repo) that exposes the
APIs this client consumes. From the client's perspective it provides:

```
Backend server
├── REST API           (/api/...)         # users, conversations, messages, files, etc.
│   └── returns a { success, data, error } envelope
├── Auth               (/api/auth/...)    # login, register, refresh, Google token exchange
│   └── issues JWT access tokens (+ refresh)
├── Real-time          (/ws/websocket)    # STOMP over WebSocket for live messaging/events
├── File storage                          # upload/download of media & attachments
├── Push fan-out                          # sends FCM pushes to offline members
└── Call signaling                        # high-priority FCM data pushes drive WebRTC calls
```

> Media (WebRTC voice/video) is peer-to-peer over STUN; the backend is used only for
> **signaling** (call setup), not for relaying media.

### How frontend & backend connect

```
┌──────────────────────────────┐                       ┌──────────────────────────────┐
│        Conviqo (Flutter)      │                       │        Backend server          │
│                               │   HTTPS  /api/...     │                                │
│  DioClient  ───────────────────────────────────────▶ │  REST + Auth (JWT)             │
│                               │   (Bearer JWT)        │                                │
│  RealtimeClient ──────────────────────────────────▶  │  STOMP  /ws/websocket          │
│   (STOMP/WS)                  │   wss://              │                                │
│                               │                       │                                │
│  FCM ◀──────────────────────────────────────────────  │  Push fan-out (FCM)           │
│                               │   data push           │                                │
│  WebRTC ◀───── STUN/P2P ─────▶ (other peer)           │  Call signaling only           │
└──────────────────────────────┘                       └──────────────────────────────┘
```

- The host the client points at is set in `lib/core/config/app_secrets.dart` (gitignored)
  and assembled into base URLs in `lib/core/config/app_config.dart`.
- HTTPS/`wss` are used against the remote host; plain `http`/`ws` against a local dev server.

---

## Backend repository

The backend lives in a **separate repository**. It is not publicly published here — if
you'd like to run Conviqo end-to-end, **you can request access to the backend**:

- **Backend repo:** https://github.com/Shivam-kushwah/conviqo-serv
- **Request access / contact:** rudrashiva2731@gmail.com

---

## Disclaimer

> ⚠️ **This project is provided for educational purposes only.**
>
> It is intended to demonstrate building a full-featured, real-time chat client with
> Flutter and a companion backend. **Do not misuse it** — do not use it to harass,
> surveil, or harm others, to transmit unlawful content, or in any way that violates
> applicable laws or the terms of the third-party services it integrates (Firebase,
> Google, etc.). You are solely responsible for how you deploy and use this software.
> The author provides it "as is", without warranty of any kind.
