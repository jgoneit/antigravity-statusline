#!/usr/bin/env python3
"""Render README demo media from REAL antigravity-statusline.sh & xmas-statusline.sh output.

    uv run --with pillow python docs/render_demo.py

Feeds mock Antigravity CLI session JSON + a temporary mock transcript.jsonl into
the scripts, parses ANSI truecolor foreground/background codes and half-block
glyphs, and draws macOS terminal frames:
  - docs/demo.gif            (Antigravity Logo Trophy starlight shimmer loop)
  - docs/screenshot.png      (2x Retina still of antigravity-statusline.sh)
  - docs/xmas-screenshot.png (2x Retina still of xmas-statusline.sh winter scene)

Requires macOS fonts: Menlo + Apple Symbols.
"""
import datetime
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
AGY_SCRIPT = ROOT / "antigravity-statusline.sh"
XMAS_SCRIPT = ROOT / "xmas-statusline.sh"
DOCS = ROOT / "docs"
COLS = 108
SID = "readme-demo"
T0 = 1797510000  # 2026-12-17T12:20:00Z (even timestamp; T0 % 8 == 0)

FONT = "/System/Library/Fonts/Menlo.ttc"
SYMBOLS = "/System/Library/Fonts/Apple Symbols.ttf"

BG = (12, 16, 25)
FG = (208, 214, 224)
TITLE_BG = (21, 26, 37)
TITLE_FG = (128, 138, 154)
RULE = (38, 46, 60)
LIGHTS = [(255, 95, 87), (254, 188, 46), (40, 200, 64)]
SGR = re.compile(r"\x1b\[([0-9;]*)m")


def make_mock_env(tmp_dir: Path):
    """Create a realistic mock git workspace + transcript.jsonl (~$1.84, 47m elapsed)."""
    ws = tmp_dir / "antigravity-statusline"
    ws.mkdir()
    subprocess.run(["git", "-C", str(ws), "init", "-b", "main", "-q"], check=True)
    subprocess.run(["git", "-C", str(ws), "config", "user.name", "demo"], check=True)
    subprocess.run(["git", "-C", str(ws), "config", "user.email", "demo@example.com"], check=True)
    (ws / "a.txt").write_text("base\n")
    (ws / "b.txt").write_text("base\n")
    (ws / "c.txt").write_text("base\n")
    subprocess.run(["git", "-C", str(ws), "add", "."], check=True)
    subprocess.run(["git", "-C", str(ws), "commit", "-q", "-m", "init"], check=True)
    (ws / "a.txt").write_text("staged\n")
    subprocess.run(["git", "-C", str(ws), "add", "a.txt"], check=True)
    (ws / "b.txt").write_text("mod1\n")
    (ws / "c.txt").write_text("mod2\n")

    t_start = datetime.datetime.fromtimestamp(T0 - 47 * 60, tz=datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    t_mid = datetime.datetime.fromtimestamp(T0 - 5 * 60, tz=datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    tp = tmp_dir / "brain" / "00000000-0000-0000-0000-000000000001" / ".system_generated" / "logs" / "transcript.jsonl"
    tp.parent.mkdir(parents=True)
    tp.write_text("\n".join([
        json.dumps({"step_index": 0, "source": "USER_EXPLICIT", "type": "USER_INPUT", "created_at": t_start, "content": "demo"}),
        # Carbon: 160k*4 + 200k*0.2 + 20k*20 = 1,080,000 micro ($1.08)
        json.dumps({"step_index": 1, "source": "MODEL", "type": "PLANNER_RESPONSE", "model": "gemini-4-carbon-high", "created_at": t_start, "input_tokens": 160000, "cache_read_tokens": 200000, "output_tokens": 20000}),
        # Neon: 120k*3 + 400k*0.15 + 22667*15 = 760,005 micro ($0.76) -> total ~$1.84
        json.dumps({"step_index": 2, "source": "MODEL", "type": "PLANNER_RESPONSE", "model": "gemini-4-neon-xhigh", "created_at": t_mid, "input_tokens": 120000, "cache_read_tokens": 400000, "output_tokens": 22667}),
    ]) + "\n")
    return ws, tp


def build_payload(ws: Path, tp: Path, cols: int) -> str:
    return json.dumps({
        "cwd": str(ws),
        "session_id": SID,
        "conversation_id": SID,
        "transcript_path": str(tp),
        "model": {"id": "Orchestrator (Neon)", "display_name": "Orchestrator (Neon)"},
        "orchestrator": {
            "planner": "Gemini 4 Carbon (High)",
            "executor": "Gemini 4 Neon (XHigh)",
        },
        "workspace": {"current_dir": str(ws), "project_dir": str(ws)},
        "context_window": {"used_percentage": 58, "remaining_percentage": 42},
        "cycle_mode": "auto",
        "sandbox": {"enabled": True},
        "subagents": [{"name": "research", "role": "Explorer", "status": "running"}],
        "task_count": 1,
        "terminal_width": cols,
        "quota": {
            "gemini-5h": {"remaining_fraction": 0.77, "reset_in_seconds": 2 * 3600 + 39 * 60},
            "gemini-weekly": {"remaining_fraction": 0.24, "reset_time": "2026-12-20T01:06:00Z"},
        },
    })


def run_script(script: Path, payload: str, now: int, tmp_dir: Path, cols: int, extra_env=None):
    env = dict(
        os.environ,
        TMPDIR=str(tmp_dir),
        COLUMNS=str(cols),
        AGY_NOW=str(now),
        XMAS_NOW=str(now),
        AGY_SETTINGS_FILE="/nonexistent",
        STATUSLINE_COLOR="truecolor",
    )
    if extra_env:
        env.update(extra_env)
    out = subprocess.run(
        ["/bin/bash", str(script)],
        input=payload,
        env=env,
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    return out.rstrip("\n").split("\n")


def cleanup_tmp():
    for pattern in (f"agy-statusline-*-{SID}", f"agy-xmas-statusline-*-{SID}"):
        for p in Path("/tmp").glob(pattern):
            p.unlink(missing_ok=True)


# --- ANSI -> cells ----------------------------------------------------------
def xterm256(n):
    if n < 16:
        base = [(0, 0, 0), (205, 49, 49), (13, 188, 121), (229, 229, 16), (36, 114, 200),
                (188, 63, 188), (17, 168, 205), (229, 229, 229)]
        return base[n % 8] if n < 8 else tuple(min(255, c + 40) for c in base[n - 8])
    if n < 232:
        n -= 16
        lv = [0, 95, 135, 175, 215, 255]
        return lv[n // 36], lv[(n // 6) % 6], lv[n % 6]
    g = 8 + (n - 232) * 10
    return g, g, g


def blend(c, base, t):
    return tuple(round(a * (1 - t) + b * t) for a, b in zip(c, base))


def cells(line):
    """[(char, fg_rgb, bg_rgb_or_None)] for one row of ANSI text."""
    out, fg, bg, dim, pos = [], None, None, False, 0
    for m in list(SGR.finditer(line)) + [None]:
        text = line[pos:m.start()] if m else line[pos:]
        color = fg or FG
        eff_fg = blend(color, bg or BG, 0.5) if dim else color
        for ch in text:
            out.append((ch, eff_fg, bg))
        if not m:
            break
        pos = m.end()
        p = [int(x) for x in m.group(1).split(";") if x] or [0]
        i = 0
        while i < len(p):
            if p[i] == 0:
                fg, bg, dim = None, None, False
            elif p[i] == 2:
                dim = True
            elif p[i] == 22:
                dim = False
            elif p[i] == 39:
                fg = None
            elif p[i] == 49:
                bg = None
            elif p[i] == 38 and i + 4 < len(p) and p[i + 1] == 2:
                fg = tuple(p[i + 2:i + 5]); i += 4
            elif p[i] == 38 and i + 2 < len(p) and p[i + 1] == 5:
                fg = xterm256(p[i + 2]); i += 2
            elif p[i] == 48 and i + 4 < len(p) and p[i + 1] == 2:
                bg = tuple(p[i + 2:i + 5]); i += 4
            elif p[i] == 48 and i + 2 < len(p) and p[i + 1] == 5:
                bg = xterm256(p[i + 2]); i += 2
            i += 1
    return out


# --- drawing ----------------------------------------------------------------
class Window:
    def __init__(self, cols=COLS, scale=1):
        s = self.s = scale
        self.cols = cols
        size = 18 * s
        self.font = ImageFont.truetype(FONT, size, index=0)
        self.sym = ImageFont.truetype(SYMBOLS, round(size * 1.05))
        self.title_font = ImageFont.truetype(FONT, 13 * s, index=0)
        self.cw = self.font.getlength("M")
        self.lh = round(size * 1.44)
        asc, desc = self.font.getmetrics()
        self.base = round((self.lh - (asc + desc)) / 2 + asc)
        self.pad_x, self.title_h, self.pad_top, self.pad_bot = 24 * s, 36 * s, 10 * s, 16 * s
        self.w = round(self.pad_x * 2 + self.cw * cols)
        self.h = round(self.title_h + self.pad_top + self.lh * 4.7 + self.pad_bot)

    def draw(self, lines, title="antigravity-statusline", note=None):
        s = self.s
        img = Image.new("RGB", (self.w, self.h), BG)
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, self.w, self.title_h], fill=TITLE_BG)
        cy = self.title_h // 2
        for i, c in enumerate(LIGHTS):
            cx, r = (20 + i * 20) * s, 6 * s
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)
        d.text((self.w / 2, cy), title, font=self.title_font, fill=TITLE_FG, anchor="mm")
        if note:
            d.text((self.w - 18 * s, cy), note, font=self.title_font, fill=TITLE_FG, anchor="rm")

        y0 = self.title_h + self.pad_top
        rule_y = round(y0 + self.lh * 0.35)
        d.line([(self.pad_x, rule_y), (self.w - self.pad_x, rule_y)], fill=RULE, width=s)
        y0 += round(self.lh * 0.7)
        gap = round(self.lh * 0.18)

        for r, line in enumerate(lines):
            top = y0 + r * self.lh
            bot = top + self.lh
            mid = top + self.lh // 2
            for col, (ch, fg_col, bg_col) in enumerate(cells(line)):
                x = self.pad_x + col * self.cw
                x0, x1 = round(x), round(x + self.cw)
                if bg_col is not None:
                    d.rectangle([x0, top, x1, bot], fill=bg_col)
                if ch in " \x01":
                    continue
                if ch == "▀":
                    d.rectangle([x0, top, x1, mid], fill=fg_col)
                elif ch == "▄":
                    d.rectangle([x0, mid, x1, bot], fill=fg_col)
                elif ch == "█":
                    d.rectangle([x0, top + gap, x1, bot - gap], fill=fg_col)
                elif ch == "▌":
                    d.rectangle([x0, top + gap, round(x + self.cw / 2), bot - gap], fill=fg_col)
                elif ch == "░":
                    d.rectangle([x0, top + gap, x1, bot - gap], fill=blend(fg_col, BG, 0.55))
                elif ch == "⧗":
                    d.text((x + self.cw / 2, top + self.base), ch, font=self.sym, fill=fg_col, anchor="ms")
                elif ch in ("✧", "✦"):
                    cx_s = x + self.cw / 2
                    cy_s = top + self.lh * 0.52
                    ro = self.cw * 0.44
                    ri = ro * 0.30
                    pts = [
                        (cx_s, cy_s - ro), (cx_s + ri, cy_s - ri),
                        (cx_s + ro, cy_s), (cx_s + ri, cy_s + ri),
                        (cx_s, cy_s + ro), (cx_s - ri, cy_s + ri),
                        (cx_s - ro, cy_s), (cx_s - ri, cy_s - ri),
                    ]
                    if ch == "✦":
                        d.polygon(pts, fill=fg_col)
                    else:
                        d.polygon(pts, outline=fg_col, width=max(1, s))
                else:
                    d.text((x, top + self.base), ch, font=self.font, fill=fg_col, anchor="ls")
        return img


def polish(img, s):
    """Rounded corners + soft shadow on a transparent canvas (PNG only)."""
    r, m = 12 * s, 28 * s
    w, h = img.size
    canvas = Image.new("RGBA", (w + 2 * m, h + 2 * m), (0, 0, 0, 0))
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([m, m + 8 * s, m + w, m + h + 8 * s], r, fill=(0, 0, 0, 140))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(14 * s)))
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    canvas.paste(img, (m, m), mask)
    return canvas


def save_gif(frames, path, durations):
    sample = Image.new("RGB", (frames[0].width, frames[0].height * len(frames)))
    for i, f in enumerate(frames):
        sample.paste(f, (0, i * f.height))
    pal = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save(path, save_all=True, append_images=q[1:], duration=durations, loop=0)
    print(f"{path.relative_to(ROOT)}: {len(frames)} frames, {path.stat().st_size // 1024} KB")


def main():
    DOCS.mkdir(exist_ok=True)
    cleanup_tmp()
    with tempfile.TemporaryDirectory(prefix="agy-demo-") as td:
        tmp_dir = Path(td)
        ws, tp = make_mock_env(tmp_dir)
        pl = build_payload(ws, tp, COLS)

        # 1. Antigravity Logo Trophy starlight shimmer GIF (4 shimmer phases x 2 cycles)
        win1 = Window(cols=COLS, scale=1)
        frames = []
        for step in range(8):
            lines = run_script(AGY_SCRIPT, pl, T0 + step * 2, tmp_dir, COLS)
            frames.append(win1.draw(lines, title="antigravity-statusline"))
        save_gif(frames, DOCS / "demo.gif", [650] * len(frames))

        # 2. Antigravity 2x Retina still screenshot
        win2 = Window(cols=COLS, scale=2)
        still_lines = run_script(AGY_SCRIPT, pl, T0, tmp_dir, COLS)
        out_png = DOCS / "screenshot.png"
        polish(win2.draw(still_lines, title="antigravity-statusline"), 2).save(out_png, optimize=True)
        print(f"{out_png.relative_to(ROOT)}: {out_png.stat().st_size // 1024} KB")

        # 3. Bonus Xmas theme 2x Retina still screenshot (fast-forward snow drifts + snowman)
        xmas_cols = 114
        xmas_pl = build_payload(ws, tp, xmas_cols)
        now = T0
        xmas_lines = run_script(XMAS_SCRIPT, xmas_pl, now, tmp_dir, xmas_cols)
        for _ in range(90):
            now += 3
            xmas_lines = run_script(XMAS_SCRIPT, xmas_pl, now, tmp_dir, xmas_cols)
        win_xmas = Window(cols=xmas_cols, scale=2)
        out_xmas = DOCS / "xmas-screenshot.png"
        polish(win_xmas.draw(xmas_lines, title="antigravity-statusline · xmas"), 2).save(out_xmas, optimize=True)
        print(f"{out_xmas.relative_to(ROOT)}: {out_xmas.stat().st_size // 1024} KB")

    cleanup_tmp()


if __name__ == "__main__":
    main()
