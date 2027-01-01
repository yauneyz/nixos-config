"""Prepare native 4K pairs independently of the graphical session."""

import argparse
import colorsys
import datetime
import fcntl
import filecmp
import io
import json
import os
import random
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image, ImageFilter, ImageOps

ROOT = Path.home() / ".local/state/wallpaper-queue"
FAVORITES = Path.home() / "nixos-config/wallpapers/favorites"
HOST = socket.gethostname().split(".")[0]
DEPTH = 7
THEMES = [
    "mountains",
    "aurora",
    "forest",
    "nebula",
    "city lights",
    "ocean",
    "Japan",
    "sunset",
    "fantasy landscape",
    "snow",
    "galaxy",
    "waterfall",
]
SIZES = {"landscape": (3840, 2160), "portrait": (2160, 3840)}
MAX_BYTES = 48 * 1024**2


def read(path, default=None):
    return json.loads(path.read_text()) if path.exists() else default


def write(path, data):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(data if isinstance(data, str) else json.dumps(data, indent=2))
    tmp.replace(path)


def fetch(url, limit=1024**2, payload=None, timeout=35):
    body = json.dumps(payload).encode() if payload else None
    req = urllib.request.Request(
        url,
        body,
        {"User-Agent": "WallpaperQueue/1.0", "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError("response too large")
    return data


def gpu_ready():
    for sample in range(3):
        if sample:
            time.sleep(2)
        stats = subprocess.check_output(
            [
                "nvidia-smi",
                "-i",
                "0",
                "--query-gpu=memory.free,utilization.gpu",
                "--format=csv,noheader,nounits",
            ],
            text=True,
            timeout=8,
        )
        free, usage = map(int, stats.strip().split(","))
        if free < 18000 or usage > 10:
            return False
    return True


def interrupted(*_):
    raise SystemExit("Qwen request interrupted")


def suggest():
    if HOST != "desktop":
        raise RuntimeError("Qwen runs on desktop only")
    cache = ROOT / "suggestions.json"
    if cache.exists() and time.time() - cache.stat().st_mtime < 86400:
        return read(cache)
    if not gpu_ready():
        return []
    # Never attach to or stop the user's interactive server.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    url = f"http://127.0.0.1:{port}"
    signal.signal(signal.SIGHUP, interrupted)
    signal.signal(signal.SIGTERM, interrupted)
    server = subprocess.Popen(
        [
            "llm-serve",
            "qwen",
            "--bind-host",
            "127.0.0.1",
            "--port",
            str(port),
            "--ctx-size",
            "4096",
        ],
        stdout=sys.stderr,
    )
    try:
        for _ in range(90):
            if server.poll() is not None:
                raise RuntimeError("Qwen failed to start")
            try:
                fetch(url + "/health", timeout=2)
                break
            except OSError:
                time.sleep(1)
        else:
            raise TimeoutError("Qwen startup timed out")
        prompt = (
            "Suggest 12 varied, popular Wallhaven search tags for cinematic, "
            "atmospheric scenery suitable for a dark desktop, strong color harmony "
            "and both wide and vertical crops. Mix nature, space, Japanese landscapes "
            "and illustrated cityscapes. Avoid images focused on attractive women, "
            "pin-up imagery; fan art of games is certainly allowed. also avoid text "
            "or brands. Include video game artwork from Pokemon, Zelda, Metroid, Halo,"
            ""
            "Return only "
            "a JSON array of short English strings of one or two words."
        )
        result = json.loads(
            fetch(
                url + "/v1/chat/completions",
                payload={
                    "model": "qwen4-35b-a3b",
                    "messages": [{"role": "user", "content": prompt}],
                    "chat_template_kwargs": {"enable_thinking": False},
                    "max_tokens": 512,
                },
            )
        )
        content = result["choices"][0]["message"]["content"]
        tags = json.loads(content[content.index("[") : content.rindex("]") + 1])
        tags = valid_tags(tags)
        if tags:
            write(cache, tags)
        return tags
    finally:
        server.terminate()
        try:
            server.wait(timeout=10)
        except subprocess.TimeoutExpired:
            server.kill()
            server.wait()


def valid_tags(tags):
    return [
        tag
        for tag in tags
        if isinstance(tag, str)
        and re.fullmatch(r"[A-Za-z]{2,20}( [A-Za-z]{2,20})?", tag)
    ][:12]


def themes():
    try:
        if HOST == "desktop":
            with (ROOT / "suggest.lock").open("w") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                tags = suggest()
        else:
            command = [
                "ssh",
                "-oBatchMode=yes",
                "-oConnectTimeout=6",
                "desktop",
                "wallpaper-queue",
                "suggest",
            ]
            result = subprocess.check_output(command, timeout=240)
            tags = valid_tags(json.loads(result))
    except (
        OSError,
        ValueError,
        TypeError,
        KeyError,
        IndexError,
        RuntimeError,
        subprocess.SubprocessError,
    ) as error:
        print("Using built-in themes:", error, file=sys.stderr)
        tags = []
    random.shuffle(tags)
    defaults = random.sample(THEMES, len(THEMES))
    return list(dict.fromkeys(tags[:7] + defaults))


def crop(image, size):
    # Find a focal region by rewarding detail near the middle of each crop.
    thumb = image.convert("L").resize((160, 160))
    edges = thumb.filter(ImageFilter.FIND_EDGES)
    wide = image.width / image.height > size[0] / size[1]
    fraction = (size[0] * image.height) / (size[1] * image.width)
    span = round(160 * min(fraction, 1 / fraction))
    if not wide:
        edges = edges.transpose(Image.Transpose.TRANSPOSE)
    profile = list(edges.crop((2, 2, 158, 158)).resize((160, 1)).tobytes())

    def score(start):
        detail = sum(profile[start : start + span])
        middle = sum(profile[start + span // 4 : start + 3 * span // 4])
        return (detail + middle) * (1 - abs(start + span / 2 - 80) / 320)

    start = max(range(161 - span), key=score)
    offset = start / max(1, 160 - span)
    return ImageOps.fit(
        image,
        size,
        Image.Resampling.LANCZOS,
        centering=(offset, 0.5) if wide else (0.5, offset),
    )


def palette(samples):
    colors = samples.quantize(20).convert("RGB").getcolors()
    ranked = []
    for count, rgb in colors:
        h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in rgb))
        ranked.append((count**0.5 * (0.1 + s) * v, h))
    ranked.sort(reverse=True)
    hue = ranked[0][1]
    second = next(
        (h for _, h in ranked if 0.14 < (h - hue) % 1 < 0.86), (hue + 0.2) % 1
    )

    def color(h, s, v):
        return "#" + "".join(
            f"{round(x * 255):02x}" for x in colorsys.hsv_to_rgb(h % 1, s, v)
        )

    values = [
        color(hue, s, v)
        for s, v in [
            (0.44, 0.10),
            (0.38, 0.16),
            (0.32, 0.23),
            (0.26, 0.47),
            (0.18, 0.78),
            (0.08, 0.96),
            (0.04, 0.99),
            (0, 1),
        ]
    ]
    values += [
        color(h, 0.43, 1)
        for h in [0, 0.075, 0.13, 0.39, (hue - 0.10), hue, second, 0.045]
    ]
    return {f"base{i:02X}": value for i, value in enumerate(values)}


def prepare(item, folder):
    url = item["path"]
    if not re.fullmatch(
        r"https://w\.wallhaven\.cc/full/\w{2}/wallhaven-[a-z0-9]+\.(jpg|png)", url
    ):
        raise ValueError("unexpected image URL")
    samples = Image.new("RGB", (256, 128))
    with Image.open(
        io.BytesIO(fetch(url, MAX_BYTES, timeout=65)), formats=["JPEG", "PNG"]
    ) as src:
        if min(src.size) < 3840 or src.width * src.height > 65_000_000:
            raise ValueError("unsuitable dimensions")
        image = ImageOps.exif_transpose(src).convert("RGB")
    for index, (name, size) in enumerate(SIZES.items()):
        result = crop(image, size)
        result.save(folder / f"{name}.jpg", quality=95, subsampling=0)
        samples.paste(result.resize((128, 128)), (index * 128, 0))
    write(folder / "palette.json", palette(samples))
    write(folder / "source.json", item)


def ready():
    return sorted(ROOT.glob("pair-*"))


def fill():
    remaining = DEPTH - len(ready())  # Includes the active pair.
    if remaining <= 0:
        return
    history = read(ROOT / "history.json", [])
    seen = set(history) | {p.name.split("-")[-1] for p in ready()}
    for tag in themes()[:12]:
        params = urllib.parse.urlencode(
            {
                "q": tag,
                "purity": "100",
                "categories": "110",
                "atleast": "3840x3840",
                "sorting": "toplist",
                "topRange": "1y",
            }
        )
        try:
            items = json.loads(fetch("https://wallhaven.cc/api/v1/search?" + params))[
                "data"
            ]
            candidates = [
                i
                for i in items
                if i["id"] not in seen
                and i["purity"] == "sfw"
                and re.fullmatch("[a-z0-9]+", i["id"])
                and i["file_size"] <= MAX_BYTES
                and i["dimension_x"] * i["dimension_y"] <= 65_000_000
            ]
            if candidates:
                item = random.choice(candidates[:8])
                with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
                    folder = Path(tmp)
                    prepare(item, folder)
                    folder.rename(ROOT / f"pair-{time.time_ns()}-{item['id']}")
                seen.add(item["id"])
                history.append(item["id"])
                write(ROOT / "history.json", history[-180:])
                print("Queued", tag, item["url"], flush=True)
                remaining -= 1
                if not remaining:
                    break
        except (OSError, ValueError, KeyError, Image.DecompressionBombError) as error:
            print(tag, error, file=sys.stderr)
        time.sleep(1)
    if not ready():
        raise RuntimeError("No wallpapers available")


def display(folder):
    query = subprocess.check_output(["awww", "query"], text=True)
    outputs = re.findall(r"^\s*:?\s*([\w.-]+): (\d+)x(\d+)", query, re.MULTILINE)
    if not outputs:
        raise RuntimeError("No active outputs")
    for name, width, height in outputs:
        orientation = "portrait" if int(height) > int(width) else "landscape"
        subprocess.run(
            [
                "awww",
                "img",
                "-t",
                "none",
                "--outputs",
                name,
                folder / f"{orientation}.jpg",
            ],
            check=True,
        )
    colors = read(folder / "palette.json")
    write(ROOT / "palette.json", colors)
    write(
        ROOT / "palette.css",
        "".join(f"@define-color {k} {v};\n" for k, v in colors.items()),
    )
    if HOST == "laptop":
        subprocess.run(["systemctl", "--user", "reload", "waybar.service"], check=False)


def rotate(mode):
    today = datetime.date.today().isoformat()
    state = read(ROOT / "current.json", {})
    current = ROOT / state.get("pair", "missing")
    if mode != "next" and state.get("date") == today and current.exists():
        if mode == "restore":
            display(current)
        return
    queue = [p for p in ready() if p != current]
    if not queue:
        if current.exists() and mode == "restore":
            display(current)
        elif mode != "daily":
            raise RuntimeError("Queue empty")
        return
    display(queue[0])
    write(ROOT / "current.json", {"pair": queue[0].name, "date": today})
    if current.exists() and current.name.startswith("pair-"):
        shutil.rmtree(current)


def favorite():
    # Copy rather than move: restore needs the active pair until rotation deletes it.
    pair = read(ROOT / "current.json", {}).get("pair", "missing")
    current = ROOT / pair
    if not current.exists():
        raise SystemExit("No current wallpaper in the queue")
    FAVORITES.mkdir(parents=True, exist_ok=True)
    for name in SIZES:
        source = current / f"{name}.jpg"
        target = FAVORITES / f"wallhaven-{pair.split('-')[-1]}-{name}.jpg"
        # Compare contents too, so renamed favorites still count as duplicates.
        duplicate = next(
            (
                p
                for p in [target, *sorted(FAVORITES.iterdir())]
                if p.is_file() and (p == target or filecmp.cmp(source, p, False))
            ),
            None,
        )
        if duplicate:
            print("Already a favorite:", duplicate)
            continue
        tmp = target.with_suffix(".tmp")
        shutil.copyfile(source, tmp)
        tmp.replace(target)
        print("Saved", target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "action",
        choices=["suggest", "fill", "restore", "daily", "next", "status", "favorite"],
    )
    action = parser.parse_args().action
    ROOT.mkdir(parents=True, exist_ok=True)
    lock = action if action in ("suggest", "fill") else "rotate"
    with (ROOT / (lock + ".lock")).open("w") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        if action == "suggest":
            print(json.dumps(suggest()))
        elif action == "fill":
            fill()
        elif action == "favorite":
            favorite()
        elif action == "status":
            current = read(ROOT / "current.json", {})
            for folder in ready():
                print(
                    current["date"] if current.get("pair") == folder.name else "queued",
                    read(folder / "source.json")["url"],
                )
        else:
            rotate(action)


if __name__ == "__main__":
    main()
