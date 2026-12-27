import contextlib
import importlib.machinery
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

path = str(Path(__file__).resolve().parent.parent / "omamark")
loader = importlib.machinery.SourceFileLoader("omamark", path)
spec = importlib.util.spec_from_loader("omamark", loader)
om = importlib.util.module_from_spec(spec)
loader.exec_module(om)


class Test(unittest.TestCase):
    def test_7z(self):
        self.assertEqual(om.parse_7z("Avr:   100  5000  5000\nTot:             100   5100   5200\n"), 5200)
        with self.assertRaises(om.Skip):
            om.parse_7z("nothing")

    def test_devices(self):
        text = ("Available devices:\n  Vulkan0: AMD Radeon 780M Graphics (RADV PHOENIX) (8142 MiB, 6597 MiB free)\n"
                "  Vulkan1: llvmpipe (LLVM 20) (8188 MiB, 7855 MiB free)\n")
        self.assertEqual(om.parse_devices(text), [("Vulkan0", "AMD Radeon 780M Graphics (RADV PHOENIX)")])

    def test_score(self):
        keys = [k for k, m in om.METRICS.items() if m[0] == "inference"]
        ref = {"suite": om.SUITE, "metrics": {k: {"value": 10} for k in keys}}
        mine = {k: {"value": 20} for k in keys}
        self.assertAlmostEqual(om.score(mine, ref, "inference"), 200)
        self.assertIsNone(om.score({}, ref, "inference"))
        self.assertIsNone(om.score(mine, None, "inference"))
        self.assertIsNone(om.score(mine, dict(ref, suite=0), "inference"))

    def test_best_device_needs_all_metrics(self):
        full = {"name": "a", "runs": {"x": [1], "y": [1]}}
        part = {"name": "b", "runs": {"x": [99]}}
        self.assertEqual(om.best_device([part, full])["name"], "a")

    def test_summary(self):
        s = om.summarize([90, 100, 110])
        self.assertEqual((s["value"], s["spread"]), (100, 0.2))

    def test_glmark(self):
        out = ("    GL_RENDERER:    AMD Radeon 780M Graphics (radeonsi, phoenix)\n    Surface Size:   1920x1080 windowed\n"
               "[terrain] duration=3: FPS: 100 FrameTime: 6 ms\n[refract] duration=2: FPS: 400 FrameTime: 3 ms\n")
        name, fps = om.parse_glmark(out)
        self.assertEqual(name, "AMD Radeon 780M Graphics")
        self.assertAlmostEqual(fps, 200)
        with self.assertRaises(om.Skip):  # the compositor changed the size
            om.parse_glmark(out.replace("1920x1080", "800x600"))

    def test_c_source_is_the_same_everywhere(self):
        self.assertEqual(om.c_source(3), om.c_source(3))
        self.assertNotEqual(om.c_source(3), om.c_source(4))

    def test_power_and_battery(self):
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(om, "SYS", Path(tmp)), \
                mock.patch.object(om, "capture", side_effect=om.Skip("none")):
            self.assertTrue(om.power_state()["on_mains"])  # a desktop
            bat, ac = Path(tmp, "class/power_supply/BAT1"), Path(tmp, "class/power_supply/AC")
            bat.mkdir(parents=True), ac.mkdir()
            for name, text in {"type": "Battery", "current_now": "-2000000", "voltage_now": "15000000",
                               "charge_full": "4000000"}.items():
                (bat / name).write_text(text)
            (ac / "type").write_text("Mains"), (ac / "online").write_text("1")
            self.assertTrue(om.power_state()["on_mains"])
            with self.assertRaises(om.Skip):
                om.bench_battery(1, 0)
            (ac / "online").write_text("0")
            self.assertFalse(om.power_state()["on_mains"])
            self.assertEqual((om.battery_watts(bat), om.battery_wh(bat)), (30, 60))
            with mock.patch.object(om, "rate_cpu", return_value=5.0):
                self.assertEqual(om.bench_battery(1, 0)["runs"], {"battery_idle": [2], "battery_cpu": [5.0]})
            with mock.patch.object(om, "cpu_busy", return_value=0), \
                    mock.patch.object(om, "gpu_busy", return_value=0):
                self.assertEqual(om.preflight(["basics"])[1], ["battery"])
                self.assertEqual(om.preflight(["battery"])[1], [])
                om.gpu_busy.return_value = 93
                self.assertEqual(om.preflight(["battery"])[1], ["gpu:93"])

    def test_one_hiccup_leaves_endurance_steady(self):
        self.assertEqual(om.last_third([200] * 18 + [100, 100, 100, 100, 50, 100, 100, 100, 100]), [100, 100, 100])
        self.assertEqual(om.last_third([3, 2, 1]), [3, 2, 1])

    def test_reference_covers_everything_but_the_battery(self):
        ref = om.reference()
        self.assertEqual((ref["suite"], ref["problems"]), (om.SUITE, []))
        self.assertEqual(set(ref["metrics"]), {k for k, m in om.METRICS.items() if m[0] != "battery"})
        self.assertAlmostEqual(om.score(ref["metrics"], ref, "basics"), 100)

    def test_pci_name(self):
        with tempfile.NamedTemporaryFile("w") as f:
            f.write("1000  Other\n\t1900  Wrong\n1002  AMD/ATI\n\t1900  HawkPoint1\n\t747e  Navi 32 [Radeon RX 7800 XT]\n")
            f.flush()
            self.assertEqual(om.pci_name("0x1002", "0x747e", f.name), "AMD Radeon RX 7800 XT")
            self.assertEqual(om.pci_name("0x1002", "0x1900", f.name), "AMD HawkPoint1")
            self.assertEqual(om.pci_name("0x8086", "0x1900", f.name), "Intel 0x1900")

    def test_import_and_status(self):
        result = {"omamark": "x", "suite": om.SUITE, "date": "2026-01-02T03:04:05", "problems": ["battery"],
                  "machine": {"model": "../../Evil PC", "cpu": "c", "gpus": []}, "profiles": {"coding": {}},
                  "metrics": {"compile": {"value": 5, "spread": 0, "runs": [5]}, "future": {"value": 1, "spread": 0}}}
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(om, "RESULTS", Path(tmp, "r")):
            file = Path(tmp, "in.json")
            file.write_text(json.dumps(result))
            with contextlib.redirect_stdout(io.StringIO()) as out:
                om.cmd_import(mock.Mock(files=[str(file)]))
            name = out.getvalue().strip()
            self.assertNotIn("/", name)
            got = om.describe(om.load(name), name, None)
            self.assertTrue(got["imported"])
            self.assertEqual(list(got["metrics"]), ["compile"])
            file.write_text("{}")
            with self.assertRaises(SystemExit):
                om.load(file)


if __name__ == "__main__":
    unittest.main()
