# Implementation Plan: Stage 2, `identity`, what's left

> Source: [SPEC-identity.md](../specs/SPEC-identity.md), [SPEC.md › DevOps & Delivery](../specs/SPEC.md#devops--delivery) (there is no separate devops spec) · How it runs: [WORKFLOW.md](../specs/WORKFLOW.md)
> Status: approved 2026-11-19, reorganized 2026-12-22 for the new workflow, refined the same day against the repo, GitHub and the locked tools. No unfinished work was dropped.
> Tasks: [todo.md](todo.md) · The full original plan, with Slices 1–3's decisions, is in git at `d175283`.

## Where it stands (checked 2026-12-22)

> Snapshot from before the work started. [todo.md](todo.md) has the current state: since then #16 merged, the debug key is registered, and the live rules were read (they deny everything, so the first release run overwrites nothing).

- **Git:** `dev` is at `38dd95d` (#15), CI green. `main` is at `239fa76`, tagged `v0.1.0`. Version `0.1.0+2`. No open PRs, no worktrees.
- **On `dev`:** the account screen, sign-out, display-name edit, web Google sign-in, password reset, the seed profiles and the KI-4 fix.
- **Not on `dev` yet:** Android Google sign-in through the account picker (nine files in `lib/`, `test/` and `pubspec.*`) and the README's emulator guide. Both are uncommitted in the main checkout, clean, with no conflict markers. So are this refined plan and the matching change to SPEC-households, until Task 19 commits them. That version passed format, analyze, 184 Flutter tests and 21 rules tests before; the gate wasn't rerun for this plan.
- **Real Firebase project:** Firestore exists (`nam5`, no custom indexes). The Android app has **no** SHA fingerprint, so Google sign-in on Android can't work yet. No deploy has been recorded. The rules now live there weren't read: Task 21 asks the developer to look.
- **GitHub:** no environments and no secrets. The rulesets need `flutter` and `rules`, allow only squash into `dev` and only merge commits into `main`, and need no approvals.
- **CI never builds an Android app.** Until `release.yml` runs, only a local build shows that Gradle still works.

## Order

```
18 Google sign-in ─→ 19 README, .gitignore ─→ Checkpoint A
                                                  │
      ┌──────────────────┬──────────────────┬─────┴────────────┐
 15+16 pipeline     20 languages      21 setup brief      early lanes
   (lane)              (lead)            (lead)         (don't block the close)
      └──────────────────┴──────────────────┘
                         │
                    Checkpoint B ─→ 17 version, deps ─→ 22 stage-end checks ─→ 23 candidate ─→ Checkpoint 4 (developer)

12 Google on the phone (developer): any time after 18, before Checkpoint 4
```

- **18 and 19 first.** Both start from uncommitted work in the main checkout, so the lead does them there, one after the other. 19 makes git ignore the worktrees before any exist.
- **The setup brief goes out early.** The developer's console work is the slowest part of the release. Every name it needs is [fixed below](#names-the-pipeline-and-the-brief-share), so it doesn't wait for the pipeline PR.
- **The emulators are one shared resource.** Tasks 12 and 20 hold the lock for a whole session, and any rules lane waits meanwhile. Do 12 and 20 in one emulator session if the phone is connected.
- **`households` doesn't wait for the release.** Its plan can be written at any time, and its contract starts once Stage 2 is only waiting on the developer, so `v0.2.0` ships no stubs. Its rules and the cache wipe merge after `release/v0.2.0` is cut.

## Decisions for the release pipeline

- **The release key lives only in the GitHub `production` environment, plus the developer's offline backup** (2026-11-19).
  - The developer is its required reviewer, with "Prevent self-review" off. It runs only on `v*` tags.
  - `build.gradle.kts` signs release builds from a gitignored `android/key.properties` when that file exists (Flutter's documented setup). Otherwise it uses the debug key, as today, so local release runs, Docker and CI keep working without the key.
- **`release.yml` runs on `v*` tag pushes, in four jobs** (split 2026-12-22 after the security review).
  1. `check`, with no environment: the tag must equal `v` + pubspec's version (`v0.2.0` ↔ `0.2.0+3`), **and the tagged commit must already be on `main`**. A mistyped or misplaced tag fails here and never asks for approval.
  2. `build`, in `production`: build and sign the APK, check and print its signer, hand on the APK and its checksum.
  3. `deploy`, in `production`: rules and indexes to `prod`.
  4. `draft`, with no environment: verify the checksum, create a **draft** release with the APK.
  The developer approves twice (`build`, then `deploy`). The side effects run last, so a failed build deploys and drafts nothing.
- **Deploy credentials: Workload Identity Federation** (2026-11-19). Google trusts only this repo's `production` jobs, the deploy identity can change only rules and indexes, and no Google key exists anywhere.
- **The deploy identity needs three roles, not two:**

  | Role | Why |
  |---|---|
  | `roles/firebaserules.admin` | test, upload and release the rules |
  | `roles/datastore.indexAdmin` | list and create indexes, read the database's metadata |
  | `roles/serviceusage.serviceUsageConsumer` | firebase-tools 15.36 first asks Service Usage whether Firestore is enabled. A 403 there stops the deploy, and neither role above covers it. This role can't enable or change anything |

- **Trust the repo by id, never by `sub`.** GitHub puts ids in this repo's OIDC subject (`repo:DanMau1410@111515316/fridge_food_managing@1407379470:…`), so a binding on the classic `repo:OWNER/REPO:…` subject never matches. Use `repository_id == '1407379470'`, `environment == 'production'` and a `ref` starting `refs/tags/v`.
- **Each credential has its own job.** Code in a job can read that job's secrets and token from the runner's memory, so deleting files is not enough: npm runs only in `deploy`, which has no signing secrets and can't write to the repo.
- **Every action in `release.yml` is pinned to a full commit SHA,** with the version in a comment. A moved tag on a third-party action would otherwise run next to the signing key. `ci.yml` holds no secrets and stays as it is.
- **Version:** `0.2.0+3`, tagged `v0.2.0`.

### Names the pipeline and the brief share

All in the `production` environment. Changing one means changing both tasks.

| Name | Kind | Value |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | secret | the PKCS12 keystore, base64 |
| `ANDROID_KEYSTORE_PASSWORD` | secret | one password for store and key; letters and digits only, since a `.properties` file treats `\` as an escape |
| `GCP_WIF_PROVIDER` | variable | the provider's full resource name |
| `GCP_DEPLOY_SERVICE_ACCOUNT` | variable | the `firebase-deploy` service account's email |

The key alias is `upload`.

## Security

**Task 18 (auth):**
- **Boundary:** a Google ID token from the account picker goes to Firebase Auth, and nowhere else.
- **Abuse cases, already tested:** cancel and interrupted sign nobody in; a missing token or a configuration error is a generic failure; logs carry the code name only.

**Tasks 15 and 16 (release pipeline):**
- **Boundaries:** GitHub Actions secrets, the `production` environment, a public repo's public logs, and Google Cloud IAM.
- **Worth attacking:**
  - getting the keystore or deploy rights from a fork PR, a branch push or a workflow edit
  - a third-party action's tag being moved to malicious code
  - a tag on a commit that never went through the release PR
  - secrets leaking into public logs
  - a release APK quietly signed with the debug key
- **Controls, checked in the security review:**
  - The secrets exist only in `production`, never at repo level. Fork PRs and branch pushes can't reach them.
  - WIF trusts only `production` jobs from this repo, by repository id.
  - `check` refuses a tag that doesn't match pubspec's version or isn't on `main`.
  - The build fails when the keystore secret is empty, and again if the finished APK's signer is `CN=Android Debug`.
  - Secrets are decoded straight to files and never echoed, and no npm code runs in their job. The tag name reaches scripts through `env`, never pasted into them.
  - `id-token: write` only on `deploy`, `contents: write` only on `draft`, which runs no repo code. All actions are pinned by SHA.
  - The log prints the APK's signer SHA-256, so the developer can compare it before publishing.
- **Residual:**
  - Agents can merge workflow changes into `dev`. Nothing runs with the secrets until the developer merges the release PR, tags it and approves the run, so that PR [lists every workflow, signing and rules change](../specs/SECURITY.md#working-on-a-public-repo).
  - Gradle and pub code run next to the signing key, and npm code in `deploy` could deploy bad rules with its Google token. The lockfiles and the release PR's dependency list are the control.
  - The `gh` login on the developer's machine has admin rights, so anything using it could tag a commit and approve its own run. Agents never approve runs; narrowing that login is the developer's call.

**Tasks 17, 19, 20, 22, 23:** none of their own. 17 changes dependencies, so its PR says which. 20 becomes UI-only fixes. 22 is where the stage's security review happens.

**Early lanes:**

| Lane | Boundary | Abuse cases to test first |
|---|---|---|
| `recipe-discovery` parser | text from an external API | a zero denominator (`1/0`), a huge number, a very long string: always the original text as a note, never a crash, infinity or NaN |
| `recipe-discovery` service | an external API over HTTPS; the search text leaves the device | search text with `&`, `#` or `=` stays inside its parameter; malformed or missing fields become a typed error; an `http:` or `javascript:` image URL is dropped |
| `recipes` starter set | none: bundled text | — |
| `households` rules | another user's data: the most attacked surface in the app | the [AC-HH-10](../specs/SPEC-households.md#acceptance-criteria) list, plus: join with a cancelled invite; join and rename in one write; an extra field on a household or an invite; a 41-character name |
| `households` cache-wipe | the previous user's data on a shared device | sign out, go offline, sign in as someone else and read; sign out while a write is still queued |

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Losing the release key | High: installed APKs can't be updated, only uninstalled and reinstalled | The `.jks` file and its password go into the developer's password manager before they go into GitHub. GitHub secrets can't be read back |
| `release.yml` is only fully exercised by a real tag | Med | Every `run:` step is tried locally first, with a throwaway keystore. The real run makes only a draft, and the deploy comes before it, so a failure leaves nothing half-released |
| A failure inside the repo can't be fixed by a re-run, which uses the tagged commit's own workflow file | Med | Wrong secret, role or setting: fix it and re-run the same tag. Wrong file: fix on `dev`, cherry-pick to `release/v0.2.0`, bump to `0.2.1+4`, new PR and new tag. Never move a pushed tag |
| firebase-tools doesn't accept the WIF credentials | Med: the deploy step fails | It reads standard Google default credentials, which is what the login action writes. A service-account key secret is the fallback (ask first) |
| A release build behaves differently from debug: code shrinking runs only there, and Google sign-in has never run in one | Med: found only after tagging | The phone check in Task 12 uses a **release-mode** build |
| "Prevent self-review" on the environment | Med: the only reviewer would be locked out | Leave it off. The setup brief says so |
| Two PRs that are green alone break `dev` together | Med: GitHub doesn't require branches to be up to date | The merge bar: update the branch, wait for CI, merge one at a time, check `dev` |
| Both rulesets have `require_extra_approval_for_unattributed_changes` on, and no public documentation of it was found | Low: #15 merged with it as it stands | If GitHub refuses a merge, send a brief. Don't work around it |

## Open questions

None. Answered 2026-12-22: the `households` rules have no `{document=**}` grant; each module opens only its own collection ([SPEC-households.md](../specs/SPEC-households.md#data-owned)).
