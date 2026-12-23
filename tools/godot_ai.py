# /// script
# requires-python = ">=3.11,<3.15"
# dependencies = ["godot-ai==4.6.2"]
# ///
"""Steuert das laufende Spiel über godot-ai (github.com/hi-godot/godot-ai, MIT), für Agenten unter Linux.

  uv run tools/godot_ai.py start [--spiel="--zustand=klein --fahrt"]
  uv run tools/godot_ai.py ruf project_run
  uv run tools/godot_ai.py ruf editor_screenshot '{"source":"game"}' --bild=/tmp/bild.png
  uv run tools/godot_ai.py ruf logs_read '{"source":"game"}'
  uv run tools/godot_ai.py werkzeuge [NAME]
  uv run tools/godot_ai.py stop

Der Editor läuft in einer Kopie unter ~/.cache/wound-up-godot-ai, weil sich das Addon in project.godot
einträgt. Quelltext immer im Repo ändern: Vor project_run gleicht das Skript die Kopie ab, was der
Editor in der Kopie ändert, geht dabei verloren. Neues class_name oder project.godot: neu starten.
"""
import asyncio
import base64
import hashlib
import json
import os
import shutil
import signal
import subprocess
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
HOME = Path.home() / ".cache" / "wound-up-godot-ai"
COPY = HOME / "projekt"
LOG = HOME / "editor.log"
PORT, WS_PORT = "8642", "9500"
GODOT = "Godot_v4.8-stable_linux.x86_64"
GODOT_ZIP = (f"https://github.com/godotengine/godot-builds/releases/download/4.8-stable/{GODOT}.zip", "sha512",
    "3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b")
ADDON_ZIP = ("https://github.com/hi-godot/godot-ai/releases/download/v4.6.2/godot-ai-v4-plugin.zip", "sha256",
    "3b47ea425873a76de25b67d1920913290d5ac59dafdf6a3f84046e53d436b9b3")
# godot-ai meldet sonst Nutzungsdaten an seine Entwickler.
MARK = "WOUND_UP_GODOT_AI=1"
ENV = dict(os.environ, WOUND_UP_GODOT_AI="1", GODOT_AI_DISABLE_TELEMETRY="true", DISABLE_TELEMETRY="true")


def fetch(source: tuple[str, str, str], target: Path) -> None:
    """Lädt und entpackt ein geprüftes Archiv, wenn es noch nicht da ist."""
    if target.exists():
        return
    url, method, expected = source
    print("Lade", url)
    data = urllib.request.urlopen(url).read()
    if hashlib.new(method, data).hexdigest() != expected:
        sys.exit(f"Prüfsumme stimmt nicht: {url}")
    part = target.with_name(target.name + ".teil")
    shutil.rmtree(part, ignore_errors=True)
    archive = HOME / "laden.zip"
    archive.write_bytes(data)
    with zipfile.ZipFile(archive) as packed:
        packed.extractall(part)
    archive.unlink()
    part.rename(target)


def sync() -> None:
    """Bringt die Kopie auf den Stand des Repos, ohne project.godot und das Addon anzufassen."""
    listed = subprocess.run(["git", "-C", str(REPO), "ls-files", "-coz", "--exclude-standard"], check=True, capture_output=True)
    wanted = {name for name in listed.stdout.decode().split("\0") if name and (REPO / name).is_file()}
    wanted.discard("project.godot")
    for name in wanted:
        source, target = REPO / name, COPY / name
        if not target.exists() or target.read_bytes() != source.read_bytes():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
    known = HOME / "dateien.json"
    if known.exists():
        for name in set(json.loads(known.read_text())) - wanted:
            (COPY / name).unlink(missing_ok=True)
    known.write_text(json.dumps(sorted(wanted)))


def running() -> list[int]:
    """Editor, Spiel und Server, erkannt an der Marke in ihrer Umgebung. Der Server überlebt sonst den Editor."""
    found: list[int] = []
    for entry in Path("/proc").iterdir():
        try:
            if entry.name.isdigit() and MARK.encode() in (entry / "environ").read_bytes().split(b"\0"):
                found.append(int(entry.name))
        except OSError:
            pass
    return found


def stop() -> None:
    for sign in (signal.SIGTERM, signal.SIGKILL):
        for pid in running():
            try:
                os.kill(pid, sign)
            except ProcessLookupError:
                pass
        for _ in range(50):
            if not running():
                return
            time.sleep(0.1)


def start(game_args: str) -> None:
    stop()
    HOME.mkdir(parents=True, exist_ok=True)
    fetch(GODOT_ZIP, HOME / "godot-4.8")
    fetch(ADDON_ZIP, HOME / "addon-4.6.2")
    godot = HOME / "godot-4.8" / GODOT
    godot.chmod(0o755)
    sync()
    if not (COPY / "addons").exists():
        shutil.copytree(HOME / "addon-4.6.2" / "addons", COPY / "addons")
    settings = (REPO / "project.godot").read_text()
    if "[editor_plugins]" in settings or "[editor]" in settings:
        sys.exit("project.godot hat schon einen Editor-Abschnitt, bitte tools/godot_ai.py anpassen")
    settings += '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/godot_ai/plugin.cfg")\n'
    if game_args:
        settings += f"\n[editor]\n\nrun/main_run_args={json.dumps('-- ' + game_args)}\n"
    (COPY / "project.godot").write_text(settings)
    subprocess.run([godot, "--headless", "--path", COPY, "--import"], env=ENV, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    with LOG.open("w") as log:
        editor = subprocess.Popen(["xvfb-run", "-a", godot, "--editor", "--path", COPY, "--rendering-method", "gl_compatibility"],
            env=ENV, stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)
    for _ in range(120):
        if "MCP | authenticated" in LOG.read_text(errors="replace"):
            print("Editor läuft, godot-ai ist verbunden.")
            return
        if editor.poll() is not None:
            break
        time.sleep(1)
    stop()
    sys.exit(f"Editor kam nicht hoch, siehe {LOG}")


async def talk(tool: str, arguments: dict, picture: str) -> bool:
    """Ruft ein Werkzeug auf, ohne Namen listet es alle. Falsch, wenn es einen Fehler meldet."""
    from fastmcp import Client
    from fastmcp.client.transports import StdioTransport

    bridge = StdioTransport(sys.executable, ["-m", "godot_ai", "attach", "--port", PORT, "--ws-port", WS_PORT, "--disable-telemetry"],
        env=ENV, log_file=HOME / "bruecke.log")
    async with Client(bridge) as client:
        if not tool:
            for entry in await client.list_tools():
                if not arguments or entry.name == arguments["name"]:
                    print(entry.name, "-", entry.description if arguments else (entry.description or "").split("\n")[0])
                    if arguments:
                        print(json.dumps(entry.model_dump(by_alias=True)["inputSchema"], ensure_ascii=False))
            return True
        answer = await client.call_tool(tool, arguments, raise_on_error=False)
        for part in answer.content:
            if part.type == "image":
                Path(picture).write_bytes(base64.b64decode(part.data))
                print("Bild:", picture)
            else:
                print(getattr(part, "text", part))
        return not answer.is_error


def main() -> None:
    options = dict(word[2:].split("=", 1) for word in sys.argv[1:] if word.startswith("--") and "=" in word)
    words = [word for word in sys.argv[1:] if not word.startswith("--")]
    command = words[0] if words else ""
    if command == "start":
        start(options.get("spiel", ""))
    elif command == "stop":
        stop()
    elif command in ("ruf", "werkzeuge"):
        if not running():
            sys.exit("Es läuft kein Editor, zuerst: uv run tools/godot_ai.py start")
        if command == "werkzeuge":
            asyncio.run(talk("", {"name": words[1]} if len(words) > 1 else {}, ""))
        elif len(words) < 2:
            sys.exit(__doc__)
        else:
            if words[1] == "project_run":
                sync()
            arguments = json.loads(words[2]) if len(words) > 2 else {}
            if not asyncio.run(talk(words[1], arguments, options.get("bild", str(HOME / "bild.png")))):
                sys.exit(1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
