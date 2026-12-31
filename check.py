import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def check(folder, *arguments):
    result = subprocess.run(
        [os.environ.get("GODOT", "godot"), "--headless", "--path", str(folder), *arguments],
        env=dict(os.environ, APPDATA=str(folder), XDG_DATA_HOME=str(folder)),
        timeout=60, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace",
    )
    print(result.stdout)
    if result.returncode or "ERROR:" in result.stdout:
        sys.exit(result.returncode or 1)


def main():
    source = Path(__file__).parent / "game"
    names = ("chat_filter", "rutube_chat", "youtube_chat")
    with tempfile.TemporaryDirectory(prefix="oborbot-verify-scene-") as directory:
        folder = Path(directory)
        (folder / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="' + folder.name + '"\n'
        )
        for name in names:
            for path in (Path("scripts", name + ".gd"), Path("tests", "test_" + name + ".gd")):
                (folder / path.parent).mkdir(exist_ok=True)
                shutil.copyfile(source / path, folder / path)
        check(folder, "--import")
        for name in names:
            check(folder, "--script", f"res://tests/test_{name}.gd")


if __name__ == "__main__":
    main()
