# Plays every MP3 in the music folder on loop with VLC (minimized, no video).
# All settings are read from <stream running folder>\config.json ("music" section).
# The music files are not in the repo - put them in the configured folder.
. (Join-Path $PSScriptRoot "Config.ps1")

$musicFolder = Resolve-ConfigPath $Config.music.folder

# --- Find VLC (first existing path wins) ---
$vlcPath = $Config.music.vlc_paths |
    ForEach-Object { Resolve-ConfigPath $_ } |
    Where-Object { Test-Path $_ } |
    Select-Object -First 1

if (-not $vlcPath) {
    Write-Error "VLC not found at any of: $($Config.music.vlc_paths -join ', ')"
    exit 1
}

# --- Collect tracks ---
# -Force: include hidden files (the MP3s on the stream machine are hidden)
$tracks = Get-ChildItem -Path $musicFolder -Filter *.mp3 -File -Force -ErrorAction SilentlyContinue | Sort-Object Name
if (-not $tracks) {
    Write-Error "No .mp3 files found in $musicFolder"
    exit 1
}

# --- Build argument list ---
$argList = @()
foreach ($file in $tracks) {
    $argList += "`"$($file.FullName)`""
}
$argList += $Config.music.vlc_args

# --- Launch VLC ---
Start-Process -FilePath $vlcPath -ArgumentList $argList
