# Shared standard (D:/Programming/GameDev/architecture). Run from the project root after (re-)vendoring:
#   ./standards/tools/install.ps1              .editorconfig from the layers, tools/check.ps1, .gitignore, git hooks
#   ./standards/tools/install.ps1 -Baseline    also freeze today's findings of rules that are new to this project, file by
#                                              file; a new finding of an older rule is not frozen, so the check fails on it
# Safe to re-run: the project's own block at the end of .editorconfig is kept.
param([switch]$Baseline)
$ErrorActionPreference = 'Stop'
$s = Split-Path $PSScriptRoot -Parent          # the vendored standards folder
$root = Split-Path $s -Parent
Set-Location $root
$settings = if (Test-Path standards.json) { Get-Content standards.json -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
$isGodot = Test-Path project.godot

$marker = '# ==== project: this project''s own settings, kept by install.ps1. Every setting says why, on its line.'
$baselineMarker = '# ---- baseline: code that broke a rule when the rule arrived. Shrink it; check.ps1 -Strict fails if it grows.'

# ---- the project's own block (everything after the marker), split into overrides and baseline
$own = ''
if (Test-Path .editorconfig) {
    $old = [IO.File]::ReadAllText("$root/.editorconfig")
    $at = $old.IndexOf($marker)
    if ($at -ge 0) { $own = $old.Substring($at + $marker.Length).Trim("`r", "`n") }
}
$cut = $own.IndexOf($baselineMarker)
$overrides = if ($cut -ge 0) { $own.Substring(0, $cut).Trim("`r", "`n") } else { $own }
$frozen = if ($cut -ge 0) { $own.Substring($cut + $baselineMarker.Length).Trim("`r", "`n") } else { '' }

# ---- layers: csharp, then godot for Godot projects, then vendored folders the analyzers skip
$ec = [IO.File]::ReadAllText("$s/csharp/csharp.editorconfig").TrimEnd() + "`n"
if ($isGodot) { $ec += "`n" + [IO.File]::ReadAllText("$s/godot/godot.editorconfig").TrimEnd() + "`n" }
$ec += "`n# Vendored code: not ours to fix here (the standard itself and standards.json `"ignore`").`n"
foreach ($i in @('standards') + @($settings.ignore | Where-Object { $_ })) {
    # WHY: the compiler takes generated_code as "no nullable context" and warns (CS8669) at every string? in it
    $ec += "[$($i.Trim('/'))/**]`ngenerated_code = true`ndotnet_analyzer_diagnostic.severity = none`ndotnet_diagnostic.CS8669.severity = none`n"
}

function Write-EditorConfig([string]$frozenBlock) {
    $text = $ec + "`n$marker`n"
    if ($overrides) { $text += "$overrides`n" }
    if ($frozenBlock) { $text += "`n$baselineMarker`n$frozenBlock`n" }
    [IO.File]::WriteAllText("$root/.editorconfig", $text)
}

# ---- baseline: build without it, collect ARCH findings per file, write one section per file
if ($Baseline) {
    # the rules main already had: their findings stay frozen only where they were frozen before
    function Read-Main([string]$path) {
        $blob = git rev-parse --verify --quiet "main:$path"
        if ($blob) { git cat-file blob $blob }
    }
    $mainConfig = @(Read-Main .editorconfig)
    $installed = $mainConfig -contains $marker
    $before = if ($installed) { Read-Main standards/analyzers/ArchRules.Analyzers/Descriptors.cs }
    $known = @($before | Select-String '"(ARCH\d+)"' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    $wasFrozen = @{}
    $section = ''
    foreach ($line in $mainConfig + ($frozen -split "`r?`n")) {     # main's too: an earlier run here may have dropped some
        if ($line -match '^\[(.+)\]') { $section = $Matches[1] }
        elseif ($line -match 'dotnet_diagnostic\.(ARCH\d+)') { $wasFrozen["$section $($Matches[1])"] = $true }
    }
    # a file moved since main keeps what was frozen under its old path
    $moves = if ($installed) { git -c core.quotepath=off diff --name-status --find-renames --diff-filter=R main }
    foreach ($move in $moves) {
        $from, $to = ($move -split "`t")[1, 2]
        foreach ($pair in @($wasFrozen.Keys | Where-Object { $_.StartsWith("$from ") })) {
            $wasFrozen["$to $($pair.Substring($from.Length + 1))"] = $true
        }
    }
    $refused = [System.Collections.Generic.SortedSet[string]]::new()
    $projects = @(Get-ChildItem *.csproj) + @(Get-ChildItem tests, tools -Recurse -Filter *.csproj -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '[\\/](bin|obj)[\\/]' })
    $found = @{}
    $builds = @()
    try {
        Write-EditorConfig ''
        $ErrorActionPreference = 'Continue'     # a line on dotnet's stderr is not an exception
        foreach ($p in $projects) {
            $out = dotnet build $p.FullName -nologo -v q --no-incremental -p:StandardsStrict=false 2>&1
            # code that doesn't compile hides analyzer findings, so its baseline would be wrong
            $broken = @($out | Select-String 'error (?!ARCH)[A-Z]+\d+' | Select-Object -First 1)
            if ($broken -or ($LASTEXITCODE -and -not ($out | Select-String 'error ARCH'))) {
                throw "baseline unchanged, $($p.Name) does not build: $(if ($broken) { $broken } else { $out | Select-Object -First 1 })"
            }
            $builds += , $out
        }
    }
    finally {
        $ErrorActionPreference = 'Stop'
        Write-EditorConfig $frozen
    }
    foreach ($out in $builds) {
        foreach ($m in ($out | Select-String '^\s*(.+?\.cs)\(\d+,\d+\): (?:warning|error) (ARCH\d+)')) {
            $file = [IO.Path]::GetFullPath($m.Matches[0].Groups[1].Value)
            if (-not $file.StartsWith($root, 'OrdinalIgnoreCase')) { continue }
            $rel = $file.Substring($root.Length + 1).Replace('\', '/')
            $rule = $m.Matches[0].Groups[2].Value
            if ($known -contains $rule -and -not $wasFrozen["$rel $rule"]) { [void]$refused.Add("$rel $rule"); continue }
            if (-not $found[$rel]) { $found[$rel] = [System.Collections.Generic.SortedSet[string]]::new() }
            [void]$found[$rel].Add($rule)
        }
    }
    $frozen = ($found.Keys | Sort-Object | ForEach-Object {
        "[$_]`n" + (($found[$_] | ForEach-Object { "dotnet_diagnostic.$_.severity = suggestion" }) -join "`n")
    }) -join "`n"
    $pairs = ($found.Values | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum
    Write-Host "baseline: $($found.Count) files, $pairs file-rule pairs"
    foreach ($r in $refused) { Write-Host "baseline: not frozen, the rule is not new: $r" }
    if ($refused.Count) { Write-Host "baseline: fix these; for a file you only moved, git add the move and run this again" }
}
Write-EditorConfig $frozen

# ---- the rest of the project wiring
Copy-Item "$s/tools/vendor.ps1" vendor.ps1 -Force
New-Item -ItemType Directory -Force tools | Out-Null
$shim = "# The project's one check: fix analyzer findings, build, test, report. See standards/general/AGENTS.md.`n" +
    "& `"`$PSScriptRoot/../standards/tools/check.ps1`" @args`nexit `$LASTEXITCODE`n"
[IO.File]::WriteAllText("$root/tools/check.ps1", $shim)

$gi = if (Test-Path .gitignore) { @(Get-Content .gitignore) } else { @() }
foreach ($line in '.scratch/', 'local.settings.json') { if ($gi -notcontains $line) { Add-Content .gitignore $line } }

if (Test-Path .git) {
    git config core.hooksPath standards/tools/hooks
    Write-Host 'git hooks: standards/tools/hooks'
}
Write-Host "standards installed (layers: general, csharp$(if ($isGodot) { ', godot' }))"
