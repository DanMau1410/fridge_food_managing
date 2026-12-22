# Fridge Food Managing

A Flutter app (Android + web) on Firebase Auth and Firestore. People in a household share an inventory, a grocery list and recipes.

## Read first

1. [specs/WORKFLOW.md](specs/WORKFLOW.md): who does what, how parallel work runs, when to call the developer. **Follow it.**
2. [tasks/todo.md](tasks/todo.md): what's next. [tasks/NEEDS-YOU.md](tasks/NEEDS-YOU.md): what waits on the developer.
3. The spec for what you're touching: [specs/SPEC.md](specs/SPEC.md) (whole project) or `specs/SPEC-<module-id>.md`.
4. [specs/SECURITY.md](specs/SECURITY.md) before touching rules, auth, user input, dependencies, workflows or signing.

"Continue", "resume" or "build" means: run the [resume steps](specs/WORKFLOW.md#resuming) and take the next open work in `todo.md`.

## Standing instructions from the developer (2026-12-22)

- **Build without waiting.** Approved specs are the go-ahead. Write the plan, have a second agent check it, build it.
- **Git is yours up to `dev`.** Branch, commit, push, open PRs, and squash-merge into `dev` when the [merge bar](specs/WORKFLOW.md#merge-bar) is met. No need to ask each time.
- **Use subagents.** This is a standing request to run independent lanes in parallel, each in its own worktree, and to review every PR with a fresh agent.
- **`main` is the developer's.** Never merge into `main`, push a tag, approve a production run or publish a release.
- **When you need the developer, send a [brief](specs/WORKFLOW.md#the-brief),** then keep going on whatever it doesn't block.

If you're a subagent: do only your lane, commit on your own branch, and report back. Don't push, open PRs, or edit `.claude/`.

## Quality gate

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build web --release
cd firebase && flock /tmp/fridge-emulators.lock npm test   # when rules or their tests change
```

The rules tests need Java 21+. If they complain about Java, prefix them with `JAVA_HOME=/usr/lib/jvm/java-21-openjdk`.
