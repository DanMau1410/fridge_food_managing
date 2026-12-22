# firebase/

Firestore rules, indexes and the local emulators (project `demo-fridge`; `--project prod` is the real one). Needs Node (`.nvmrc`) and Java 21+.

- `npm test`: rules tests against the Firestore emulator.
- `npm run emulators`: Auth + Firestore emulators with `seed/` loaded; UI at http://localhost:4000.

## Production rules

Rules and indexes reach `prod` through the release run ([release.yml](../.github/workflows/release.yml)), after the developer approves it. Deploying by hand needs the developer's yes, every time.

To roll them back, redeploy the files of the previous good release tag (`v0.2.0` here). A worktree leaves your checkout alone. From the repo root:

```bash
git worktree add ../fridge-rollback v0.2.0
cd ../fridge-rollback/firebase
npm ci
npx firebase login
npx firebase deploy --project prod --only firestore:rules,firestore:indexes
```

Then, back in the repo root, run `git worktree remove ../fridge-rollback`. With no earlier release to go back to, use the rules history in the Firebase console.

## Seed accounts (emulator only)

`ana@fridge.test` (username `ana`, Ana) and `bea@fridge.test` (username `bea`, Bea), password `fridge-test-123` for both. Both have a profile, so they sign in straight to the shell. Never reuse them on the real project.

To change the seed, run `npx firebase emulators:start --only auth,firestore --import=seed --export-on-exit=seed`, edit in the UI, and stop with Ctrl+C. The export replaces everything in `seed/`, so keep notes here, not there.
