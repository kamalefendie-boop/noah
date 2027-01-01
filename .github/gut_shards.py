"""Формирует два списка файлов для обычного набора GUT."""

import argparse
from pathlib import Path


# Длительность тяжёлых файлов по Actions 53034999269. Для десяти новых
# прохождений закладываем запас: на 53161045798 они не уложились в оставшиеся
# 496 с после погони и обычных путей. Оценка влияет только на распределение.
SLOW_TEST_SECONDS = {
    "test_srok_paths.gd": 630,
    "test_demo_arc.gd": 308,
    "test_srok.gd": 225,
    "test_srok_chase.gd": 164,
    "test_paths.gd": 88,
    "test_smudge.gd": 44,
    "test_grey_fill.gd": 42,
    "test_paint_probe.gd": 39,
    "test_variants.gd": 37,
    "test_combat_show.gd": 32,
    "test_audit_fixes.gd": 29,
    "test_footing.gd": 27,
    "test_troubles.gd": 25,
    "test_audit_two.gd": 25,
    "test_passive.gd": 23,
    "test_sleep_before_crisis.gd": 19,
    "test_second_half.gd": 19,
    "test_arena.gd": 19,
    "test_loop.gd": 19,
    "test_live_camp.gd": 18,
    "test_srok_troubles.gd": 17,
    "test_grey_prologue.gd": 16,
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
