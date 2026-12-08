# Sets up the stream running folder from the GitHub upload folder.
# Safe to re-run for gitignored files only: config.json, venv, data.db,
# autoobserver\, robot\ etc. are created if missing and never overwritten.
# Files tracked in git ARE overwritten from the GitHub upload folder, so don't
# edit them in the stream running folder. Later updates arrive on reboot via
# startup\UpdateFromDeploy.ps1; this script is only needed for setup.
#
# Run it FROM THE GITHUB UPLOAD FOLDER:
#
#   powershell -ExecutionPolicy Bypass -File <github upload folder>\cicd\Deploy.ps1
#
# It:
#   - creates the stream running folder (default Desktop\aiarena-stream)
#   - copies the repo files from the GitHub upload folder into it
#   - creates config.json from config.example.json if it doesn't exist, with
#     startup.github_upload_folder pointing at the GitHub upload folder
#     (the Twitch/AI Arena secrets come from GitHub via .env, not config.json)
#   - creates the venv and installs requirements if there is no venv
#   - creates data.db (match queue) if it doesn't exist
#   - creates empty autoobserver\, robot\ and Music\ folders if missing (fill them by hand)
#   - creates the startup shortcuts (startup\InstallStartup.ps1)

param(
    [string]$StreamFolder = (Join-Path ([Environment]::GetFolderPath("Desktop")) "aiarena-stream")
)

$ErrorActionPreference = "Stop"
$uploadFolder = Split-Path -Parent $PSScriptRoot

function Step($msg) { Write-Host "`n=== $msg" -ForegroundColor Cyan }
$warnings = @()
$next = @()

# --- Checks ---
Step "Folders"
if (-not (Test-Path (Join-Path $uploadFolder "config.example.json"))) {
    throw "Run this script from the GitHub upload folder (config.example.json not found in $uploadFolder)"
}
Write-Host "GitHub upload folder:  $uploadFolder"
Write-Host "Stream running folder: $StreamFolder"

# --- Repo files ---
Step "Copying repo files from the GitHub upload folder"
New-Item -ItemType Directory -Force -Path $StreamFolder | Out-Null
# Overwrites tracked files. /XX: keeps files that exist only here (the gitignored ones)
robocopy $uploadFolder $StreamFolder /E /XD .git /XX /NJH /NJS /NP /NDL /NFL | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed (exit $LASTEXITCODE)" }
Write-Host "Done"

# --- config.json ---
Step "config.json"
$configFile = Join-Path $StreamFolder "config.json"
if (Test-Path $configFile) {
    Write-Host "Exists, not changed"
} else {
    $json = Get-Content -Raw (Join-Path $StreamFolder "config.example.json")
    $value = $uploadFolder -replace '\\', '/'
    $json = $json -replace '("github_upload_folder"\s*:\s*)"[^"]*"', "`$1""$value"""
    [IO.File]::WriteAllText($configFile, $json, (New-Object Text.UTF8Encoding $false))
    Write-Host "Created from config.example.json"
    Write-Host "github_upload_folder = $value"
    $next += "Check the paths in $configFile."
}

# --- .env (Twitch/AI Arena secrets, written by the deploy workflow) ---
Step ".env"
if (Test-Path (Join-Path $StreamFolder ".env")) {
    Write-Host "Present (copied from the GitHub upload folder)"
} else {
    $warnings += ".env not found. Add the secrets TWITCH_IRC_TOKEN, TWITCH_CLIENT_ID and AIARENA_API_TOKEN to the GitHub environment "stream" and re-run the deploy workflow, or create .env from .env.example by hand."
}

# --- venv ---
Step "Python venv"
$python = Join-Path $StreamFolder "venv\Scripts\python.exe"
if (Test-Path $python) {
    Write-Host "Exists, not changed (UpdateFromDeploy.ps1 installs changed requirements on reboot)"
} else {
    py -3.10 -m venv (Join-Path $StreamFolder "venv")
    if ($LASTEXITCODE) { throw "Creating venv failed - is Python 3.10 installed (py -3.10)?" }
    & $python -m pip install -r (Join-Path $StreamFolder "requirements.txt")
    if ($LASTEXITCODE) { throw "pip install failed" }
    Write-Host "Created and requirements installed"
}

# --- data.db ---
Step "Match queue (data.db)"
if (Test-Path (Join-Path $StreamFolder "data.db")) {
    Write-Host "Exists, not changed"
} else {
    Push-Location $StreamFolder
    try {
        & $python util.py
        if ($LASTEXITCODE) { throw "python util.py failed" }
    } finally { Pop-Location }
    Write-Host "Created"
}

# --- Local-only folders ---
Step "Local-only folders"
# Gitignored, so their contents never come from GitHub: create them empty and
# copy the files in by hand.
$localDirs = [ordered]@{
    "autoobserver" = "AutoObserver.jar + lib\"
    "robot"        = "the robot overlay (index.html, script.js, style.css, background.gif)"
    "Music"        = "the music MP3s"
}
foreach ($dir in $localDirs.Keys) {
    $path = Join-Path $StreamFolder $dir
    if (-not (Test-Path $path)) {
        New-Item -ItemType Directory -Path $path | Out-Null
        Write-Host "Created $dir\"
    }
    if (Get-ChildItem $path -Force | Select-Object -First 1) {
        Write-Host "$dir\ has files"
    } else {
        $next += "Copy $($localDirs[$dir]) into $path"
    }
}

# --- Startup shortcuts ---
Step "Creating startup shortcuts for the stream running folder"
& (Join-Path $StreamFolder "startup\InstallStartup.ps1")

# --- Done ---
Step "Deploy done"
foreach ($w in $warnings) { Write-Host "WARNING: $w" -ForegroundColor Yellow }
$next += "Reboot. The stream starts from $StreamFolder; check the newest log in the startup log folder."
Write-Host "`nNext:"
for ($i = 0; $i -lt $next.Count; $i++) { Write-Host "  $($i + 1). $($next[$i])" }
