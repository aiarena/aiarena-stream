"""Loads config.json (see config.example.json) for all stream scripts.

Values are exposed as attributes, e.g. ``config.twitch.nick``.
Set AIARENA_STREAM_CONFIG to use a config file other than <stream running folder>/config.json.

Also loads <stream running folder>/.env (KEY=value lines, written by the deploy
workflow from GitHub secrets) into os.environ. Variables already set win.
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


def resolve_path(path: str) -> str:
    """Expands %VARS% / $VARS and makes relative paths relative to the stream running folder."""
    path = os.path.expandvars(path)
    if not os.path.isabs(path):
        path = os.path.join(ROOT, path)
    return os.path.normpath(path)
