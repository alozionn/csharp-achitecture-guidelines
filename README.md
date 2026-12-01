# standards

The shared engineering standard for the Godot/C# projects under `D:\Programming\GameDev`: the rules
(`standards/AGENTS.md`) and the tools that enforce them. Projects vendor the `standards/` folder like any tech piece,
so every project carries the version it was checked against, and a change here reaches a project when it re-vendors.

| File | What |
|---|---|
| `AGENTS.md` | The rules. A project's own `AGENTS.md` starts with `@standards/AGENTS.md`. |
| `Standards.props` | Analyzers, code style in the build, BannedApiAnalyzers; warnings-as-errors when `StandardsStrict=true`. |
| `BannedSymbols.txt`, `BannedSymbols.Core.*` | Banned APIs for all code, and the stricter list for `Core/` (applied in the test project). |
| `GuardTests.cs` | Structure guards (file cap, layer names, Core purity, `game/` layout, clean root, flag expiry). |
| `check.ps1` | Format, build, tests, report; `-Strict` for `main`. Called by the project's `tools/check.ps1`. |
| `hooks/` | Git hooks: check on commit, strict on `main`. |
| `format-edited.ps1`, `claude-settings.json` | Claude Code hook that formats each edited `.cs` file. |
| `root.editorconfig`, `root.csharpierrc.json`, `vendor.ps1` | Copied to the project root by `install.ps1`. |

## Adding it to a project

1. `vendor.json` at the project root:
   ```json
   { "standards": { "repo": "D:/Programming/GameDev/godot_tech/standards", "ref": "main", "path": "standards", "dest": "standards" } }
   ```
   then `./vendor.ps1 standards` (the first time, copy `standards/vendor.ps1` from here).
2. `./standards/install.ps1`: root configs, CSharpier tool manifest, `tools/check.ps1`, git hooks, `.claude/settings.json`.
3. Every csproj: `<Import Project="standards/Standards.props" />` (path relative to it). The test csproj also imports
   `standards/BannedSymbols.Core.props` and compiles `<Compile Include="../../standards/GuardTests.cs" />`.
4. `global.json` pins the .NET SDK; `standards.json` holds the project's settings:
   ```json
   {
     "ignore": ["ocean", "terrain"],        // vendored or generated code the guards and formatter skip
     "rootAllow": ["shaders", "i18n"],      // extra entries allowed in the project root
     "tours": ["--tour", "--wtour"]         // dev-flag runs that -Strict executes with --fresh --slot 7
   }
   ```
5. `AGENTS.md` starting with `@standards/AGENTS.md`, `CLAUDE.md` containing `@AGENTS.md`.

## Changing the standard

Edit here, commit, then in each project `./vendor.ps1 standards; ./standards/install.ps1; tools/check.ps1`. A rule
change that a project can't meet yet lands with the fixes for that project, not with a weakened guard.
