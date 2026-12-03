param(
    [string]$Destination = "C:\Users\omgur\OneDrive\GenSol_Soluna_Backups",
    [string]$SecondaryDrive = "D:\GenSol_Soluna_Backups"
)

$ErrorActionPreference = "Stop"
$source = Join-Path $PSScriptRoot "..\soluna\data"
$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"

if (-not (Test-Path $source)) {
    Write-Error "Soluna data folder not found at $source"
    exit 1
}

function Copy-Snapshot($targetRoot) {
    $snapshotDir = Join-Path $targetRoot "soluna_data_$timestamp"
    New-Item -ItemType Directory -Force -Path $snapshotDir | Out-Null
    Copy-Item -Path "$source\*" -Destination $snapshotDir -Recurse -Force
    Write-Host "Backed up Soluna data to: $snapshotDir" -ForegroundColor Green
}

# Primary backup (e.g., OneDrive / Google Drive folder)
Copy-Snapshot $Destination

# Optional secondary drive backup (if drive exists)
$driveRoot = Split-Path -Qualifier $SecondaryDrive
if (Test-Path "$driveRoot\") {
    Copy-Snapshot $SecondaryDrive
}
