---
name: pr-screenshots
description: Upload screenshots or screen recordings to GitHub and put them in a PR description's `### Screenshots` block (before/after table, replacing any existing block). Use when asked to add, attach, or upload screenshots, before/after images, or videos to a PR description.
argument-hint: "<pr-number>"
---

# PR Screenshots

`upload.sh` (next to this file) does the work: checks every file, uploads each one, builds the
block, and edits the PR body. Never write a new upload script.

## 1. Find the files

Resolve every image to a real path before building the command. Check, in order:

- **Images pasted into this session.** `[Image #N]` is saved as
  `/private/tmp/claude-$(id -u)/<project-slug>/<session-id>/images/N.png`. Find it with
  `ls /private/tmp/claude-$(id -u)/*/*/images/` and match the newest session.
- **Images fetched by a tool** (Linear `extract_images`, Slack): the `source:` path in the tool
  result, under `~/.claude/projects/<project>/<session>/tool-results/`.
- `~/Desktop`, `~/Downloads`, and simulator captures (`qa/design/<pr>/`, the scratchpad).

If a file isn't on disk (still on the clipboard or a device), say so and stop. Don't guess a path.

## 2. Pick labels

`Before` / `After` for a bug fix; otherwise a short caption per image (`iPhone`, `iPad dark`).
Labels become the table headers and alt text, in argument order.

## 3. Check what's in the images

Uploads are permanent and visible to anyone with repo access. If an image shows an email, a real
person's name, an org or account page, or anything else personal, point it out and suggest
cropping before uploading.

## 4. Hand Dan the command

Dan runs uploads himself. Give him one command to run from inside the PR's repo, with the
absolute path to `upload.sh` and quoted paths:

```bash
~/skills/pr-screenshots/upload.sh 70280 "Before=/abs/path/before.png" "After=/abs/path/after.png"
```

He can prefix it with `!` to run it in the session. Afterwards, confirm with
`gh pr view <pr> --json body --jq .body | grep -o 'src="[^"]*"'` that each `src` is filled.

## What the script does

- Fails before uploading anything if a path is missing, unlabeled, or an unsupported type
  (png, jpg, gif, mp4, mov).
- Images go in one table row; videos go below as bare URLs, which GitHub plays inline.
- Replaces an existing `### Screenshots…` section. Otherwise inserts it before `### LLM Slop`,
  or appends it to the end of the body.
- The repository id comes from the current repo, so it works in any GitHub repo.
