---
name: handoff
description: Turn the current conversation or an agreed plan into a handoff prompt for another capable agent to pick up. Use when the user says "handoff", "make me a handoff prompt", or approves a plan and wants another agent to run it.
argument-hint: "What will the next session be used for?"
---

Write a handoff prompt for another highly capable, trusted agent to continue this work. If the user passed arguments, treat them as what the next session will focus on and tailor the prompt to it. If a plan was just agreed, the prompt is for executing that plan.

## Output

Give it to the user as a single fenced `markdown` block in your reply so they can copy and paste it. Also save it to the OS temp directory (not the workspace) and print that path.

## Content

- The goal, the current state, and the decisions already made, with the reasons that aren't obvious.
- Where to look: files, branches, PRs, issues, plans. Reference other artifacts (PRDs, plans, ADRs, issues, commits, diffs) by path or URL instead of copying them.
- A "Suggested skills" section naming skills the agent should invoke.
- Anything already ruled out, so the agent doesn't retry it.

## Tone

Trust the agent. Don't be overly defensive: no long lists of warnings, no restating obvious engineering practice, no micromanaging steps it can work out itself. State the goal and constraints and let it work.

Redact anything sensitive: API keys, passwords, personal information.
