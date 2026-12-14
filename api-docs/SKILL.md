---
name: api-docs
description: Inline API documentation and naming pass over the current diff, written as if it were public developer documentation, in the language's idiomatic doc-comment style. Use when new or changed public API needs doc comments or naming cleanup. Triggers on "api pass", "documentation pass", "doc pass", "document this API".
argument-hint: "[optional base ref]"
---

# API Docs Pass

Do an API and documentation pass, inline, on everything this diff adds or changes. Document it the idiomatic way for the language, as if it were going to be released as public developer documentation.

## Documentation

- Doc comments on new or changed types, functions, properties, and their parameters where the meaning isn't obvious from the name. Use the language's convention (Swift `///` with `- Parameters:` / `- Returns:` / `- Throws:`, Go comments that start with the identifier's name, JSDoc/TSDoc, KDoc).
- High quality, readable, well explained, not complicated. Say what it does, what it returns, and anything a caller must know (preconditions, threading, side effects, failure modes).
- No emdashes, no overuse of semicolons, no jargon. Short sentences.
- Doc comments only. This isn't a license for inline comments inside bodies; those still follow the usual comment rules.
- Skip private helpers whose name says it all.

## Naming

Make sure every new or changed variable, function, type, and parameter name is idiomatic for the language (Swift API Design Guidelines, Effective Go, etc.). Rename where it isn't, and update every call site.

## Report

List the renames (old → new) and the symbols that gained docs. Don't commit, build, or run tests unless asked.
