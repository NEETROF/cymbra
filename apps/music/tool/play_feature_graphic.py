#!/usr/bin/env python3
"""Draws the Google Play feature graphic (1024x500) of each listing language.

    python3 apps/music/tool/play_feature_graphic.py

The approved drawing is the opening of cymbra.app's Music page: its staff, its
colours and its fonts are read from `apps/site`, so the two never differ.
Needs Google Chrome; CHROME names another build of it.
"""
import os
import pathlib
import re
import subprocess
import tempfile

MUSIC = pathlib.Path(__file__).resolve().parents[1]
SITE = MUSIC.parent / "site" / "src"
CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

# Tagline, what the app says on the awaited note, the name of its key.
TEXT = {
    "en": ("Learn piano and drums", "Cymbra is waiting for your A", "A"),
    "es": ("Aprende piano y batería", "Cymbra espera tu la", "La"),
    "fr": ("Apprends le piano et la batterie", "Cymbra attend ton la", "La"),
    "it": ("Impara piano e batteria", "Cymbra aspetta il tuo la", "La"),
}
AWAITED = 33  # of the 62 white keys, as on the page

LAYOUT = """
* { box-sizing: border-box } body { margin: 0 }
.music { width: 1024px; height: 500px; overflow: hidden; background: var(--bg); color: var(--text) }
.top { height: 200px; padding-top: 34px; text-align: center }
.music .top h1 { font-size: 84px; line-height: 1 }
.music .top p { margin-top: 12px; color: var(--muted); font-size: 31px; font-weight: 500 }
.music .strip { --left: -98px; --key: 48px; height: 300px; padding-top: 10px }
.music .staff { scale: 1.03; transform-origin: 610px 50% }
.music .waiting { margin-top: -6px; font-size: 19px }
.music .keys { height: 91px; margin-top: 14px }
.music .keys .black::after { height: 52px }
"""


def page(lang: str) -> str:
    css = (SITE / "styles/music.css").read_text()
    css = css.replace("../assets/fonts", (SITE / "assets/fonts").as_uri())
    # The graphic is light, and as wide as the page on a computer.
    css = re.sub(r"@media \(prefers-color-scheme: dark\) \{.*?\n\}\n", "", css, flags=re.S)
    css = css.replace("@media (max-width: 820px)", "@media not all")
    staff = re.search(r"<svg.*</svg>", (SITE / "components/MusicStaff.astro").read_text(), re.S)[0]
    tagline, waiting, key = TEXT[lang]
    keys = "".join(
        f'<b class="{"black" if i % 7 in (0, 1, 3, 4, 5) else ""} {"awaited" if i == AWAITED else ""}">'
        f'{key if i == AWAITED else ""}</b>'
        for i in range(62)
    )
    return f"""<!doctype html><html lang="{lang}"><meta charset="utf-8"><style>{css}{LAYOUT}</style>
<body class="music"><div class="top"><h1>Cymbra Music</h1><p>{tagline}</p></div>
<div class="strip"><div class="run">{staff.replace("{label}", '""')}<p class="waiting">{waiting}</p></div>
<div class="keys">{keys}</div></div></body></html>"""


for lang in TEXT:
    out = MUSIC / "store/play" / lang / "play_feature_graphic_1024x500.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    # Left to the system to clear: Chrome may still write to its profile as it quits.
    tmp = tempfile.mkdtemp()
    source = pathlib.Path(tmp, "graphic.html")
    source.write_text(page(lang))
    subprocess.run(
        [CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
         f"--user-data-dir={tmp}/chrome", "--window-size=1024,500", "--virtual-time-budget=3000",
         f"--screenshot={out}", source.as_uri()],
        check=True, stderr=subprocess.DEVNULL, timeout=60,
    )
    print(out.relative_to(MUSIC))
