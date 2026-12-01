# Vendored from godot_tech/standards. Claude Code PostToolUse hook: formats the .cs file that was just edited with the
# CSharpier pinned by the nearest project's tool manifest. Never blocks the agent.
try {
    $in = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $file = $in.tool_input.file_path
    if (-not $file -or -not $file.EndsWith('.cs') -or -not (Test-Path $file)) { exit 0 }
    $dir = Split-Path (Resolve-Path $file).Path -Parent
    while ($dir -and -not (Test-Path (Join-Path $dir '.csharpierrc.json'))) { $dir = Split-Path $dir -Parent }
    if (-not $dir) { exit 0 }
    Push-Location $dir
    dotnet csharpier format $file *> $null
    Pop-Location
} catch { }
exit 0
