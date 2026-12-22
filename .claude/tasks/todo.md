# Tasks: Stage 2, `identity`, what's left

> Plan: [plan.md](plan.md) · Workflow: [WORKFLOW.md](../specs/WORKFLOW.md) · Waiting on the developer: [NEEDS-YOU.md](NEEDS-YOU.md)
> Last checked against git and GitHub: 2026-12-22.
> **Gate** = the [quality gate](../CLAUDE.md#quality-gate). Every PR also meets the [merge bar](../specs/WORKFLOW.md#merge-bar), so the tasks don't repeat it.

| Task | Who | Needs | Size | State |
|---|---|---|---|---|
| 18. Land Android Google sign-in | lead | — | M | done (#16) |
| 19. README guide and `.gitignore` | lead | 18 | S | done with this file |
| [Checkpoint A](#checkpoint-a-clean-base) | lead | 18, 19 | | done |
| 15 + 16. Release pipeline | lane `ci/release` | A | M | done with this file |
| 20. Language and width check | lead | A | S | done (with its fix) |
| 21. Setup brief for the release | lead | A | S | sent; [waiting](NEEDS-YOU.md) |
| 12. Google on the phone | developer | 18 | | done 2026-12-22 |
| [Checkpoint B](#checkpoint-b-ready-to-close) | lead | 15, 16, 20, 21 | | done |
| 17. Version and dependencies | lead | B | S | done with this file |
| 22. Stage-end checks | lead + reviewer | 17 | S | done |
| 23. Release candidate | lead | 22 | S | done, [#21](https://github.com/DanMau1410/fridge_food_managing/pull/21) |
| [Checkpoint 4](#checkpoint-4-release-v020-developer). Release `v0.2.0` | developer | 12, 21's steps, 23 | | **waiting: [briefs 1 and 2](NEEDS-YOU.md)** |
| Early lanes | lanes | A | | [when there's capacity](#early-lanes) |

---

## Task 18: Land Android Google sign-in

#14 was merged on 2026-12-22 **without** this change, so `dev` still uses `signInWithProvider` on Android. The change is finished but uncommitted in the main checkout.

1. Check that it's still clean: `git grep -nE '^(<<<<<<<|>>>>>>>)' -- lib test pubspec.yaml pubspec.lock` prints nothing. If it does print, `git restore --source=6b705783360d -- lib test` brings back the good version (stash commit, identical on 2026-12-22). Don't drop the developer's stashes.
2. Run the gate. Expect 184 Flutter tests.
3. Branch `feat/identity-google-android` off `dev`. Commit only the nine files below, not `README.md`. Message: `feat(identity): Android Google sign-in through the account picker`, with the reason from [SPEC.md › Tech Stack](../specs/SPEC.md#tech-stack). (The old `REVIEW.md` that held a draft no longer exists.)
4. PR, review by a fresh agent plus a security review (it touches auth), squash-merge.

**Done when**
- [x] merged into `dev` as #16, `flutter` and `rules` green on the PR
- [x] `git grep signInWithProvider -- lib` prints nothing on `dev`

**Files:** `lib/config/dependencies.dart`, `lib/data/repositories/auth_repository.dart`, `pubspec.yaml`, `pubspec.lock`, `test/fakes.dart`, `test/data/auth_repository_test.dart`, `test/ui/auth/harness.dart`, `test/ui/auth/sign_in_screen_test.dart`, `test/ui/auth/view_models/sign_in_view_model_test.dart`

## Task 19: README guide and `.gitignore`

On a `docs/readme-emulators` branch:
- **`.claude/`:** commit the refined `plan.md`, `todo.md` and `NEEDS-YOU.md`, and the rules decision in `SPEC-households.md`, all uncommitted in the main checkout. Lanes are cut from `dev`, so without this they'd build from the old tasks.
- **`README.md`:** commit the emulator guide that is uncommitted in the main checkout. Its Google troubleshooting row describes Task 18's change.
- **`.gitignore`:**
  - ignore `.claude/worktrees/`, where lane agents' checkouts live
  - the comment that points to `dev_rules.md §9` → `.claude/specs/SECURITY.md`
  - the comment on `.claude/specs/REVIEW.md` → retired; keep the rule so a local copy never gets committed

**Done when**
- [x] merged into `dev` as #17, and every link in the README resolves
- [x] `git check-ignore .claude/worktrees/x` prints the path

**Files:** `README.md`, `.gitignore`, `.claude/tasks/*.md`, `.claude/specs/SPEC-households.md`

## Checkpoint A: clean base

- [x] `git status` in the main checkout is empty
- [x] `flutter` and `rules` were green on both PRs
- [x] `feat/identity-account` is deleted, locally and on GitHub (merged as #14; identical to `d175283`)

Only now create worktrees and start lanes.

---

## Task 15: Release signing and the release workflow

One lane, `ci/release`, does Tasks 15 and 16 in one PR. The spec side is already written in [SPEC.md › Release](../specs/SPEC.md#release). Use the [names fixed in the plan](plan.md#names-the-pipeline-and-the-brief-share).

1. **`android/app/build.gradle.kts`:** a `release` signing config read from `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) when that file exists. Otherwise it signs with the debug key, as today. Remove the template's signing TODO.
2. **`.github/workflows/release.yml`**, on `push: tags: ['v*']`, with top-level `permissions: contents: read`, one run per tag at a time, and every action pinned to a full commit SHA (`gh api repos/OWNER/REPO/commits/TAG --jq .sha`):
   - **job `check`**, no environment, full-history checkout. Fail unless both are true:
     - the tag equals `v` + pubspec's version without `+build`
     - `git merge-base --is-ancestor HEAD origin/main`
   - **job `release`**: `needs: check`, `environment: production`, `contents: write`. In order:
     1. checkout with `persist-credentials: false`, so the write token isn't left on disk; Java 17; Flutter from `pubspec.yaml`
     2. `flutter pub get --enforce-lockfile`
     3. fail if `ANDROID_KEYSTORE_BASE64` is empty, decode it to `$RUNNER_TEMP/upload.jks`, and write `android/key.properties` with alias `upload`. A PKCS12 keystore uses one password for both, so it needs only `ANDROID_KEYSTORE_PASSWORD`
     4. `flutter build apk --release`
     5. `apksigner verify --print-certs`: print the signer SHA-256, and fail if the signer is `CN=Android Debug`. `apksigner` isn't on the `PATH`; it's in `$ANDROID_HOME/build-tools/`. Then delete `$RUNNER_TEMP/upload.jks` and `android/key.properties`, before any npm code runs
     6. *(Task 16's deploy goes here)*
     7. `gh release create "$TAG" --draft --verify-tag --generate-notes`, attaching the APK renamed `fridge-food-managing-$TAG.apk`. `gh` needs `GH_TOKEN` from `github.token`, set on this step only

**Done when**
- [x] locally, with a throwaway keystore outside the repo and a temporary `key.properties`: the release APK's signer is the throwaway cert. Without the file it's the debug cert, and step 5's check refuses it. The temporary file is deleted afterwards
- [x] the `check` logic, run locally, passes a matching tag on `main`, and refuses both a wrong version and a commit that is only on `dev`
- [x] no step echoes a secret, the empty-secret guard stops the build, and the keystore and `key.properties` are gone before Task 16's steps

**Files:** `android/app/build.gradle.kts`, `.github/workflows/release.yml`

## Task 16: Rules deploy in the release run

In `release`, between the signer check and the draft, in this order:
1. Node from `firebase/.nvmrc`, then `npm ci` in `firebase/`
2. `google-github-actions/auth`, with `vars.GCP_WIF_PROVIDER` and `vars.GCP_DEPLOY_SERVICE_ACCOUNT`. They're identifiers, not secrets
3. `npx firebase deploy --project prod --only firestore:rules,firestore:indexes --non-interactive`

`id-token: write` on this job only. `firebase/README.md` gets a short note: rules reach `prod` through the release run, and how to roll them back ([SPEC.md › Rollback](../specs/SPEC.md#rollback)).

**Done when**
- [x] the job's only Google credential comes from OIDC: no key file or token in any secret
- [x] the deploy runs only after a successful signer check and before the draft, so a failed deploy creates no draft
- [x] the security review has no open finding against the [plan's controls](plan.md#security)

Not verifiable before the first real tag: the Google login and the deploy itself. The PR says so.

**Files:** `.github/workflows/release.yml`, `firebase/README.md`

Evidence (2026-12-22): signer, secret-guard and `check` scripts run locally with a throwaway keystore and throwaway refs. Security review of #19: one blocking finding (npm code could read the signing key from the runner's memory), fixed by splitting the job into `build`, `deploy` and `draft`, which changes the steps above and costs a second approval. Not run: anything on GitHub (`actionlint` unavailable), the Google login, the deploy, `gh release create`.

## Task 20: Language and width check (AC-ID-10, AC-AF-1)

Carried over from Stages 1 and 2. On web, against the emulators, the lead opens the app in Chromium with a throwaway profile. `--accept-lang=es` sets the language (checked 2026-12-22):

```bash
chromium --user-data-dir=$(mktemp -d) --accept-lang=es http://localhost:8080
```

- [x] Sign-in, sign-up, the reset dialog, Choose-username, the account screen and the rename dialog, in English and in Spanish
- [x] with `--accept-lang=fr`, the app falls back to English
- [x] each of them in a narrow window (< 840 px) and a wide one, with nothing cut off or overflowing

Evidence (2026-12-22): headless Chromium against the emulators, release web build, 360 px and 1200 px, `en`, `es` and `fr`, screenshots of each screen. Found and fixed: in Spanish at phone width the Choose-username title and display-name hint ended in "…" (widget test failed first).

Fix what's wrong in a `fix/identity-…` PR, each with a widget test that failed first. Write the evidence here.

## Task 21: Setup brief for the release

The lead writes one brief into [NEEDS-YOU.md](NEEDS-YOU.md) and posts it in chat. It can go out before the pipeline merges. Exact, [fish-ready](../specs/WORKFLOW.md#the-brief) commands, in this order:

1. **Release key:** `keytool -genkeypair` (PKCS12, RSA, long validity, alias `upload`, password of letters and digits), outside the repo. Then its SHA-1 and SHA-256, and the file and password saved in the password manager **before** anything is uploaded.
2. **GitHub environment `production`:** the developer as required reviewer, "Prevent self-review" **off**, refs limited to `v*` tags, and a ruleset against moving or deleting them. Then `gh secret set … --env production`, reading the keystore from stdin so it's never pasted or echoed, and `gh variable set … --env production`.
3. **Google Cloud**, in Cloud Shell (`gcloud` isn't installed on the developer's machine):
   - enable `iamcredentials.googleapis.com`, `sts.googleapis.com` and `serviceusage.googleapis.com`
   - a `firebase-deploy` service account with the [three roles in the plan](plan.md#decisions-for-the-release-pipeline)
   - a WIF pool and GitHub provider that maps `repository_id` and `environment`, with the condition on `repository_id`, `environment` and a `refs/tags/v` ref
   - the `roles/iam.workloadIdentityUser` binding on `attribute.repository_id/1407379470`, not on a `sub`
4. **Firebase console:**
   - Email/Password and Google providers on, with a support email; the release key's SHA-1 and SHA-256 registered; email enumeration protection **on**
   - Firestore → Rules: paste back what's published now. The first release run replaces it
5. **Before the first public release** ([SECURITY.md](../specs/SECURITY.md#before-a-stage-merges-into-main)): the APK will be downloadable by anyone, so check the Android API key's restriction (package + the debug and release SHA-1), the web key's referrers, authorized domains and the password policy. Budget alerts and Hosting headers don't apply yet: no billing plan, nothing hosted. App Check stays off (ask first).

**Done when**
- [ ] the brief is in NEEDS-YOU.md and in chat, and a second agent has checked each command against its tool's current docs
- [ ] once the developer replies: `gh api …/environments/production`, `gh secret list --env production` and `gh variable list --env production` show the names in the plan, and `apps:android:sha:list` (Task 12) shows the release key's fingerprints

**Files:** `.claude/tasks/NEEDS-YOU.md`

## Task 12: Continue with Google on Android (AC-ID-3)

The code lands with Task 18. Web was checked by the developer on 2026-11-24.

- [x] Mocked picker: first-time user lands on Choose-username with the name prefilled; cancel and interrupted show nothing; configuration error or no token shows the generic message
- [x] Web loads nothing from `accounts.google.com` on start
- [x] Phone: the picker opens with no browser, and closing it shows nothing (2026-11-24, debug build)
- [x] Phone: picking an account lands on Choose-username with the name prefilled (2026-12-22, release build against the emulators: the Auth emulator holds a `google.com` account, and the screen's Display name field was filled). Shrinking is checked too. The debug key's SHA-1 and SHA-256 are registered (`apps:android:sha:list`)

**For the lead, when the phone is connected:**
- Install a **release-mode** build: `flutter run --release -d A059 --dart-define=USE_EMULATOR=true`. It's signed with the debug key registered for Google sign-in, and it's the first run of this code after shrinking. If a release build can't reach the emulators, use debug and write down that shrinking is still unchecked.
- Read failures with `adb logcat -s flutter`.
- Afterwards, confirm the fingerprints with `npx firebase apps:android:sha:list 1:868015333907:android:240a5dcaa3c70bc49395e6 --project prod` in `firebase/`.

## Checkpoint B: ready to close

- [x] Tasks 15, 16 and 20 are on `dev` (#18, #19), and CI on `dev` is green
- [x] the setup brief has been sent
- [x] `flutter build apk --release` works on `dev` without `key.properties` (2026-12-22, signer `CN=Android Debug`). CI doesn't build Android, so nothing else would catch it

---

## Task 17: Version and dependencies

One PR, `chore/identity-close`:
- Version `0.2.0+3`
- Drop `cupertino_icons` (unused)
- Run `flutter pub outdated`, and `npm audit` in `firebase/`. Triage by [reachability](../specs/SECURITY.md#dependencies) and update the deferred findings below

**Done when**
- [x] merged, and `git grep -i cupertino_icons` finds only this file's history notes
- [x] every deferred finding below has a reason and a review point

**Files:** `pubspec.yaml`, `pubspec.lock`, `.claude/tasks/todo.md`

## Task 22: Stage-end checks

On `dev`, after Task 17:
- [x] a reviewer walks the security checklist over `git diff origin/main...origin/dev`, with no open finding, and both secret scans print nothing (2026-12-22; what it left for later is under Deferred findings)
- [x] every acceptance criterion in SPEC-identity is ticked with evidence, or listed as a developer step (the table in [#21](https://github.com/DanMau1410/fridge_food_managing/pull/21))
- [x] `docker compose build test && docker compose run --rm test` is green, from a clean checkout (185 tests and the web build; the two rules deny-tests added after it run in CI)

A fix goes in its own `fix/…` PR, then the affected check runs again.

**Files:** `.claude/specs/SPEC-identity.md`, `.claude/tasks/todo.md`

## Task 23: Release candidate

- [x] `release/v0.2.0` is cut from the `dev` commit Task 22 checked. If anything merged since, rerun Task 22 first
- [x] `flutter build apk --release` works on it
- [ ] its PR into `main` is open and green. The description has the acceptance criteria with evidence, rules and data notes, a rollback note, Task 22's security findings, Task 17's dependency check, and the [list of sensitive changes](../specs/SECURITY.md#working-on-a-public-repo) since `v0.1.0`: workflows, `firestore.rules`, `build.gradle.kts` and dependency files
- [x] the Checkpoint 4 brief is in NEEDS-YOU.md

Then `dev` is free: `households` rules and cache-wipe may merge.

## Checkpoint 4: Release `v0.2.0` (developer)

Sent as one brief. Commands must not switch branches in the shared checkout, so the tag is made on `origin/main`.
- [ ] the setup brief is done
- [ ] merge the release PR into `main` with a merge commit, tag `v0.2.0` (annotated, `v0.2.0: identity (Stage 2)`), push the tag
- [ ] confirm the run's commit is on `main`, then approve `production` twice (build, then deploy), on the newest run only; it then drafts the release
- [ ] before publishing: the signer SHA-256 of the **downloaded** APK is the release key's, not only the logged one (npm code runs between the check and the upload); the APK installs on the phone; email and Google sign-in work against the real project. Uninstall the debug build first: Android refuses an update signed with a different key
- [ ] publish

The lead then checks the tag, the run and the release with read-only calls. If the run fails, see the re-run row in the [plan's risks](plan.md#risks).

---

## Early lanes

Only with spare capacity, after Checkpoint A, and never ahead of the tasks above. Files and criteria are in each spec's Build lanes table; the abuse cases are in the [plan](plan.md#security).

- [ ] `recipe-discovery` **parser** (AC-RD-4): pure Dart, can merge at any time
- [ ] `recipe-discovery` **service**, including the terms and CORS checks. The lead adds `http` to `pubspec.yaml` first
- [ ] `recipes` **starter set** texts, EN and ES
- [ ] `households` **cache-wipe**: build now, merge after `release/v0.2.0` is cut. It edits `auth_repository.dart`, so it starts after Task 18
- [ ] `households` **rules**: build now, merge after `release/v0.2.0` is cut. No `{document=**}` grant (decided 2026-12-22)
- [ ] `households` **plan and contract**: replaces this file's stage section once Stage 2 is only waiting on the developer. Keep the open Stage 2 items

## Done in Stage 2

- [x] Slice 1 (#12), Tasks 1–4: spec answers, `users`/`usernames` rules, username and display-name parsing, the claim transaction
- [x] Slice 2 (#13), Tasks 5–9: email sign-up and sign-in, Choose-username, session and gate, emulator runs on the phone
- [x] Slice 3 (#14), Tasks 10, 11, 13, 14 and web Google sign-in: account screen, sign-out, display-name edit, password reset, seed profiles, KI-4

The evidence for each is in this file's history at `d175283`.

## Deferred findings

- **`npm audit` in `firebase/`: 20 findings (1 low, 14 moderate, 5 high), 0 critical** (2026-12-22, after patching `cross-spawn` and `websocket-driver` within range). All in dev tooling; none ship in the app. `firebase-tools` also runs in the release job, but only to deploy this repo's own rules and indexes, so the high ones (`tar` extraction, `@grpc/grpc-js`, the `firebase` SDK the rules tests use) aren't reachable there with outside input. A non-force `npm audit fix` would clear 4 of the 5 high ones but rewrites 127 lockfile entries in release-job tooling just before a release; the rest need major changes. **Review:** next stage close.
- **`vector_math`, `vm_service`, `test_api`, `material_color_utilities`:** pinned by the Flutter SDK. They move with a Flutter bump.
- **19 Dart packages have newer minor or patch versions** (`http`, `uuid` and others, all transitive; 2026-12-22). No advisory on any. **Review:** next stage close.
- **`IndexedStack` builds all three tabs at launch.** **Review:** the `inventory` plan, before tabs open Firestore listeners.
- **Release hardening left out** (security review of #19): the workflow doesn't require the release certificate's fingerprint (Checkpoint 4 compares it by hand), and Flutter SDK and Gradle downloads aren't checksummed. **Review:** next stage close.
- **KI-3: the offline cache survives sign-out.** **Review:** the `households` cache-wipe lane (AC-HH-12).
- **`allowBackup` is unset on Android,** so the offline cache (names) goes into device backups. **Review:** the same lane; set it to `false`.
- **No App Check:** anyone with the public config can script sign-ups and hold usernames for good. Off by plan (ask first). **Review:** developer, before the app has outside users.
- **Any signed-in account can guess a username and read its display name** (by spec, so people can be invited). **Review:** the `households` plan: `householdId` would be readable the same way, and other people's names should have bidirectional and control characters stripped.
- **No account or data deletion** (out of v1), and sign-up tells whether an email is registered. **Review:** before the app has outside users.
- **Account pre-hijack (security review of #16, not introduced by it).** Someone can register another person's email with a password and set up the profile. When the owner later uses Google they get that same account, so anyone the squatter invited to its household would see the owner's data. Harmless until households exist. **Review:** the `households` plan, as a developer decision (for example, require `email_verified` to join or invite).
- **Sign-out doesn't clear Credential Manager's state,** which Google recommends. **Review:** the `households` cache-wipe lane.
