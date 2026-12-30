import importlib.util
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "queue_module", Path(__file__).parents[1] / "wallpaper-queue.py"
)
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)


class WallpaperTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.enterContext(patch.object(queue, "ROOT", self.root))

    def test_rotation(self):
        first, second = [self.root / f"pair-{i}" for i in range(2)]
        first.mkdir()
        second.mkdir()
        with patch.object(queue, "display") as display:
            queue.rotate("daily")
            queue.rotate("daily")
            display.assert_called_once_with(first)
            queue.rotate("restore")
            display.assert_called_with(first)
            current = self.root / "current.json"
            queue.write(current, {"pair": first.name, "date": "2020-01-01"})
            display.side_effect = OSError()
            with self.assertRaises(OSError):
                queue.rotate("daily")
            self.assertTrue(first.exists())
            display.side_effect = None
            queue.rotate("daily")
            self.assertFalse(first.exists())
            self.assertEqual(queue.read(current)["pair"], second.name)

    def test_favorite_deduplicates(self):
        pair = self.root / "pair-1-abcdef"
        pair.mkdir()
        for name in queue.SIZES:
            (pair / f"{name}.jpg").write_text(name)
        favorites = self.root / "favorites"
        with patch.object(queue, "FAVORITES", favorites), patch("builtins.print"):
            with self.assertRaises(SystemExit):
                queue.favorite()
            queue.write(self.root / "current.json", {"pair": pair.name})
            queue.favorite()
            queue.favorite()
            saved = favorites / "wallhaven-abcdef-landscape.jpg"
            self.assertEqual(saved.read_text(), "landscape")
            self.assertEqual(len(list(favorites.iterdir())), 2)
            saved.rename(favorites / "renamed.jpg")
            queue.favorite()
            self.assertEqual(len(list(favorites.iterdir())), 2)
        self.assertTrue(pair.exists())

    def test_bad_image_never_queued(self):
        item = {
            "id": "abcdef",
            "purity": "sfw",
            "file_size": 400,
            "dimension_x": 4000,
            "dimension_y": 4000,
            "path": "https://w.wallhaven.cc/full/ab/wallhaven-abcdef.jpg",
        }
        with (
            patch.object(queue, "themes", return_value=["forest"]),
            patch.object(
                queue, "fetch", side_effect=[json.dumps({"data": [item]}), b"bad"]
            ),
            patch.object(queue.time, "sleep"),
        ):
            with self.assertRaises(RuntimeError):
                queue.fill()
            self.assertEqual(queue.ready(), [])

    def test_laptop_uses_ssh_and_filters_output(self):
        with (
            patch.object(queue, "HOST", "laptop"),
            patch.object(
                queue.subprocess, "check_output", return_value=b'["starlight","; bad"]'
            ) as ssh,
        ):
            tags = queue.themes()
            self.assertEqual(
                ssh.call_args.args[0][-3:], ["desktop", "wallpaper-queue", "suggest"]
            )
            self.assertEqual(tags[0], "starlight")
            self.assertNotIn("; bad", tags)

    def test_busy_gpu(self):
        with (
            patch.object(queue, "HOST", "desktop"),
            patch.object(queue.subprocess, "check_output", return_value="20000, 45"),
            patch.object(queue.subprocess, "Popen") as start,
        ):
            self.assertEqual(queue.suggest(), [])
            start.assert_not_called()

    def test_model_stopped_on_bad_response(self):
        with (
            patch.object(queue, "HOST", "desktop"),
            patch.object(queue, "gpu_ready", return_value=True),
            patch.object(queue, "fetch", return_value=b"bad"),
            patch.object(queue.subprocess, "Popen") as start,
            patch.object(queue.socket, "socket"),
            patch.object(queue.signal, "signal"),
        ):
            start.return_value.poll.return_value = None
            with self.assertRaises(ValueError):
                queue.suggest()
            start.return_value.terminate.assert_called_once()
            start.return_value.wait.assert_called_once()


if __name__ == "__main__":
    unittest.main()
