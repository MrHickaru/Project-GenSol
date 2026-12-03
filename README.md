# Project GenSol

A brand-new, standalone workspace combining **Project Genesis** (2D hearth-and-survival god sandbox) and **Project Soluna** (local-first AI companion with persistent memory & personality).

## Repository Layout
- `genesis/` — Copy of Project Genesis (Deno + TypeScript browser game)
- `soluna/` — Copy of Project Soluna (Python + Ollama/Gemini companion)
- `bridge/` — The glue layer connecting Genesis world events & divine tools to Soluna
- `scripts/` — Utility scripts, including cloud/drive backups for Soluna's evolving data

## Backing Up Soluna's Evolving Data (Without GitHub)
`soluna/data/` (her `memory.db`, `identity.json`, and `personality.json`) is **gitignored** so her private memories are never pushed to GitHub.

To safely snapshot her evolving data to your OneDrive (and `D:\` drive):
```powershell
powershell -ExecutionPolicy Bypass -File scripts\backup_soluna_data.ps1
```
You can also point `-Destination` to any Google Drive / OneDrive / external drive folder.
