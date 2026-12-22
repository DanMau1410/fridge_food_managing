# Implementation Plan: Stage 2, `identity`, what's left

> Source: [SPEC-identity.md](../specs/SPEC-identity.md), [SPEC.md › Release](../specs/SPEC.md#release) · How it runs: [WORKFLOW.md](../specs/WORKFLOW.md)
> Status: approved 2026-11-19, reorganized 2026-12-22 for the new workflow. No unfinished work was dropped.
> Tasks: [todo.md](todo.md) · The full original plan, with Slices 1–3's decisions, is in git at `d175283`.

## Where it stands (checked 2026-12-22)

- **Git:** `dev` is at `d175283` (#14), plus the PR that brought in this workflow. `main` is at `239fa76`, tagged `v0.1.0`. Version `0.1.0+2`.
- **On `dev`:** the account screen, sign-out, display-name edit, web Google sign-in, password reset, the seed profiles and the KI-4 fix.
- **Not on `dev` yet:** Android Google sign-in through the account picker (`lib/`, `test/`, `pubspec.*`) and the README's emulator guide. Both are uncommitted in the main checkout. The clean version passed format, analyze, 184 Flutter tests and 21 rules tests.
- **Real Firebase project:** Firestore exists (`nam5`, no custom indexes). The Android app has **no** SHA fingerprint, so Google sign-in on Android can't work yet. No deploy has been recorded. The rules now live there weren't read.
- **GitHub:** no environments and no secrets. The rulesets need `flutter` and `rules`, allow only squash into `dev` and only merge commits into `main`, and need no approvals.

## Order

```
18 Android Google sign-in ───────────────────┐
19 README, .gitignore ──┬──→ 15+16 pipeline ──┼──→ 17 close ──→ release/v0.2.0 ──→ developer
                        ├──→ 20 languages ────┘
                        └──→ early lanes (households…), which don't block the close
```

- **18 and 19 first.** Both start from uncommitted work in the main checkout, so the lead does them there. 19 is small, and makes git ignore the worktrees before any exist.
- **Then up to three lanes at once:** the release pipeline, the language check, and one early lane.
- **`households` doesn't wait for the release.** Its plan can be written at any time, and its contract can start once 19 is merged. Its rules and the cache wipe merge after `release/v0.2.0` is cut.

## Decisions for the release pipeline

- **The release key lives only in the GitHub `production` environment, plus the developer's offline backup** (2026-11-19).
  - The developer is its required reviewer, with "Prevent self-review" off. It runs only on `main` and `v*` refs.
  - `build.gradle.kts` signs release builds from a gitignored `android/key.properties` when that file exists (Flutter's documented setup). Otherwise it uses the debug key, as today, so local release runs, Docker and CI keep working without the key.
- **`release.yml` runs on `v*` tag pushes, in two jobs.**
  1. `check`, with no environment: the tag must equal `v` + pubspec's version (`v0.2.0` ↔ `0.2.0+3`). A mistyped tag fails here and never asks for approval.
  2. `release`, in `production`: one approval covers the whole job. In order: build and sign the APK and print its signer SHA-256 → deploy rules and indexes to `prod` → create a **draft** release with the APK. The side effects run last, so a failed build deploys and drafts nothing.
- **Deploy credentials: Workload Identity Federation** (2026-11-19). Google trusts only this repo's `production` jobs, the deploy identity can change only rules and indexes, and no Google key exists anywhere.
- **Version:** `0.2.0+3`, tagged `v0.2.0`.

## Security

**Task 18 (auth):**
- **Boundary:** a Google ID token from the account picker goes to Firebase Auth, and nowhere else.
- **Abuse cases, already tested:** cancel and interrupted sign nobody in; a missing token or a configuration error is a generic failure; logs carry the code name only.

**Tasks 15 and 16 (release pipeline):**
- **Boundaries:** GitHub Actions secrets, the `production` environment, a public repo's public logs, and Google Cloud IAM.
- **Worth attacking:**
  - getting the keystore or deploy rights from a fork PR, a branch push or a workflow edit
  - a mistyped tag shipping the wrong commit
  - secrets leaking into public logs
  - a release APK quietly signed with the debug key
- **Controls, checked in the security review:**
  - The secrets exist only in `production`, never at repo level. Fork PRs and branch pushes can't reach them.
  - WIF trusts only `production` jobs from this repo.
  - `check` refuses a tag that doesn't match pubspec's version.
  - The build fails when the keystore secret is empty, instead of falling back to the debug key.
  - Secrets are decoded straight to files in `$RUNNER_TEMP` and never echoed.
  - Only the `release` job gets `contents: write` and `id-token: write`.
  - The log prints the APK's signer SHA-256, so the developer can compare it before publishing.
- **Residual:** agents can now merge workflow changes into `dev`. Nothing runs with the secrets until the developer merges the release PR, tags it and approves the run, so that PR [lists every workflow, signing and rules change](../specs/SECURITY.md#working-on-a-public-repo).

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Losing the release key | High: installed APKs can't be updated, only uninstalled and reinstalled | The `.jks` file and its password go into the developer's password manager before they go into GitHub. GitHub secrets can't be read back |
| The release workflow is only fully exercised by a real tag | Med | Gradle signing is checked locally with a throwaway keystore first. The real run makes only a draft. A failed run is re-run from the Actions page for the same tag |
| firebase-tools doesn't pick up the WIF credentials | Med: the deploy step fails | The deploy runs before the draft, so a failure leaves nothing half-released. Fix and re-run. A service-account key secret is the fallback (ask first) |
| "Prevent self-review" on the environment | Med: the only reviewer would be locked out | Leave it off. The setup brief says so |
| Two PRs that are green alone break `dev` together | Med: GitHub doesn't require branches to be up to date | The merge bar: update the branch, wait for CI, merge one at a time, check `dev` |
