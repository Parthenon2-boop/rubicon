"""Ébenkarika – a hangok és a zene előállítása programból (saját szerzemény, nincs külső minta).

    python tools/hangok.py      ->  audio/*.wav
"""
import os
import wave

import numpy as np

SR = 22050
KI = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
rng = np.random.default_rng(7)


def t_(mp):
    return np.arange(int(SR * mp)) / SR


def burok(n, fel=0.01, le=0.3, hossz=None):
    """attack + exponenciális lecsengés"""
    t = np.arange(n) / SR
    a = np.minimum(t / max(fel, 1e-4), 1.0)
    return a * np.exp(-t / max(le, 1e-4))


def alul(x, hatar):
    """aluláteresztő szűrő FFT-vel"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / (1 + (f / hatar) ** 4)
    return np.fft.irfft(X, len(x))


def zengetes(x, ido=1.6, keveres=0.3):
    n = int(SR * ido)
    imp = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 4.5 / ido)
    imp = alul(imp, 3500)
    imp /= np.sqrt(np.sum(imp ** 2)) + 1e-9
    L = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, L) * np.fft.rfft(imp, L), L)
    return np.concatenate([x, np.zeros(n)]) * (1 - keveres) + y * keveres


def fureszfog(f, t, reszek=12):
    y = np.zeros_like(t)
    for k in range(1, reszek + 1):
        if f * k > SR / 2:
            break
        y += np.sin(2 * np.pi * f * k * t) / k
    return y


def hangszer_kurt(f, mp):
    t = t_(mp)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t / 0.4, 1)
    y = fureszfog(f, t * vib, 10)
    y = alul(y, 1400 + 400 * np.sin(1))
    e = np.minimum(t / 0.08, 1) * np.minimum((mp - t) / 0.25, 1)
    return y * e


def ment(nev, x, cel=0.85):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) + 1e-9
    x = x / m * cel
    d = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(KI, exist_ok=True)
    with wave.open(os.path.join(KI, nev + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(d.tobytes())


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


# ── Hanghatások ─────────────────────────────────────────────

def kurt():
    a = hangszer_kurt(hz(50), 0.7)
    b = hangszer_kurt(hz(57), 1.1)
    x = np.concatenate([a, np.zeros(int(SR * 0.05)), b])
    return zengetes(x, 2.0, 0.35)


def dob():
    t = t_(0.9)
    f = 55 + 60 * np.exp(-t * 18)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5)
    y += alul(rng.standard_normal(len(t)), 900) * np.exp(-t * 30) * 0.6
    return zengetes(y, 1.2, 0.25)


def szavaz():
    t = t_(0.25)
    y = np.sin(2 * np.pi * 520 * t) * np.exp(-t * 40) + 0.5 * np.sin(2 * np.pi * 1310 * t) * np.exp(-t * 60)
    y += alul(rng.standard_normal(len(t)), 3000) * np.exp(-t * 120) * 0.5
    return y


def lap():
    t = t_(0.3)
    n = rng.standard_normal(len(t))
    e = np.sin(np.pi * np.minimum(t / 0.3, 1)) ** 2
    return alul(n, 2600) * e


def fordit():
    t = t_(0.22)
    n = alul(rng.standard_normal(len(t)), 3500) * np.exp(-((t - 0.06) / 0.04) ** 2)
    n += np.sin(2 * np.pi * 300 * t) * np.exp(-((t - 0.15) / 0.01) ** 2) * 0.8
    return n


def akkord(hangok, mp, fenyes=1800):
    t = t_(mp)
    y = np.zeros_like(t)
    for m in hangok:
        for d in (-0.08, 0.0, 0.07):
            y += fureszfog(hz(m + d), t + rng.uniform(0, 0.01), 8)
    return alul(y, fenyes)


def siker():
    y = akkord([50, 54, 57, 62, 66], 2.0, 2200)
    t = t_(2.0)
    y *= np.minimum(t / 0.35, 1) * np.exp(-np.maximum(t - 0.8, 0) * 2.2)
    return zengetes(y, 2.2, 0.4)


def kudarc():
    t = t_(2.0)
    y = akkord([38, 41, 44, 45], 2.0, 700)
    y *= np.minimum(t / 0.05, 1) * np.exp(-t * 1.6)
    boom = np.sin(2 * np.pi * np.cumsum(45 - 20 * t) / SR) * np.exp(-t * 2.5)
    return zengetes(y * 0.6 + boom, 2.0, 0.35)


def szem():
    t = t_(1.6)
    n = alul(rng.standard_normal(len(t)), 600) * np.sin(np.pi * t / 1.6) ** 2
    dr = np.sin(2 * np.pi * (40 + 25 * t) * t) * np.sin(np.pi * t / 1.6)
    return zengetes(n * 0.8 + dr * 0.6, 1.8, 0.4)


def gong():
    t = t_(3.0)
    y = np.zeros_like(t)
    for f, a, d in [(110, 1.0, 1.2), (176, 0.6, 1.6), (263, 0.5, 2.0), (391, 0.35, 2.8), (517, 0.25, 3.5), (742, 0.15, 4.5)]:
        y += a * np.sin(2 * np.pi * f * t * (1 + 0.002 * np.sin(2 * np.pi * 3 * t))) * np.exp(-t * d)
    y *= np.minimum(t / 0.005, 1)
    return zengetes(y, 2.5, 0.3)


def hollo():
    darab = []
    for k in range(2):
        t = t_(0.32)
        f = 520 - 120 * t / 0.32
        nyers = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * (1 + 0.6 * rng.standard_normal(len(t)))
        y = alul(nyers, 2400) * np.sin(np.pi * t / 0.32) ** 0.6
        darab += [y, np.zeros(int(SR * 0.12))]
    return zengetes(np.concatenate(darab), 1.5, 0.3)


def gyozelem():
    hangok = [(50, 0.25), (54, 0.25), (57, 0.25), (62, 0.9)]
    x = np.concatenate([hangszer_kurt(hz(m), d) for m, d in hangok])
    k = akkord([50, 57, 62, 66], 1.4, 2000) * np.exp(-t_(1.4) * 1.5) * 0.4
    x = np.concatenate([x[: len(x) - len(k)], x[len(x) - len(k):] + k])
    return zengetes(x, 2.5, 0.4)


def vereseg():
    hangok = [(57, 0.4), (55, 0.4), (53, 0.4), (50, 1.2)]
    x = np.concatenate([hangszer_kurt(hz(m - 12), d) for m, d in hangok])
    return zengetes(x, 2.5, 0.4)


def kattint():
    t = t_(0.05)
    return np.sin(2 * np.pi * 1800 * t) * np.exp(-t * 160)


def csengo():
    t = t_(1.2)
    y = np.zeros_like(t)
    for f, tt in [(1318.5, 0.0), (1760.0, 0.13)]:
        s = np.clip(t - tt, 0, None)
        y += (t >= tt) * np.exp(-s * 5) * (np.sin(2 * np.pi * f * s) + 0.3 * np.sin(2 * np.pi * f * 2.76 * s) * np.exp(-s * 9))
    return y


def latomas():
    y = np.zeros(int(SR * 1.6))
    for k, m in enumerate([74, 78, 81, 86, 90]):
        t = t_(1.6 - k * 0.12)
        h = np.sin(2 * np.pi * hz(m) * t) * np.exp(-t * 2.5) * np.minimum(t / 0.02, 1)
        y[int(SR * k * 0.12):] += h[: len(y) - int(SR * k * 0.12)]
    return zengetes(y, 2.5, 0.55)


# ── Zene: lassú, vonós-furulyás, d-dór ─────────────────────

def zene():
    utem = 4.0
    akkordok = [[38, 50, 53, 57], [36, 48, 52, 55], [34, 46, 50, 53], [36, 48, 52, 57]] * 4
    hossz = utem * len(akkordok)
    N = int(SR * hossz)
    y = np.zeros(N + SR * 3)
    for k, ak in enumerate(akkordok):
        t = t_(utem + 1.5)
        p = np.zeros_like(t)
        for m in ak:
            for d in (-0.06, 0.06):
                p += fureszfog(hz(m + d), t, 6) * (0.6 if m < 45 else 0.35)
        p = alul(p, 900)
        e = np.minimum(t / 1.2, 1) * np.minimum(np.maximum(utem + 1.5 - t, 0) / 1.5, 1)
        i = int(SR * k * utem)
        y[i:i + len(t)] += p * e
    # furulya-dallam (pentaton, lassan)
    dallam = [(62, 2), (65, 1), (67, 1), (69, 3), (67, 1), (65, 2), (62, 2), (60, 2), (62, 2),
              (69, 2), (72, 1), (70, 1), (69, 2), (67, 2), (65, 3), (62, 1), (64, 2), (62, 6),
              (57, 2), (60, 2), (62, 3), (65, 1), (64, 2), (62, 2), (60, 4), (62, 8)]
    pozicio = 16.0
    for m, d in dallam:
        mp = d * 0.5 * 2
        if pozicio + mp > hossz - 2:
            break
        t = t_(mp + 0.4)
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5 * t) * np.minimum(t / 0.5, 1)
        h = np.sin(2 * np.pi * hz(m) * np.cumsum(vib) / SR) + 0.15 * np.sin(4 * np.pi * hz(m) * t)
        h += alul(rng.standard_normal(len(t)), 2500) * 0.04
        e = np.minimum(t / 0.12, 1) * np.minimum(np.maximum(mp + 0.4 - t, 0) / 0.4, 1)
        i = int(SR * pozicio)
        y[i:i + len(t)] += h * e * 0.35
        pozicio += mp
    # lágy dob minden második ütemben
    for k in range(0, len(akkordok), 2):
        t = t_(1.2)
        d = np.sin(2 * np.pi * np.cumsum(50 + 30 * np.exp(-t * 15)) / SR) * np.exp(-t * 4) * 0.5
        i = int(SR * k * utem)
        y[i:i + len(t)] += d
    y = zengetes(y, 3.0, 0.35)
    # a vég rácsúszik az elejére, hogy hézag nélkül ismétlődjön
    farok = y[N:]
    y = y[:N].copy()
    y[:len(farok)] += farok
    return y


if __name__ == "__main__":
    for nev, f in [("kurt", kurt), ("dob", dob), ("szavaz", szavaz), ("lap", lap), ("fordit", fordit),
                   ("siker", siker), ("kudarc", kudarc), ("szem", szem), ("gong", gong), ("hollo", hollo),
                   ("gyozelem", gyozelem), ("vereseg", vereseg), ("kattint", kattint), ("csengo", csengo),
                   ("latomas", latomas)]:
        ment(nev, f(), 0.8)
    ment("zene", zene(), 0.55)
    print("kész:", sorted(os.listdir(KI)))
