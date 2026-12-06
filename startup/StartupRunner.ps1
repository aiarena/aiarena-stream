# Starts the AI Arena stream: updates from the GitHub upload folder, then starts
# the replay player, twitch bot and OBS.
# Runs at logon via the "AIArena Stream" shortcut in shell:startup (see InstallStartup.ps1).
# All settings are read from <stream running folder>\config.json ("startup" and "obs" sections).
. (Join-Path $PSScriptRoot "Config.ps1")

# --- Wait a bit after login for system to stabilize ---
Start-Sleep -Seconds $Config.startup.delay_seconds

$obsFolder = Resolve-ConfigPath $Config.obs.folder
$obsExe = Join-Path $obsFolder "obs64.exe"
$logFolder = Resolve-ConfigPath $Config.startup.log_folder
$venvFolder = if ($Config.startup.python_venv) { $Config.startup.python_venv } else { "venv" }
$python = Join-Path (Resolve-ConfigPath $venvFolder) "Scripts\python.exe"

# --- Ensure log folder exists ---
if (-not (Test-Path $logFolder)) {
    New-Item -ItemType Directory -Path $logFolder | Out-Null
}

$logFile = Join-Path $logFolder "StartupLog_$(Get-Date -Format 'yyyy-MM-dd_HH-mm-ss').txt"

function Log($msg) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    "$timestamp  $msg" | Out-File -FilePath $logFile -Append
}

Log "=== Startup script initialized ==="
Log "Project path: $RepoRoot"
Log "Config file: $ConfigFile"

# --- Pull in new files from the deploy checkout, then start ---
Log "Checking for updates..."
& (Join-Path $PSScriptRoot "UpdateFromDeploy.ps1") *>&1 | ForEach-Object { Log $_ }

# --- Start the two AI Arena PowerShell sessions ---
# Runs the venv's python.exe directly (no activate), so a missing venv fails loudly
# instead of silently falling back to the system Python.
if (-not (Test-Path $python)) {
    Log "ERROR: venv python not found at $python - run cicd\Deploy.ps1 or create the venv"
}
Log "Python: $python"
foreach ($script in @("aiarena-player.py", "aiarena-twitchbot.py")) {
    Log "Starting $script"
    Start-Process powershell -ArgumentList @(
        "-NoExit",
        "-ExecutionPolicy Bypass",
        "-Command",
        "cd `"$RepoRoot`"; & `"$python`" $script"
    )
}

# --- Start OBS ---
if (Test-Path $obsExe) {
    Log "Delaying before starting OBS..."
    Start-Sleep -Seconds $Config.startup.obs_delay_seconds
    Log "Starting OBS Studio with args: $($Config.obs.args -join ' ')"
    Start-Process -FilePath $obsExe `
        -WorkingDirectory $obsFolder `
        -ArgumentList $Config.obs.args
} else {
    Log "OBS not found at $obsExe"
}

Log "=== Startup script completed ==="
