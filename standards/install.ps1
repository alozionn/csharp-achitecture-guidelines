# Vendored from godot_tech/standards. Run from the project root after vendoring or re-vendoring standards:
#   ./standards/install.ps1
# Copies the root config files, writes tools/check.ps1 and sets the git hooks. Safe to re-run.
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
Copy-Item "$s/vendor.ps1" vendor.ps1 -Force

New-Item -ItemType Directory -Force tools | Out-Null
$shim = "# The project's one check: fix analyzer findings, build, test, report. See standards/AGENTS.md section 8.`n" +
    "& `"`$PSScriptRoot/../standards/check.ps1`" @args`nexit `$LASTEXITCODE`n"
[IO.File]::WriteAllText("$root/tools/check.ps1", $shim)

$gi = if (Test-Path .gitignore) { @(Get-Content .gitignore) } else { @() }
foreach ($line in '.scratch/', 'local.settings.json') { if ($gi -notcontains $line) { Add-Content .gitignore $line } }

if (Test-Path .git) {
    git config core.hooksPath standards/hooks
    Write-Host 'git hooks: standards/hooks'
}

Write-Host 'standards installed'
