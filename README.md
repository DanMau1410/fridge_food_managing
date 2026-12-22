# Fridge Food Managing

Personal app to manage the food stored in the fridge, so you can plan your cooking and not let food go bad.

## Status

Early stage. The app currently shows an empty "My Fridge" screen (`lib/main.dart`); inventory, expiry tracking and recipe suggestions are still to be built.

## Tech stack

- Flutter (Dart SDK `^3.13.5`), targeting Android, iOS, web, Windows, macOS and Linux
- Lints: `flutter_lints` (see `analysis_options.yaml`)

## Project layout

- `lib/` – application code (entry point: `lib/main.dart`)
- `test/` – widget tests
- `Dockerfile`, `docker-compose.yml` – containerized web/Linux workflow
- `android/ ios/ web/ windows/ macos/ linux/` – platform runners

## Running locally

```bash
flutter pub get
flutter run
flutter analyze && flutter test
```

## Emulator mode (web and Android phone)

Emulator mode points the app's Auth and Firestore at the local [Firebase Emulator Suite](firebase/README.md) instead of the real project. Nothing reaches real Firebase, and every account you create is throwaway.

### What switches it on

The build flag `--dart-define=USE_EMULATOR=true`, read in [lib/main.dart](lib/main.dart) as `bool.fromEnvironment('USE_EMULATOR')`. Without it, the app uses the real project from `lib/firebase_options.dart`.

- The editor's Run button doesn't pass the flag (there's no `.vscode/launch.json`), so use the terminal commands below.
- `docker compose up dev` doesn't pass it either.

### Where the ports are defined

| Service | Port | Defined in |
|---|---|---|
| Auth emulator | 9099 | [firebase/firebase.json](firebase/firebase.json) (`emulators.auth.port`) and [lib/main.dart](lib/main.dart) (`useAuthEmulator`) |
| Firestore emulator | 8085 | [firebase/firebase.json](firebase/firebase.json) (`emulators.firestore.port`) and [lib/main.dart](lib/main.dart) (`useFirestoreEmulator`) |
| Emulator UI | 4000 | [firebase/firebase.json](firebase/firebase.json) (`emulators.ui.port`) |
| Web dev server | 8080 | the `--web-port` flag below; also `.claude/launch.json`, `Dockerfile` and `docker-compose.yml` |

- **To change an emulator port,** change it in `firebase/firebase.json`, in `lib/main.dart` and in the `adb reverse` commands below.
- **Why 8085:** Firestore's default, 8080, is taken by the web dev server.
- **Project id:** the emulators run as `demo-fridge` ([firebase/.firebaserc](firebase/.firebaserc)). The `demo-` prefix means they can never reach real Firebase.

### One-time setup

- Node 26 (pinned in [firebase/.nvmrc](firebase/.nvmrc)) and Java 21 or newer, for the emulators.
- The emulator tooling:

  ```bash
  cd firebase && npm ci
  ```

- For the phone: USB debugging is on, and `adb devices` lists the phone as `device`.

### 1. Start the emulators (each session)

```bash
cd firebase && npm run emulators
```

- Wait for `All emulators ready! It is now safe to connect your app.`, and leave this terminal running.
- The Emulator UI is at http://localhost:4000.
- Data resets on every restart. Only `firebase/seed/` is loaded.

### 2a. Web

In a second terminal, from the project root:

```bash
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

Without Chrome, serve the app and open http://localhost:8080 in any browser:

```bash
flutter run -d web-server --web-port 8080 --dart-define=USE_EMULATOR=true
```

**Expect:**
- the browser console logs `Using Firebase emulators (Auth :9099, Firestore :8085)`
- a red strip at the bottom of the page says "Running in emulator mode. Do not use with production credentials."

### 2b. Android phone over USB

The app connects to `localhost` on every platform (`automaticHostMapping: false` in `lib/main.dart`). `adb reverse` makes the phone's `localhost:9099` and `localhost:8085` reach this computer over the USB cable. The emulators stay bound to `localhost`; never bind them to `0.0.0.0`.

In a second terminal, from the project root:

```bash
adb reverse tcp:9099 tcp:9099 && adb reverse tcp:8085 tcp:8085
```

```bash
adb reverse --list
```

Expect two lines, `tcp:9099 tcp:9099` and `tcp:8085 tcp:8085`. The forwards are lost when the phone is unplugged or adb restarts, so rerun the command then.

```bash
flutter run -d DEVICE_ID --dart-define=USE_EMULATOR=true
```

`DEVICE_ID` is the id or name `flutter devices` shows for the phone. The same steps work on an Android emulator (AVD).

**Expect:** the terminal prints `I/flutter (…): Using Firebase emulators (Auth :9099, Firestore :8085)`. If that line is missing, the app is talking to the real project: press `q` and rerun with the flag.

### 3. Try it

1. On **Sign in**, tap **New here? Create an account**.
2. Enter any made-up email, a password of at least 6 characters and, optionally, a display name. Tap **Create account**.
3. On **Choose a username**, enter 3–20 characters (`a–z`, `0–9`, `_`) and tap **Continue**. The Food / Groceries / Recipes shell opens.

The Emulator UI's **Authentication** tab lists the new account. The seed accounts are in [firebase/README.md](firebase/README.md).

### Troubleshooting

| You see | Cause | Fix |
|---|---|---|
| "Something went wrong. Try again." or "No connection…" on **Create account** | The emulators aren't running, or (phone) the `adb reverse` forwards are missing | Step 1, then rerun the `adb reverse` command |
| No `Using Firebase emulators` line | The app was started without `--dart-define=USE_EMULATOR=true` | Stop it and rerun with the flag |
| The app opens on **Choose a username**, or on an account that no longer exists | The emulators restarted with fresh data, but the app kept the old session | **Sign out** (on Choose a username, or under the shell's account icon). If that fails, phone: `adb shell pm clear com.danmau1410.fridge_food_managing`; web: clear the site data for `localhost` |
| Phone: **Continue with Google** shows "Something went wrong", or the account picker closes by itself | The debug key's SHA-1 isn't registered. The picker asks real Google, even in emulator mode | Firebase console → Project settings → the Android app → Add fingerprint. Print it with `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android` (the file is `~/.config/.android/debug.keystore` when `XDG_CONFIG_HOME` is set) |
| The Emulator UI's Firestore tab doesn't show the app's docs | The app was built before the named `demo-fridge` app in `lib/main.dart` | Rebuild with the current code |

## Docker

- Dev server (web): `docker compose up dev` → http://localhost:8080
- Release web build with nginx: `docker compose up --build web` → http://localhost:8081
- Analyze + tests: `docker compose run --rm test`

Containers cover web/Linux-side tooling only; iOS/macOS builds need a Mac and Windows desktop builds need Windows. The Docker image pins Flutter via the `FLUTTER_VERSION` build arg.

## Branches

`main` is the stable branch; day-to-day work happens on `dev`.
