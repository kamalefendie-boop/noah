from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, main

from gut_shards import split_tests


class GutShardsTest(TestCase):
    def test_both_groups_cover_the_same_catalog_as_the_full_run(self) -> None:
        directory = Path(__file__).resolve().parents[1] / "tests"
        original = [path.name for path in directory.glob("test_*.gd") if path.is_file()]
        first, second = split_tests(directory)
        self.assertTrue(first)
        self.assertTrue(second)
        self.assertCountEqual(first + second, original)

    def test_new_test_is_included_and_helpers_remain_outside_the_groups(self) -> None:
        with TemporaryDirectory() as temporary:
            directory = Path(temporary)
            for name in ("test_a.gd", "test_b.gd", "test_new.gd", "kit.gd", "test_a.gd.uid"):
                (directory / name).touch()
            nested = directory / "nested"
            nested.mkdir()
            (nested / "test_nested.gd").touch()
            first, second = split_tests(directory)
            self.assertCountEqual(first + second, ["test_a.gd", "test_b.gd", "test_new.gd"])


if __name__ == "__main__":
    main()
