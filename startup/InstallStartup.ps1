# Registers the stream to start on login, from the stream running folder (where this script is).
# Run once, as the user the stream runs as:
#   powershell -ExecutionPolicy Bypass -File .\startup\InstallStartup.ps1
#
# Creates two shortcuts in that user's Startup folder (shell:startup):
#   "AIArena Stream.lnk" -> StartupRunner.ps1
#   "AIArena Music.lnk"  -> PlayMusicLoop.ps1
# Other shortcuts there that run either script (e.g. from an old install folder)
# are removed, so the stream doesn't start twice. Also removes the "AIArena"
# scheduled tasks an earlier version of this script created.

$startupFolder = [Environment]::GetFolderPath("Startup")
$shell = New-Object -ComObject WScript.Shell
$powershell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
$repoRoot = Split-Path -Parent $PSScriptRoot
$shortcuts = [ordered]@{
    "AIArena Stream" = "StartupRunner.ps1"
    "AIArena Music"  = "PlayMusicLoop.ps1"
}

# --- Remove old shortcuts that start either script ---
Get-ChildItem -Path $startupFolder -Filter *.lnk | ForEach-Object {
    $lnk = $shell.CreateShortcut($_.FullName)
    $cmd = "$($lnk.TargetPath) $($lnk.Arguments)"
    foreach ($script in $shortcuts.Values) {
        if ($cmd -like "*$script*") {
            Write-Host "Removing old shortcut: $($_.Name) -> $cmd"
            Remove-Item $_.FullName
            break
        }
    }
}

# --- Remove scheduled tasks from the earlier version ---
foreach ($name in $shortcuts.Keys) {
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $name -Confirm:$false
        Write-Host "Removed old scheduled task: $name"
    }
}

# --- Create shortcuts pointing at the stream running folder ---
foreach ($name in $shortcuts.Keys) {
    $scriptPath = Join-Path $PSScriptRoot $shortcuts[$name]
    $lnk = $shell.CreateShortcut((Join-Path $startupFolder "$name.lnk"))
    $lnk.TargetPath = $powershell
    $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    $lnk.WorkingDirectory = $repoRoot
    $lnk.Save()
    Write-Host "Created shortcut: $name -> $scriptPath"
}

Write-Host "Done. Shortcuts are in $startupFolder"
