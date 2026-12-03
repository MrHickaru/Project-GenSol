param(
    [ValidateSet("genesis", "soluna", "both")]
    [string]$Target = "",
    [string]$GenesisDest = "C:\Users\omgur\.gemini\antigravity\scratch\project-genesis",
    [string]$SolunaDest = "C:\Users\omgur\ProjectSoluna"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"

Write-Host "=== Project GenSol: Sync TO Originals (Safe Mode) ===" -ForegroundColor Cyan

if (-not $Target) {
    Write-Host "Which original project do you want to update from Project GenSol?"
    Write-Host "  [1] Project Genesis ($GenesisDest)"
    Write-Host "  [2] Project Soluna  ($SolunaDest)"
    Write-Host "  [3] Both"
    $choice = Read-Host "Enter 1, 2, or 3 (or Q to cancel)"
    switch ($choice) {
        "1" { $Target = "genesis" }
        "2" { $Target = "soluna" }
        "3" { $Target = "both" }
        default { Write-Host "Cancelled."; exit 0 }
    }
}

if ($Target -eq "genesis" -or $Target -eq "both") {
    if (Test-Path $GenesisDest) {
        $backupDir = Join-Path $GenesisDest "backups\pre_gensol_sync_$timestamp"
        Write-Host "Backing up original Genesis to $backupDir ..." -ForegroundColor Yellow
        robocopy $GenesisDest $backupDir /E /XD .git backups dist node_modules /NFL /NDL /NJH /NJS | Out-Null

        Write-Host "Syncing GenSol\genesis -> Original Genesis ..." -ForegroundColor Yellow
        robocopy "$repoRoot\genesis" $GenesisDest /E /XD .git backups dist node_modules /XF gensol_bridge.ts /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Genesis with exit code $LASTEXITCODE" }
        Write-Host "  Original Genesis updated safely!" -ForegroundColor Green
    } else {
        Write-Warning "Original Genesis folder not found at $GenesisDest"
    }
}

if ($Target -eq "soluna" -or $Target -eq "both") {
    if (Test-Path $SolunaDest) {
        $backupDir = Join-Path $SolunaDest "backups\pre_gensol_sync_$timestamp"
        Write-Host "Backing up original Soluna to $backupDir ..." -ForegroundColor Yellow
        robocopy $SolunaDest $backupDir /E /XD .git backups __pycache__ .pytest_cache /NFL /NDL /NJH /NJS | Out-Null

        Write-Host "Syncing GenSol\soluna -> Original Soluna (preserving original data/ & .env) ..." -ForegroundColor Yellow
        robocopy "$repoRoot\soluna" $SolunaDest /E /XD .git backups data __pycache__ .pytest_cache .agent /XF .env /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Soluna with exit code $LASTEXITCODE" }
        Write-Host "  Original Soluna updated safely (original data/ & .env untouched)!" -ForegroundColor Green
    } else {
        Write-Warning "Original Soluna folder not found at $SolunaDest"
    }
}

Write-Host "`nAll done!" -ForegroundColor Cyan
exit 0
