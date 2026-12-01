# Godot + C# engineering standard

Shared by every Godot/C# project under `D:\Programming\GameDev` (games in `experimentation/`, tech pieces in
`godot_tech/`). Each project vendors this folder to `standards/` and its own `AGENTS.md` starts with
`@standards/AGENTS.md`, then adds only what is specific to it. The source is `godot_tech/standards`; edit it there and
re-vendor (`./vendor.ps1 standards`), never in a project's copy.

Humans verify; tools enforce. A rule marked **[checked]** has a test, analyzer or script behind it: never weaken that
check to get green. Unmarked rules are judgment; a reviewer holds you to them.

## 1. Working mode

- The active prompt is the priority. Don't revive an older objective because it appears in notes or a past report.
- Stay in the task's files. Expand scope only when the current foundation demonstrably can't carry the result.
- Debugging is an investigation: before each test, say what uncertainty it resolves and what each result would mean;
  after it, update the understanding. If tests stop reducing uncertainty, step back and compare with a reference.
  Prefer one decision-driving diagnostic over a checklist of them.
- Bring a feature to a satisfying stopping point, then stop. No drive-by redesigns.
- Report honestly: what was verified, what wasn't, what failed (with the output). No praise or agreement as padding.
- Keep prose and code compact; optimise for reading and for getting context back after two months away.

## 2. Layout: vertical slices

Code is organised by **feature**, not by technical layer, so a feature can be read, moved or deleted as a unit.

```
game/
  features/<Feature>/     one folder per feature: its rules, state, commands, events, views, scenes, shaders
    Core/                 the feature's pure rules: no Godot (compiled into the tests)
  shared/                 what several features really use (session, content, save, window stack, ui kit)
    <Area>/Core/          pure shared pieces
  dev/                    dev flags, tours, demos, capture
tests/<Project>.Tests/    one test file per feature, named after it (InventoryTests.cs), plus GuardTests
tools/                    converters and scripts (tools/check.ps1 is the one entry point)
docs/decisions/<area>.md  decisions, open questions, what's left
content/ data/ assets/    data, generated packs, art (assets are referenced by key from data, not by path in code)
```

- **[checked]** `game/` holds only `features/`, `shared/`, `dev/` and the main scene. No `core/`/`presentation/` layers.
- **[checked]** Any `Core/` folder is pure C#: no `using Godot`, no engine types.
- **A feature owns its commands, events, state and save fields.** A file that grows a section per feature (one big
  Commands/Events/Model file) is a smell: split it along features.
- **`shared/` must be earned:** something moves there when a second feature actually needs it, not in anticipation.
- **One namespace per project** (`<Root>`; tests `<Root>.Tests`). Folders carry the structure; per-folder namespaces
  only add `using` churn and break the session's per-feature partials (`GameSession.<Feature>.cs` in the feature's
  `Core/`, holding that feature's commands, events and handlers).

## 3. Files

- **[checked]** Hand-written `.cs` files: `check.ps1` warns above 500 lines; the guard fails above 1200. Split along
  sub-features, never into `Part1/Part2`. Scenes and generated data are exempt.
- A type gets its own file when it's a feature's main type, is used across features, or passes ~150 lines. Small
  records, enums and helpers stay in the file of the type that uses them. A folder needs about 3 files
  (`check.ps1` reports smaller ones).
- **[checked]** The repo root stays clean (README, AGENTS/CLAUDE, PLAN/DESIGN/ROADMAP, project, solution and config
  files). Notes go to `docs/`, throwaway output (screenshots, logs, run reports) to `.scratch/` (ignored).
- `.cs.uid` files are Godot's: commit them with their `.cs`, never edit them.
- **Delete, don't deprecate.** Whatever got replaced goes in the same commit: old code paths, flags, assets. No
  `[Obsolete]`, no commented-out code, no "kept for later".

## 4. Code shape

- **[checked]** No type named `*Manager`, `*Service`, `*Helper(s)`, `*Util(s)`, `*Facade`, `*Wrapper`,
  `*Controller`, `*Provider`. If a name needs one of those words, the code has no clear owner.
- **No pass-through code:** no 1–5 line functions that only forward a call, no interface with one implementation
  (unless the tests need the seam), no wrapper around a library. Call the thing directly.
- **Functional core, imperative shell:** rules are pure functions and plain state in `Core/`; Godot nodes read state,
  send commands and draw. Commands in → events out → reactive values; views never mutate state.
- **Data-oriented:** state is plain records and collections, content is data (sheets → converter → pack), behaviour
  is a small vocabulary in code keyed by data. No inheritance trees beyond Godot's node types; prefer composition.
- No static mutable state outside one autoload/host per concern.
- **[checked]** Banned APIs (`BannedSymbols.txt`): `DateTime.Now`, unseeded `new Random()`, `Thread.Sleep`,
  Newtonsoft. In `Core/` the guard also fails on wall time (`DateTime.UtcNow`, `TickCount`, `Stopwatch`),
  `Guid.NewGuid` and `Console`: time, randomness and output come in and go out through the shell.
- No `#pragma warning disable` or `[SuppressMessage]` without a comment saying why on the same line.

## 5. Determinism and the agent's eyes and hands

Anything an agent can reproduce, it can assert. Anything it can see, it can check like a person would.

- **One seeded RNG** owned by the session (saved with it); game time moves through the game's clock, never wall time.
- **Dev flags** (after `--` on the Godot command line, parsed in `game/dev/`) are permanent and documented in the
  README. Every game has at least: `--fresh` (ignore the save), `--slot N` (save slot; agents use 7, slot 1 is the
  player's), `--seed N`, `--shot path.png` (screenshot and quit), `--tour` (drive every screen through real input,
  exit 1 on failure). Add `--fixed-fps 60` (Godot's own) when a run must be frame-exact.
- **Input goes through InputMap actions,** so tours and replays drive the same path a player does. Record/replay of
  actions by physics frame is the target for bug repros.
- **Look at what you built.** Take `--shot` screenshots of every screen touched and compare them **side by side with
  the mockup**; fix what differs before reporting. Shots go to `.scratch/`. Art changes are signalled by the user, so
  a screenshot never fails a build.
- Headless runs use the `_console` exe; a fresh checkout or worktree needs `godot --headless --path . --import` once.
  The Godot path is in `local.settings.json` (`{"godot": "..."}`, git-ignored).

## 6. Feature flags

Flags use the `featureflags` tech piece (`godot_tech/featureflags`: Microsoft.FeatureManagement, cached reads,
overrides, F3 panel). They are for work in progress on the trunk, not for settings.

- **[checked]** Every flag in `featureflags.json` has an `owner` and an `expires` date (default: 14 days out); the
  guard fails once a flag expires. Extending one is a deliberate edit with a reason in the commit.
- Removing a flag means deleting the flag **and the losing code path** in one commit.
- Dev flags (section 5) and player settings are not feature flags.

## 7. Contracts and tests

- **Write the contract before the code, and change it in the same commit as the code.** A feature's contract is its
  commands, events, state shape and save fields, written in `docs/decisions/<area>.md`. Before parallel work starts,
  the shared contract (and stub types) land on `main` first.
- **Tests are the specification.** New core logic comes with tests. Prefer guards that fail and name what's missing
  ("command X has no test", "screen Y has no tour step", "key Z has no text") over prose checklists.
- **[checked]** Guard tests (`standards/GuardTests.cs` plus the project's own: localization, content regeneration,
  save shape) never get weakened to pass.

## 8. The check

`tools/check.ps1` (calls `standards/check.ps1`) is the only command to remember. It fixes what the analyzers flag
(`dotnet format style/analyzers`: unused usings, redundant casts...), builds, runs the tests, then prints a report:
long files, small folders, unexplained suppressions, toolchain drift.

- `-Strict`: nothing is auto-fixed, warnings are errors, the project's tours run, outdated packages are listed.
- **Git hooks** (`standards/hooks`, set by `standards/install.ps1`): every commit runs the check; on `main` it runs
  `-Strict`. Merges into `main` are `--no-ff` so the pre-merge hook runs. Warnings are fine on branches, never on
  `main`. Never bypass a hook (`--no-verify`).
- **No whitespace formatter.** CSharpier was tried and grew the code 30% (one declarator per line, exploded
  initialisers); `dotnet format whitespace` churned brace styles. Code keeps its compact shape: follow the style of the
  file you are in, one statement per line, no gratuitous line breaks.

## 9. Definition of done

1. `tools/check.ps1` green (on a branch); `-Strict` green before asking to merge.
2. New logic has tests; touched screens have `--shot` screenshots compared with their mockups, problems fixed.
3. `docs/decisions/<area>.md` updated: decisions taken, what's left, open questions.
4. A fresh-context review (section 10) with its findings resolved or answered.
5. The report says what was verified, what wasn't, and what failed.

## 10. Review

- **The author never approves its own work.** Before merge, a reviewer with a fresh context (a new session, a
  subagent or `/code-review`) gets the diff and this file, nothing else.
- Every finding states a concrete failure scenario (inputs/state → wrong result). A finding without one is noise.
- The human reads the review, the check output and the screenshots; reading the code is optional.

## 11. Branches and parallel agents

- Short-lived branches, each in its own worktree (`../<project>-wt/<name>`); `main` only on the user's word; never
  push unasked.
- **Land shared infrastructure first** (window stack, input, drag-drop), then branch features from it; otherwise each
  branch invents its own.
- One feature area per run. Give every agent the same rules (this file + the project's), the exact run commands and
  the definition of done.
- Parallel runs share `user://`: test runs use `--fresh --slot 7`.

## 12. Libraries

- **Godot is the first library.** Before hand-writing tweening, animation, navigation, noise, resources, theming,
  input remapping or UI layout, use the engine's own; if you don't, say why in the decision notes.
- Before writing more than ~150 lines of infrastructure (parsing, pathfinding, state machines, serialization...),
  compare against one established library in a short note. If it looks worth it, run a time-boxed spike in a worktree
  and report: lines saved, API fit, Godot/.NET compatibility, licence (MIT/Apache/BSD/zlib only), a release in the
  last 12 months. The user decides.
- Each project keeps `docs/decisions/libraries.md`: what each dependency is for, licence, alternative considered,
  cost to remove. Current set: R3 (+ R3.Godot), TUnit, System.Text.Json source-gen, BannedApiAnalyzers;
  GdUnit4 for engine tests; Microsoft.FeatureManagement through `featureflags`.
- Use libraries directly, no wrapper layer. When a library replaces hand-written code, delete that code and ban its
  entry points in `BannedSymbols.txt`.
- Our own tech pieces (ocean, terrain, featureflags, standards) are vendored with `vendor.json` + `vendor.ps1`,
  pinned to a commit. A vendored folder is read-only: change it at its source and re-vendor.

## 13. Toolchain upgrades

The user installs new Godot and .NET versions by hand; the agent brings the code along when told.

- Pins: .NET in `global.json`, Godot in the csproj `Sdk="Godot.NET.Sdk/x.y.z"` (and `config/features` in
  `project.godot`). `check.ps1` reports when the installed versions differ from the pins.
- Upgrade steps: bump the pins → `godot --headless --path . --import` → read the migration notes for the version range
  → fix obsolete APIs (`CS0618` is an error on `main`) → `check.ps1 -Strict` → screenshots of every screen → note it
  in `docs/decisions/toolchain.md`. NuGet updates follow the same steps; `-Strict` lists outdated packages.

## 14. C# and Godot specifics

- .NET 10, `Godot.NET.Sdk` 4.7, nullable disabled, file-scoped namespaces, records for data.
- Godot script classes (`partial`, deriving a Godot type) need a public parameterless constructor besides any
  constructor taking dependencies. A script's file name must match its class.
- C# classes aren't Godot class names: find nodes with `FindChildren("*", "", true, false).OfType<T>()`.
- No LINQ or allocations in per-frame code (`_Process`, `_PhysicsProcess`, `_Input`); fine elsewhere.
- Build a screen either in code from art or in `.tscn`, consistently within a feature; don't mix both for one screen.
- `ImplicitUsings` is on everywhere (System.Threading is off for Godot.Timer). Where a name clashes, qualify it:
  `Godot.Environment`. `FileAccess` is aliased to Godot's in Godot projects.
- R3 subscriptions in nodes use `AddTo(this)`. Saves are game state (System.Text.Json source-gen, versioned
  migrations, atomic write + `.bak`), never node state.
- Tests: TUnit for pure code (`dotnet run --project tests/<Project>.Tests`), GdUnit4 when the engine is needed.

## 15. Temporary context

`CURRENT_WORK.md`, when present, is a disposable handoff. Read it when continuing that work; the prompt overrides it;
delete it when the work moves on.
