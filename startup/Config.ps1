# Shared helper: loads <stream running folder>\config.json for the startup scripts.
# Dot-source it:  . (Join-Path $PSScriptRoot "Config.ps1")

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ConfigFile = if ($env:AIARENA_STREAM_CONFIG) { $env:AIARENA_STREAM_CONFIG } else { Join-Path $RepoRoot "config.json" }

if (-not (Test-Path $ConfigFile)) {
    Write-Error "Config file not found: $ConfigFile (copy config.example.json to config.json)"
    exit 1
}

$Config = Get-Content -Raw -Path $ConfigFile | ConvertFrom-Json

# Expands %VARS% and makes relative paths relative to the stream running folder.
function Resolve-ConfigPath([string]$Path) {
    $Path = [Environment]::ExpandEnvironmentVariables($Path)
    if (-not [IO.Path]::IsPathRooted($Path)) {
        $Path = Join-Path $RepoRoot $Path
    }
    return [IO.Path]::GetFullPath($Path)
}
