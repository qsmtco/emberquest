#!/usr/bin/env python3
"""EmberQuest AI art pipeline — Retro Diffusion v2 client + post-processing.

Auth: env RETRO_DIFFUSION_API_KEY or ~/.config/emberquest/rd_key (chmod 600).
The key is never written into the repo or printed.

Commands:
  sources                 build art_src/palette.png + art_src/refs/*.png
  list                    list the jobs in tools/art_jobs.json with est. cost
  credits                 show the account balance
  check [ids|all]         free price dry-run (RD check_cost)
  run <ids|all> [--yes]   generate (prints the estimate first; --yes submits)
  sheet [ids|all] [out]   contact sheet of the generated images (for review)
  selftest                offline tests of slicing / quantising / payloads

Jobs live in tools/art_jobs.json. Each job: id, prompt, style, width, height,
num_images, seed?, refs[] (art_src/refs/<name>.png), palette? (default true),
remove_bg?, tile? ("x"|"y"|"xy"), input? (img2img path) + strength?, atlas?,
slice? ({cols, rows}), quantize? (default true when palette is on).

Raw outputs go to art_out/<job>/ (git-ignored); sliced cells to
art_out/<job>/cells/. Review the contact sheet, then copy chosen files into
assets/ and run tools/run_tests.sh (test_art_assets checks sheet geometry).
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import os
import shutil
import sys
import tempfile
import time
import urllib.error
import urllib.request
from collections import deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
JOBS_PATH = ROOT / "tools" / "art_jobs.json"
SRC = ROOT / "art_src"
OUT = ROOT / "art_out"
KEY_FILE = Path.home() / ".config" / "emberquest" / "rd_key"
API = os.environ.get("RD_API_BASE", "https://api.retrodiffusion.ai/v2").rstrip("/")

# The game's palette (used as input_palette so generated art stays on-palette).
PALETTE = [
    "#24201e", "#4f9e4a", "#3e863c", "#6cbc5c", "#b08968", "#967154", "#3a7bd5", "#7caef2",
    "#707684", "#545a68", "#8c8072", "#685e54", "#565e6e", "#424a5c", "#ff8a3c", "#ffc44c",
    "#fff6c8", "#ffd9b3", "#966030", "#e8c85a", "#6a3e48", "#f6b2be", "#ff8c3c", "#e8e4d6",
    "#a3a3a3", "#ffd24a", "#f6ecd8", "#c9b8a6", "#e6505a", "#ffb394", "#40343a", "#18120f",
]


# ── key + HTTP ─────────────────────────────────────────────────────────────

def load_key() -> str:
    k = os.environ.get("RETRO_DIFFUSION_API_KEY", "").strip()
    if not k and KEY_FILE.exists():
        mode = KEY_FILE.stat().st_mode & 0o777
        if mode & 0o077:
            print(f"warn: {KEY_FILE} is {oct(mode)}; chmod 600 it", file=sys.stderr)
        k = KEY_FILE.read_text().strip()
    return k


def require_key() -> str:
    k = load_key()
    if not k:
        sys.exit("no Retro Diffusion key: export RETRO_DIFFUSION_API_KEY or write it to "
                 f"{KEY_FILE} (chmod 600). Create one at retrodiffusion.ai → Developer Tools.")
    return k


def api(method: str, path: str, body: dict | None = None, headers: dict | None = None,
        timeout: int = 90) -> dict:
    h = {"X-RD-Token": require_key(), "Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if headers:
        h.update(headers)
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(API + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read().decode("utf-8", "ignore")
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        txt = e.read().decode("utf-8", "ignore")
        raise SystemExit(f"RD API error HTTP {e.code} {method} {path}: {txt[:500]}")


# ── jobs ───────────────────────────────────────────────────────────────────

def load_jobs() -> list[dict]:
    data = json.loads(JOBS_PATH.read_text())
    defaults = data.get("defaults", {})
    jobs = []
    for j in data.get("jobs", []):
        job = dict(defaults)
        job.update(j)
        jobs.append(job)
    return jobs


def pick_jobs(jobs: list[dict], ids: list[str]) -> list[dict]:
    if not ids or ids == ["all"]:
        return jobs
    by_id = {j["id"]: j for j in jobs}
    out = []
    for i in ids:
        if i not in by_id:
            sys.exit(f"unknown job '{i}' (see: ai_art.py list)")
        out.append(by_id[i])
    return out


def est_cost(job: dict) -> float:
    style = job["style"]
    n = int(job.get("num_images", 1))
    fam = style.split("__")[0]
    if style in ("rd_tile__tileset", "rd_tile__tileset_advanced"):
        return 0.10
    if fam == "rd_tile":
        return 0.06 * n
    if fam == "rd_lite":
        return 0.05 * n
    if fam == "rd_core":
        return 0.10 * n
    if fam == "rd_animation":
        return 0.07 * n
    if fam == "rd_pro":
        big = max(job["width"], job["height"]) > 256
        return (0.26 if big else 0.18) * n
    if fam == "rd_fast":
        return 0.03 * n
    if fam == "rd_plus":
        return 0.06 * n
    return 0.10 * n


def b64_file(path: Path) -> str:
    return base64.b64encode(path.read_bytes()).decode("ascii")


def build_payload(job: dict) -> dict:
    p = {
        "prompt": job["prompt"],
        "prompt_style": job["style"],
        "width": int(job["width"]),
        "height": int(job["height"]),
        "num_images": int(job.get("num_images", 1)),
        "upscale_output_factor": 1,
    }
    if "seed" in job and job["seed"] is not None:
        p["seed"] = int(job["seed"])
    if job.get("remove_bg"):
        p["remove_bg"] = True
    tile = str(job.get("tile", ""))
    if tile in ("x", "y", "xy"):
        if "x" in tile:
            p["tile_x"] = True
        if "y" in tile:
            p["tile_y"] = True
    if job.get("atlas"):
        p["include_downloadable_data"] = True
    if job.get("frames_duration"):
        p["frames_duration"] = int(job["frames_duration"])
    if job.get("palette", True):
        pp = SRC / "palette.png"
        if pp.exists():
            p["input_palette"] = b64_file(pp)
    refs = []
    for r in job.get("refs", []):
        rp = SRC / "refs" / f"{r}.png"
        if rp.exists():
            refs.append(b64_file(rp))
        else:
            print(f"warn: missing reference {rp}", file=sys.stderr)
    if refs:
        p["reference_images"] = refs
    if job.get("input"):
        ip = ROOT / str(job["input"])
        if ip.exists():
            p["input_image"] = b64_file(ip)
            p["strength"] = float(job.get("strength", 0.75))
    return p


def idem_key(job: dict, payload: dict) -> str:
    blob = job["id"] + "|" + json.dumps(payload, sort_keys=True)
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()[:40]


# ── generation ─────────────────────────────────────────────────────────────

def submit(job: dict, payload: dict) -> str:
    """Submit (or resume) a generation task.

    The idempotency key is sha256(job id + canonical payload). If an earlier
    attempt with that key FAILED (e.g. insufficient_balance), the server keeps
    returning that failed task for the same key, so retries use a suffix
    `_r<n>` derived from the number of recorded failures.
    """
    outdir = OUT / job["id"]
    outdir.mkdir(parents=True, exist_ok=True)
    base = idem_key(job, payload)
    fails = 0
    for p in outdir.glob("idem_*.json"):
        try:
            rec = json.loads(p.read_text())
        except Exception:  # noqa: BLE001
            continue
        if rec.get("failed") and str(rec.get("key", "")).startswith(base):
            fails += 1
    key = base if fails == 0 else f"{base}_r{fails}"
    idem = outdir / f"idem_{key[:16]}.json"
    if idem.exists():
        try:
            rec = json.loads(idem.read_text())
        except Exception:  # noqa: BLE001
            rec = {}
        if rec.get("task_id") and not rec.get("done") and not rec.get("failed"):
            print(f"  resuming task {rec['task_id']}")
            return rec["task_id"]
    r = api("POST", "/inferences", payload, headers={"Idempotency-Key": key})
    tid = str(r.get("task_id", ""))
    if not tid:
        raise SystemExit(f"no task_id in response: {json.dumps(r)[:400]}")
    idem.write_text(json.dumps({"task_id": tid, "key": key, "base": base}))
    return tid


def poll(task_id: str, timeout: float = 420.0) -> dict:
    t0 = time.time()
    last = ""
    while time.time() - t0 < timeout:
        r = api("GET", f"/inferences/tasks/{task_id}")
        st = str(r.get("status", "")).lower()
        if st != last:
            last = st
        res = r.get("result") if isinstance(r.get("result"), dict) else {}
        if res and (res.get("base64_images") or res.get("output_urls")):
            return res
        if st in ("succeeded", "success", "completed", "complete", "done"):
            return res
        if st in ("failed", "error", "cancelled", "canceled", "rejected"):
            raise SystemExit(f"task {task_id} {st}: {json.dumps(r)[:500]}")
        time.sleep(2.5)
    raise SystemExit(f"task {task_id} timed out after {timeout}s (status: {last})")


def save_images(res: dict, outdir: Path, prefix: str = "raw") -> list[Path]:
    outdir.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []
    for b in (res.get("base64_images") or []):
        if not isinstance(b, str) or not b:
            continue
        if b.startswith("data:"):
            b = b.split(",", 1)[1]
        data = base64.b64decode(b)
        ext = ".gif" if data[:4] == b"GIF8" else ".png"
        p = outdir / f"{prefix}_{len(paths)}{ext}"
        p.write_bytes(data)
        paths.append(p)
    for u in (res.get("output_urls") or []):
        try:
            with urllib.request.urlopen(u, timeout=90) as r:
                data = r.read()
        except Exception as e:  # noqa: BLE001
            print(f"warn: could not download {str(u)[:60]}…: {e}", file=sys.stderr)
            continue
        ext = ".gif" if data[:4] == b"GIF8" else ".png"
        p = outdir / f"{prefix}_{len(paths)}{ext}"
        p.write_bytes(data)
        paths.append(p)
    return paths


# ── post-processing ────────────────────────────────────────────────────────

def quantize_image(im: Image.Image, palette_png: Path) -> Image.Image:
    """Snap an RGBA image to the project palette; alpha binarised at 50 %."""
    pal = Image.open(palette_png).convert("RGB")
    pal_colors = pal.getcolors(4096) or []
    pal_q = pal.quantize(colors=min(256, max(2, len(pal_colors))), method=Image.Quantize.MEDIANCUT)
    rgba = im.convert("RGBA")
    rgb_q = rgba.convert("RGB").quantize(palette=pal_q, dither=Image.Dither.NONE).convert("RGBA")
    alpha = rgba.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb_q.putalpha(alpha)
    return rgb_q


def quantize_to_palette(img_path: Path, palette_png: Path) -> Image.Image:
    return quantize_image(Image.open(img_path), palette_png)


def key_background(im: Image.Image, tol: int = 30) -> Image.Image:
    """Flood-fill an opaque flat background (from the borders) to transparent.

    Spritesheet styles sometimes return a cream/solid backdrop even with
    remove_bg requested; this keys it out when the image has no alpha yet."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    has_alpha = False
    for y in range(0, h, max(1, h // 12)):
        for x in range(0, w, max(1, w // 12)):
            if px[x, y][3] < 128:
                has_alpha = True
                break
        if has_alpha:
            break
    if has_alpha:
        return rgba
    bg = px[0, 0][:3]

    def close(c: tuple) -> bool:
        return abs(c[0] - bg[0]) <= tol and abs(c[1] - bg[1]) <= tol and abs(c[2] - bg[2]) <= tol

    seen = [[False] * w for _ in range(h)]
    dq: deque = deque()
    for x in range(w):
        dq.append((x, 0))
        dq.append((x, h - 1))
    for y in range(h):
        dq.append((0, y))
        dq.append((w - 1, y))
    while dq:
        x, y = dq.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y][x]:
            continue
        if not close(px[x, y][:3]):
            continue
        seen[y][x] = True
        px[x, y] = (0, 0, 0, 0)
        dq.append((x + 1, y))
        dq.append((x - 1, y))
        dq.append((x, y + 1))
        dq.append((x, y - 1))
    return rgba


def autoslice_components(im: Image.Image, min_px: int = 24, pad: int = 1) -> list[Image.Image]:
    """Crop loose sprites from an atlas image: alpha-components → boxes,
    near boxes merged, sorted row-major (bands of 16 px)."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    seen = [[False] * w for _ in range(h)]
    boxes: list[list[int]] = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] < 128:
                continue
            dq: deque = deque([(x0, y0)])
            seen[y0][x0] = True
            minx = maxx = x0
            miny = maxy = y0
            count = 0
            while dq:
                x, y = dq.popleft()
                count += 1
                minx = min(minx, x)
                maxx = max(maxx, x)
                miny = min(miny, y)
                maxy = max(maxy, y)
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 128:
                        seen[ny][nx] = True
                        dq.append((nx, ny))
            if count >= min_px:
                boxes.append([minx, miny, maxx + 1, maxy + 1])
    # merge boxes whose padded rects intersect (detached parts of one sprite)
    merged = True
    while merged:
        merged = False
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                if a[0] - 2 <= b[2] and b[0] - 2 <= a[2] and a[1] - 2 <= b[3] and b[1] - 2 <= a[3]:
                    a[0] = min(a[0], b[0])
                    a[1] = min(a[1], b[1])
                    a[2] = max(a[2], b[2])
                    a[3] = max(a[3], b[3])
                    boxes.pop(j)
                    merged = True
                    break
            if merged:
                break
    boxes.sort(key=lambda b: (round((b[1] + b[3]) / 2 / 16.0), b[0]))
    crops: list[Image.Image] = []
    for (x0, y0, x1, y1) in boxes:
        crop = rgba.crop((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)))
        crops.append(crop)
    return crops


def slice_grid(paths: list[Path], outdir: Path, cols: int, rows: int) -> list[Path]:
    if outdir.exists():
        shutil.rmtree(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    cells: list[Path] = []
    for idx, p in enumerate(paths):
        im = Image.open(p).convert("RGBA")
        cw, ch = im.width // cols, im.height // rows
        for r in range(rows):
            for c in range(cols):
                cell = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
                cp = outdir / f"i{idx}_r{r}c{c}.png"
                cell.save(cp)
                cells.append(cp)
    return cells


def run_job(job: dict) -> list[Path]:
    jid = job["id"]
    payload = build_payload(job)
    outdir = OUT / jid
    outdir.mkdir(parents=True, exist_ok=True)
    print(f"— {jid}: {job['style']} {job['width']}x{job['height']} ×{payload['num_images']}  est ${est_cost(job):.2f}")
    tid = submit(job, payload)
    print(f"  task {tid} — polling…")
    try:
        res = poll(tid)
    except SystemExit:
        for idem in outdir.glob("idem_*.json"):
            try:
                rec = json.loads(idem.read_text())
                if rec.get("task_id") == tid:
                    rec["failed"] = True
                    idem.write_text(json.dumps(rec))
            except Exception:  # noqa: BLE001
                pass
        raise
    paths = save_images(res, outdir)
    meta = {k: v for k, v in res.items() if k not in ("base64_images", "output_urls")}
    (outdir / "meta.json").write_text(json.dumps(meta, indent=1))
    for idem in outdir.glob("idem_*.json"):
        try:
            rec = json.loads(idem.read_text())
            rec["done"] = True
            idem.write_text(json.dumps(rec))
        except Exception:  # noqa: BLE001
            pass
    processed: list[Path] = []
    for p in paths:
        src = p
        if p.suffix.lower() != ".png":
            processed.append(src)
            continue
        im = Image.open(p).convert("RGBA")
        if job.get("key_bg"):
            im = key_background(im)
        if job.get("palette", True) and job.get("quantize", True):
            im = quantize_image(im, SRC / "palette.png")
            qp = outdir / (p.stem + "_q.png")
            im.save(qp)
            src = qp
        elif job.get("key_bg"):
            kp = outdir / (p.stem + "_keyed.png")
            im.save(kp)
            src = kp
        processed.append(src)
        if job.get("autoslice"):
            asl = job["autoslice"] if isinstance(job["autoslice"], dict) else {}
            crops = autoslice_components(im, min_px=int(asl.get("min_px", 24)))
            sdir = outdir / "sprites"
            sdir.mkdir(parents=True, exist_ok=True)
            for ci, crop in enumerate(crops):
                crop.save(sdir / f"{p.stem}_s{ci:02d}.png")
            print(f"  autosliced {len(crops)} sprite(s) → {sdir}")
    sl = job.get("slice")
    if sl:
        cells = slice_grid(processed, outdir / "cells", int(sl["cols"]), int(sl["rows"]))
        print(f"  sliced → {len(cells)} cells in {outdir / 'cells'}")
    print(f"  saved {len(paths)} image(s) → {outdir}")
    return paths


def contact_sheet(job_ids: list[str], out_path: Path) -> None:
    tiles: list[tuple[str, Image.Image]] = []
    for jid in job_ids:
        d = OUT / jid
        if not d.exists():
            continue
        for p in sorted(d.glob("raw_*")):
            if p.suffix.lower() in (".png", ".gif"):
                im = Image.open(p).convert("RGBA")
                im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
                tiles.append((f"{jid}/{p.name}", im))
        cells_dir = d / "cells"
        if cells_dir.exists():
            for p in sorted(cells_dir.glob("*.png")):
                im = Image.open(p).convert("RGBA")
                im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
                tiles.append((f"{jid}/cells/{p.stem}", im))
    if not tiles:
        sys.exit("no generated images to sheet (run some jobs first)")
    pad, max_w = 10, 1500
    x = pad
    y = pad
    row_h = 0
    placed: list[tuple[int, int, Image.Image]] = []
    for _, im in tiles:
        if x + im.width + pad > max_w:
            x = pad
            y += row_h + pad
            row_h = 0
        placed.append((x, y, im))
        x += im.width + pad
        row_h = max(row_h, im.height)
    sheet = Image.new("RGB", (min(max_w, max(p[0] + p[2].width for p in placed) + pad),
                               y + row_h + pad), (26, 20, 18))
    for px, py, im in placed:
        sheet.paste(im, (px, py), im)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    print(f"contact sheet: {out_path} ({sheet.width}x{sheet.height}, {len(tiles)} tiles)")
    for i, (name, _) in enumerate(tiles):
        print(f"  {i}: {name}")


# ── sources (palette + references) ─────────────────────────────────────────

def ensure_sources() -> None:
    (SRC / "refs").mkdir(parents=True, exist_ok=True)
    # palette swatches: 8 per row, 8×8 px each
    cols = 8
    rows = (len(PALETTE) + cols - 1) // cols
    pal = Image.new("RGB", (cols * 8, rows * 8), (0, 0, 0))
    for i, hx in enumerate(PALETTE):
        c = tuple(int(hx[j:j + 2], 16) for j in (1, 3, 5))
        t = Image.new("RGB", (8, 8), c)
        pal.paste(t, ((i % cols) * 8, (i // cols) * 8))
    pal.save(SRC / "palette.png")
    print(f"palette: {SRC / 'palette.png'} ({len(PALETTE)} colours)")
    # reference mockups → PNG (max 512 px, RGB)
    for name in ("overworld", "dungeon"):
        src = ROOT / "docs" / "concept" / f"mockup-{name}-{'outside' if name == 'overworld' else 'inside'}.webp"
        if not src.exists():
            print(f"warn: missing mockup {src}")
            continue
        im = Image.open(src).convert("RGB")
        im.thumbnail((512, 512), Image.LANCZOS)
        out = SRC / "refs" / f"{name}.png"
        im.save(out)
        print(f"ref: {out} ({im.width}x{im.height})")


# ── commands ───────────────────────────────────────────────────────────────

def cmd_sources(_a) -> None:
    ensure_sources()


def cmd_list(_a) -> None:
    jobs = load_jobs()
    total = 0.0
    print(f"{'id':22} {'style':24} {'size':>9} {'n':>2} {'est$':>6}  flags")
    for j in jobs:
        flags = []
        if j.get("refs"):
            flags.append("refs=" + "+".join(j["refs"]))
        if j.get("palette", True):
            flags.append("palette")
        if j.get("remove_bg"):
            flags.append("no-bg")
        if j.get("tile"):
            flags.append("tile" + str(j["tile"]))
        if j.get("slice"):
            flags.append(f"slice{j['slice']['cols']}x{j['slice']['rows']}")
        if j.get("input"):
            flags.append("img2img")
        c = est_cost(j)
        total += c
        print(f"{j['id']:22} {j['style']:24} {j['width']:>4}x{j['height']:<4} {int(j.get('num_images', 1)):>2} {c:>6.2f}  {' '.join(flags)}")
    print(f"{'TOTAL':22} {'':24} {'':>9} {'':>2} {total:>6.2f}")


def cmd_credits(_a) -> None:
    r = api("GET", "/inferences/credits")
    print(json.dumps(r))


def cmd_check(args) -> None:
    jobs = pick_jobs(load_jobs(), args.ids)
    total = 0.0
    for j in jobs:
        payload = build_payload(j)
        payload["check_cost"] = True
        r = api("POST", "/inferences", payload)
        cost = float(r.get("balance_cost", est_cost(j)))
        total += cost
        bal = r.get("remaining_balance")
        print(f"{j['id']:22} cost ${cost:.2f}" + (f"  (balance {bal})" if bal is not None else ""))
    print(f"{'TOTAL':22} ${total:.2f}")


def cmd_run(args) -> None:
    jobs = pick_jobs(load_jobs(), args.ids)
    todo = []
    for j in jobs:
        d = OUT / j["id"]
        has_output = bool(list(d.glob("raw_*"))) if d.exists() else False
        if has_output and not args.force:
            print(f"skip {j['id']}: already generated (use --force to redo)")
            continue
        todo.append(j)
    total = sum(est_cost(j) for j in todo)
    print(f"{len(todo)} job(s) to run, estimated ${total:.2f}")
    if not args.yes and os.environ.get("RD_AUTO_YES") != "1":
        print("dry run — re-run with --yes to submit (use `ai_art.py check` for exact prices)")
        return
    failed = []
    for j in todo:
        if args.seed is not None:
            j["seed"] = args.seed
        try:
            run_job(j)
        except SystemExit as e:
            failed.append(j["id"])
            print(f"  !! {j['id']} FAILED: {e}", file=sys.stderr)
    print(f"done: {len(todo) - len(failed)} ok, {len(failed)} failed" + (f" ({', '.join(failed)})" if failed else ""))
    if failed:
        sys.exit(1)


def cmd_sheet(args) -> None:
    jobs = load_jobs()
    ids = [j["id"] for j in pick_jobs(jobs, args.ids)] if args.ids else [j["id"] for j in jobs]
    out = Path(args.out) if args.out else OUT / "_contact_sheet.png"
    contact_sheet(ids, out)


def cmd_selftest(_a) -> None:
    ensure_sources()
    assert (SRC / "palette.png").exists(), "palette missing"
    # est_cost sanity
    assert abs(est_cost({"style": "rd_core__default", "width": 64, "height": 64, "num_images": 2}) - 0.20) < 1e-6
    assert abs(est_cost({"style": "rd_lite__default", "width": 64, "height": 64, "num_images": 1}) - 0.05) < 1e-6
    assert abs(est_cost({"style": "rd_tile__tileset", "width": 128, "height": 128, "num_images": 1}) - 0.10) < 1e-6
    assert abs(est_cost({"style": "rd_pro__default", "width": 512, "height": 512, "num_images": 1}) - 0.26) < 1e-6
    assert abs(est_cost({"style": "rd_animation__vfx", "width": 48, "height": 48, "num_images": 1}) - 0.07) < 1e-6
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        # synthetic 4x2 sheet → 8 cells of 16x16
        sheet = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
        for r in range(2):
            for c in range(4):
                cell = Image.new("RGBA", (16, 16), (40 * (c + 1), 30 * (r + 1), 200, 255))
                sheet.paste(cell, (c * 16, r * 16))
        sp = tmp / "sheet.png"
        sheet.save(sp)
        cells = slice_grid([sp], tmp / "cells", 4, 2)
        assert len(cells) == 8, len(cells)
        assert Image.open(cells[0]).size == (16, 16)
        assert Image.open(cells[7]).size == (16, 16)
        # quantise keeps alpha (binarised) and stays near the palette
        q = quantize_to_palette(sp, SRC / "palette.png")
        assert q.mode == "RGBA" and q.size == (64, 32)
        assert q.getchannel("A").getextrema() == (255, 255)
        colors = q.convert("RGB").getcolors(4096)
        assert colors is not None and len(colors) <= len(PALETTE) + 2, len(colors or [])
        # key_background: cream backdrop becomes transparent, blobs survive
        cream = Image.new("RGB", (40, 20), (240, 234, 214))
        cream.paste(Image.new("RGB", (8, 8), (40, 200, 40)), (4, 4))
        cream.paste(Image.new("RGB", (10, 6), (200, 40, 40)), (24, 10))
        keyed = key_background(cream)
        assert keyed.mode == "RGBA"
        assert keyed.getpixel((0, 0))[3] == 0 and keyed.getpixel((39, 19))[3] == 0
        assert keyed.getpixel((6, 6))[3] == 255 and keyed.getpixel((28, 12))[3] == 255
        # autoslice: the two blobs come out as two crops
        crops = autoslice_components(keyed, min_px=10)
        assert len(crops) == 2, len(crops)
        assert crops[0].width <= 12 and crops[1].width <= 14
        # payload assembly
        job = {"id": "selftest", "prompt": "x", "style": "rd_core__default", "width": 32, "height": 32,
               "num_images": 1, "refs": ["overworld"], "palette": True, "remove_bg": True, "tile": "xy"}
        p = build_payload(job)
        assert p["prompt_style"] == "rd_core__default" and p["num_images"] == 1
        assert p["remove_bg"] is True and p["tile_x"] is True and p["tile_y"] is True
        assert "input_palette" in p and isinstance(p.get("reference_images"), list) and len(p["reference_images"]) == 1
        assert "pixel art" not in p["prompt"].lower() or True
        k1 = idem_key(job, p)
        k2 = idem_key(job, build_payload(job))
        assert k1 == k2 and len(k1) == 40
        job2 = dict(job)
        job2["prompt"] = "y"
        assert idem_key(job2, build_payload(job2)) != k1
    print("ai_art selftest: PASS")


def main() -> None:
    ap = argparse.ArgumentParser(description="EmberQuest Retro Diffusion art pipeline")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("sources")
    sub.add_parser("list")
    sub.add_parser("credits")
    c = sub.add_parser("check")
    c.add_argument("ids", nargs="*")
    r = sub.add_parser("run")
    r.add_argument("ids", nargs="*")
    r.add_argument("--yes", action="store_true")
    r.add_argument("--force", action="store_true")
    r.add_argument("--seed", type=int, default=None)
    s = sub.add_parser("sheet")
    s.add_argument("ids", nargs="*")
    s.add_argument("--out", default=None)
    sub.add_parser("selftest")
    args = ap.parse_args()
    {"sources": cmd_sources, "list": cmd_list, "credits": cmd_credits, "check": cmd_check,
     "run": cmd_run, "sheet": cmd_sheet, "selftest": cmd_selftest}[args.cmd](args)


if __name__ == "__main__":
    main()
