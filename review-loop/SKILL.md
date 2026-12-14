---
name: review-loop
description: Loop review passes over the current branch's change until a round comes back clean or three rounds have run. Each round runs the reviewer agents, Dan's own first-pass-review rules, /simplify and cleanup-comments. Fixes stay uncommitted. Ends with SwiftLint strict and the Xcode issue check. Use before opening or updating a PR. Triggers on "review loop", "loop the reviewers", "loop until clean", "loop review and simplify".
argument-hint: "[optional base ref, defaults to staging or the stack parent]"
---

# Review Loop

Run the passes below in rounds over the change, fix what they find, and stop when a round turns up
nothing new worth fixing or after round 3. Never commit, build, or run tests: fixes stay in the
working tree for Dan to commit or amend.

## Scope

Review everything since the merge-base with the base, plus the working tree (staged, unstaged and
untracked).

- The base is `$ARGUMENTS` if given. Otherwise use `staging`, or the parent branch when the current
  branch was cut from another feature branch (check with `git merge-base`).
- Stop if the current branch is the base itself.
- Leave `implementation_notes.md` and unrelated local files (such as `.claude/settings.json`) out of
  every pass and every fix.

## One round

### 1. Read passes, in parallel

In one message, spawn:

- `code-reviewer` on the change.
- When the change touches a `.swift`, `.m`, `.mm` or `.h` file under `ios/`: `swift-concurrency-reviewer`
  and `ios-cost-reviewer` too.

Give each agent the base ref, the file list, and, from round 2 on, the **accepted trade-offs** list
(below), so they don't raise those again. Don't hand them your own conclusions about the code.

While they run, do the **self-review pass** yourself:

```bash
~/.claude/skills/first-pass-review/scan.sh --base <base>
```

Then walk the diff against `~/.claude/skills/first-pass-review/patterns.md` (read it every run). Use
its drop rules for hits that don't really fit. Skip its posting, payload and voice steps: these are
findings to fix, not comments to draft.

### 2. Triage and fix

For every finding from the agents and the self-review pass:

- **Fix** real bugs and clear rule violations (CLAUDE.md, `.claude/rules/`, `patterns.md`).
- **Skip** nits and anything that only restyles working code. Write down one line on why.
- **Ask Dan** about design calls and trade-offs, with a recommendation. When he accepts a trade-off,
  add it to the accepted trade-offs list and don't raise it again.
- Hold every finding to `no-speculative-defenses.md`: when a fix would add a guard, wrapper, test
  seam or retry, question the finding before building the fix.
- Treat the concurrency reviewer's Swift 6 notes as FYI. List them in the report and don't fix them.

### 3. Edit passes, in order

1. Run the `simplify` skill on the change.
2. Run the `cleanup-comments` skill on the change.

### 4. Was the round clean?

A round is clean when no pass found anything worth fixing, and simplify and cleanup-comments
changed nothing. A clean round ends the loop. Otherwise start the next round, which re-reviews
everything, including this round's fixes.

After round 3, stop even if the round wasn't clean. Report what's still open instead of continuing.

## Finish

Once the loop ends:

1. **SwiftLint strict**, when Swift changed:
   ```bash
   Tools/SwiftLint/swiftlint lint --config .swiftlint.yml --quiet --strict
   ```
   Fix only violations in lines the change touched.
2. **Xcode issue check**: run `XcodeRefreshCodeIssuesInFile` on every touched Swift file, fix what
   it reports, and re-run until clean. First check with `XcodeListWorkspaces` that the open workspace
   is this worktree's. If it isn't, skip the check and say so. Cross-module results can be stale
   until a real build.

If the fixes changed user-visible behavior and a PR is already open, say which Test Steps are now
stale. Don't edit the PR.

## Report

```
## Review loop: clean after round <N> | stopped after round 3

| Round | Findings | Fixed | Skipped | Asked |
|---|---|---|---|---|
| 1 | 7 | 4 | 2 | 1 |
| 2 | 1 | 1 | 0 | 0 |
| 3 | 0 | 0 | 0 | 0 |

### Accepted trade-offs
- <one line each, ready to paste into the PR's "Things to know">

### Skipped
- `path/File.swift:88` · <finding> · <why skipped>

### Still open (only if stopped at round 3)
- <finding> · <what's blocking it>

### Swift 6 notes (FYI)
- <note>

### Checks
- SwiftLint strict: clean | <violations fixed>
- Xcode issues: clean | skipped (<why>)
```

Fixes are uncommitted. End by listing the files they changed.
