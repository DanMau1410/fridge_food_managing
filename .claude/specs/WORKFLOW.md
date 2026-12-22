# Workflow: agents build, the developer steps in when needed

> Decided by the developer 2026-12-22. Replaces `dev_rules.md` and the old per-slice `REVIEW.md` handoff.
> Security rules live in [SECURITY.md](SECURITY.md).

The building session takes approved specs to merged code on `dev` by itself. The developer is called only for things agents can't or mustn't do, and each call is a short brief with the exact steps.

## Roles

| Role | Who | Does |
|---|---|---|
| **Developer** | the engineer who owns the repo | approves specs, does the [steps only they can do](#when-the-developer-is-needed), owns `main`, tags and releases |
| **Lead** | the building session | plans, splits work into lanes, edits shared files, opens and merges PRs, keeps `todo.md` true, writes briefs |
| **Lane agent** | a subagent in its own worktree | builds one lane on one branch, tests it, commits it, reports back |
| **Reviewer** | a fresh subagent that wrote none of the code | checks a plan or a PR against the spec and reports findings |

## Who may do what

| Action | Lane agent | Lead | Developer |
|---|---|---|---|
| Commit on a feature branch | yes | yes | |
| Push, open and update PRs | | yes | |
| Squash-merge into `dev` when the [merge bar](#merge-bar) is met | | yes | |
| Delete merged feature branches and their worktrees | | yes | |
| Cut `release/v0.N.0` and open its PR into `main` | | yes | |
| Merge into `main`, push `v*` tags, approve `production` runs, publish releases | | | **only** |
| Rulesets, environments, secrets and repo settings | | | **only** |
| Change the real Firebase or Google Cloud project | | | **only**, or the lead after a yes in chat |
| Create or change signing keys | | | **only** |

If GitHub refuses a push or a merge, don't look for a way around it. Send a brief.

## The stage loop

One stage = one module (Stage 2 also has the release pipeline).

1. **Plan.** The lead writes `tasks/plan.md` and `tasks/todo.md` from the module's approved spec, including its [Build lanes](#parallel-lanes). A reviewer checks the plan against the spec. No developer approval is needed. A plan may add detail to a spec but not contradict it.
2. **Contract.** The lead lands one small PR with everything the lanes share (see [Parallel lanes](#parallel-lanes)).
3. **Lanes.** Independent lanes run at the same time. Each ends in one PR, squash-merged into `dev`.
4. **Join.** The lead wires the lanes together, updates the emulator seed, and runs the whole flow against the emulators.
5. **Close.** On `dev`:
   - every acceptance criterion is ticked with evidence, or listed as a developer step
   - version `0.<stage>.0+<build>` in `pubspec.yaml`, with `<build>` always going up
   - the [stage-end security review](SECURITY.md#before-a-stage-merges-into-main)
   - `docker compose build test && docker compose run --rm test` is green
6. **Release candidate.** The lead cuts `release/v0.<stage>.0` from `dev`, opens the PR into `main`, and sends one brief with every developer step for the stage.
7. **Move on.** The next stage starts on `dev` right away. The release branch keeps the release still while `dev` moves. A fix found during release lands on `dev` first, then is cherry-picked onto the release branch.

## Parallel lanes

A lane is a set of files plus the acceptance criteria they satisfy. Each module spec has a **Build lanes** table.

**Contract first.** Before fanning out, the lead merges a PR with:
- the domain models and the repository's public signatures (bodies may throw `UnimplementedError`)
- every new string, in both arb files
- provider registration and any new constants

Lanes then build against the same types and never wait for each other.

**One owner per file.** Two lanes running at the same time never share a file. If they would, merge them into one lane or run them one after the other. These shared files belong to the lead:

| Shared file | Rule |
|---|---|
| `lib/l10n/app_en.arb`, `app_es.arb` | Filled in the contract PR. Late strings go through the lead |
| `lib/l10n/app_localizations*.dart` | Generated. On conflict, run `flutter gen-l10n`; never merge by hand |
| `lib/main.dart`, `lib/config/dependencies.dart`, `lib/ui/core/app_shell.dart` | Contract and join only |
| `pubspec.yaml`, `pubspec.lock`, `firebase/package*.json` | Lead only |
| `firebase/firestore.rules` | One rules lane at a time, across all modules |
| `firebase/seed/**` | Join only |
| `.claude/**` | Lead only |

**Limits**
- At most 3 lanes writing code at once. Reviewers don't count.
- Split only when each lane is a real piece of work. A lane smaller than one commit is faster done by the lead.
- **The emulators use fixed ports, so one run at a time on this machine.** Always start them through the lock, from `firebase/`: `flock /tmp/fridge-emulators.lock npm test` or `flock /tmp/fridge-emulators.lock npm run emulators`. If a port is taken by a process you didn't start, wait or tell the developer. Don't kill it.
- The phone is one device: only the lead uses it.

**What a lane agent gets**
- the spec section and its acceptance criteria, by id
- the files it owns, and the contract it builds against
- the abuse cases to test first, from the plan's Security line
- this setup for a fresh worktree cut from the latest `dev`: `flutter pub get --enforce-lockfile`, plus `cd firebase && npm ci` if it runs rules tests

**What it reports back:** the branch name, each criterion with its evidence, what it couldn't verify, and any change it needs in a shared file.

## Branches, commits and PRs

- Branches off `dev`: `feat/<module-id>-<lane>`, `fix/…`, `docs/…`, `ci/…`.
- Conventional Commits with the module id as scope: `feat(inventory): consume an item`. Use the attribution lines the session is configured with.
- One lane = one PR = one squash commit on `dev`, so any lane can be reverted alone.
- Stage only the files that belong to the change. Never `git add -A` in the main checkout: the developer may have work there.
- Never force-push `dev` or `main`. Never change git config.

**The PR description replaces `REVIEW.md`:**
1. What and why, with the spec section
2. Acceptance criteria, each with its evidence
3. Security line: rules, inputs, personal data, dependencies or permissions touched, or "no security-relevant change"
4. How to verify, and what was **not** verified
5. The attribution footer

### Merge bar

The lead squash-merges into `dev` when all of these are true:
- `flutter` and `rules` are green on the PR's latest commit, with current `dev` merged in (`gh pr update-branch`)
- a reviewer who didn't write it has no open blocking finding. Changes to rules, auth, workflows or signing also get a security review
- new logic has tests, and new rules have deny-tests
- both [secret scans](SECURITY.md#secrets) print nothing
- the PR contains nothing from the [ask-first list](#ask-first)

Merge one PR at a time, then check CI on `dev`. If `dev` goes red, fixing or reverting it comes before everything else.

A check only the developer can do doesn't hold up a merge into `dev`. It goes on the stage's list and must pass before `main`.

### Truthful ticks

The lead ticks a box only after seeing the evidence, and ticks a developer step only after confirming it with a read-only check where one exists. Ticks ride in the PR they belong to. Failures and skipped checks are written down, not smoothed over.

## When the developer is needed

Call them for:
1. **Accounts and secrets:** Firebase or Google Cloud console, GitHub settings, signing keys, signing in with a real Google account.
2. **Releases:** merging into `main`, tagging, approving the production run, publishing.
3. **Hands and eyes:** connecting the phone, or judging something only a person can.
4. **A decision:** anything on the [ask-first list](#ask-first), or a spec that is wrong, contradictory or missing something that changes behavior.
5. **Stuck:** three different fixes for the same problem have failed.
6. **Security stop:** a secret reached the repo, or one user can see another's data. Stop everything and say so at once.

Don't call them for: plan approval, code style, choosing between equivalent designs, a red check you can fix, merging into `dev`, or permission to continue.

**Do everything around the step yourself.** Start the emulators, build and install the app, forward the ports, open the PR, fill in the values. Leave them only the part that needs them.

**Batch and keep going.** Collect steps and send them together at the end of a stage, or earlier when nothing else can move. While waiting, continue with anything the step doesn't block. End the turn only when every open task is blocked.

### The brief

Post it in chat **and** add it to [`tasks/NEEDS-YOU.md`](../tasks/NEEDS-YOU.md). Keep it to one screen.

````markdown
## Needs you: <what, in a few words>

**Being built:** one or two sentences on the work in progress.
**Why you:** one sentence on why an agent can't do this.
**Waiting on it:** what is blocked. **Carrying on with:** what isn't.

**Steps**
1. What to do.
   ```bash
   one command, ready to paste
   ```
   You should see: the expected result.

**Then reply:** `done`, or what to paste back. I'll check X and resume with Y.
````

Rules for the steps:
- The developer's shell is **fish**. No `<placeholders>`: use real values, or UPPER_CASE names when only they know the value.
- One command per code block, in order, each with what they should see.
- Commands work from any folder (start with `cd ~/Projects/fridge_food_managing` if needed), and never switch branches or touch uncommitted files: agents may be using the checkout.
- Never ask for a secret in chat. The command reads it from a file or prompts for it.
- For a decision: give the options, what each one costs, and your recommendation.
- If something can't be undone, say so before the command.

When they reply, check the result, remove the brief from `NEEDS-YOU.md`, tick the box, and continue.

## Resuming

A new building session has no memory of the last one. State lives in the repo:

1. Read [`todo.md`](../tasks/todo.md) and [`NEEDS-YOU.md`](../tasks/NEEDS-YOU.md).
2. Compare them with reality: `git status`, `git worktree list`, `git fetch`, open PRs and their checks, CI on `dev`. Reality wins; fix the file.
3. Finish what's in flight (open PRs, unmerged lanes) before starting anything new.
4. Check whether the developer already did a pending step.
5. Take the next unblocked tasks, in parallel where the lanes allow it.

Before ending a turn, the lead leaves `todo.md` accurate enough for a stranger to pick up.

## Ask first

- Adding a dependency that isn't in SPEC.md's [Tech Stack](SPEC.md#tech-stack)
- Data-model, rules or behavior changes beyond the specs
- Changing the real Firebase or Google Cloud project outside the approved release run
- The Blaze plan, Cloud Functions, or anything that costs money
- New target platforms, or `go_router`
- Destructive data migrations, which also need a backup first
- Everything on the [security ask-first list](SECURITY.md#ask-first-security)

An approved answer is written into the spec in the same PR that uses it.

## Never

- Commit service-account or admin keys, or tokens. (`firebase_options.dart` and `google-services.json` are public config and fine to commit.)
- Loosen the rules to `allow read, write: if true`.
- Delete, skip or weaken a failing test to get green.
- Point tests or emulator runs at the real Firebase project. Test accounts exist only in the emulator (`demo-fridge`).
- Change the developer's machine: environment variables, `PATH`, system packages, anything with `sudo`.
- Discard work you didn't create: uncommitted changes, branches or worktrees.
- Everything on the [security never list](SECURITY.md#never-security).
