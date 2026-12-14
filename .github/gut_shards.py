"""Формирует два списка файлов для обычного набора GUT."""

import argparse
from pathlib import Path


# Длительность самых тяжёлых файлов по прогону Actions 49184566940.
SLOW_TEST_SECONDS = {
    "test_demo_arc.gd": 64,
    "test_paths.gd": 38,
    "test_scene.gd": 34,
    "test_audit_fable_12_11.gd": 23,
    "test_variants.gd": 22,
    "test_audit_fixes.gd": 19,
    "test_loop.gd": 17,
    "test_development.gd": 14,
    "test_speed_fixes.gd": 14,
    "test_death_show.gd": 13,
    "test_passive.gd": 12,
    "test_noah_model.gd": 10,
}
DEFAULT_TEST_SECONDS = 2


def split_tests(directory: Path) -> tuple[list[str], list[str]]:
    tests = [
        path.name
        for path in directory.iterdir()
        if path.is_file() and path.name.startswith("test_") and path.suffix == ".gd"
    ]
    if len(tests) < 2:
        raise ValueError("Для двух групп GUT нужно хотя бы два файла тестов.")

    # Сначала раскладываем долгие тесты, чтобы группы завершались примерно одновременно.
    tests.sort(key=lambda name: (-SLOW_TEST_SECONDS.get(name, DEFAULT_TEST_SECONDS), name))
    groups: tuple[list[str], list[str]] = ([], [])
    totals = [0, 0]
    for name in tests:
        index = 0 if totals[0] <= totals[1] else 1
        groups[index].append(name)
        totals[index] += SLOW_TEST_SECONDS.get(name, DEFAULT_TEST_SECONDS)

    for group in groups:
        group.sort()
    return groups


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group", type=int, choices=(1, 2))
    args = parser.parse_args()
    group = split_tests(Path("tests"))[args.group - 1]
    print(",".join(f"res://tests/{name}" for name in group))
