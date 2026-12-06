# Copies new/changed files from the GitHub upload folder (the deploy runner's checkout,
# config "startup.github_upload_folder") into the stream running folder. Called by
# StartupRunner.ps1 before the stream starts, so updates land on reboot only.
#
# Files tracked in git are overwritten with the GitHub upload folder's version,
# so local edits to them are lost. Gitignored files (config.json, venv,
# autoobserver/, robot/, data.db, ...) are never touched - except .env, which the
# deploy workflow writes into the GitHub upload folder (GitHub secrets) and is
# copied like a repo file. Files deleted
# from the repo are NOT deleted here. Runs pip install if requirements.txt changed.
. (Join-Path $PSScriptRoot "Config.ps1")

if (-not $Config.startup.github_upload_folder) {
    Write-Output "No startup.github_upload_folder configured, skipping update."
    return
}
$githubUploadFolder = Resolve-ConfigPath $Config.startup.github_upload_folder
if (-not (Test-Path $githubUploadFolder)) {
    Write-Output "GitHub upload folder not found: $githubUploadFolder, skipping update."
    return
}
if ($githubUploadFolder -eq $RepoRoot) {
    Write-Output "GitHub upload folder is the stream running folder, skipping update."
    return
}

$requirements = Join-Path $RepoRoot "requirements.txt"
$reqBefore = if (Test-Path $requirements) { (Get-FileHash $requirements).Hash } else { "" }

# /E: subfolders, /XD .git: skip git data, /XX: keep files that exist only here (the gitignored ones),
# /NJH /NJS /NP /NDL: short log. Only files that differ are copied.
$copied = robocopy $githubUploadFolder $RepoRoot /E /XD .git /XX /R:2 /W:2 /NJH /NJS /NP /NDL
$code = $LASTEXITCODE
if ($code -ge 8) {
    Write-Output "Update FAILED (robocopy exit $code), starting with current files:"
    $copied | ForEach-Object { Write-Output "  $_".TrimEnd() }
    return
}
# Exit code is a bitmask: bit 1 = files were copied, 8+ = failure.
if (($code -band 1) -eq 0) {
    Write-Output "No new files in $githubUploadFolder."
    return
}
Write-Output "Copied new files from $githubUploadFolder :"
$copied | Where-Object { $_.Trim() } | ForEach-Object { Write-Output "  $($_.Trim())" }

$commitFile = Join-Path $githubUploadFolder ".git\HEAD"
if (Test-Path $commitFile) {
    $sha = git -C $githubUploadFolder rev-parse --short HEAD 2>$null
    if ($sha) { Write-Output "Now at commit $sha" }
}

if ((Get-FileHash $requirements).Hash -ne $reqBefore) {
    Write-Output "requirements.txt changed, running pip install"
    $venvFolder = if ($Config.startup.python_venv) { $Config.startup.python_venv } else { "venv" }
    $python = Join-Path (Resolve-ConfigPath $venvFolder) "Scripts\python.exe"
    & $python -m pip install -r $requirements 2>&1 | ForEach-Object { Write-Output "  $_" }
    if ($LASTEXITCODE) { Write-Output "pip install FAILED (exit $LASTEXITCODE)" }
}
