# Getting started (stream machine)

Setup for a Windows VM that runs the AI Arena stream.

## Prerequisites

| Item | Notes |
|---|---|
| Python **3.10** | Newer versions fail on the pinned deps (`multidict`, `yarl`, `twitchio`). |
| Java | Needed to run `AutoObserver.jar`. |
| `AutoObserver.jar` | Goes in `autoobserver/` (not in git, copy it in by hand) together with its `lib/` folder: the jar loads `lib/*.jar` relative to itself. |
| StarCraft II | See [StarCraft II](#starcraft-ii) below. |
| OBS Studio | Location set in `obs.folder`. |
| Visual C++ 2019 runtime | OBS needs it, and it has to be installed manually: https://obsproject.com/visual-studio-2019-runtimes |
| VLC | Used by `startup/PlayMusicLoop.ps1` for background music. |
| Virtual display/audio (headless VM) | Video: VDD (Virtual Display Driver). Audio: VB-Cable. Install and configure both as the root/admin user. |

## Install

```powershell
git clone <repo> C:\Users\<user>\Desktop\aiarena-twitch
cd C:\Users\<user>\Desktop\aiarena-twitch
py -3.10 -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy config.example.json config.json   # then fill it in
python util.py            # creates data.db (match queue)
```

## Configuration

Python and the startup scripts both read their settings from **`config.json`** in the repo root. The file is gitignored; `config.example.json` is the template. To use a config file somewhere else, set the `AIARENA_STREAM_CONFIG` environment variable to its path.

- Write paths with `/` or `\\`. JSON treats a single `\` as an escape character.
- Relative paths resolve against the repo root, and `%VARS%` are expanded.

| Section | What it controls |
|---|---|
| `twitch` | Bot tokens, nick, channel, command prefix |
| `aiarena` | API token and API/site URLs |
| `sc2` | SC2 executable and `data_version` passed to the observer, maps folder, process names `!next` kills |
| `observer` | Java executable, `AutoObserver.jar` path, extra args |
| `player` | Replay temp folder, state/database files, ReplayChatRemove path, TTS language, retry delay |
| `obs` | OBS folder and launch args, and the stop/start stream hotkeys used by `!restart` (each sent with Ctrl) |
| `startup` | Log folder, delays, venv folder |
| `music` | Music folder, VLC locations and args |

## StarCraft II

- **"Unable to load map"**: download a map from AI Arena and double-click it. After you log in, Battle.net downloads the dependencies it needs.
- The replays need the version set in `sc2.data_version`. If SC2 starts the latest version instead, disable that version by renaming its folder under `StarCraft II\Versions`.

## Music

The MP3s are not in the repo. Put them in the folder set in `music.folder` (by default `%USERPROFILE%\Desktop\Music`).

## Run manually

Start two PowerShell windows in the repo folder:

```powershell
.\venv\Scripts\Activate.ps1; python aiarena-player.py
.\venv\Scripts\Activate.ps1; python aiarena-twitchbot.py
```

Then start the music (`startup\PlayMusicLoop.ps1`) and OBS.

## Run on login

1. Press `Win + R` and enter `shell:startup`.
2. Put shortcuts to `startup\PlayMusicLoop.ps1` and `startup\StartupRunner.ps1` in that folder. Set each shortcut's target to
   `powershell.exe -ExecutionPolicy Bypass -File "<repo>\startup\StartupRunner.ps1"` (do the same for the music script).

`StartupRunner.ps1` works out the repo path from where the script is located. It writes logs to `startup.log_folder`.

## Folder layout

| Folder | In git? | Contents |
|---|---|---|
| `autoobserver/` | No | `AutoObserver.jar` + `lib/`. Copy in by hand. |
| `robot/` | No | Animated robot scene for an OBS browser source. Copy in by hand. |
| `startup/` | No | Startup scripts (`Config.ps1`, `StartupRunner.ps1`, `PlayMusicLoop.ps1`). Copy in by hand. |
| `wallpapers/` | Yes | Desktop wallpapers. |

> Don't keep your own files in `temp/`. The player clears it before every match and uses it for downloaded replays.
