# Vendored from godot_tech/standards. Run from the project root after vendoring or re-vendoring standards:
#   ./standards/install.ps1
# Copies the root config files, sets up CSharpier, the git hooks and the Claude Code format hook. Safe to re-run.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$s = $PSScriptRoot
$settings = if (Test-Path standards.json) { Get-Content standards.json -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }

$ec = [IO.File]::ReadAllText("$s/root.editorconfig")
foreach ($i in @($settings.ignore | Where-Object { $_ })) {
    $ec += "`n[$($i.Trim('/'))/**]`ngenerated_code = true`ndotnet_analyzer_diagnostic.severity = none`n"
}
[IO.File]::WriteAllText("$root/.editorconfig", $ec)
Copy-Item "$s/root.csharpierrc.json" .csharpierrc.json -Force
Copy-Item "$s/vendor.ps1" vendor.ps1 -Force
$ignore = @('.godot/', '.scratch/', 'addons/', 'standards/', '**/bin/', '**/obj/') +
    @($settings.ignore | Where-Object { $_ } | ForEach-Object { $_.Trim('/') + '/' })
[IO.File]::WriteAllText("$root/.csharpierignore", ($ignore -join "`n") + "`n")

New-Item -ItemType Directory -Force tools | Out-Null
$shim = "# The project's one check: format, build, tests, report. See standards/AGENTS.md section 8.`n" +
    "& `"`$PSScriptRoot/../standards/check.ps1`" @args`nexit `$LASTEXITCODE`n"
[IO.File]::WriteAllText("$root/tools/check.ps1", $shim)

if (-not (Test-Path .config/dotnet-tools.json)) { dotnet new tool-manifest | Out-Null }
if (-not (Select-String -Path .config/dotnet-tools.json -Pattern '"csharpier"' -Quiet)) {
    dotnet tool install csharpier --version 1.1.2 | Out-Null
}

$gi = if (Test-Path .gitignore) { @(Get-Content .gitignore) } else { @() }
foreach ($line in '.scratch/', 'local.settings.json') { if ($gi -notcontains $line) { Add-Content .gitignore $line } }

if (Test-Path .git) {
    git config core.hooksPath standards/hooks
    Write-Host 'git hooks: standards/hooks'
}

$claude = '.claude/settings.json'
if (-not (Test-Path $claude)) {
    New-Item -ItemType Directory -Force .claude | Out-Null
    Copy-Item "$s/claude-settings.json" $claude
} elseif (-not (Select-String -Path $claude -Pattern 'format-edited' -Quiet)) {
    Write-Host "$claude exists without the format hook: merge standards/claude-settings.json into it." -ForegroundColor Yellow
}
Write-Host 'standards installed'
