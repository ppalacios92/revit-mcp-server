# Adds the "revit" MCP server to the Claude Desktop configuration.
# Run with Claude Desktop CLOSED (tray icon -> right click -> Quit), in a normal PowerShell:
#   powershell -ExecutionPolicy Bypass -File .\scripts\configure-claude-desktop.ps1
# Optional: -ServerPath "<repo>\server\build\index.js"
#
# Claude Desktop has used several configuration folders depending on version and
# install type (Microsoft Store or regular installer). The entry is merged into every
# candidate folder that exists or is standard, keeping the other settings of each file
# and leaving a .bak copy next to it.

param(
    [string]$ServerPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "server\build\index.js")
)

$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { $node = "C:\Program Files\nodejs\node.exe" }

if (Get-Process -Name "Claude" -ErrorAction SilentlyContinue) {
    Write-Host "Claude Desktop is still running. Quit it from the tray icon or run: Stop-Process -Name Claude -Force" -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $ServerPath)) {
    Write-Host "Server not found: $ServerPath (run 'npm install' and 'npm run build' in the server folder)" -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $node)) { Write-Host "node.exe not found. Install Node.js LTS." -ForegroundColor Red; exit 1 }

$dirs = @()
$dirs += Get-ChildItem "$env:LOCALAPPDATA\Claude-Data" -Directory -Filter "claude_*" -ErrorAction SilentlyContinue | ForEach-Object FullName
$dirs += "$env:LOCALAPPDATA\Claude"
$dirs += "$env:APPDATA\Claude"
$dirs += Get-ChildItem "$env:LOCALAPPDATA\Packages" -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue | ForEach-Object { "$($_.FullName)\LocalCache\Roaming\Claude" }

$entry = [pscustomobject]@{ command = $node; args = @((Resolve-Path $ServerPath).Path) }

foreach ($d in $dirs) {
    New-Item -ItemType Directory -Force $d | Out-Null
    $cfg = Join-Path $d "claude_desktop_config.json"
    $j = $null
    if (Test-Path $cfg) {
        Copy-Item $cfg "$cfg.bak" -Force
        try { $j = Get-Content $cfg -Raw | ConvertFrom-Json } catch { Write-Host "Invalid JSON in $cfg, replaced (see .bak)" -ForegroundColor Yellow }
    }
    if (-not $j) { $j = [pscustomobject]@{} }
    if (-not $j.mcpServers) { $j | Add-Member -NotePropertyName mcpServers -NotePropertyValue ([pscustomobject]@{}) -Force }
    $j.mcpServers | Add-Member -NotePropertyName revit -NotePropertyValue $entry -Force
    [IO.File]::WriteAllText($cfg, ($j | ConvertTo-Json -Depth 10))
    Write-Host "OK -> $cfg" -ForegroundColor Green
}

Write-Host ""
Write-Host "Done. Open Claude Desktop -> new chat (Chat tab) -> + -> Connectors -> 'revit'." -ForegroundColor Green
Write-Host "If it does not appear: Get-Content `"$env:LOCALAPPDATA\Claude\logs\mcp-server-revit.log`" -Tail 20"
