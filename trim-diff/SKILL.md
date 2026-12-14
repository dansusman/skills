---
name: trim-diff
description: One pass over the current diff looking only for changes that leave net less code (overdefensive checks, one-off helpers, over-general functions, low-value tests) and applies them. Use after an implementation lands and before review. Triggers on "trim the diff", "simplification pass", "net less code", "cut the fat".
argument-hint: "[optional base ref, defaults to the merge-base with the main branch]"
---

# Trim Diff

Do one pass through this diff and look for simplifications that result in net less code. If there are none, say so and stop. Don't invent work.

## Scope

Everything since the merge-base with `$ARGUMENTS` (or the repo's main branch), plus the working tree. Only touch lines the diff added or changed.

## What to cut

- **Overdefensive validation**: checks for states already asserted upstream, or for failures that would already surface as an acceptable error downstream.
- **Overly general functions**: parameters, generics, or options with one real caller. Narrow them to what's used.
- **Small one-time-use helpers**: inline them into their only caller.
- **Tests that are redundant or not valuable enough**: duplicates of another case, tests of the compiler or stdlib, tests of trivial pass-throughs.

## Rules

- Every change must shrink the diff. A rewrite that's the same size isn't a trim.
- Keep behavior identical. If a cut changes behavior, list it and ask instead of applying it.
- Don't commit, build, or run tests unless asked.

## Report

One line per change: file, what went, lines saved. Then the net line delta (`git diff --stat` before vs after).
