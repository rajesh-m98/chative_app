# CHATIVE — Enterprise AI Copilot for SAP Business One

**CHATIVE** is a sleek, dark-themed Flutter mobile application that brings real-time conversational business intelligence for **SAP Business One (SAP HANA)** to Android and iOS devices. Users sign in seamlessly using company-prefixed credentials, ask natural-language questions, view streamed Markdown insights, inspect generated SQL, explore interactive charts, and export formatted Excel reports directly from their phone.

---

## Key Features

- **Multi-Tenant Prefix Routing:** Resolves each client's dedicated SAP B1 backend URL dynamically from the username prefix (e.g., `PAI_JOHN` → `pai`), enabling one mobile app to serve multiple organizations with zero hardcoded client endpoints.
- **Live Streaming AI Answers:** Streams responses token-by-token over NDJSON with rich Markdown tables, expandable SQL & table routing details, clarification option chips, and suggested follow-up queries.
- **Native Interactive Charts:** Automatically renders bar, line, area, and pie charts natively on mobile using `fl_chart`.
- **One-Tap Excel Reports:** Generates and opens full `.xlsx` exports directly on the device, including a fast follow-up export path.
- **Voice-to-Text Query Input:** Built-in microphone dictation for hands-free business queries.
- **Per-User Chat History:** Saves recent conversations locally per organization and user with instant new-chat creation.
- **In-App Client Registry Manager:** Dedicated admin mode for Techative administrators to add, edit, and remove client endpoints securely via JWT authentication.
- **Mandatory Version Gate & In-App Updates:** Integrates Google Play In-App Updates (`in_app_update`) alongside a server-side minimum build check so users stay on supported releases.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Mobile Framework** | Flutter 3 / Dart 3 |
| **State & Storage** | `flutter_secure_storage`, `shared_preferences` |
| **Networking** | `http` (REST + NDJSON Streaming) |
| **UI & Visualization** | `flutter_markdown_plus`, `fl_chart` |
| **Voice & Files** | `speech_to_text`, `flutter_tts`, `path_provider`, `open_filex` |
| **Play Store Updates** | `in_app_update`, `package_info_plus`, `url_launcher` |
| **Registry Backend** | Vercel Serverless API + Supabase (`aichatbot.techative.in`) |

---

## Project Structure

```text
lib/
├── main.dart                         # App entry, session restore & force-update gate
├── models/models.dart                # Client, session, message & chart models
├── theme/chative_theme.dart          # Sleek dark palette & Material 3 theme
├── services/
│   ├── registry_service.dart         # Client prefix lookup & admin CRUD client
│   ├── sap_chat_service.dart         # SAP login, NDJSON streaming & Excel download
│   ├── voice_service.dart            # Speech-to-text & audio helpers
│   └── app_update_service.dart       # Play Store immediate update & version check
├── screens/
│   ├── login_screen.dart             # Prefix login & Techative admin switch
│   ├── admin_clients_screen.dart     # In-app client URL management (Add/Edit/Delete)
│   ├── chat_screen.dart              # Streaming copilot UI, drawer & composer
│   └── force_update_screen.dart      # Blocking update prompt for outdated builds
└── widgets/
    ├── chart_card.dart               # Native bar, line, area & pie chart renderer
    └── voice_only_sheet.dart         # Voice assistant modal sheet
```

---

## Getting Started

### Prerequisites
- Flutter SDK (`3.47+` recommended)
- Android Studio / Android SDK (for Android builds)
- Xcode (for iOS builds on macOS)

### Local Setup & Verification

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

---

## Release Build (Google Play Store)

1. Configure your Android upload keystore in `android/key.properties` and update signing in `android/app/build.gradle.kts`.
2. Increment `version:` in `pubspec.yaml` (for example `1.0.0+1` → `1.0.1+2`).
3. Build the signed Android App Bundle:

```powershell
flutter build appbundle --release
```

The output bundle is generated at `build/app/outputs/bundle/release/app-release.aab`.
