# Many Hands mobile app (Flutter)

The Many Hands website rebuilt as a native Android and iOS app with Flutter. It uses the same Firebase project and the same `firestore.rules` as the website, so both show the same members, issues, tasks, comments and chats.

**Download:** <https://digiey-tech.github.io/many-hands/download.html>

- Android: <https://github.com/digiey-tech/many-hands/releases/download/app/many-hands.apk>
- iPhone: <https://github.com/digiey-tech/many-hands/releases/download/app/many-hands.ipa>

## What's in it

Everything on the website:

- Log in, sign up, password reset, and editing your profile.
- **Home:** your tasks, tasks that need someone, and active issues.
- **Issues:** search and filter, an issue's health and task board, issue discussion, and creating, editing and deleting issues.
- **Tasks:** take a task, set its status, give it back, reassign (issue owners), comments, and a form that shows each person's workload.
- **Members:** the directory and profiles with Message, Call, Text and Email buttons.
- **Chat:** public rooms and one-to-one messages.
- **Calendar:** every issue and task with a due date, by month.
- **Admin:** kick members, let them back in, and edit or delete any issue. This only appears for admins.
- Dark mode.

Plus the two new features:

- **Voice-to-text:** every search box, title, description, comment and message box has a mic button. It uses the phone's own speech recognition.
- **AI search:** its own tab in the bottom bar, also reachable from **Ask AI search** on Home. Ask in plain words, typed or spoken. A spoken question is searched as soon as you stop talking. It uses Gemini through Firebase AI Logic, the same way as the website (see the main README, step 8).

## Installing on an iPhone

The iOS build is **unsigned**, because signing needs a paid Apple Developer account. To install it:

1. Download `many-hands.ipa` on a Mac or Windows PC.
2. Install [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io) and connect the iPhone with a cable.
3. Drag the `.ipa` in and sign in with any Apple ID. A free one works.
4. On the iPhone, open **Settings › General › VPN & Device Management** and trust that Apple ID. On iOS 16 and later, also turn on **Settings › Privacy & Security › Developer Mode**.

With a free Apple ID the app must be re-signed every 7 days. AltStore can do this automatically over Wi-Fi.

## How the downloads are built

[`.github/workflows/mobile.yml`](../.github/workflows/mobile.yml) runs on every push to `main` that changes `mobile/`, and you can also start it by hand from **Actions › Build mobile apps › Run workflow**. It:

1. Runs `flutter analyze` and `flutter test`.
2. Builds a signed release APK on Linux.
3. Builds an unsigned IPA on a macOS runner.
4. Uploads both to the GitHub release tagged `app`, replacing the previous files, so the download links never change.

The Android release key is stored in these repository secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` and `ANDROID_KEY_ALIAS`. Every build is signed with the same key, so a new APK installs over the old one. Keep a backup of the key: if it's lost, people have to uninstall the app before they can install a new build.

## Running it yourself

You need Flutter 3.47 or newer and Android Studio (for Android), or a Mac with Xcode (for iOS).

```bash
cd mobile
flutter pub get
flutter run            # on a connected phone or emulator
flutter test           # unit tests for the shared logic
flutter build apk      # release APK in build/app/outputs/flutter-apk/
```

Release builds on your own computer are signed with `android/key.properties`, which is never committed. Without it they fall back to the debug key.

## Code map

| Path | What's there |
| --- | --- |
| `lib/main.dart` | Startup, theme, the login gate, and the bottom tabs |
| `lib/data/store.dart` | Who is signed in, plus live lists of members, issues and tasks |
| `lib/data/api.dart` | Every Firestore write, shaped to pass `firestore.rules` |
| `lib/logic/` | Pure logic ported from the website (dates, health labels, filters, phone numbers, dictation text, AI search catalog), covered by `test/logic_test.dart` |
| `lib/services/` | Speech recognition and the Gemini call |
| `lib/screens/` | One file per area: auth, home, issues, tasks, members, chat, calendar, search, admin |
| `lib/ui/` | Theme colors (from the website's `theme.css`), shared widgets, and navigation |
