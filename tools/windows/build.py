"""Сборка Windows из отслеживаемых игровых файлов. Запускать из рабочей копии."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
VERSION = "4.7.2.stable"
PRESET = "Windows Desktop"


def stage(project):
    # Без редакторских плагинов и .dialogue.import диалоги останутся текстом.
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "project.godot", "icon.svg", "icon.svg.import",
         "art", "assets", "core", "data", "scenes", "shaders"], cwd=ROOT
    ).decode("utf-8").split("\0")
    manifest = {}
    for name in filter(None, files):
        if name.startswith(("scenes/proto/", "scenes/exploration/preview.", "art/proto/")):
            continue
        src = ROOT / name
        if name.startswith("data/"):
            if src.suffix not in (".json", ".dialogue"):
                continue
            manifest["res://" + name] = hashlib.sha256(src.read_bytes()).hexdigest()
        if src.is_symlink() or not src.resolve().is_relative_to(ROOT):
            raise ValueError("Недопустимая ссылка в ресурсах")
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dest)
    shutil.copyfile(HERE / "export_presets.cfg", project / "export_presets.cfg")
    (project / "override.cfg").write_text(
        "[editor_plugins]\nenabled=PackedStringArray()\n", encoding="utf-8")
    return manifest


def run(exe, folder, log, *args):
    engine_log = log.with_suffix(".engine.log")
    with log.open("wb") as out:
        result = subprocess.run([str(exe), "--headless", "--log-file", str(engine_log), *args], cwd=folder,
                                stdout=out, stderr=subprocess.STDOUT, timeout=900)
    output = log.read_text(encoding="utf-8", errors="replace")
    if engine_log.exists():
        output += engine_log.read_text(encoding="utf-8", errors="replace")
    if result.returncode or any(word in output for word in ("ERROR:", "Parse Error", "SCRIPT ERROR")):
        raise RuntimeError(f"Ошибка Godot. Подробности в {log}")


def build(target, editor):
    if target.exists() or target.is_relative_to(ROOT):
        raise ValueError("Укажите новую папку вне проекта")
    version = subprocess.check_output([editor, "--version"], text=True).strip()
    if not version.startswith(VERSION + "."):
        raise ValueError("Требуется Godot " + VERSION)
    build_id = subprocess.check_output(
        ["git", "describe", "--always", "--dirty", "--abbrev=12", "--exclude", "*"],
        cwd=ROOT, text=True).strip()
    target.parent.mkdir(parents=True, exist_ok=True)
    log_dir = Path(tempfile.mkdtemp(prefix="noah-windows-logs-"))
    print("Журналы", log_dir, flush=True)
    with tempfile.TemporaryDirectory(prefix="noah-windows-") as temp:
        project = Path(temp) / "project"
        package = Path(temp) / "game"
        package.mkdir()
        manifest = stage(project)
        run(editor, project, log_dir / "import.log", "--recovery-mode", "--import")
        exe = package / "Noah.exe"
        run(editor, project, log_dir / "export.log",
            "--recovery-mode", "--export-release", PRESET, str(exe))
        if not exe.is_file() or not exe.with_suffix(".pck").is_file():
            raise RuntimeError("Нет исполняемого файла или пакета")
        # Исключаем доступ к исходникам при проверке экспортированной игры.
        profile = "NoahSmoke-" + uuid.uuid4().hex
        override = package / "override.cfg"
        override.write_text('[application]\nconfig/use_custom_user_dir=true\n'
                            f'config/version="{build_id}"\n'
                            f'config/custom_user_dir_name="{profile}"\n', encoding="utf-8")
        hashes = Path(temp) / "files.json"
        hashes.write_text(json.dumps(manifest), encoding="utf-8")
        report = Path(temp) / "result.txt"
        # Релизный шаблон запускает штатную сцену даже при --script.
        # Проверяем содержимое именно выпущенного PCK консольным движком той же версии.
        run(editor, package, log_dir / "check.log", "--main-pack", str(exe.with_suffix(".pck")),
            "--script", str(HERE / "check.gd"),
            "--", profile, str(hashes), str(report))
        if not report.is_file() or not report.read_text().startswith("OK "):
            raise RuntimeError("Проверка пакета не завершена")
        print(report.read_text(), flush=True)
        save = Path(os.environ["APPDATA"]) / profile / "save.json"
        if save.exists():
            raise RuntimeError("Проверка пакета затронула основное сохранение профиля")
        run(exe, package, log_dir / "start.log", "--quit-after", "60")
        if not save.is_file() or save.stat().st_size == 0:
            raise RuntimeError("После запуска EXE не найдено сохранение в отдельном профиле")
        sessions = list((save.parent / "session_logs").glob("session_*.jsonl"))
        if len(sessions) != 1:
            raise RuntimeError("Ожидался один журнал запуска EXE в отдельном профиле")
        with sessions[0].open(encoding="utf-8") as log:
            first = json.loads(log.readline())
        if first.get("kind") != "session_start" or first.get("build") != build_id:
            raise RuntimeError("Версия в журнале запуска EXE не совпадает со сборкой")
        print("Версия в журнале", build_id, flush=True)
        override.write_text(override.read_text(encoding="utf-8").replace(profile, "NoahWindowsTest"),
                            encoding="utf-8")
        shutil.copytree(package, target)
    print("Сборка", target)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", type=Path, help="Новая папка вне проекта")
    parser.add_argument("--godot", default="godot_console")
    options = parser.parse_args()
    build(options.target.resolve(), options.godot)
