---
name: pr-table
description: "Read the inline review comments on a GitHub PR and output a triage table of each comment, whether to address it now, the justification, and ease of implementation. Triggers on 'pr table for <num>', 'triage pr comments for <num>', or a request to look at PR comments and decide what to address."
argument-hint: <pr-number>
---

# Triage PR Comments

Given a PR number, fetch its inline review comments and produce a single table the human can use to decide what to act on.

## Inputs

The user gives a PR number (e.g. `55102`), optionally with a repo (e.g. `pr table for owner/repo#123`).

**Resolve the repo first, don't hardcode it:**
- If the user names a repo, use it.
- Otherwise default to the repo of the current working directory: `REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)`.
- If that fails (not inside a repo) and the user gave no repo, stop and ask which repo.

All `gh` calls below take `--repo "$REPO"` (or substitute `$REPO` into the api path) so the skill works in any repo, not just one.

## Workflow

### 1. Gather PR context and comments

```bash
REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)   # or the repo the user named

gh pr view <num> --repo "$REPO" --json title,body,author,url
gh pr diff <num> --repo "$REPO"
# Inline review comments (line-level) — the ONLY comment source for the table.
# Do not fetch or triage top-level review bodies or issue-style conversation
# comments; the table covers inline threads exclusively.
gh api "repos/$REPO/pulls/<num>/comments" --paginate
# Thread RESOLUTION state — the REST /comments endpoint does NOT expose whether a
# thread is resolved/outdated. Always pull this too and key the table off it.
# owner/name come from $REPO (split on the slash).
gh api graphql -F owner="${REPO%/*}" -F name="${REPO#*/}" -F num=<num> -f query='
query($owner:String!, $name:String!, $num:Int!) {
  repository(owner:$owner, name:$name) {
    pullRequest(number:$num) {
      reviewThreads(first:100) {
        nodes {
          isResolved
          isOutdated
          comments(first:20) { nodes { databaseId author{login} path line originalLine } }
        }
      }
    }
  }
}'
```

Read the diff so you can judge each comment against the actual code, not just its text.

**Resolution state is the primary signal, not the diff.** Join each comment (by `databaseId`) to its thread's `isResolved` / `isOutdated`. A maintainer who resolved a thread has already dispositioned it — treat it as closed even if the code looks unchanged (it's a conscious won't-do / deferral). Do not re-litigate resolved threads or infer "still open" from the diff alone; the diff tells you *how* something was addressed, the thread state tells you *whether* it's still live.

### 2. Build the table

One row per substantive **unresolved** inline comment. Skip pure chatter (e.g. "LGTM", emoji-only, bot noise) — note in a line below the table how many you dropped and why.

Put **resolved** threads in a separate "Already resolved — no action" list below the table, each with a one-clause disposition (fixed in commit X / declined by author / deferred). Don't give them table rows — they're not decisions the human still has to make.

For each comment, fill the columns:

- **File** — `file:line` of the thread's root comment (basename is fine when unambiguous).
- **Commenter** — GitHub login(s) of whoever made the ask, as written (never guess real names). For a thread with replies, list the root commenter first.
- **Comment** — the reviewer's comment **verbatim** and in full, never paraphrased, summarized, or cut. When the ask lives in a reply (e.g. the author's note started the thread), quote the reply. When several reviewers each ask something in one thread, quote each, prefixed with their login.
- **Address now or not** — `Now` or `Later` (use `Later` for follow-up tickets, nits the author can defer, or out-of-scope ideas).
- **Justification** — one clause on *why* that call: blocks correctness/ship → Now; cosmetic, speculative, or separate concern → Later.
- **Ease of implementation** — `Trivial` / `Moderate` / `Involved`, judged from the diff and surrounding code.
- **Draft response** — a brief reply (one or two sentences) the human can paste into the thread, in their voice, grounded in the code (check the diff before answering a question). For a deferral, name the follow-up. When the right answer is a code change, start with `**Code change:**` and say what changes, then the reply to post once it lands. This is a draft only; never post it.

One row per thread, never merged across threads, so each row maps to one GitHub thread. Order rows the way GitHub's Conversation tab does: by the thread root comment's `created_at`, oldest first, most recent last. Use the same order for the resolved list.

### 3. Output

The table is an HTML page opened in terminal-browser in a Rex split beside this session. It is not printed in chat.

1. **Write the page** to `~/.claude/pr-tables/<owner>-<repo>/<num>.html`, filling the placeholders in [`template.html`](template.html). Overwrite it on a rerun.
   - One `<tr>` per row, cells in the header's order. `#` numbers the rows from 1. **Status** starts as `todo`.
   - **File** links to the root comment's `html_url`: `<a href="…"><code>File.swift:42</code></a>`.
   - **Now?** is `<span class="pill now">Now</span>` or `<span class="pill later">Later</span>`. **Draft response** gets `class="draft"`, and a code change opens with `<b>Code change:</b>`.
   - HTML-escape every comment and reply. Keep the comment's line breaks as `<br>`, and turn its backticks into `<code>`.
   - `{{DROPPED_NOTE}}` says how many chatter comments were skipped and why, or is empty. Each resolved thread is an `<li>` with `file:line · login · disposition`.
   - When a row needs more than its cell holds, put it in `{{NOTES}}` as `<h2>Notes</h2><ol class="notes">…</ol>` and point to it from the cell as `(note 1)`. Otherwise leave `{{NOTES}}` empty.
2. **Open it** in a split to the right:

   ```bash
   terminal-browser open ~/.claude/pr-tables/<owner>-<repo>/<num>.html --split right
   ```

   To reopen a table, run the same command. The user can also press **⇧⌘T** in Rex to pick one or generate a new one.
3. **Reply in chat** with the page's path and one line of counts (rows, Now vs Later, resolved).

When you address a row later in the session, update that row's **Status** cell in the file to `<span class="pill done-pill">done abc1234</span>` and add `class="done"` to its `<tr>`. A row the user decides to skip becomes `skipped`.

Do **not** post anything to the PR, reply to comments, or push changes — the table is for the human to act on. If the user then asks you to address a row, that's a separate request.

## Notes

- If a comment thread has back-and-forth, judge the *latest* state — don't surface asks the author already pushed back on and the reviewer dropped. A thread marked `isResolved` is settled regardless of what the visible code shows.
- If `gh` can't reach the PR (wrong repo, auth), stop and report it rather than guessing.
