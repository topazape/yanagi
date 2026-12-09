#!/usr/bin/env python3
"""Generate the macOS icon variants from a willow silhouette and a kana mark."""

from pathlib import Path


OUT_DIR = Path(__file__).with_name("src")
WILLOW_PATH = (
    "M856 886 c-8 -3 -12 -7 -14 -12 -22 -49 -56 -88 -102 -115 -30 -18 -61 -29 -130 -47 -56 -14 -86 "
    "-24 -121 -40 -87 -38 -154 -101 -196 -182 -8 -18 -13 -24 -28 -35 -44 -33 -71 -68 -91 -119 -23 "
    "-57 -33 -152 -22 -205 l1 -5 3 9 c9 32 19 46 62 90 40 42 56 62 69 91 15 34 20 61 22 119 1 37 2 "
    "40 11 60 24 49 86 105 148 134 14 7 40 17 40 15 0 0 -2 -3 -5 -6 -24 -29 -40 -66 -43 -96 -1 -6 -1 "
    "-15 -2 -20 -1 -15 -3 -20 -12 -40 -20 -40 -26 -66 -26 -104 0 -79 39 -163 97 -212 17 -14 17 -14 "
    "12 -3 -20 39 -22 77 -6 135 2 7 4 18 6 23 10 40 11 74 1 105 -4 12 -13 30 -22 45 -23 39 -28 66 "
    "-17 99 15 45 51 81 102 100 24 9 96 28 98 27 0 0 -6 -13 -14 -28 -40 -81 -50 -128 -37 -180 10 -39 "
    "39 -83 79 -121 17 -17 43 -36 48 -36 1 0 -1 3 -4 7 -18 27 -22 52 -16 112 4 54 -6 94 -36 135 -19 "
    "26 -20 27 -19 42 0 25 18 56 44 77 7 6 16 11 36 22 50 28 86 67 116 124 6 12 7 12 5 18 -4 13 -24 "
    "22 -37 17z"
)
KANA_STROKES = (
    "M215 303 C329 313 473 292 556 264 "
    "M410 184 C383 347 324 485 220 608 "
    "M654 270 C708 285 760 317 794 348 "
    "M625 422 C618 492 639 561 637 635 C636 711 599 758 529 754 "
    "C462 749 430 717 439 674 C448 624 509 596 580 603 "
    "C657 611 728 653 782 701"
)


def svg(width, height, artwork):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 1024 1024">
{artwork}
</svg>
'''


def willow(fill):
    return f'  <path fill="{fill}" transform="translate(0 1024) scale(1 -1)" d="{WILLOW_PATH}"/>'


def app_icon(top="#285549", bottom="#162F28", mark="#EDF2D8"):
    return svg(1024, 1024, f'''  <defs>
    <linearGradient id="background" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="{top}"/>
      <stop offset="1" stop-color="{bottom}"/>
    </linearGradient>
  </defs>
  <rect width="1024" height="1024" rx="229" fill="url(#background)"/>
{willow(mark)}''')


def menu_badge():
    # A transparent な cutout honors nagi and stays visible when macOS tints the badge.
    return svg(256, 256, f'''  <defs>
    <mask id="cutout" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="#ffffff"/>
      <path transform="translate(7 35)" fill="none" stroke="#000000" stroke-width="86"
        stroke-linecap="round" stroke-linejoin="round" d="{KANA_STROKES}"/>
    </mask>
  </defs>
  <rect width="1024" height="1024" rx="160" fill="#000000" mask="url(#cutout)"/>''')


def template_icon():
    # The System Settings list uses the willow as a PDF template.
    return svg("32pt", "32pt", willow("#000000"))


if __name__ == "__main__":
    OUT_DIR.mkdir(exist_ok=True)
    icons = {
        "app-icon.svg": app_icon(),
        "uninstaller-icon.svg": app_icon("#696969", "#444444", "#F5F5F5"),
        "badge.svg": menu_badge(),
        "template-icon.svg": template_icon(),
    }
    for filename, artwork in icons.items():
        (OUT_DIR / filename).write_text(artwork, encoding="utf-8")
