# Spec: Fridge Food Managing

> Status: **approved** · Last updated: 2026-12-22
> This is the project-wide spec and the index of module specs (see [Capability map](#capability-map)).
> It is a living document: update it before changing any decision it records.
> How the work gets done is in [WORKFLOW.md](WORKFLOW.md). Security rules are in [SECURITY.md](SECURITY.md).

## Objective

A cross-platform app (Android phone + web for computers in v1) where a **household**, for example a couple sharing one fridge, keeps track of the food at home, shops together from a live shared list, and finds recipes they can cook with what they have.

**Users:** people who share food storage and shopping, usually 2–4 per household. Each person has their own account and a unique username. People join a household by invite.

**User stories**

1. As a household member, I see what's in the fridge, freezer and cabinet, with quantity, when it was bought and when it expires, so we use food before it goes bad.
2. As a household member, I share that inventory with everyone in my household. Any change one of us makes shows up for the others within seconds.
3. As a shopper, I keep a grocery list shared with my household. When we split up in the store, we check items off on our own phones and see each other's checks live, even with patchy signal.
4. As a shopper, when I finish the trip, the items I bought move into the inventory automatically.
5. As a planner, I get restock suggestions (items below a minimum I set, or things we buy regularly that ran out) with healthy items first, and add them to the list in one tap.
6. As a cook, I browse recipes (our own, a starter set, or ideas from a public recipe site) and filter them by name, by what we can cook now, or by the ingredients I pick. I can add a recipe's missing items, or all of them, to the grocery list.
7. I can use the app in English or Spanish.

**Success looks like:** see [Success criteria](#success-criteria).

## Tech Stack

| Layer | Choice |
|---|---|
| UI framework | Flutter **3.47.6** / Dart **3.13.5**, pinned (see [DevOps Stage 0](#stage-0-baseline)) |
| Targets (v1) | **Android + web**. iOS/Windows/macOS later. Linux desktop is not supported by FlutterFire, so local dev runs as web or on an Android emulator |
| Architecture | Flutter's official MVVM guide: views → `ChangeNotifier` view models → repositories → services, wired with **`provider`** |
| Backend | Firebase **Auth** (email/password + Google) and **Cloud Firestore** (real-time listeners, offline persistence). Spark (free) plan, no Cloud Functions |
| Recipe ideas | TheMealDB public API v1 (`https://www.themealdb.com/api/json/v1/1/`) |
| i18n | `flutter_localizations` + `intl`, ARB files, `flutter gen-l10n` (EN + ES) |
| Runtime packages | `firebase_core`, `firebase_auth`, `cloud_firestore`, `provider`, `google_sign_in_android` + `google_sign_in_platform_interface` (Android only; approved 2026-11-24), `http`, `intl`, `flutter_localizations` (sdk), `flutter_web_plugins` (sdk; Flutter's generated web plugin registrant imports it, and `firebase_core_web` ≥ 3.12 no longer brings it in) |
| Dev packages | `flutter_test`, `flutter_lints`, `fake_cloud_firestore`, `firebase_auth_mocks` |
| Rules tooling | `firebase/` Node project: `firebase-tools`, `@firebase/rules-unit-testing`, Node's built-in `node --test` |
| Release tooling | GitHub Actions, environment `production`; `google-github-actions/auth` for Workload Identity Federation (approved 2026-11-19) |

Package versions are the latest stable at install time and are then locked: `pubspec.lock` and `firebase/package-lock.json` are committed. Any package not in this table needs approval first (see [Boundaries](#boundaries)).

**Google sign-in** uses `signInWithPopup` on web. On Android, `google_sign_in`'s Android implementation shows the system account picker (Credential Manager), and its ID token signs in through `signInWithCredential`. The app depends on `google_sign_in_android` and the shared `google_sign_in_platform_interface`, not the umbrella `google_sign_in`: that one also registers a web plugin that loads Google's sign-in script on every page load, which web never uses. (`signInWithProvider` was tried first: it opened the default browser, which stayed in front after sign-in, and a second submit crashed firebase-auth. Decided 2026-11-24.) Android needs the app's SHA-1/SHA-256 registered in the Firebase console, even against the emulators, since the picker asks real Google. The web client ID comes from `google-services.json`.

## Commands

```bash
# Setup
flutter pub get
flutterfire configure --platforms=android,web     # once, after the Firebase project exists (developer; done)
cd firebase && npm ci                             # rules/emulator tooling

# Quality gate (same checks as CI)
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
cd firebase && npm test                           # security rules tests (runs firebase emulators:exec)
docker compose run --rm test                      # all Flutter checks in the pinned container

# Run (dev)
cd firebase && npm run emulators                  # auth + firestore emulators with the seed (UI: http://localhost:4000)
flutter run -d chrome --dart-define=USE_EMULATOR=true
flutter run -d web-server --web-port 8080 --dart-define=USE_EMULATOR=true   # no Chrome: open http://localhost:8080
adb reverse tcp:9099 tcp:9099 && adb reverse tcp:8085 tcp:8085   # Android (phone or AVD): forward the emulator ports over USB
flutter run -d <android-device-id> --dart-define=USE_EMULATOR=true
docker compose up dev                             # web dev server in the pinned container -> http://localhost:8080

# Build
flutter build web --release
flutter build apk --release
docker compose up --build web                     # nginx-served release build -> http://localhost:8081

# Deploy: runs inside the approved release workflow (see Release). By hand: ask first, every time
cd firebase && npx firebase deploy --project prod --only firestore:rules,firestore:indexes   # .firebaserc defaults to demo-fridge
```

Emulator ports: Firestore **8085** (8080 is taken by the web dev server), Auth **9099**, Emulator UI **4000**. Emulator project id: `demo-fridge`.

## Project Structure

```
lib/
  main.dart                      → entry: Firebase init, emulator switch, provider wiring, runApp
  firebase_options.dart          → generated by flutterfire (public config, committed)
  config/                        → dependency wiring (providers), constants (thresholds, URLs)
  domain/
    models/                      → plain Dart models: FoodCategory, StorageLocation, Unit, Quantity,
                                   InventoryItem, GroceryItem, HistoryEntry, StockLevel, Recipe, …
    *.dart                       → pure logic: item_key, units, suggestions, recipe_availability,
                                   mealdb_measure_parser (no Flutter, no Firebase imports)
  data/
    repositories/                → <feature>_repository.dart: Firestore reads/writes → domain models
    services/                    → themealdb_service.dart (HTTP)
  ui/
    core/                        → app shell, theme, shared widgets (quantity field, date field, badges)
    <feature>/view_models/       → <feature>_view_model.dart (ChangeNotifier)
    <feature>/widgets/           → <feature>_screen.dart + feature widgets
  l10n/
    app_en.arb, app_es.arb       → every user-facing string
assets/
  seed_recipes.json              → starter recipes (EN + ES)
test/                            → mirrors lib/ (domain/, data/, ui/)
firebase/
  firebase.json, .firebaserc     → emulator config, project alias
  firestore.rules                → security rules (the trust boundary)
  firestore.indexes.json
  test/*.test.js                 → rules tests (node --test)
  seed/                          → emulator seed export (committed)
  package.json, package-lock.json
.github/workflows/ci.yml         → CI
.claude/
  CLAUDE.md                                → entry point, loaded by every session
  specs/SPEC.md, specs/SPEC-<module-id>.md → what we build
  specs/WORKFLOW.md                        → how agents and the developer work together
  specs/SECURITY.md                        → security rules
  tasks/plan.md, tasks/todo.md             → plan and tasks for the current stage
  tasks/NEEDS-YOU.md                       → open steps for the developer
  worktrees/                               → lane agents' checkouts (never committed)
```

Feature folders under `lib/ui/` are `auth`, `household`, `inventory`, `grocery`, `suggestions`, `recipes`, `discover`.

## Code Style

`flutter_lints` + `dart format` (CI-enforced), following Effective Dart. One real example of the house style:

```dart
// lib/data/repositories/inventory_repository.dart
class InventoryRepository {
  InventoryRepository(this._db, this._householdId);

  final FirebaseFirestore _db;
  final String _householdId;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('households').doc(_householdId).collection('inventory');

  Stream<List<InventoryItem>> watchAll() => _items.snapshots().map(
        (snap) => snap.docs.map(InventoryItem.fromFirestore).toList(),
      );
}

// lib/ui/inventory/view_models/inventory_view_model.dart
class InventoryViewModel extends ChangeNotifier {
  InventoryViewModel(this._repo) {
    _sub = _repo.watchAll().listen(
      (items) {
        _items = items;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _error = e;
        notifyListeners();
      },
    );
  }

  final InventoryRepository _repo;
  late final StreamSubscription<List<InventoryItem>> _sub;
  List<InventoryItem>? _items; // null = still loading
  Object? _error;

  List<InventoryItem>? get items => _items;
  Object? get error => _error;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
```

Conventions:
- **Files** use `snake_case.dart`, **types** use `PascalCase`, and **members** use `camelCase`. One screen per file: `<feature>_screen.dart`.
- **Layers only call downward**: widgets → view models → repositories → Firebase/HTTP. Widgets never touch Firestore. Repositories return domain models, never snapshots.
- **Pure logic** lives in `lib/domain/` with no Flutter/Firebase imports, so it is unit-testable without fakes.
- **Firestore** field names are `camelCase`. Date-only fields are `yyyy-MM-dd` strings. Instants are `Timestamp`. Enums are stored by `name`.
- **Strings**: every user-facing string goes through `AppLocalizations.of(context)` and exists in both ARB files.
- **Comments** only explain *why*. Known shortcuts get `// shortcut: <limit>, <when to upgrade>`.
- **Keep it small**: no abstraction, option or config until a second caller needs it.

## Testing Strategy

| Level | What | Tool | Where |
|---|---|---|---|
| Unit | Pure logic: `itemKey`, unit conversion, suggestions, recipe availability, TheMealDB measure parsing, Finish-trip defaults | `flutter test` | `test/domain/` |
| Repository / view model | Firestore reads/writes, batches, transactions, auth flows | `fake_cloud_firestore`, `firebase_auth_mocks` | `test/data/`, `test/ui/**/view_models/` |
| Widget | Each screen renders states (loading/empty/data/error), validation, key interactions, EN + ES | `WidgetTester` with fake repositories | `test/ui/` |
| Security rules | Every allow **and** deny path (membership, invites, usernames, user docs) | Firestore emulator + `@firebase/rules-unit-testing` | `firebase/test/` |
| Manual | Two accounts in one household, Android ↔ web, real-time + offline | Emulator, then prod | The stage's checkpoint in `todo.md` |

- There's no percentage coverage target. Every pure function, every repository write path and every rule must have a test.
- Logic that depends on time takes `today`/`now` as a parameter, so tests are deterministic.
- A bug fix starts with a failing test that reproduces it.
- `integration_test` is not used in v1.

## Boundaries

The full lists are in WORKFLOW.md ([who may do what](WORKFLOW.md#who-may-do-what), [ask first](WORKFLOW.md#ask-first), [never](WORKFLOW.md#never)) and SECURITY.md. The ones that shape the product:

- **Always**
  - Meet the [merge bar](WORKFLOW.md#merge-bar) before anything reaches `dev`.
  - Put every UI string in both `app_en.arb` and `app_es.arb`.
  - Keep household data only under `households/{hid}/…`, protected by membership rules.
  - Update the relevant spec *before* changing a decision it records.
  - Make schema changes additive only (new optional fields; readers default missing ones).
- **Ask first**
  - Dependencies not in the [Tech Stack](#tech-stack), data-model or rules changes beyond the specs, changes to the real Firebase project outside a release run, anything that costs money, new platforms, `go_router`, destructive migrations.
- **Never**
  - Agents never merge into `main`, push tags, approve production runs or publish releases.
  - Loosen rules to `allow read, write: if true`, weaken failing tests, commit secrets, or point tests at the real Firebase project.

## Capability Map

Map approved 2026-11-12. Module specs: `app-foundation` and `identity` approved earlier, the other six approved 2026-12-22 with their proposed defaults. Module ids are stable; specs, plans and tasks refer to them.

| Module id | Responsibility | Depends on | Spec |
|---|---|---|---|
| `app-foundation` | Firebase init (Android + web), emulator switch, app shell + navigation, theme, EN/ES l10n, shared models (FoodCategory, StorageLocation, Unit, Quantity, `itemKey`), `firebase/` rules + emulator test harness | — | [SPEC-app-foundation.md](SPEC-app-foundation.md) |
| `identity` | Email + Google sign-in/out, password reset, unique username claim, user profile doc | app-foundation | [SPEC-identity.md](SPEC-identity.md) |
| `households` | Create household, invite by username, accept/decline/cancel, leave, members list; membership rules for all household data | identity | [SPEC-households.md](SPEC-households.md) |
| `inventory` | "Food Managing": items in fridge/freezer/cabinet with quantity, bought date, expiry; expiring-soon badges; add/edit/consume/delete; purchase + consumption history | households | [SPEC-inventory.md](SPEC-inventory.md) |
| `grocery-list` | Live shared list; manual add; check/uncheck while shopping; sort A–Z or group by category; category filter; Finish trip → inventory | households, inventory | [SPEC-grocery-list.md](SPEC-grocery-list.md) |
| `restock-suggestions` | Minimum stock levels + history-based suggestions, healthy-first, one-tap add to grocery list | inventory, grocery-list | [SPEC-restock-suggestions.md](SPEC-restock-suggestions.md) |
| `recipes` | Household recipes (CRUD) + seeded starter set; required/optional ingredients; sort/filter A–Z, by availability, by selected ingredients; add all/missing to grocery list | inventory, grocery-list | [SPEC-recipes.md](SPEC-recipes.md) |
| `recipe-discovery` | Browse TheMealDB (search, by ingredient, random); import into household recipes | recipes | [SPEC-recipe-discovery.md](SPEC-recipe-discovery.md) |

**Build order:** Stage 0 DevOps baseline ✓ → `app-foundation` ✓ → `identity` (in progress) → `households` → `inventory` → `grocery-list` → `restock-suggestions` ∥ `recipes` → `recipe-discovery`

**What can run side by side.** Each module spec has a Build lanes table for the work inside its stage. Across stages, these lanes don't need the stage before them and can fill free capacity:

| While this stage is being built | These can run beside it | Why they're safe |
|---|---|---|
| `identity` close (release pipeline) | `households`: rules, KI-3 cache wipe | Different files from the release pipeline |
| `households` | `recipe-discovery`: measure parser and TheMealDB service · `recipes`: starter recipe texts | Need only `Unit` and `Quantity` from `app-foundation` |
| `inventory` (after its contract PR) | `recipes`: availability and filter logic | Pure Dart over the inventory models |
| `grocery-list` (after its contract PR) | `restock-suggestions`: suggestion logic | Pure Dart over the inventory and grocery models |
| `restock-suggestions` ∥ `recipes` | each other | Separate folders; the rules lanes take turns |

The current stage goes first: early lanes only use spare capacity. Pure code with no screen can merge at any time. An early lane that changes rules or existing behavior merges only after the current stage's `release/v0.<stage>.0` is cut, so a release never deploys rules for a feature it doesn't have.

**Out of scope for v1:**
- Item position inside the fridge. Planned for later; Firestore is schemaless, so adding the field later needs no migration.
- Push/expiry notifications (need FCM + Cloud Functions/Blaze).
- Multiple households per user.
- Removing other members.
- iOS/Windows/macOS builds.
- Deep-link URLs/`go_router`.
- An in-app language switch (the app follows the device language).

## Data Model (Firestore)

Each collection is owned by exactly one module; that module's spec defines its fields, validation and rules in detail.

| Path | Fields | Owner |
|---|---|---|
| `users/{uid}` | username, displayName, householdId? | identity (householdId written by households) |
| `usernames/{username}` | uid | identity |
| `invites/{hid}_{toUid}` | householdId, householdName, fromUid, fromUsername, toUid, createdAt | households |
| `households/{hid}` | name, memberIds[], createdBy, recipesSeeded | households (recipesSeeded written by recipes) |
| `households/{hid}/inventory/{id}` | name, itemKey, category, location, quantity, unit, acquiredOn, expiresOn?, addedBy, updatedAt | inventory |
| `households/{hid}/history/{id}` | itemKey, name, category, type (purchased\|consumed), quantity, unit, at, by | inventory |
| `households/{hid}/grocery/{id}` | name, itemKey, category, quantity, unit, checked, checkedBy?, addedBy, createdAt, source (manual\|suggestion\|recipe) | grocery-list |
| `households/{hid}/stockLevels/{id}` (id made from the `itemKey`) | name, category, minQuantity, unit | restock-suggestions |
| `households/{hid}/recipes/{id}` | title, servings?, steps, ingredients[{name, itemKey, quantity?, unit?, optional, note?}], source (own\|seed\|themealdb), externalId?, createdBy, updatedAt | recipes (themealdb imports via recipe-discovery) |

**Cross-module rules**
- **Item identity**: items match across inventory, grocery list and recipes by `itemKey(name)`: trimmed, lowercased, inner whitespace collapsed, diacritics stripped (`" Jalapeño  Peppers"` → `"jalapeno peppers"`). Name fields autocomplete from names already known in the household, so keys converge.
  - `shortcut:` there is no plural or language matching ("tomato" ≠ "tomatoes" ≠ "tomate"). Upgrade to a synonyms table if mismatches bother users.
- **Units**: `pcs`; mass `g`, `kg`; volume `ml`, `l`, `tsp` (5 ml), `tbsp` (15 ml), `cup` (240 ml). Quantities convert only within the same dimension. Comparing across dimensions (e.g. pcs vs g) gives "amount unknown".
- **Categories** (shared enum): see [SPEC-app-foundation.md](SPEC-app-foundation.md#food-categories). It defines each category's healthy flag, default storage location and default shelf life.
- **Dates**: date-only fields are `yyyy-MM-dd` strings in the device's local calendar. Instants are `Timestamp`.
- **Offline**: Firestore persistence is on for Android (default) and web (enabled explicitly). Writes made offline queue and sync on reconnect. Transactions need a connection; batches don't.

## DevOps & Delivery

Goals: **stable** (nothing reaches `dev`/`main` without green checks), **backtrackable** (every merge and release can be reverted or rebuilt), **reproducible** (same toolchain and locked dependencies locally, in Docker and in CI).

Stages 0 and 1 are done (`v0.0.0`, `v0.1.0`). Their sections stay because the conventions still apply.

### Collaboration protocol

See [WORKFLOW.md](WORKFLOW.md). In short: agents plan, build, review and merge into `dev`. The developer approves specs, owns `main` and releases, and gets a short [brief](WORKFLOW.md#the-brief) when a step needs them.

### Stage 0: Baseline

One PR to `dev`, before any feature code.

- **Toolchain pin**: `environment: flutter: 3.47.6` in `pubspec.yaml`, so `flutter pub get` refuses any other Flutter version. The Dockerfile `ARG FLUTTER_VERSION` must match; a mismatch makes the Docker `pub get` fail, so the pin checks itself.
- **Locked deps**: CI runs `flutter pub get --enforce-lockfile`.
- **CI** (`.github/workflows/ci.yml`), on every PR and on pushes to `dev`/`main`, job `flutter`: `subosito/flutter-action` (`flutter-version-file: pubspec.yaml`, cache on) → `pub get --enforce-lockfile` → format check → `flutter analyze` → `flutter test` → `flutter build web --release`.
- **Local = CI**: the `test` service in `docker-compose.yml` runs the same commands.
- **Branch model**: `main` holds released stages only. `dev` is integration. Work happens on short-lived `feat/<module-id>-<lane>` branches off `dev`. A stage is released from `release/v0.<stage>.0`, cut from `dev`, so `dev` can move on while the release waits for the developer.
- **Commits**: Conventional Commits scoped by module id (`feat(inventory): consume item`, `docs(spec): …`, `ci: …`). Feature PRs are **squash-merged** into `dev` (one revertable commit per lane). `release/v0.<stage>.0` → `main` uses a **merge commit** per stage.
- **Branch protection** (rulesets `Dev PR` and `Main PR`, set by the developer): on `main` and `dev`, require a PR, require the CI checks to pass, and block force-push and deletion.

Acceptance:
- [x] A trivial PR to `dev` runs CI, and CI is green. *(PR #2 into `dev`, green.)*
- [x] A deliberately mis-formatted Dart file makes CI fail at the format step. *(PR #3: failed at Format; Analyze/Test/Build skipped; closed unmerged.)*
- [x] Changing `environment.flutter` to another version makes `flutter pub get` fail locally.
- [x] `docker compose run --rm test` runs the same checks as CI and passes.

### Stage 1: Environments

Delivered inside `app-foundation`.

- **Firebase Emulator Suite** (auth + firestore) in `firebase/`, project id `demo-fridge`. The `demo-` prefix means emulator runs can never reach real Firebase. `firebase-tools` and `@firebase/rules-unit-testing` are locked in `firebase/package-lock.json`. The Node version is in `.nvmrc`.
- **App ↔ emulator**: `--dart-define=USE_EMULATOR=true` connects Auth (9099) and Firestore (8085) to `localhost` everywhere, with the plugins' Android host mapping off. It runs a named Firebase app on project `demo-fridge`, so the app, the seed and the Emulator UI share one namespace. (Overriding the default app's project doesn't work: on Android it comes from `google-services.json`.) On Android (phone or AVD), `adb reverse tcp:9099 tcp:9099` and `adb reverse tcp:8085 tcp:8085` forward both ports over USB. The emulators stay on `localhost`, never `0.0.0.0`.
- **Seed data**: committed in `firebase/seed/` and loaded with `--import`, so every dev and test session starts from the same state. It has two users with profiles today. Each module's join step adds its own data: one shared household, then a few items per section.
- **Prod**: one real Firebase project, `fridge-food-managing`, which the developer created and connected via `flutterfire configure --platforms=android,web`. There's no staging project in v1; adding one needs approval first.
- **CI job `rules`**: `actions/setup-node` (`node-version-file: firebase/.nvmrc`) + `actions/setup-java` (21) → `npm ci` → `npm test` (in `firebase/`).

Acceptance:
- [x] `cd firebase && npm test` passes locally and in CI. *(Slice 2; rerun at Stage 1 close, 2026-11-17)*
- [x] The app run with `USE_EMULATOR=true` shows its reads and writes in the Emulator UI (http://localhost:4000), and the seed data is visible. *(Web, 2026-11-24: seed account ana signs in to the shell, and a rename and a new sign-up show in the Emulator UI under `demo-fridge`. On a phone, forward the ports first: see App ↔ emulator above.)*
- [x] Without `USE_EMULATOR`, the app uses the prod options from `firebase_options.dart`. *(Clean start on a phone, 2026-11-17)*

### Stages 2–8: Module loop

The order is `identity` → `households` → `inventory` → `grocery-list` → `restock-suggestions` ∥ `recipes` → `recipe-discovery`.

Each stage follows the [stage loop](WORKFLOW.md#the-stage-loop): plan → contract PR → parallel lanes → join → close → release candidate. The next stage starts on `dev` without waiting for the release. Stages 6 and 7 run side by side; if they close together, one release, `v0.7.0`, covers both.

### Release

Built in Stage 2 (Tasks 15 and 16) and used from `v0.2.0` on. The developer's approval of the `production` run is the approval for that release and its rules deploy.

1. The lead opens `release/v0.<stage>.0` → `main` with the acceptance criteria, rules and data notes, the [list of sensitive changes](SECURITY.md#working-on-a-public-repo) and a rollback note.
2. The developer merges it with a merge commit, then tags `main` with an annotated `v0.<stage>.0` (message `v0.2.0: identity (Stage 2)`, and so on) and pushes the tag.
3. `release.yml` checks that the tag matches `pubspec.yaml`, then waits for the developer's approval of `production`.
4. The developer approves twice: once to build and sign the APK, once to deploy the rules and indexes. The run then drafts a GitHub Release. Signing, deploying and drafting are separate jobs, so `npm` code never runs where the signing key or write access to the repo is (2026-12-22).
5. The developer checks the draft (signer fingerprint, install, sign-in) and publishes it.

The web app isn't deployed anywhere yet (see [Open Questions](#open-questions)).

### Rollback

- **Code**: `git revert <squash-commit>` on `dev`. To rebuild any stage exactly: `git checkout v0.N.0 && docker compose run --rm test`.
- **Security rules**: redeploy `firebase/firestore.rules` from the previous tag. The rules history in the Firebase console is the backup path.
- **Web**: Firebase Hosting is recommended (free tier, release history, one-click rollback). The nginx Docker `web` target stays for local prod-like testing.
- **Android**: rebuild the previous tag with a higher `+build` number (versionCode must always increase).
- **Data**: schema changes are additive only, so older app versions keep working. Destructive migrations need approval first and a backup first.
- **Backups**: Firestore scheduled backups need the Blaze plan (see [Open Questions](#open-questions)).

Skipped in v1: Dependabot, Crashlytics/monitoring, staging Firebase project, Play Store tracks, CHANGELOG file (annotated tags and generated GitHub release notes cover it).

## Success Criteria

- [ ] Two accounts in the same household, one on Android and one on web, each see the other's inventory and grocery changes within ~2 s.
- [ ] A grocery item checked off while offline shows as checked immediately and syncs to the other member on reconnect.
- [ ] Rules tests prove that a non-member can neither read nor write any household data, and nobody can claim someone else's username.
- [ ] Every screen is fully usable in English and Spanish (no hard-coded strings).
- [ ] Finish trip, restock suggestions, recipe availability and "add missing" each meet their module's acceptance criteria.
- [ ] `flutter analyze` is clean, all tests pass, CI is green, and the Docker web release build serves the app.

## Known Issues

Deferred problems, each with what triggers its fix. Delete an entry when its fix merges.

### KI-1: The Android project still opts out of built-in Kotlin

*Found 2026-11-17. The plugin half was fixed at Stage 1's close: firebase_core 5.2.0, firebase_auth 7.1.0 and cloud_firestore 7.2.0 no longer apply the Kotlin Gradle Plugin (KGP), and the "plugins that apply Kotlin Gradle Plugin" build warning is gone.*

- **What's left:** `android/gradle.properties` keeps Flutter's template opt-outs (`android.builtInKotlin=false`, `android.newDsl=false`), so Flutter still applies KGP itself. A future Flutter release drops that ([Flutter's migration guide](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers)).
- **Risk:** low while Flutter stays pinned at 3.47.6. A debug APK already builds with `android.builtInKotlin=true` (checked 2026-11-17).
- **Fix, before bumping Flutter:**
  1. Set `android.builtInKotlin=true`.
  2. Check whether `android/settings.gradle.kts` still needs its `org.jetbrains.kotlin.android` line.
  3. Build a debug APK and run it on the phone.
  4. Keep `android.newDsl=false` until Flutter's guide says otherwise.
- **Ignorable noise in Android build logs:**
  - "SDK XML version 4": the command-line tools are newer than AGP's SDK parser.
  - cloud_firestore's "unchecked or unsafe operations": a note about the plugin's own Java code.
  - The `--enable-dart-profiling` Intent notice: comes from the Flutter tool's debug launch.
  - `gralloc` / `AHardwareBuffer` errors: the phone's GPU driver probing a pixel format under Impeller. The app renders fine.

### KI-3: The offline cache survives sign-out

*Found 2026-11-19, while planning `identity`. Deferred to `households` (decided 2026-11-19), where it is the `cache-wipe` lane and AC-HH-12.*

- **Problem:** Firestore keeps its offline cache on the device after sign-out, since persistence is on for Android and web. While offline, the next person to sign in on the same device could read the previous user's cached docs. [SECURITY.md](SECURITY.md#app-code) requires that sign-out doesn't leave them readable.
- **Impact now:** low. In Stage 2 the cache holds only `users/` and `usernames/` docs, which any signed-in user can read anyway.
- **Fix, before `households` caches household data:**
  - On sign-out, call `terminate()` and then `clearPersistence()`.
  - Spike it on web and Android first: after `terminate()`, the Firestore instance has to be recreated and its settings applied again.
  - Update SPEC-identity's sign-out line in the same change.

## Open Questions

Answered:
- **Shelf-life defaults** (2026-11-14): the table in [SPEC-app-foundation.md](SPEC-app-foundation.md#food-categories), with fruit defaulting to the cabinet.
- **Firebase project** and **branch protection**: both set up.
- **Starter recipes, suggestion thresholds and every module's open question** (2026-12-22): the proposed defaults, now written into each module spec.

Still the developer's to decide. None blocks work before the point named:

| Question | Recommendation | Needed by |
|---|---|---|
| **Web hosting**: Firebase Hosting or self-hosted nginx? | Firebase Hosting: free tier, release history, one-click rollback | before anyone uses the web version outside this machine |
| **Backups**: turn on the Blaze plan (≈ cents/month) for scheduled Firestore backups? | Yes, with a budget alert | before the household keeps real data in it |
| **TheMealDB terms**: is the free test key fine for a personal app? | The `recipe-discovery` service lane reads the terms and reports; only an unclear answer comes to the developer | `recipe-discovery` |
