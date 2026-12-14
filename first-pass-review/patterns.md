# Dan's Review Patterns

Mined from ~600 top-level review comments Dan left on other people's PRs. Sections run from most to
least frequent.

## 1. Tests not worth keeping (most frequent)

Dan pushes back on tests far more often than he asks for them.

- **Claude self-verification tests.** These check enum exhaustiveness, trivial computed values,
  invariants already covered elsewhere, or static decisions on a view. "Are these valuable long term?
  They seem like artifacts of Claude self verification loops?"
- **Backend and tooling subservices.** These want short e2e tests, not full unit specs. Tests for
  `Tools/` scripts aren't needed. Golden files or fixtures that only helped Claude iterate stay out of
  the PR.
- **Placement.** New cases go in the existing `<Type>Tests` suite. A file is named
  `<Type>Tests.swift` so Cmd+Ctrl+Arrow jumps between the type and its tests. New suites use Swift
  Testing. A nested suite is overkill. A test that only exercises view code is testing the wrong layer.
- **Test hygiene.** Use a mock, not the real `UIPasteboard`, in unit tests. No `nonisolated` in
  tests. Reuse existing test helpers such as seeded random generators. Move slow tests to a nightly
  run.
- **Code shaped for tests.** If the tests go, the testable helpers can often be inlined too.
- He does praise good tests on a method that really needs coverage. Don't flag those.

## 2. Redux hygiene

- **Global `appState` lookup.** A view should use `@Select` or a selector it subscribes to, not read
  the global. Decisions about state don't belong in static methods on a view.
- **Consistent snapshot.** Several reads or dispatches in a row should be one `Thunk` that uses
  `store.state` and `store.dispatch(...)`, not the global `appState`. The same applies to a thread
  hop with `appState` reads on both sides and to `Task { }` reading the global.
- **Pure reducers.** No I/O or persistence inside a reducer or `GlobalAction`. A reducer that takes
  no input hides side effects, and so does a side effect tucked into an action protocol. Two `reduce`
  methods on one action is odd. Ask whether a new `GlobalAction` really needs to be global.
- **Selector shape.** A selector scoped to one entity takes that entity's ID. Look for an existing
  selector before adding one. Business logic in a view belongs in its own selector.
- **Typed IDs.** Use typed ID wrappers, not `String` IDs. Avoid legacy Objective-C model types in
  modern APIs.

## 3. Strings and localization

- **Duplicates.** Before adding a string, check whether one already exists. This is his most repeated
  string comment. `scan.sh` finds exact and contained matches. Also grep the catalogs for the key
  words of each new string.
- **Not translatable.** A URL doesn't go in a catalog; hardcode it at the call site. A count or time
  goes in a parameter like `%1$lld`.
- **Approval.** Ask whether new copy came from product or design. That includes marketing tone such
  as "Upgrade to unlock...".
- **Style.** Sentence case vs title case. Passive voice. "We" in assistant-style responses. Vague
  pronouns like "it". Abbreviations.
- **Length.** A long German, French, Vietnamese or Spanish translation may truncate or wrap,
  especially in menus. Ask for a small-screen or max Dynamic Type check.
- **Per-language conventions.** Capitals for emphasis, periods after abbreviations, and qualifier word
  order don't carry across languages. Check nested quotes.
- **Analytics naming.** Event names follow existing conventions. Analytics functions are `track...`
  (not `report...`) and live on the shared analytics type.

## 4. One-off abstractions and indirection

- **New top-level `enum` wrapper.** "Claude is obsessed with adding one-off `enum`s". Look for an
  existing home first.
- **New protocol** for a single conformer.
- **View model or "Snapshot" type** where plain Redux subscriptions or a few `@State`s would do.
- **A view that draws two unrelated UIs** behind a `Layout` enum.
- **A struct built only to read its fields**, or an `init` used as a translation layer.
- **Single-use helpers and selectors.** Inline them. A file holding one small extension can live in
  the type's own file.
- **The reverse.** Long argument lists to a callback should be a struct. Normalization logic can be
  its own small ID type.

## 5. Error handling and logging

- **`try?` hides errors.** Use do-try-catch and log.
- **Silent swallow.** "Should we at least `.log` these?" A `?? self` that hides a failed operation.
- **Crashy code.** `try!`, `precondition` with raw subscripts, force unwraps.
- **Right severity.** Is it log-worthy at all? Should it be an assertion failure instead? Use plain
  `assert` inside reducers.
- **Nested do/catch** with typed throws is odd.

## 6. Swift and iOS rules

These are hard rules from Dan's CLAUDE.md. Flag them even when the author is senior.

- **`lazy var`.** Not thread safe and causes obscure crashes.
- **`+` list concatenation.**
- **Pragma MARKs** in small files.
- **New Objective-C code or `@objc` exposure.** Swiftify or use a Swift extension instead. Watch for
  logic duplicated in Swift and Objective-C.
- **`Date` in a persisted, serialized, or URL-destination type.** Use Int64 Unix seconds, which makes
  testing easier.
- **`actor`** where `final class: Sendable` would do. `@MainActor` instead of hopping.
- **Subclassing** a stock UIKit type. A custom `hitTest` outside the central input handler. Side
  effects in `shouldReceive`.
- **`async` mixed with callbacks.** A method that does network I/O but is named like a getter.
- **New compiler warnings** introduced by the PR.

## 7. Feature flags and rollout

- **Rollout stage in `Feature.swift`.** A jump straight to `.beta` or 100%: "Make sure the release
  manager is aware." Dan prefers a separate PR for the move to beta.
- **Crash fixes in sensitive areas** (Objective-C, launch flow, presentation) should be feature-gated
  so they can be killed remotely.
- **Debug-only code** should be gated to debug builds.
- **Production stays unchanged with the flag off.** Add a top-level `guard available(...)` to make
  that obvious.

## 8. Design system and UI

- Use the existing design-system component (alerts, assets, tables and cells, fonts) instead of a
  custom one. Raw `Color` parameters usually aren't expressible in the design system.
- **Did design approve it? Does it match Figma?**
- **Screenshots.** Ask for screenshots or a before-and-after matrix when UI changes.
- **Platform coverage.** Mac Catalyst, iPhone vs iPad, RTL, long English titles. Is it in the test
  steps?
- **Custom layout or presentation code** where native UIKit would do. "Are we solving a problem with
  a custom view by adding more custom logic?"

## 9. Scope

- **Tangential changes.** Should this be a separate PR?
- **Behavior changes** inside a refactor: "Is this a behavior change?"
- **Removed code.** "Was this unused?" "Is this dead code now?" Point out leftover dead code the PR
  could delete.
- **Tech debt cleanup** bundled into a feature PR needs test steps that cover the whole regression
  matrix.
- **Conflicts.** Warn when a PR will conflict with another open PR, and when it needs a rebase onto a
  refactor that already landed.

## 10. Naming

- `Record` suffix on GRDB types is redundant. `controller` implies a view controller. `sync` used for
  something that isn't syncing. A domain term that clashes with an existing app concept. A file named
  after the wrong type.
- An `@objc static func` that is really a computed property. `report` vs `track`.

## 11. Persistence

- **Can it be derived** from state that's already persisted, instead of persisting it?
- **`UserDefaults`.** Does it scale? Should it live in GRDB or an existing persistence manager
  instead? Is per-user state wiped on sign-out?
- **GRDB conventions.** Conform the domain type to `FetchableRecord, PersistableRecord` instead of
  adding a parallel struct. Table creation follows the pattern of the file it's in.
- **Unused protocol plumbing** on the persistence container.

## 12. Comments and docstrings

- "A decent number of AI-generated docstrings and inline comments could be removed". Comments he
  couldn't follow. Comments that restate the obvious.
- Prose in `.md` docs and skills should be shorter.

## 13. Reuse before adding

"Don't we already have...?" comes up constantly. Before accepting a new helper, selector, type,
string, asset, or flow, grep for an existing one and cite it with `path:line`.

## 14. Agent rules, skills and CLAUDE.md PRs

- Rules should be as strict as possible, with no exception clauses for agents to hide behind.
- Prefer `.claude/rules/` over skill-only guidance, so the auto-reviewer applies it too.
- Shorter prose. Ask whether a section earns its keep.
- Watch the token and time cost of always-on reviewers.

## Judgment-only (flag for Dan, don't draft a verdict)

These come up often but need Dan's own read. List them under **Look yourself**.

- Races and stale snapshots across async hops.
- Launch flow or deep-link changes, which risk regressions.
- Cross-platform behavior and sync, including whether something should sync via backend.
- Product direction, such as removing an entry point or A/B variants being removed instead of added.
- Performance: quadratic loops, work on main, needless work on background daemons.
- Architecture: whether a new system should reuse an existing queue or pipeline.
- Interaction edge cases: rapid repeated taps, zoom levels, empty states.
