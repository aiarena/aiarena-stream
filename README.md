# aiarena-twitchbot

Code for running the [AI Arena stream](https://www.twitch.tv/aiarenastream)

## License

Copyright (c) 2019

Licensed under the [GPLv3 license](LICENSE).

# Getting started (stream machine)

Setup for a Windows VM that runs the AI Arena stream.

## Two folders

The stream machine has two copies of this repo.

**GitHub upload folder**, e.g. `C:\actions-runner\_work\aiarena-stream\aiarena-stream`

- The runner's workspace. The deploy workflow refreshes it on every push to `master`.
- Holds a clean checkout of the repo and nothing else. Don't run the stream from it or put local files in it.

**Stream running folder**, e.g. `C:\Users\<user>\Desktop\aiarena-stream`

- Where the stream runs. You install it once, and `UpdateFromDeploy.ps1` updates it at every reboot. (By default daily)
- Holds the repo files plus the gitignored local files: `config.json`, `venv\`, `autoobserver\`, `robot\`, `data.db`, `state.txt`.
- Only the gitignored files are safe here. Repo files are overwritten on every update, so make changes in git, not here.

At startup, new repo files are copied **from the GitHub upload folder into the stream running folder**. Nothing ever goes the other way. Everything below happens in the stream running folder unless it says otherwise.

## Prerequisites

| Item                                | Notes                                                                                                                                   |
| ------------------- | -------------------------- | --------- | ------------------------- |
| Python **3.10**                     | Newer versions fail on the pinned deps (`multidict`, `yarl`, `twitchio`).                                                               |
| Java                                | Needed to run `AutoObserver.jar`.                                                                                                       |
| `AutoObserver.jar`                  | Goes in `autoobserver/` (not in git, copy it in by hand) together with its `lib/` folder: the jar loads `lib/*.jar` relative to itself. |
| StarCraft II                        | See [StarCraft II](#starcraft-ii) below.                                                                                                |
| OBS Studio                          | Location set in `obs.folder`.                                                                                                           |
| Visual C++ 2019 runtime             | OBS needs it, and it has to be installed manually: https://obsproject.com/visual-studio-2019-runtimes                                   |
| VLC                                 | Used by `startup/PlayMusicLoop.ps1` for background music.                                                                               |
| Virtual display/audio (headless VM) | Video: VDD (Virtual Display Driver). Audio: VB-Cable. Install and configure both as the root/admin user.                                |

## Install

```powershell
# Stream running folder
git clone <repo> C:\Users\<user>\Desktop\aiarena-stream
cd C:\Users\<user>\Desktop\aiarena-stream
py -3.10 -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy config.example.json config.json   # then check the paths
copy .env.example .env                  # then fill in the tokens
python util.py            # creates data.db (match queue)
```

## Configuration

Python and the startup scripts both read their settings from **`config.json`** in the stream running folder. The file is gitignored; `config.example.json` is the template. To use a config file somewhere else, set the `AIARENA_STREAM_CONFIG` environment variable to its path.

The Twitch and AI Arena settings are not in `config.json`. They come from environment variables, which `settings.py` loads from **`.env`** in the stream running folder (gitignored; `.env.example` is the template). On the stream machine the deploy workflow writes `.env` from GitHub secrets (see [Secrets from GitHub](#secrets-from-github)).

| Variable            | Python name                | Required? | Default                   |
| ------------------- | -------------------------- | --------- | ------------------------- |
| `TWITCH_IRC_TOKEN`  | `config.twitch.irc_token`  | Yes       |                           |
| `TWITCH_CLIENT_ID`  | `config.twitch.client_id`  | Yes       |                           |
| `TWITCH_NICK`       | `config.twitch.nick`       | No        | `aiarenastream`           |
| `TWITCH_CHANNEL`    | `config.twitch.channel`    | No        | `#aiarenastream`          |
| `TWITCH_PREFIX`     | `config.twitch.prefix`     | No        | `!`                       |
| `AIARENA_API_TOKEN` | `config.aiarena.api_token` | Yes       |                           |
| `AIARENA_API_URL`   | `config.aiarena.api_url`   | No        | `https://aiarena.net/api` |
| `AIARENA_SITE_URL`  | `config.aiarena.site_url`  | No        | `https://aiarena.net`     |

`config.json`:

- Write paths with `/` or `\\`. JSON treats a single `\` as an escape character.
- Relative paths resolve against the stream running folder, and `%VARS%` are expanded.

| Section    | What it controls                                                                                       |
| ---------- | ------------------------------------------------------------------------------------------------------ |
| `sc2`      | SC2 executable and `data_version` passed to the observer, maps folder, process names `!next` kills     |
| `observer` | Java executable, `AutoObserver.jar` path, extra args (`-w`/`-h`: SC2 window size)                    |
| `player`   | Replay temp folder, state/database files, ReplayChatRemove path, TTS language, retry delay             |
| `obs`      | OBS folder and launch args, and the stop/start stream hotkeys used by `!restart` (each sent with Ctrl) |
| `startup`  | Log folder, delays, venv folder, GitHub upload folder (`github_upload_folder`)                         |
| `music`    | Music folder, VLC locations and args                                                                   |

## StarCraft II

- **"Unable to load map"**: download a map from AI Arena and double-click it. After you log in, Battle.net downloads the dependencies it needs.
- The replays need the version set in `sc2.data_version`. If SC2 starts the latest version instead, disable that version by renaming its folder under `StarCraft II\Versions`.

## Music

The MP3s are not in the repo. Put them in the folder set in `music.folder`, by default `Music\` in the stream running folder. `Deploy.ps1` creates it empty.

## Run manually

Start two PowerShell windows in the stream running folder:

```powershell
.\venv\Scripts\Activate.ps1; python aiarena-player.py
.\venv\Scripts\Activate.ps1; python aiarena-twitchbot.py
```

Then start the music (`startup\PlayMusicLoop.ps1`) and OBS.

## Run on login

From the stream running folder, as the user the stream runs as, run once:

```powershell
powershell -ExecutionPolicy Bypass -File .\startup\InstallStartup.ps1
```

This creates two shortcuts in `shell:startup`, "AIArena Stream" (`startup\StartupRunner.ps1`) and "AIArena Music" (`startup\PlayMusicLoop.ps1`), pointing at the stream running folder. Other shortcuts there that run either script, for example from a previous install folder, are removed. Run it again whenever you move the repo.

`StartupRunner.ps1` first applies any deployed update (see below), then starts the stream. It writes logs to `startup.log_folder`.

## Deploying updates (applied on reboot)

A push to `master` never touches the running stream. The stream keeps going until the machine is rebooted.

1. **On push**: `.github/workflows/deploy.yml` checks out `master` into the **GitHub upload folder** (the runner's workspace). The job log shows its path.
2. **On startup**: before starting anything, `StartupRunner.ps1` runs `startup\UpdateFromDeploy.ps1`. It:
   - copies new and changed repo files from the GitHub upload folder into the stream running folder (robocopy, skipping `.git`)
   - overwrites repo files, so local edits to them are lost
   - leaves the gitignored files alone (`config.json`, `venv`, `autoobserver\`, `robot\`, `data.db`)
   - runs `pip install` if `requirements.txt` changed

   If nothing is new, or the GitHub upload folder is missing, it starts with the current files. The log shows what was copied.

To apply an update, push, wait for the job to go green, then reboot.

One-time setup: `startup.github_upload_folder` in the stream running folder's `config.json` must point at the GitHub upload folder. `cicd\Deploy.ps1` sets it when it creates `config.json`.

Limitation: a file deleted from the repo is not deleted from the stream running folder. Delete it by hand if it matters.

## Secrets from GitHub

The Twitch and AI Arena tokens reach the stream as environment variables, through a `.env` file.

1. In GitHub, go to Settings → Environments → `stream` and add the environment secrets `TWITCH_IRC_TOKEN`, `TWITCH_CLIENT_ID` and `AIARENA_API_TOKEN`. Paste the bare values, without quotes. Under "Deployment branches and tags", allow only `master`. The deploy job names this environment (`environment: stream`), so only it, running from `master`, gets the secrets. Don't add them as repository secrets too: those reach every workflow on every branch.
2. **On push**: the deploy workflow writes `.env` (`TWITCH_IRC_TOKEN=...` etc.) into the GitHub upload folder. It's gitignored plain text, and the values are masked in the job log. A secret that isn't set gives a warning in the job.
3. **On startup**: `UpdateFromDeploy.ps1` copies `.env` into the stream running folder with the other files.
4. **In Python**: `settings.py` loads `.env` into the environment and builds `config.twitch` / `config.aiarena` from it. A variable that is already set wins.

To check it arrived: `Get-Content .env` in the stream running folder.

To add another secret: add it to the `stream` environment in GitHub, then add it to `env:` and `$names` in the "Write .env" step of `deploy.yml`.

## Setup (`cicd\Deploy.ps1`)

Sets up the stream running folder from the GitHub upload folder. It's safe to re-run for the gitignored files: `config.json`, the venv and `data.db` are only created if missing and never overwritten. Repo files are always overwritten from the GitHub upload folder. After setup, updates arrive on reboot (see [Deploying updates](#deploying-updates-applied-on-reboot)).

1. **Push** and wait for the deploy job to go green. The GitHub upload folder now has the code; the job log shows its path.
2. **Run** from the GitHub upload folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File "<github upload folder>\cicd\Deploy.ps1"
   ```

   It:
   - creates the stream running folder `Desktop\aiarena-stream` (pass `-StreamFolder` to use another one)
   - copies the repo files into it
   - creates `config.json` from `config.example.json` if it doesn't exist, with `startup.github_upload_folder` already set
   - warns if `.env` is missing (the deploy job writes it from the GitHub secrets)
   - creates the venv, `data.db` and empty `autoobserver\`, `robot\` and `Music\` folders if they don't exist
   - creates the startup shortcuts

   At the end it lists warnings and next steps.
3. **Check the paths** in `config.json`. The tokens come from the GitHub secrets (see [Secrets from GitHub](#secrets-from-github)), so add those before pushing.
4. **Fill `autoobserver\` and `robot\`.** The script creates them empty, because their contents aren't in git. Copy `AutoObserver.jar` + `lib\` into `autoobserver\`, and the robot overlay files into `robot\`.
5. **Reboot.** The stream starts from the stream running folder. Check the newest log in `startup.log_folder`.

From then on: push → the deploy job updates the GitHub upload folder → the next reboot applies it.

## Folder layout

Inside the stream running folder. "In git? No" means the folder exists only in the stream running folder, never in the GitHub upload folder.

| Folder          | In git? | Contents                                                         |
| ------------------- | -------------------------- | --------- | ------------------------- |
| `autoobserver/` | No      | `AutoObserver.jar` + `lib/`. Copy in by hand once.               |
| `robot/`        | No      | Robot scene for an OBS browser source. Copy in by hand once.     |
| `Music/`        | No      | Background music MP3s. Copy in by hand once.                     |
| `startup/`      | Yes     | Startup scripts (run at logon), `InstallStartup.ps1`.            |
| `cicd/`         | Yes     | `Deploy.ps1`: sets up the stream running folder.                 |
| `wallpapers/`   | Yes     | Desktop wallpapers.                                              |

> Don't keep your own files in `temp/`. The player clears it before every match and uses it for downloaded replays.
