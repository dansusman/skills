---
name: split-commits
description: Break the current uncommitted or single-commit work into a stack of incremental, reviewable commits, each building on the last. Use when a change is one big blob and needs to be reviewable commit by commit. Triggers on "split this into commits", "incremental commits", "break this down into commits". Also invoked by the commit skill whenever the work to commit holds more than one idea.
---

# Split Commits

Break this work into incremental commits stacked on top of each other. Nothing too small, but not one mega commit either. Each commit ships an incremental, reviewable piece of work.

## Plan first

1. Read the full change (`git diff` against the base, or `git show` if it's already one commit).
2. Propose the sequence: one line per commit with its subject and the files or hunks it takes. Order so each commit compiles and makes sense on its own: plumbing and models before callers, standalone refactors before the feature, tests with the code they cover.
3. Show the plan. When the work is already committed, wait for an OK before rewriting anything. When it is uncommitted and the user asked to commit, that request is the OK: go ahead.

## Sizing

- A commit is one idea a reviewer can hold in their head. Renames, moves, and mechanical changes get their own commit, separate from behavior changes.
- Don't split a type from its only caller just to make commits smaller.
- A refactor gets its own commit only when it stands on its own. Prep that exists only for the feature goes in the feature's commit.
- When unsure, fewer commits.
- Don't leave a commit that breaks the build.

## Doing it

- If the work is already committed, park it first: note the original SHA so it can be restored, then `git reset --soft` to the base. Never `reset --hard`.
- Stage per commit with `git add -p` or by path. Use the `commit` skill for each message.
- At the end, `git diff <original-sha>` must be empty. Report the new log (`git log --oneline <base>..`).
