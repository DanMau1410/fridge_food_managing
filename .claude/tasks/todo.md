# Tasks: Stage 2, `identity`, what's left

> Plan: [plan.md](plan.md) · Workflow: [WORKFLOW.md](../specs/WORKFLOW.md) · Waiting on the developer: [NEEDS-YOU.md](NEEDS-YOU.md)
> Last checked against git, GitHub and Firebase: 2026-12-22.

| Task | Who | Needs | State |
|---|---|---|---|
| 18. Land Android Google sign-in | lead | — | **next** |
| 19. README guide and `.gitignore` | lead | — | open; before the first worktree |
| 15 + 16. Release pipeline | lane `ci/release` | 19 | open |
| 20. Language and width check | lane or lead | 19 | open |
| 12. Google on the phone | developer | 18 | [brief 1](NEEDS-YOU.md) |
| 17. Stage close | lead | 15, 16, 20 | open |
| Checkpoint 4. Release `v0.2.0` | developer | 12, 17 | open |
| Early lanes | lanes | 19 | [when there's capacity](#early-lanes) |

---

## Task 18: Land Android Google sign-in

#14 was merged on 2026-12-22 **without** this change, so `dev` still uses `signInWithProvider` on Android. The change is uncommitted in the main checkout: `lib/config/dependencies.dart`, `lib/data/repositories/auth_repository.dart`, `pubspec.yaml`, `pubspec.lock`, and five files under `test/`.

1. **Repair first.** Moving the change through a stash left conflict markers in five of those files (checked 2026-12-22). The clean version is in local stash commit `6b705783360d`. If `git grep -nE '^(<<<<<<<|>>>>>>>)' -- lib test` finds any, run `git restore --source=6b705783360d -- lib test`. Don't drop the developer's stashes.
2. Run the quality gate. Expect 184 Flutter tests.
3. Branch `feat/identity-google-android` off `dev` and commit only the files above. Leave `README.md` for Task 19.
   - A ready commit message is in the local, gitignored `.claude/specs/REVIEW.md`, section 7. Drop its "Specs" bullet: the specs are already on `dev`.
4. PR, review by a fresh agent plus a security review (it touches auth), squash-merge at the merge bar.

**Done when**
- [ ] merged into `dev`, with CI on `dev` green
- [ ] no conflict markers anywhere in the repo

## Task 19: README guide and `.gitignore`

The specs and this workflow are on `dev`. What's left is outside `.claude/`, on a `docs/…` branch:
- the README's emulator guide, uncommitted in the main checkout. Its Google troubleshooting row describes Task 18's change
- `.gitignore`:
  - ignore `.claude/worktrees/`, where lane agents' checkouts live
  - the comment that points to `dev_rules.md §9` → `.claude/specs/SECURITY.md`
  - the comment on `.claude/specs/REVIEW.md` → retired; keep the rule so the local copy never gets committed

**Done when**
- [ ] merged into `dev`, and the README's links resolve

## Task 12: Continue with Google on Android (AC-ID-3)

The code is written and lands with Task 18: `signInWithProvider` is replaced by the system account picker (`google_sign_in_android`). Web was checked by the developer on 2026-11-24.

- [x] Mocked picker: first-time user lands on Choose-username with the name prefilled; cancel and interrupted show nothing; configuration error or no token shows the generic message
- [x] Web loads nothing from `accounts.google.com` on start
- [x] Phone: the picker opens with no browser, and closing it shows nothing (2026-11-24)
- [ ] Phone: picking an account lands on Choose-username with the name prefilled. **Developer:** [brief 1](NEEDS-YOU.md). Afterwards, confirm the fingerprints with `npx firebase apps:android:sha:list 1:868015333907:android:240a5dcaa3c70bc49395e6 --project prod` in `firebase/`

## Task 20: Language and width check (AC-ID-10, AC-AF-1)

Carried over from Stages 1 and 2. On web, against the emulators:
- [ ] Sign-in, sign-up, the reset dialog, Choose-username, the account screen and the rename dialog, in English and in Spanish
- [ ] the app in a language that is neither (e.g. French) falls back to English
- [ ] each of them in a narrow window (< 840 px) and a wide one, with nothing cut off or overflowing

Fix what's wrong in a `fix/identity-…` PR. Write the evidence here.

## Task 15: Release signing and the release workflow

One lane, `ci/release`, does Tasks 15 and 16 in one PR. The spec side is already written in [SPEC.md › Release](../specs/SPEC.md#release).

1. **`android/app/build.gradle.kts`:** a `release` signing config read from `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) when that file exists. Otherwise it signs with the debug key, as today.
2. **`.github/workflows/release.yml`**, on `push: tags: ['v*']`, with top-level `permissions: contents: read` and one run per tag at a time:
   - **job `check`**, no environment: fail unless the tag equals `v` + pubspec's version without `+build`.
   - **job `release`**: `needs: check`, `environment: production`, `contents: write`. In order:
     1. checkout, Java 17, and Flutter from `pubspec.yaml`
     2. `pub get --enforce-lockfile`
     3. fail if `ANDROID_KEYSTORE_BASE64` is empty, decode it to `$RUNNER_TEMP/upload.jks`, and write `android/key.properties` with alias `upload`. A PKCS12 keystore uses one password for both, so it needs only `ANDROID_KEYSTORE_PASSWORD`
     4. `flutter build apk --release`
     5. print the signer SHA-256 with `apksigner verify --print-certs`
     6. *(Task 16's deploy goes here)*
     7. `gh release create "$TAG" --draft --verify-tag --generate-notes`, attaching the APK renamed `fridge-food-managing-$TAG.apk`

**Done when**
- [ ] locally, with a throwaway keystore outside the repo and a temporary `key.properties`: the release APK's signer is the throwaway cert. Without the file it's the debug cert. The temporary file is deleted afterwards
- [ ] the `check` logic, run locally, passes `v0.2.0` and refuses `v0.2.1` while pubspec says `0.2.0+3`
- [ ] no step echoes a secret, and the empty-secret guard stops the build

**Files:** `android/app/build.gradle.kts`, `.github/workflows/release.yml`

## Task 16: Rules deploy in the release run

In `release`, between the build and the draft:
1. `google-github-actions/auth`, using the WIF provider and the service account. They're identifiers, not secrets, so they're environment variables
2. Node from `firebase/.nvmrc`
3. `npm ci` in `firebase/`
4. `npx firebase deploy --project prod --only firestore:rules,firestore:indexes --non-interactive`

`id-token: write` on this job only.

**Done when**
- [ ] the job's only Google credential comes from OIDC: no key file or token in any secret
- [ ] the deploy runs only after a successful build and before the draft, so a failed deploy creates no draft
- [ ] **the setup brief is in NEEDS-YOU.md**, with exact commands for:
  - the release keystore: `keytool -genkeypair` (PKCS12, alias `upload`), its fingerprints, and the password-manager backup **before** anything is uploaded
  - the GitHub environment `production`: the developer as required reviewer, "Prevent self-review" **off**, refs `main` and `v*`
  - `gh secret set … --env production`, reading the keystore from stdin so it's never pasted or echoed
  - Google Cloud: a WIF pool and GitHub provider with the condition `assertion.repository == 'DanMau1410/fridge_food_managing' && assertion.environment == 'production'`, a `firebase-deploy` service account with only the rules and index admin roles, and the binding. `gcloud` isn't installed on the developer's machine, so use Cloud Shell
  - Firebase console: Email/Password and Google providers on, with a support email; the release key's SHA-1 and SHA-256 registered; email enumeration protection on

**Files:** `.github/workflows/release.yml`, `firebase/README.md`

## Task 17: Stage close

- [ ] Version `0.2.0+3`
- [ ] Drop `cupertino_icons` (unused). Run `flutter pub outdated` and `npm audit` in `firebase/`, triage, and update the deferred findings below
- [ ] Security review over `git diff origin/main...origin/dev`, and both secret scans
- [ ] SPEC-identity's acceptance criteria ticked with evidence, or listed as a developer step
- [ ] `docker compose build test && docker compose run --rm test` is green
- [ ] `release/v0.2.0` cut from `dev`, with its PR into `main` open and green
- [ ] The Checkpoint 4 brief is in NEEDS-YOU.md

## Checkpoint 4: Release `v0.2.0` (developer)

Sent as one brief. Commands must not switch branches in the shared checkout, so the tag is made on `origin/main`.
- [ ] brief 1 and the setup brief are done
- [ ] merge the release PR into `main` with a merge commit, tag `v0.2.0` (annotated), push the tag
- [ ] approve the `production` run; it builds, deploys the rules and drafts the release
- [ ] before publishing: the logged signer SHA-256 is the release key's, the APK installs on the phone, and email and Google sign-in work against the real project
- [ ] publish

The lead then checks the tag, the run and the release with read-only calls.

---

## Early lanes

Only with spare capacity, and never ahead of the tasks above. Details are in each spec's Build lanes table.

- [ ] `recipe-discovery` **parser** (AC-RD-4): pure Dart, can merge at any time
- [ ] `recipe-discovery` **service**, including the terms and CORS checks
- [ ] `recipes` **starter set** texts, EN and ES
- [ ] `households` **plan and contract**: replaces this file's stage section once Stage 2 is only waiting on the developer. Keep the open Stage 2 items
- [ ] `households` **rules** and **cache-wipe**: build now, merge after `release/v0.2.0` is cut

## Done in Stage 2

- [x] Slice 1 (#12), Tasks 1–4: spec answers, `users`/`usernames` rules, username and display-name parsing, the claim transaction
- [x] Slice 2 (#13), Tasks 5–9: email sign-up and sign-in, Choose-username, session and gate, emulator runs on the phone
- [x] Slice 3 (#14), Tasks 10, 11, 13, 14 and web Google sign-in: account screen, sign-out, display-name edit, password reset, seed profiles, KI-4

The evidence for each is in this file's history at `d175283`.

## Deferred findings

- **`npm audit` in `firebase/`: 24 findings (14 moderate, 10 high)** as of Stage 1, all in the dev-only emulator tooling. npm's "fixes" are major downgrades. **Review:** Task 17.
- **`cupertino_icons` 2.0.0 (major):** a template dependency the app doesn't use. **Review:** Task 17 drops it.
- **`vector_math`, `vm_service`, `test_api`, `material_color_utilities`:** pinned by the Flutter SDK. They move with a Flutter bump.
- **`IndexedStack` builds all three tabs at launch.** **Review:** the `inventory` plan, before tabs open Firestore listeners.
- **KI-3: the offline cache survives sign-out.** **Review:** the `households` cache-wipe lane (AC-HH-12).
