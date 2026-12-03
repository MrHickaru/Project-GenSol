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
        # Copy everything except .git, backups, dist, node_modules, and keep GenSol's gensol_bridge.ts
        robocopy $GenesisSource "$repoRoot\genesis" /E /XD .git backups dist node_modules /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Genesis with exit code $LASTEXITCODE" }

        # Re-attach the minimal GenSol bridge hook in genesis/src/main.ts if original main.ts overwrote it
        $mainTs = Join-Path $repoRoot "genesis\src\main.ts"
        $content = Get-Content -Path $mainTs -Raw
        if ($content -notmatch "initGenSolBridge") {
            Write-Host "  Re-attaching GenSol bridge hook in genesis/src/main.ts ..." -ForegroundColor DarkCyan
            $content = $content -replace 'import \{ HudController \} from "\./ui/hud\.ts";', "import { HudController } from `"./ui/hud.ts`";`r`nimport { initGenSolBridge } from `"./gensol_bridge.ts`";"
            $hook = @"
  initGenSolBridge({
    getWorld: () => world,
    showToast: (msg) => hud.showToast(msg),
    markTerrainDirty: () => renderer.markTerrainDirty(),
    worldToScreen: (wx, wy) => {
      const rect = canvas.getBoundingClientRect();
      return {
        x: (wx - camera.x) * camera.zoom + rect.width * 0.5 + rect.left,
        y: (wy - camera.y) * camera.zoom + rect.height * 0.5 + rect.top,
      };
    },
  });

  requestAnimationFrame(loop);
"@
            $content = $content -replace '  requestAnimationFrame\(loop\);', $hook
            Set-Content -Path $mainTs -Value $content -NoNewline
        }

        Write-Host "  Verifying Genesis TypeScript build (deno task check)..." -ForegroundColor Yellow
        Push-Location (Join-Path $repoRoot "genesis")
        try {
            deno task check | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Genesis typecheck failed! Run 'git checkout -- genesis' to revert cleanly." }
        } finally {
            Pop-Location
        }
        Write-Host "  Genesis synced & verified!" -ForegroundColor Green
    } else {
        Write-Warning "Genesis source not found at $GenesisSource"
    }
}

if ($Target -eq "all" -or $Target -eq "soluna") {
    if (Test-Path $SolunaSource) {
        Write-Host "Syncing Project Soluna -> $repoRoot\soluna (preserving GenSol data & .env) ..." -ForegroundColor Yellow
        robocopy $SolunaSource "$repoRoot\soluna" /E /XD .git backups data __pycache__ .pytest_cache .agent /XF .env /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed for Soluna with exit code $LASTEXITCODE" }
        python -m py_compile (Join-Path $repoRoot "bridge\server.py")
        if ($LASTEXITCODE -ne 0) { throw "Bridge compile check failed! Run 'git checkout -- soluna' to revert cleanly." }
        Write-Host "  Soluna synced & verified (GenSol data/ and .env untouched)!" -ForegroundColor Green
    } else {
        Write-Warning "Soluna source not found at $SolunaSource"
    }
}

Write-Host "`nDone! If anything looks off, run 'git checkout -- .' to instantly undo." -ForegroundColor Cyan
exit 0
