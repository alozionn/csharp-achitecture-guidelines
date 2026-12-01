// Vendored from godot_tech/standards; edit it there. The project's test csproj compiles it:
//   <Compile Include="../../standards/GuardTests.cs" />
// Project-specific settings come from standards.json at the project root (see the standards README).
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Standards;

/// <summary>Structure rules of standards/AGENTS.md that a test can hold. Each failure names the offending files.</summary>
public partial class GuardTests
{
    const int HardLineCap = 1200;

    static readonly string[] BannedSuffixes =
        ["Manager", "Service", "Helper", "Helpers", "Util", "Utils", "Facade", "Wrapper", "Controller", "Provider"];

    static readonly string[] GameFolders = ["features", "shared", "dev"];

    static readonly string[] RootAllowed =
    [
        "README.md", "AGENTS.md", "CLAUDE.md", "PLAN.md", "DESIGN.md", "ROADMAP.md", "CHANGELOG.md", "LICENSE",
        "THIRD_PARTY_NOTICES.md", "VENDOR.txt", "project.godot", "export_presets.cfg", "icon.svg", "icon.svg.import",
        "global.json", "vendor.json", "vendor.ps1", "standards.json", "featureflags.json", "local.settings.json",
        ".editorconfig", ".csharpierrc.json", ".csharpierignore", ".gitignore", ".gitattributes",
        ".config", ".claude", ".godot", ".git", ".scratch", ".vs", ".vscode", ".idea", "bin", "obj",
        "game", "tests", "tools", "docs", "assets", "addons", "content", "data", "standards", "demo", "dev",
    ];

    static readonly string[] AlwaysIgnored =
        [".godot", ".git", ".scratch", ".vs", ".vscode", ".idea", "bin", "obj", "addons", "standards"];

    [Test]
    public void NoCodeFileOverTheHardCap()
    {
        var bad = CodeFiles()
            .Select(f => (f, n: File.ReadLines(f).Count()))
            .Where(x => x.n > HardLineCap)
            .Select(x => $"{Rel(x.f)}: {x.n} lines (cap {HardLineCap}; split along sub-features)");
        Fail(bad, "files over the hard cap");
    }

    [Test]
    public void NoManagerServiceHelperTypes()
    {
        var decl = new Regex(@"\b(?:class|record|struct|interface)\s+(\w+)");
        var bad = CodeFiles()
            .SelectMany(f => decl.Matches(File.ReadAllText(f)).Select(m => (f, name: m.Groups[1].Value)))
            .Where(x => BannedSuffixes.Any(s => x.name.EndsWith(s, StringComparison.Ordinal)))
            .Select(x => $"{Rel(x.f)}: {x.name} (name it after what it owns or does)");
        Fail(bad, "types with layer names");
    }

    static readonly (Regex re, string why)[] CoreBans =
    [
        (new(@"^\s*using\s+(static\s+)?Godot\b|\bGodot\.\w", RegexOptions.Multiline), "references Godot"),
        (new(@"\bDateTime(Offset)?\.(Utc)?Now\b|\bEnvironment\.TickCount|\bStopwatch\b"), "reads wall time (pass it in)"),
        (new(@"\bGuid\.NewGuid\b|\bnew\s+Random\s*\(\s*\)"), "uses unseeded randomness (use the session RNG)"),
        (new(@"\bConsole\.\w"), "writes to the console (report through events or return values)"),
    ];

    [Test]
    public void CoreFoldersArePure()
    {
        var bad = CodeFiles()
            .Where(f => Rel(f).Split('/').Contains("Core", StringComparer.OrdinalIgnoreCase))
            .SelectMany(f => CoreBans.Where(b => b.re.IsMatch(File.ReadAllText(f))).Select(b => $"{Rel(f)}: {b.why}"));
        Fail(bad, "Core/ files that aren't pure");
    }

    [Test]
    public void GameFolderIsFeaturesSharedDev()
    {
        var game = Path.Combine(Root, "game");
        if (!Directory.Exists(game)) return;
        var bad = Directory.GetDirectories(game)
            .Select(Path.GetFileName)
            .Where(d => !GameFolders.Contains(d))
            .Select(d => $"game/{d} (only features/, shared/, dev/: no layer folders)");
        Fail(bad, "unexpected folders in game/");
    }

    [Test]
    public void RootStaysClean()
    {
        var allowed = RootAllowed.Concat(Settings.RootAllow).ToHashSet(StringComparer.OrdinalIgnoreCase);
        var bad = Directory.GetFileSystemEntries(Root)
            .Select(Path.GetFileName)
            .Where(e => !allowed.Contains(e) && !e.EndsWith(".csproj", StringComparison.Ordinal) && !e.EndsWith(".sln", StringComparison.Ordinal) && !e.EndsWith(".slnx", StringComparison.Ordinal))
            .Select(e => $"{e} (notes go to docs/, throwaway output to .scratch/, or list it in standards.json rootAllow)");
        Fail(bad, "unexpected entries in the project root");
    }

    [Test]
    public void FeatureFlagsHaveAnOwnerAndHaveNotExpired()
    {
        var file = Path.Combine(Root, "featureflags.json");
        if (!File.Exists(file)) return;
        using var doc = JsonDocument.Parse(File.ReadAllText(file));
        if (!doc.RootElement.TryGetProperty("feature_management", out var fm)
            || !fm.TryGetProperty("feature_flags", out var flags)) return;
        var bad = new List<string>();
        foreach (var f in flags.EnumerateArray())
        {
            var id = f.TryGetProperty("id", out var i) ? i.GetString() : "?";
            if (!f.TryGetProperty("owner", out _)) bad.Add($"{id}: no owner");
            if (!f.TryGetProperty("expires", out var e) || !DateOnly.TryParse(e.GetString(), out var exp))
                bad.Add($"{id}: no expires date (yyyy-mm-dd)");
            else if (exp < DateOnly.FromDateTime(DateTime.Today))
                bad.Add($"{id}: expired {exp:yyyy-MM-dd} (remove the flag and its losing code path, or extend it on purpose)");
        }
        Fail(bad, "feature flags");
    }

    // ---- project discovery

    static readonly string Root = FindRoot();
    static readonly ProjectSettings Settings = ProjectSettings.Load(Root);

    static string FindRoot()
    {
        for (var d = new DirectoryInfo(AppContext.BaseDirectory); d != null; d = d.Parent)
            if (File.Exists(Path.Combine(d.FullName, "project.godot"))) return d.FullName;
        throw new InvalidOperationException("No project.godot above " + AppContext.BaseDirectory);
    }

    static IEnumerable<string> CodeFiles()
    {
        var ignored = AlwaysIgnored.Concat(Settings.Ignore).Select(p => p.Trim('/') + "/").ToArray();
        return Directory.EnumerateFiles(Root, "*.cs", SearchOption.AllDirectories)
            .Select(f => (f, rel: Rel(f)))
            .Where(x => !ignored.Any(i => x.rel.StartsWith(i, StringComparison.OrdinalIgnoreCase)))
            .Where(x => !x.rel.Split('/').SkipLast(1).Any(d => d is "bin" or "obj" or ".godot"))
            .Select(x => x.f);
    }

    static string Rel(string path) => Path.GetRelativePath(Root, path).Replace('\\', '/');

    static void Fail(IEnumerable<string> bad, string what)
    {
        var list = bad.ToList();
        if (list.Count > 0) Assert.Fail($"{list.Count} {what}:\n  " + string.Join("\n  ", list));
    }

    sealed class ProjectSettings
    {
        public string[] Ignore { get; set; } = [];
        public string[] RootAllow { get; set; } = [];

        static readonly JsonSerializerOptions Json =
            new() { PropertyNameCaseInsensitive = true, ReadCommentHandling = JsonCommentHandling.Skip };

        public static ProjectSettings Load(string root)
        {
            var f = Path.Combine(root, "standards.json");
            if (!File.Exists(f)) return new ProjectSettings();
            return JsonSerializer.Deserialize<ProjectSettings>(File.ReadAllText(f), Json) ?? new ProjectSettings();
        }
    }
}
