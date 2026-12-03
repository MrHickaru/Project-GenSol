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

        Write-Host "Syncing GenSol\genesis -> Original Genesis (stripping GenSol bridge hook) ..." -ForegroundColor Yellow
        robocopy "$repoRoot\genesis" $GenesisDest /E /XD .git backups dist node_modules /XF gensol_bridge.ts /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Genesis with exit code $LASTEXITCODE" }

        # Strip the GenSol-only bridge hook from original main.ts so original Genesis stays 100% standalone
        $destMainTs = Join-Path $GenesisDest "src\main.ts"
        if (Test-Path $destMainTs) {
            $c = Get-Content -Path $destMainTs -Raw
            $c = $c -replace '\r?\nimport \{ initGenSolBridge \} from "\./gensol_bridge\.ts";', ''
            $c = $c -replace '(?s)\r?\n  initGenSolBridge\(\{.*?\}\);\r?\n', "`r`n"
            Set-Content -Path $destMainTs -Value $c -NoNewline
        }

        Write-Host "  Verifying original Genesis build (deno task check)..." -ForegroundColor Yellow
        Push-Location $GenesisDest
        try {
            deno task check | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Original Genesis typecheck failed! Backup is at: $backupDir" }
        } finally {
            Pop-Location
        }
        Write-Host "  Original Genesis updated & verified!" -ForegroundColor Green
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
