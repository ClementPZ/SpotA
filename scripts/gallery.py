#!/usr/bin/env python3
"""SpotA, turn an archive into one shareable JPG per spot.

The archive holds the two photos of every spot side by side, which is fine to
keep and useless to send. This composes them the way a phone expects: the
selfie fills the frame, the spot sits in a corner thumbnail, and a Fujifilm
style date stamp burns the dare, the name and the moment into the bottom.

The archive comes first, it is the only source read:

    python3 scripts/archive_and_purge.py archive
    python3 scripts/gallery.py                     # newest archive found
    python3 scripts/gallery.py --archive <dir>

Files land in `<archive>/share/`, numbered oldest first so a bulk send keeps
the order, and nothing outside that folder is written.
"""

import argparse
import json
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ImportError:
    print("FAILED: Pillow is missing. python3 -m pip install --user Pillow",
          file=sys.stderr)
    sys.exit(1)

W, H = 720, 1280                 # the source photos, and the sent frame
THUMB_W = 266                    # 37 percent of the width
THUMB_RATIO = 5 / 4              # squarer than the source, the app's crop
MARGIN = 24
BOTTOM = 48                      # the caption never sits on the frame edge
RADIUS = 28
LIME = (202, 254, 0)             # theme.dart, bratLime
VIOLET = (153, 34, 255)          # theme.dart, electricViolet
ROUNDED = Path("/System/Library/Fonts/SFNSRounded.ttf")


def die(msg):
    print(f"FAILED: {msg}", file=sys.stderr)
    sys.exit(1)


def moment(stamp):
    """Postgres writes as many fractional digits as it has, `fromisoformat`
    on 3.9 accepts three or six and nothing else. Pad it, then localise."""
    head, _, tail = stamp.partition(".")
    if tail:
        i = 0
        while i < len(tail) and tail[i].isdigit():
            i += 1                              # stop before the +00:00
        digits, rest = tail[:i], tail[i:]
        stamp = f"{head}.{digits[:6].ljust(6, '0')}{rest}"
    return datetime.fromisoformat(stamp).astimezone()


def latest_archive():
    found = sorted(Path.home().glob("Documents/SpotA-archive-*"))
    if not found:
        die("no archive in ~/Documents, run archive_and_purge.py archive first")
    return found[-1]


def load(root, table):
    f = root / "tables" / f"{table}.json"
    if not f.is_file():
        die(f"{table}.json missing from {root}, the archive is incomplete")
    return json.loads(f.read_text())


def font(size, weight="Bold"):
    """SF Rounded is a variable face, the weight is chosen after loading."""
    if not ROUNDED.is_file():
        die(f"font missing: {ROUNDED}")
    f = ImageFont.truetype(str(ROUNDED), size)
    f.set_variation_by_name(weight)
    return f


def cover(path):
    """The photo, filling 720x1280 without stretching it."""
    im = Image.open(path).convert("RGB")
    scale = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * scale), round(im.height * scale)),
                   Image.LANCZOS)
    left, top = (im.width - W) // 2, (im.height - H) // 2
    return im.crop((left, top, left + W, top + H))


def crop_ratio(im, ratio):
    """The middle of the photo, at height / width = `ratio`."""
    h = min(im.height, round(im.width * ratio))
    top = (im.height - h) // 3          # a third down, faces sit high
    return im.crop((0, top, im.width, top + h))


def rounded(im, radius, border=6):
    """The thumbnail, rounded and framed in electric violet."""
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, im.width - 1, im.height - 1), radius, fill=255)
    card = Image.new("RGBA", (im.width + border * 2, im.height + border * 2),
                     (0, 0, 0, 0))
    frame = Image.new("L", card.size, 0)
    ImageDraw.Draw(frame).rounded_rectangle(
        (0, 0, card.width - 1, card.height - 1), radius + border, fill=255)
    card.paste(VIOLET + (255,), (0, 0), frame)
    card.paste(im, (border, border), mask)
    return card


def wrap(text, f, draw, width, lines=2):
    """The dare, cut to `lines` at most, the last one ellipsed if it overruns."""
    words, out, cur = text.split(), [], ""
    for word in words:
        trial = f"{cur} {word}".strip()
        if draw.textlength(trial, font=f) <= width or not cur:
            cur = trial
        else:
            out.append(cur)
            cur = word
            if len(out) == lines:
                break
    if len(out) < lines:
        out.append(cur)
    out = out[:lines]
    while out and draw.textlength(out[-1], font=f) > width:
        out[-1] = out[-1][:-1]
    if len(words) > len(" ".join(out).split()):
        out[-1] = out[-1].rstrip() + "..."
    return out


def stamp(canvas, lines):
    """Lime on a violet outline, the brand's own pair, right aligned bottom."""
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    sized = [(line, font(38 if big else 30), 48 if big else 42)
             for line, big in lines]
    y = H - BOTTOM - sum(h for _, _, h in sized)
    for line, f, h in sized:
        x = W - MARGIN - d.textlength(line, font=f)
        d.text((x, y), line, font=f, fill=LIME + (255,),
               stroke_width=5, stroke_fill=VIOLET + (255,))
        y += h
    canvas.alpha_composite(layer)


def safe(name):
    keep = [c if c.isalnum() or c in "-_" else "-" for c in name.lower()]
    return "".join(keep).strip("-") or "spot"


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--archive", help="folder made by archive_and_purge.py, "
                                      "default the newest in ~/Documents")
    args = ap.parse_args()

    root = Path(args.archive).expanduser() if args.archive else latest_archive()
    if not (root / "manifest.json").is_file():
        die(f"no manifest.json in {root}, that is not an archive")
    photos = root / "photos"
    out = root / "share"
    out.mkdir(exist_ok=True)

    spots = load(root, "spots")
    players = {p["id"]: p for p in load(root, "players")}
    prompts = {p["id"]: p for p in load(root, "prompts")}
    spots.sort(key=lambda s: s["created_at"])
    print(f"Archive: {root}\n  {len(spots)} spots")

    # A spotter with several spots gets a folder of his own, one with a single
    # spot stays at the root: a folder holding one file is noise to send.
    counts = Counter(s["player_id"] for s in spots)
    folders = {}
    for pid, n in counts.items():
        if n < 2:
            continue
        name = safe((players.get(pid) or {}).get("display_name", "?"))
        while name in folders.values():         # two spotters, one safe name
            name = f"{name}-{pid[:4]}"
        folders[pid] = name

    written, skipped = 0, []
    for i, spot in enumerate(spots, 1):
        name = (players.get(spot["player_id"]) or {}).get("display_name", "?")
        prompt = prompts.get(spot["prompt_id"] or "")
        dare = (prompt or {}).get("text") or "free spot"
        when = moment(spot["created_at"])

        back = photos / (spot["selfie_url"] or "")
        front = photos / (spot["photo_url"] or "")
        if not back.is_file():                  # no selfie, the spot goes big
            back, front = front, None
        if not back.is_file():
            skipped.append(f"{i:02d} {name}, photo missing from the archive")
            continue

        canvas = cover(back).convert("RGBA")
        if front and front.is_file():
            thumb = crop_ratio(cover(front), THUMB_RATIO).resize(
                (THUMB_W, round(THUMB_W * THUMB_RATIO)), Image.LANCZOS)
            canvas.alpha_composite(rounded(thumb, RADIUS), (MARGIN, MARGIN))
        elif front:
            skipped.append(f"{i:02d} {name}, spot photo missing, selfie only")

        d = ImageDraw.Draw(canvas)
        caption = dare[0].upper() + dare[1:] if dare else dare
        lines = [(l, True) for l in
                 wrap(caption, font(38), d, W - MARGIN * 2 - 40)]
        lines.append((f"{name} {when:%d.%m} {when:%H:%M}", False))
        stamp(canvas, lines)

        folder = out / folders.get(spot["player_id"], "")
        folder.mkdir(exist_ok=True)
        f = folder / f"{i:02d}_{when:%d.%m}_{safe(name)}.jpg"
        canvas.convert("RGB").save(f, "JPEG", quality=90, optimize=True)
        written += 1

    print(f"  {written} images written to {out}")
    for pid, folder in sorted(folders.items(), key=lambda kv: -counts[kv[0]]):
        print(f"    {folder}/: {counts[pid]} spots")
    alone = sum(n for n in counts.values() if n < 2)
    if alone:
        print(f"    root: {alone} spotters with a single spot")
    for line in skipped:
        print(f"  SKIPPED {line}")
    if not written:
        die("nothing written, the archive holds no usable spot")


if __name__ == "__main__":
    main()
