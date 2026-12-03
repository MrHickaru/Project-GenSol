$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$genesisDir = Join-Path $repoRoot "genesis"
$bridgeScript = Join-Path $repoRoot "bridge\server.py"
$backupScript = Join-Path $PSScriptRoot "backup_soluna_data.ps1"

Write-Host "=== Launching Project GenSol ===" -ForegroundColor Cyan

# 1. Start Soluna Bridge
Write-Host "Starting Soluna Bridge (http://127.0.0.1:8765)..." -ForegroundColor Yellow
$bridgeProc = Start-Process -FilePath "python" -ArgumentList "`"$bridgeScript`"" -WorkingDirectory $repoRoot -PassThru -WindowStyle Minimized

# 2. Start Project Genesis
Write-Host "Starting Project Genesis (http://127.0.0.1:5173)..." -ForegroundColor Yellow
$genesisProc = Start-Process -FilePath "deno" -ArgumentList "task dev" -WorkingDirectory $genesisDir -PassThru -WindowStyle Minimized

# 3. Wait for Genesis server to come online
$ready = $false
for ($i = 0; $i -lt 25; $i++) {
    try {
        $null = Invoke-WebRequest -Uri "http://127.0.0.1:5173" -UseBasicParsing -TimeoutSec 1
        $ready = $true
        break
    } catch {
        Start-Sleep -Milliseconds 400
    }
}

# 4. Open in a clean standalone Windows desktop window (Edge/Chrome --app mode)
$url = "http://127.0.0.1:5173"
$edgePaths = @(
    "$env:ProgramFiles (x86)\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$edge = $edgePaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($edge) {
    Write-Host "Opening Project GenSol desktop window..." -ForegroundColor Green
    Start-Process -FilePath $edge -ArgumentList "--app=$url --window-size=1440,900"
} else {
    Start-Process $url
}

Write-Host "`nProject GenSol is running!" -ForegroundColor Green
Write-Host "When you are finished playing, press ENTER here to shut down cleanly and back up Soluna's data." -ForegroundColor Cyan
Read-Host | Out-Null

# 5. Clean shutdown
if ($bridgeProc -and -not $bridgeProc.HasExited) { Stop-Process -Id $bridgeProc.Id -Force -ErrorAction SilentlyContinue }
if ($genesisProc -and -not $genesisProc.HasExited) { Stop-Process -Id $genesisProc.Id -Force -ErrorAction SilentlyContinue }

# 6. Auto-backup Soluna's evolving data to OneDrive & D:\
if (Test-Path $backupScript) {
    Write-Host "Backing up Soluna's evolving data..." -ForegroundColor Yellow
    & $backupScript
}
