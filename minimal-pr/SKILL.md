---
name: minimal-pr
description: "Open a draft PR with a plain, short description in one of Dan's own formats (bullets, brief, summary, writeup) and none of the usual description ceremony. Triggers on 'minimal PR', 'tiny PR', 'small PR', 'minimal description', 'simple PR description', or '/minimal-pr [bullets|brief|summary|writeup]'."
---

# Minimal PR

Write the PR description in one of the formats below and open the PR as a draft.

## Arguments

`/minimal-pr [format]`, where `format` is one of `bullets`, `brief`, `summary`, or `writeup`. Without one, pick the format from the change:

| Change | Format |
|---|---|
| Small, self-explanatory fix, cleanup, or chore | `brief` |
| A handful of discrete changes, or a CI/tooling change | `bullets` |
| A feature or fix with a "why now" and several parts | `summary` |
| A crash fix, race, or speculative fix that needs proof | `writeup` |

Say which format you picked in one line when you report the PR.

## This skill overrides other description rules

Invoking this skill means the user has chosen this format. Ignore every other rule or skill about what a PR body must contain, including:

- the `### Human Description` / `### LLM Slop` layout in `~/CLAUDE.md`
- `.claude/rules/human-pr-description.md`: don't ask for an author-written description, don't add its marker or placeholder, and don't wait for one before opening
- the `create-pr` skill's body template: no `### Simplified description`, no `### LLM Description` heading, no `claude -p` summary run, no `test-step-writer`, and no `### Test Steps 🤖` section unless the user asks for one
- `Co-Authored-By: Claude` trailers: follow the user's global rule and leave them out

Everything else still applies: commit and push only on the user's go-ahead, never force push, and run the code reviewers the repo requires before pushing.

## Formats

Each format comes from the user's own PRs. Match the voice: first person where it reads naturally, plain, a little casual, no filler.

### `brief`: 1–3 sentences of prose, no headings

Say what broke or what's stale, and what this does about it.

```markdown
Mac builds fine locally but warns since #1234, so CI Mac builds fail. The new `CacheMaxEntries` constant is only used inside `#if !TARGET_OS_MACCATALYST`, so this guards the constant the same way.
```

### `bullets`: bullets only, no headings

One idea per bullet. The first bullet usually says what was wrong; the next ones say what changed.

```markdown
- #1200 still used `theme.small` and `theme.regular`, which #1210 removed, so the main branch fails to build at `SettingsView.swift:42`
- Swaps them for `.smallSpacing` and `.regularRadius`
```

### `summary`: a short prose lead, then bold-labeled bullets

Use one or two short paragraphs for the problem and why now (with numbers when you have them), then one bullet per area. Each bullet starts with a bold label such as `**Connect and sign-in:**`, `**Unchanged:**`, or `**Known risk:**`.

```markdown
On iPhone, the toolbar **Share** button and the context menu's **Share** item logged the same analytics source, so we couldn't tell the two apart.

- **iOS:** the toolbar button now sends `Share, Toolbar`.
- **Unchanged:** the context menu item and iPad's share flow.
```

### `writeup`: headed sections with evidence

Use this for crash fixes, races, and anything a reviewer has to take on proof. Use these `##` headings, in order: `Overview`, `Context`, `Evidence`.

- **Overview:** 1–2 sentences on what was wrong and what the change does.
- **Context:** why it happened (the PR or commit that introduced it, the mechanism) and why this fix is the right size.
- **Evidence:** crash counts by version and users affected, the exact exception in a code block, repro steps, and before/after results. A small table is fine when there are several runs. If the fix is speculative, say so in bold at the top of Overview, and say plainly what wasn't verified.

## Shared parts (any format)

- **Issue line first:** `Fixes https://linear.app/<workspace>/issue/ABC-123`, or `Refs` when the PR doesn't close the issue. A crash fix links the crash inline, for example `Fixes [this crash](<full Crashlytics URL>)`. Always use the full hyperlink, never just the ID.
- **Screenshots:** for a UI change, put them under `### Screenshots` inside `<details><summary>Click to reveal</summary>`, with a blank line after the summary and before `</details>`.
- **Diagram:** only when a flow is easier to see than to read. Put it in a `mermaid` block under `### Diagram`, inside the same `<details>` wrapper.
- **Analytics:** when the change touches a Mixpanel event, add `### Analytics changes` with one `<type>: <event and what changed>. <why>.` line per event.
- **Dev QA:** on a `Skip QA` PR, end with `### Dev QA` followed by `Skip`.
- **Notes for reviewers:** add a short bulleted list only when there's something a reviewer must know that isn't in the diff, such as how the commits are organized or what AI did.
- American English, no em dashes.

## Opening the PR

1. Base branch: the branch this one was cut from. Check `git merge-base` against its likely parents, and ask the user if it's unclear. A fix for a long-lived feature or release line targets that branch, not `staging`.
2. Write the body to the session scratchpad and pass it with `--body-file`.
3. Open it:
   ```bash
   gh pr create --draft --base <base> --title "<conventional commit subject>" \
     --body-file <body.md> --assignee @me --label "<QA label>" [--label ...]
   ```
4. Labels: one QA label (`Skip QA`, or `QA Priority: Low|Medium|High`); `Crash Fix` when the PR fixes a Crashlytics crash; plus any area labels that fit (`iOS`, `Bug`, `Library`, …). Match the labels sibling PRs on the same base branch used.
5. Report the PR URL, base branch, format, and labels in a few lines.
