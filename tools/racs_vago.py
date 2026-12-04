# -*- coding: utf-8 -*-
"""ChatGPT-ből letöltött rácsos kép (pl. 2x2) szétvágása az art/ mappába.

Használat:
  python tools/racs_vago.py KEP.png SOROK OSZLOPOK cel1 cel2 ... [--szel=640] [--forras]
A célok art/-on belüli utak kiterjesztés nélkül (pl. szereplo/0); "-" = kihagyás.
A rács közti sötét rést a cella szélének levágásával tüntetjük el (alap: 3%).
--forras: az eredeti képet is elteszi az art_forras/ mappába.
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

GYOKER = Path(__file__).resolve().parent.parent


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kapcs = {a.split("=")[0]: (a.split("=") + [""])[1] for a in sys.argv[1:] if a.startswith("--")}
    kep, sorok, oszl, celok = Path(args[0]), int(args[1]), int(args[2]), args[3:]
    szel = int(kapcs.get("--szel") or 640)
    vag = float(kapcs.get("--vag") or 0.03)
    im = Image.open(kep).convert("RGB")
    w, h = im.size
    cw, ch = w / oszl, h / sorok
    for i, cel in enumerate(celok):
        if cel == "-":
            continue
        r, c = divmod(i, oszl)
        box = (c * cw + cw * vag, r * ch + ch * vag, (c + 1) * cw - cw * vag, (r + 1) * ch - ch * vag)
        darab = im.crop(tuple(int(round(x)) for x in box))
        if darab.width > szel:
            darab = darab.resize((szel, round(darab.height * szel / darab.width)), Image.LANCZOS)
        ki = GYOKER / "art" / (cel + ".webp")
        ki.parent.mkdir(parents=True, exist_ok=True)
        darab.save(ki, "WEBP", quality=86)
        print(ki.relative_to(GYOKER), darab.size)
    if "--forras" in kapcs:
        (GYOKER / "art_forras").mkdir(exist_ok=True)
        shutil.copy2(kep, GYOKER / "art_forras" / kep.name)


if __name__ == "__main__":
    main()
