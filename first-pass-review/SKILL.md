---
name: first-pass-review
description: Rough first pass over someone else's Notability PR that surfaces the low-hanging comments Dan usually leaves (tests not worth keeping, global appState lookups, duplicate strings, lazy var, try?, one-off enums, unflagged rollout, design-system misses) as draft comments in his voice, plus a short list of spots that need his own judgment. Local output only, nothing posted; copies a ready-to-run post command to the clipboard. Triggers on "first pass <num>", "first-pass review <num>", "rough pass on <num>", or "pre-review <num>".
---

# First-Pass Review

Do a fast, mechanical-first pass on a PR so Dan starts his review with the obvious comments already
drafted and his attention pointed at the parts that need it.

**Never post anything to GitHub yourself.** No comments, reviews, approvals, or reactions. Output
goes to the terminal, plus a review payload and a ready-to-run `gh api` command on Dan's clipboard so
he decides whether to post.

## Inputs

A PR number in the current repo. If the author is `dansusman`, say this skill is for other
people's PRs and stop.

## Workflow

### 1. Context

```bash
gh pr view <num> --json title,body,author,baseRefName,headRefOid,files,additions,deletions,labels
gh pr diff <num>
```

Read the description and test steps. Note what the author says is in scope.

### 2. Mechanical scan

From a Notability checkout (the current worktree is fine; nothing is checked out):

```bash
~/.claude/skills/first-pass-review/scan.sh <num>
```

The `review-loop` skill also uses `scan.sh --base <ref>`, which scans the local working tree against a ref.

It prints candidate hits by category, plus new test files, `Feature.swift` changes, and new string
keys with similar existing English values. Every hit is a **candidate**. Before keeping one, read the
surrounding code at the PR head (`git show <headRefOid>:<path>`).

Drop a hit when:

- The code is moved or pre-existing and the PR didn't write it. If it's still worth a mention, phrase
  it "not new, so I won't block". Dan does this often.
- `appState` is a selector parameter, comes from `store.state` inside a `Thunk`, or is read once in a
  non-view context with no dispatch nearby.
- `Date` is only a function parameter or a local, not stored, serialized, or persisted.
- A "similar existing" string differs in meaning, or the matching key is in a different feature's
  context where reuse would be wrong.

### 3. Judgment pass

Walk the diff against `patterns.md` in this directory (read it every run). It catalogs what Dan
actually comments on, ordered by frequency. Focus on the
parts a regex can't find:

- Is each new test worth maintaining (section 1)?
- Is a new type, enum, protocol, view model, or helper earning its keep, or does an existing one
  already do this (sections 4 and 13)? Grep before claiming "already exists", and cite the existing
  symbol with `path:line`.
- Do reducers stay pure, and do multi-step store interactions use one `Thunk` (section 2)?
- Is there scope creep, a hidden behavior change, or leftover dead code (section 9)?
- For UI: design-system component, screenshots, Catalyst, iPhone vs iPad (section 8).
- For new strings: an existing equivalent, product/design sign-off, length, per-language conventions
  (section 3). Grep the catalogs for each new string's key words, not just the scan's exact matches.

Don't repeat the repo's automated reviewer for generic correctness bugs. Stick to Dan's patterns.
For anything listed under **Judgment-only** in `patterns.md`, don't draft a verdict. List the spot
under **Look yourself** with one line on why it deserves his attention.

### 4. Review payload and clipboard

Write the drafts to `<scratchpad>/review<num>.json` with the Write tool (absolute path), shaped like:

```json
{
  "commit_id": "<headRefOid>",
  "body": "",
  "comments": [
    {"path": "ios/Path/File.swift", "line": 123, "side": "RIGHT", "body": "<draft text>"}
  ]
}
```

- One entry per draft, same text as the terminal draft (no `>` quoting, no category or confidence).
- `line` is the line at the PR head and must fall inside a diff hunk on the RIGHT side (an added or
  context line), or GitHub rejects the whole review with a 422. Check each one against
  `gh pr diff <num>` and move the anchor to the nearest added line in the same hunk if needed.
- Validate with `jq empty <file>`.

Then copy the post command to the clipboard:

```bash
printf '%s' "gh api -X POST repos/{owner}/{repo}/pulls/<num>/reviews --input <absolute json path> --jq .html_url" | pbcopy
```

Dan pastes it with a `! ` prefix or into a terminal. Leave `event` out so the review lands as
**pending** (Dan submits it himself on GitHub). Never set `"event": "COMMENT"`, which submits it
immediately.

GitHub allows one pending review per user per PR, so first check for one:

```bash
gh api 'repos/{owner}/{repo}/pulls/<num>/reviews' --paginate --jq '.[] | select(.state=="PENDING" and .user.login=="dansusman") | .node_id'
```

If one exists, the REST POST fails with a 422. Instead write `<scratchpad>/add<num>.sh`, which loops
over the JSON's `comments` and calls GraphQL `addPullRequestReviewThread` (`pullRequestReviewId`
set to that node id, `side: RIGHT`) once per comment, then copy the script's path. Tell Dan that the
drafts go into his existing pending review.

### 5. Output

Print to the terminal in this shape. The drafts come last so they sit right above the clipboard
notice:

```
## #<num> <title> (@author) · <N> drafts, <M> look-yourself

### Look yourself
- `path/File.swift:88` · <why it needs a human read>

### Dropped
<count> scan hits dismissed (moved code, selector params, ...)

### Drafts
1. `path/File.swift:123` · <category> · <high|medium>
   > <draft comment in Dan's voice>

Your clipboard is updated.
```

Use GitHub-relative paths with the line at the PR head so Dan can find each spot fast. Cap Drafts
at about 15. If there are more, keep the highest-confidence ones and say how many were cut. Order
drafts most useful first.

**Dan's voice**, from his real comments:

- Short, usually a question: "Should we...?", "Can we avoid...?", "Don't we already have...?", "Is this
  a behavior change?", "Are these valuable long term?"
- "IMO" or "I think" for opinion. "Optional" or "nit" when it's minor. "Out of scope, but..." for
  existing tech debt he won't block on.
- Back every draft with evidence or a concrete fix whenever possible, not just a question. Evidence
  is the existing symbol or precedent with `path:line` (the file that already does it this way, the
  selector to use). A fix is a `suggestion` block when it replaces only the anchored lines, otherwise
  a ` ```swift ` block with the rewritten code. Check the APIs it uses exist (in the repo or the
  dependency checkout) before drafting it. Example: "Could this stay in the GRDB query interface?"
  came with the full rewritten function.
- No praise padding, no emdashes, American English. Casual is fine; occasional emoji is in character
  but never required.

Examples of his phrasing:

> We should avoid `lazy var` at all costs. It's not thread safe and causes obscure crashes

> This is using the global lookup instead of subscribing to redux state. We should use `@Select` instead

> We already have `SettingsView.signInButton`. Could we reuse that instead of adding a dupe?

> Are these valuable long term? They seem like artifacts of Claude self verification loops?

> Is this intentionally jumping straight to beta? Make sure the release manager is aware of this, if so.

## Keeping this skill current

When Dan says a draft was wrong or adds a new recurring comment, update `patterns.md` (or `scan.sh`
for a mechanical check) in the same turn. To re-mine his history, pull his inline comments on PRs he
didn't author from `repos/{owner}/{repo}/pulls/comments?since=<date>` (REST, paginated,
filter `user.login == "dansusman"`). The search API hits secondary rate limits quickly.
