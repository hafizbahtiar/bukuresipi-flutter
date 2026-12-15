import unittest

from sample_memory import samples


class ProbeTest(unittest.TestCase):
    def setUp(self):
        phases = ["baseline"]
        for i in range(1, 6):
            phases.extend([f"map_{i}", f"after_map_{i}", f"web_{i}", f"after_web_{i}"])
        phases.extend(["cache_full", "home_5s", "home_30s"])
        paused = {"home_5s": 5012, "home_30s": 30020}
        self.lines = [
            f"BR_PROBE {p} anonKiB=100 swapKiB=20 totalKiB=120 "
            + ("entries=12 flutterBytes=8388608" if p == "cache_full" else "entries=0 flutterBytes=0")
            + f" pausedMs={paused.get(p, 0)}"
            for p in phases
        ]
        self.lines.insert(-2, "BR_PROBE ready")

    def test_complete(self):
        self.assertEqual(len(samples(self.lines)), 24)

    def test_rejects_partial_and_merged_runs(self):
        for lines in (self.lines[:-1], self.lines * 2):
            with self.assertRaises(ValueError):
                samples(lines)

    def test_rejects_malformed_or_truncated_samples(self):
        for bad in (
            "BR_PROBE map_1 anonKiB=1",  # truncated duplicate of a phase
            "BR_PROBE map_1 anonKiB=abc swapKiB=0 totalKiB=0 entries=0 flutterBytes=0 pausedMs=0",
            self.lines[1] + "9x",
        ):
            lines = self.lines.copy()
            lines.insert(2, bad)
            with self.assertRaises(ValueError):
                samples(lines)

    def test_ignores_logcat_prefix_and_other_lines(self):
        lines = ["I/flutter (123): " + line for line in self.lines] + ["unrelated"]
        self.assertEqual(len(samples(lines)), 24)

    def test_rejects_bad_totals_underfilled_or_retained_cache(self):
        for phase, old, new in [
            ("baseline", "totalKiB=120", "totalKiB=100"),
            ("cache_full", "entries=12", "entries=10"),
            ("cache_full", "flutterBytes=8388608", "flutterBytes=0"),
            ("home_5s", "entries=0", "entries=1"),
            ("home_30s", "flutterBytes=0", "flutterBytes=1048576"),
            ("home_30s", "pausedMs=30020", "pausedMs=95000"),  # frozen in the background
            ("home_5s", "pausedMs=5012", "pausedMs=3000"),
            ("map_1", "pausedMs=0", "pausedMs=12"),
        ]:
            lines = self.lines.copy()
            index = next(i for i, line in enumerate(lines) if line.startswith(f"BR_PROBE {phase} "))
            lines[index] = lines[index].replace(old, new)
            self.assertNotEqual(lines[index], self.lines[index])
            with self.assertRaises(ValueError):
                samples(lines)


if __name__ == "__main__":
    unittest.main()
