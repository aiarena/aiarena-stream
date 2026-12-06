# Registers the stream to start on login, from the stream running folder (where this script is).
# Run once, as the user the stream runs as:
#   powershell -ExecutionPolicy Bypass -File .\startup\InstallStartup.ps1
#
# Creates two scheduled tasks that run at logon in the user's desktop session:
#   "AIArena Stream" -> StartupRunner.ps1
#   "AIArena Music"  -> PlayMusicLoop.ps1
# Old shell:startup shortcuts that run either script (e.g. from a previous
# install folder) are removed so the stream doesn't start twice.

$powershell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
$repoRoot = Split-Path -Parent $PSScriptRoot
$user = "$env:USERDOMAIN\$env:USERNAME"
$tasks = [ordered]@{
    "AIArena Stream" = "StartupRunner.ps1"
    "AIArena Music"  = "PlayMusicLoop.ps1"
}

# --- Remove old startup shortcuts that start either script ---
$startupFolder = [Environment]::GetFolderPath("Startup")
$shell = New-Object -ComObject WScript.Shell
Get-ChildItem -Path $startupFolder -Filter *.lnk | ForEach-Object {
    $lnk = $shell.CreateShortcut($_.FullName)
    $cmd = "$($lnk.TargetPath) $($lnk.Arguments)"
    foreach ($script in $tasks.Values) {
        if ($cmd -like "*$script*") {
            Write-Host "Removing old shortcut: $($_.Name) -> $cmd"
            Remove-Item $_.FullName
            break
        }
    }
}

# --- Register scheduled tasks pointing at the stream running folder ---
foreach ($name in $tasks.Keys) {
    $scriptPath = Join-Path $PSScriptRoot $tasks[$name]
    $action = New-ScheduledTaskAction -Execute $powershell `
        -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" `
        -WorkingDirectory $repoRoot
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive
    $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0 -AllowStartIfOnBatteries
    Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings -Force | Out-Null
    Write-Host "Registered task: $name -> $scriptPath"
}

Write-Host "Done. Tasks run at logon of $user."
