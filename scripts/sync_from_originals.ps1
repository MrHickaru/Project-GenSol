param(
    [ValidateSet("all", "genesis", "soluna")]
    [string]$Target = "all",
    [string]$GenesisSource = "C:\Users\omgur\.gemini\antigravity\scratch\project-genesis",
    [string]$SolunaSource = "C:\Users\omgur\ProjectSoluna"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

Write-Host "=== Project GenSol: Sync FROM Originals ===" -ForegroundColor Cyan

if ($Target -eq "all" -or $Target -eq "genesis") {
    if (Test-Path $GenesisSource) {
        Write-Host "Syncing Project Genesis -> $repoRoot\genesis ..." -ForegroundColor Yellow
        # Note: No /MIR so GenSol-only helper files are preserved
        robocopy $GenesisSource "$repoRoot\genesis" /E /XD .git backups dist node_modules /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Genesis with exit code $LASTEXITCODE" }
        Write-Host "  Genesis synced." -ForegroundColor Green
    } else {
        Write-Warning "Genesis source not found at $GenesisSource"
    }
}

if ($Target -eq "all" -or $Target -eq "soluna") {
    if (Test-Path $SolunaSource) {
        Write-Host "Syncing Project Soluna -> $repoRoot\soluna (preserving GenSol data & .env) ..." -ForegroundColor Yellow
        robocopy $SolunaSource "$repoRoot\soluna" /E /XD .git backups data __pycache__ .pytest_cache .agent /XF .env /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Soluna with exit code $LASTEXITCODE" }
        Write-Host "  Soluna synced (GenSol data/ and .env untouched)." -ForegroundColor Green
    } else {
        Write-Warning "Soluna source not found at $SolunaSource"
    }
}

Write-Host "`nDone! Run 'git status' or 'git diff' in Project GenSol to review incoming changes." -ForegroundColor Cyan
exit 0
