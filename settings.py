"""Loads config.json (see config.example.json) for all stream scripts.

Values are exposed as attributes, e.g. ``config.sc2.maps_folder``.
Set AIARENA_STREAM_CONFIG to use a config file other than <stream running folder>/config.json.

Also loads <stream running folder>/.env (KEY=value lines, see .env.example; on the
stream machine the deploy workflow writes it from GitHub secrets) into os.environ.
Variables already set win. The twitch and aiarena sections come from there, as
``config.twitch`` and ``config.aiarena``.
"""
import json
import os
from types import SimpleNamespace

ROOT = os.path.dirname(os.path.abspath(__file__))


def _load_env(path: str) -> None:
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8-sig") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            os.environ.setdefault(key.strip(), value.strip())


_load_env(os.path.join(ROOT, ".env"))
CONFIG_FILE = os.environ.get("AIARENA_STREAM_CONFIG", os.path.join(ROOT, "config.json"))

if not os.path.exists(CONFIG_FILE):
    raise SystemExit(f"Config file not found: {CONFIG_FILE}\n"
                     f"Copy config.example.json to config.json and fill it in.")

with open(CONFIG_FILE, encoding="utf-8") as f:
    config = json.load(f, object_hook=lambda d: SimpleNamespace(**d))


class _EnvSection(SimpleNamespace):
    """Settings read from environment variables. A missing required one fails on first use,
    so e.g. the player still starts without the Twitch tokens."""

    def __init__(self, **fields):
        # fields: attribute -> (environment variable, default or None if required)
        self._names = {attr: env for attr, (env, _) in fields.items()}
        super().__init__(**{attr: os.environ.get(env) or default
                            for attr, (env, default) in fields.items()
                            if os.environ.get(env) or default is not None})

    def __getattr__(self, attr):
        if attr in self.__dict__.get("_names", {}):
            raise SystemExit(f"{self._names[attr]} is not set. Put it in "
                             f"{os.path.join(ROOT, '.env')} (see .env.example).")
        raise AttributeError(attr)


config.twitch = _EnvSection(
    irc_token=("TWITCH_IRC_TOKEN", None),
    client_id=("TWITCH_CLIENT_ID", None),
    nick=("TWITCH_NICK", "aiarenastream"),
    channel=("TWITCH_CHANNEL", "#aiarenastream"),
    prefix=("TWITCH_PREFIX", "!"),
)
config.aiarena = _EnvSection(
    api_token=("AIARENA_API_TOKEN", None),
    api_url=("AIARENA_API_URL", "https://aiarena.net/api"),
    site_url=("AIARENA_SITE_URL", "https://aiarena.net"),
)


def resolve_path(path: str) -> str:
    """Expands %VARS% / $VARS and makes relative paths relative to the stream running folder."""
    path = os.path.expandvars(path)
    if not os.path.isabs(path):
        path = os.path.join(ROOT, path)
    return os.path.normpath(path)
