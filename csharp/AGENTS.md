# Engineering standard: C#

The C# layer, on top of `general/AGENTS.md`. Every csproj imports `standards/csharp/CSharp.props` (a Godot game through
`standards/godot/Godot.props`).

## Code shape, in numbers

**[checked]** by the `ArchRules` analyzer (`analyzers/ArchRules.Analyzers/README.md` has the exact definitions;
thresholds are `arch.*` keys in `.editorconfig`). Warnings are fine on a branch, nothing is on `main`.

| Rule | Limit |
|---|---|
| ARCH001 | a named function's body has at least 5 lines (else inline it or use a lambda; overrides, interface members and constructors exempt) |
| ARCH009 | a lambda has at most 4 lines (else name it) |
| ARCH003 | a function body has at most 250 lines |
| ARCH012 | at most 5 parameters (else pass a record; overrides and interface members exempt) |
| ARCH013 | at most 8 local variables |
| ARCH002 | at most 10 functions per file |
| ARCH004 | lines at most 120 wide |
| ARCH005 / 006 | files warn above 500 lines, fail above 1200 |
| ARCH007 / 008 | no `virtual`/`abstract` members of our own; `override` only of Godot, R3 or System members |
| ARCH010 | no role names (`*Manager`, `*Service`, `*Helper`...) |
| ARCH011 | `Core/` folders: no Godot, wall time, ticks, `Stopwatch`, `Guid.NewGuid`, `Console` |

Tests (`tests/**`) skip ARCH001 and ARCH009 and may hold 60 functions per file: many short named cases are the point.

## Banned APIs and analyzers

- **[checked]** `BannedSymbols.txt`: `DateTime.Now`, unseeded `new Random()`, `Thread.Sleep`, Newtonsoft.
- **[checked]** .NET analyzers at `latest-recommended` plus code style in the build: unused usings, members, parameters
  and assignments, unreachable code and needless casts are warnings (`csharp/csharp.editorconfig`, with the reasons
  for every rule turned off). Culture rules CA1305/CA1310 stay on: a "ro" locale must not change how numbers parse or
  save.
- **No whitespace formatter.** CSharpier grew the code 30% and `dotnet format whitespace` churned brace styles. Follow
  the style of the file you are in, one statement per line, no gratuitous line breaks.

## Language

- .NET 10 (`global.json` pins the SDK), nullable disabled, file-scoped namespaces, records for data.
- **One namespace per project** (`<Root>`; tests `<Root>.Tests`). Folders carry the structure; per-folder namespaces
  only add `using` churn and break per-feature partial classes.
- `ImplicitUsings` is on everywhere, without System.Threading and System.Net.Http. Where a name clashes, qualify it.
- No static mutable state outside one host per concern.
- Saves are plain state: System.Text.Json with source generation, versioned migrations, atomic write + `.bak`.
- Tests: TUnit for pure code (`dotnet run --project tests/<Project>.Tests`).
- Libraries in use: R3, TUnit, System.Text.Json source-gen, BannedApiAnalyzers, Microsoft.FeatureManagement (through
  the `featureflags` tech piece). `check.ps1 -Strict` lists outdated packages.
