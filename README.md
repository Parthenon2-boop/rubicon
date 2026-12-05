# Rubicon

Rejtett szerepes politikai játék 5–10 főnek (Godot 4.7.2). Magyar és angol.
Windows, macOS, Android és böngésző; gép ellen, egy gépen többen, vagy online szobakóddal.

Róma, Kr. e. 49. A szenátus optimatái a köztársaságot védik – köztük ülnek Caesar titkos hívei,
a caesariánusok, és egyikük maga Caesar.

## Szabályok röviden

- Optimaták (többség) – caesariánusok – Caesar. A caesariánusok ismerik egymást és Caesart;
  Caesar csak 5–6 főnél ismeri a társát.
- Egy ülés: a princeps konzult jelöl → nyílt szavazás (V.R. / A) → a princeps 3 lapból egyet eldob,
  a konzul a maradék 2-ből egyet elfogad → bemondás (szabad hazudni) → néptörvény után hatalom.
- 3 bukott szavazás: a nép maga hoz törvényt. 5 néptörvény után néptribunusi vétó.
- Hatalmak: elfogott levelek, interrex, madárjóslat, proskripció (létszám szerint).
- Az optimaták nyernek 5 szenátusi határozattal vagy Caesar proskribálásával (márciusi idus).
- A caesariánusok nyernek 6 néptörvénnyel, vagy ha a 3. néptörvény után Caesart konzullá választják.

## Fejlesztés

| Mappa | Mi van benne |
|---|---|
| `scripts/szabaly.gd` | a teljes szabály és a gépi játékos (felület nélkül) |
| `scripts/main.gd` | menük, asztal, animációk, egy gépen több ember, online szoba |
| `scripts/halo.gd` | online: Supabase Realtime broadcast; aláírt gazdaüzenetek, a titkok RSA + AES-CBC + HMAC védelemmel |
| `tests/` | `teszt.gd` szabályteszt, `biztonsag.gd` online kulcsok és mentés, `felulet.gd` vissza gomb és újranyitás, `egyensuly.gd` gépi meccsek, `jelzo.gd` helyi próbaszerver |

```
godot --headless --path . -s res://tests/teszt.gd
godot --headless --path . -s res://tests/egyensuly.gd
godot --headless --path . -s res://tests/biztonsag.gd
godot --headless --path . -s res://tests/felulet.gd
godot --path . -- --proba-helyi
godot --path . -- --kep=asztal.png --asztal --lepes=60 --n=8
```

A képek ChatGPT-vel készültek (`tools/racs_vago.py` vágja szét a rácsos képeket; az eredetik az
`art_forras/` mappában, gitben nincsenek). A hangok a `tools/hangok.py`-val, programból.

Online szoba: a csatorna neve `tv-rb-<KÓD>` (a Parthenon-játékok `tv-` szobaszabálya; bejelentkezett fiók kell).
A szobakód a gazda RSA-kulcsának lenyomata; a gazda minden üzenetét aláírja. A vendég azonosítója egy csak
nála lévő szobatitok lenyomata (`user://halo_titok.bin`-ből), így más nem jegyezheti be a kulcsát a helyére,
de a visszatérő játékos igen. Az online játszmát a gazda is menti: összeomlás után a „Folytatás” ugyanazt a
szobát (ugyanazzal a kóddal) nyitja újra. Helyi próba: `jelzo.gd`, aztán `--proba-gazda=x` és `--proba-vendeg=x`
(`--jelzo=ws://127.0.0.1:27031/`; a kódot a gazda a `user://proba_kod.txt`-be írja).

Kiadás: `git tag vX.Y.Z && git push origin vX.Y.Z` – a GitHub Actions elkészíti a Windows, macOS és web
(és ha megvannak a tároló titkai, Android) csomagot.

Betűk: Cinzel és EB Garamond (SIL Open Font License, `fonts/OFL-*.txt`).
