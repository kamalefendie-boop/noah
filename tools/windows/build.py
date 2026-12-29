"""Сборка Windows из отслеживаемых игровых файлов. Запускать из рабочей копии."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import uuid

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
VERSION = "4.7.2.stable"
PRESET = "Windows Desktop"
GROUND = "docs/art/ground/ground_layout.json"
DEV_DIRS = {"addons", "docs", "tests", "tests_perf", "tools"}
DEV_FILES = ("scenes/exploration/preview.", "scenes/levels/live_camp.", "pigment81/live_camp.",
             "engraving/bake_", "scenes/levels/forest/bake.", "scenes/levels/forest/capture.",
             "scenes/levels/forest/generate.", "scenes/portrait_parts/audit.",
             "scenes/portrait_parts/bake.", "scenes/portrait_parts/preview.")


def game_file(name):
    if name in ("project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import", GROUND):
        return True
    folder, slash, _ = name.partition("/")
    if not slash or folder in DEV_DIRS or name.startswith((".", *DEV_FILES)):
        return False
    if folder == "data":
        return name.endswith((".json", ".dialogue"))
    return not name.endswith((".md", ".gitkeep", ".dialogue.import"))


def stage(project):
    # Без редакторских плагинов и .dialogue.import диалоги останутся текстом.
    # Новые игровые папки (звук, эффекты, погода и др.) попадают в пакет автоматически.
    files = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode("utf-8").split("\0")
    ignored = tuple(name.removesuffix(".gdignore") for name in files if name.endswith("/.gdignore"))
    manifest = {}
    for name in filter(None, files):
        if not game_file(name) or (name != GROUND and name.startswith(ignored)):
            continue
        src = ROOT / name
        if src.is_symlink() or not src.resolve().is_relative_to(ROOT):
            raise ValueError("Недопустимая ссылка в ресурсах")
        if src.suffix in (".json", ".dialogue"):
            manifest["res://" + name] = hashlib.sha256(src.read_bytes()).hexdigest()
        if src.suffix == ".glb" and src.stat().st_size < 1024:
            if src.read_bytes().startswith(b"version https://git-lfs.github.com/spec/"):
                raise ValueError(f"Вместо модели {name} получен указатель. Нужен git lfs pull")
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dest)
    if "res://" + GROUND not in manifest:
        raise ValueError("Нет игровой разметки земли " + GROUND)
    shutil.copyfile(HERE / "export_presets.cfg", project / "export_presets.cfg")
    return manifest


def import_game(project, editor, log):
    # Это только временная копия. Редактор читает список плагинов до override.cfg.
    # В Godot 4.7.2 при регистрации игровых автозагрузок в редакторе до экспорта
    # возникает «Parameter "method" is null». Подключаем их в самой игре через
    # обязательный override.cfg, сохраняя имена, пути и порядок из project.godot.
    config = project / "project.godot"
    source = config.read_text(encoding="utf-8")
    settings = re.sub(r"(?ms)^\[editor_plugins\].*?(?=^\[|\Z)", "", source)
    autoload = re.search(r"(?ms)^\[autoload\].*?(?=^\[|\Z)", settings)
    if not autoload:
        raise ValueError("В project.godot нет автозагрузок")
    # На чистой машине бинаризация .tscn заново загружает скрипты без автозагрузок.
    # Сцены и .tres оставляем текстовыми, скрипты упаковываются как раньше.
    resources = settings[:autoload.start()] + settings[autoload.end():]
    resources += "\n[editor]\nexport/convert_text_resources_to_binary=false\n"
    config.write_text(resources, encoding="utf-8")
    run(editor, project, log, "--recovery-mode", "--import")
    return autoload.group()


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
        autoload = import_game(project, editor, log_dir / "import.log")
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
                            f'config/custom_user_dir_name="{profile}"\n\n' + autoload, encoding="utf-8")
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
        user = Path(os.environ["APPDATA"]) / profile
        saves = [user / name for name in ("save.json", "painted_camp_save.json", "draft.json")]
        if any(path.exists() for path in saves):
            raise RuntimeError("Проверка пакета затронула сохранения профиля")
        run(exe, package, log_dir / "start.log", "--quit-after", "60")
        if any(path.exists() for path in saves):
            raise RuntimeError("Главное меню создало сохранение без выбора игрока")
        run(exe, package, log_dir / "draft.log", "--quit-after", "60", "--", "--draft")
        if not saves[2].is_file() or saves[2].stat().st_size == 0 or any(path.exists() for path in saves[:2]):
            raise RuntimeError("Проба должна сохранить игру только в draft.json")
        sessions = list((user / "session_logs").glob("session_*.jsonl"))
        if len(sessions) != 1:
            raise RuntimeError("Ожидался один журнал запуска EXE в отдельном профиле")
        with sessions[0].open(encoding="utf-8") as log:
            first = json.loads(log.readline())
        if first.get("kind") != "session_start" or first.get("build") != build_id:
            raise RuntimeError("Версия в журнале запуска EXE не совпадает со сборкой")
        print("Версия в журнале", build_id, flush=True)
        override.write_text(override.read_text(encoding="utf-8").replace(profile, "NoahWindowsTest"),
                            encoding="utf-8")
        (package / "play_srok.bat").write_bytes(
            b'@echo off\r\ncd /d "%~dp0"\r\nstart "" "%~dp0Noah.exe" -- --draft\r\n')
        shutil.copytree(package, target)
    print("Сборка", target)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", type=Path, help="Новая папка вне проекта")
    parser.add_argument("--godot", default="godot_console")
    options = parser.parse_args()
    build(options.target.resolve(), options.godot)
