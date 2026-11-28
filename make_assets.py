"""Génère les icônes, les sons et l'affiche de Knox Parachute (Python standard, sans dépendance).

Usage (après make_canopy.py, dont il réutilise la voile) :
    python3 -I make_assets.py [dossier du mod .../Contents/mods/KnoxParachute/42] [dossier d'images du README]

Produit :
- les icônes des objets, 32 x 32 comme celles du jeu (media/textures/Item_KP_*.png) :
  parachute plié (sac à dos olive, poignée d'ouverture), voile ouverte (la voile de make_canopy.py),
  parachute à replier (tas de tissu et de suspentes) ;
- icon.png (64 x 64) et poster.png (512 x 512) du mod (dossier 42/), copiés pour le README ;
- les icônes agrandies du README (docs/images/icone_*.png, 128 x 128, pixels nets) ;
- les sons (media/sound/KP_*.wav, mono 44,1 kHz), tous synthétisés ici (aucun son enregistré) :
  ouverture (claquements de tissu), vent en boucle sous la voile, atterrissage (choc sourd et froissement).
Tout est déterministe (graines fixes) : relancer le script redonne les mêmes fichiers."""
import math, os, random, struct, sys, wave

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # python3 -I n'ajoute pas le dossier du script
import make_canopy as C  # noqa: E402

MOD = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(HERE, "mod", "Contents", "mods", "KnoxParachute", "42")
IMG = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(HERE, "docs", "images")
TEX = os.path.join(MOD, "media", "textures")
SND = os.path.join(MOD, "media", "sound")

OLIVE = (96, 102, 64)
OLIVE_D = (66, 72, 44)
OLIVE_L = (128, 134, 88)
KHAKI = (146, 136, 96)
KHAKI_D = (110, 100, 68)
STRAP = (52, 56, 38)
METAL = (176, 178, 172)
RED = (176, 52, 40)
LINE = (70, 70, 64)
OUTLINE = (30, 30, 24)


# ---------------------------------------------------------------- petit dessin vectoriel (sur-échantillonné)
def draw(size, shapes, ss=4):
    """shapes : liste de (fonction (x, y) -> bool, couleur, ombrage (x, y) -> facteur ou None), dans l'ordre.
    x, y en [0, 1] (haut-gauche = 0, 0). Renvoie une image RVBA (lignes de tuples)."""
    img = []
    for py in range(size):
        row = []
        for px in range(size):
            acc = [0.0, 0.0, 0.0, 0.0]
            for j in range(ss):
                for i in range(ss):
                    x = (px + (i + 0.5) / ss) / size
                    y = (py + (j + 0.5) / ss) / size
                    col = None
                    for inside, c, sh in shapes:
                        if inside(x, y):
                            k = sh(x, y) if sh else 1.0
                            col = tuple(min(255.0, v * k) for v in c)
                    if col:
                        acc[0] += col[0]; acc[1] += col[1]; acc[2] += col[2]; acc[3] += 1
            n = ss * ss
            if acc[3] > 0:
                row.append((acc[0] / acc[3], acc[1] / acc[3], acc[2] / acc[3], acc[3] / n))
            else:
                row.append((0.0, 0.0, 0.0, 0.0))
        img.append(row)
    return finish(outline(img))


def outline(img):
    h, w = len(img), len(img[0])
    out = [row[:] for row in img]
    for y in range(h):
        for x in range(w):
            a = img[y][x][3]
            if a >= 0.99:
                continue
            m = 0.0
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < w and 0 <= yy < h:
                    m = max(m, img[yy][xx][3])
            if m > a:
                r, g, b, _ = img[y][x]
                k = a / m if m > 0 else 0
                out[y][x] = (r * k + OUTLINE[0] * (1 - k), g * k + OUTLINE[1] * (1 - k), b * k + OUTLINE[2] * (1 - k), m)
    return out


def finish(img):
    return [[(int(r + 0.5), int(g + 0.5), int(b + 0.5), int(a * 255 + 0.5)) for r, g, b, a in row] for row in img]


def rrect(x0, y0, x1, y1, r):
    def f(x, y):
        if x < x0 or x > x1 or y < y0 or y > y1:
            return False
        cx = min(max(x, x0 + r), x1 - r)
        cy = min(max(y, y0 + r), y1 - r)
        return (x - cx) ** 2 + (y - cy) ** 2 <= r * r
    return f


def ellipse(cx, cy, rx, ry):
    return lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1


def seg(ax, ay, bx, by, w):
    def f(x, y):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
        px, py = ax + t * dx, ay + t * dy
        return (x - px) ** 2 + (y - py) ** 2 <= w * w
    return f


def light_from_top_left(x0, y0, x1, y1):
    """Ombrage doux : plus clair en haut à gauche."""
    def f(x, y):
        u = (x - x0) / (x1 - x0)
        v = (y - y0) / (y1 - y0)
        return 1.12 - 0.28 * (0.45 * u + 0.55 * v)
    return f


def icon_packed():
    """Parachute plié : sac à dos olive vu de trois quarts, rabat, sangles, poignée rouge d'ouverture."""
    sh = light_from_top_left(0.2, 0.12, 0.8, 0.92)
    return [
        (rrect(0.20, 0.16, 0.80, 0.92, 0.10), OLIVE, sh),                     # corps du sac
        (rrect(0.18, 0.10, 0.82, 0.40, 0.09), OLIVE_L, sh),                   # rabat (voile pliée dessous)
        (rrect(0.20, 0.36, 0.80, 0.41, 0.01), OLIVE_D, None),                 # bord du rabat
        (rrect(0.31, 0.10, 0.39, 0.92, 0.02), STRAP, None),                   # sangles
        (rrect(0.61, 0.10, 0.69, 0.92, 0.02), STRAP, None),
        (rrect(0.27, 0.62, 0.73, 0.68, 0.01), STRAP, None),                   # sangle de poitrine
        (rrect(0.45, 0.60, 0.55, 0.70, 0.015), METAL, None),                  # boucle
        (ellipse(0.74, 0.50, 0.10, 0.075), RED, None),                        # poignée d'ouverture
        (ellipse(0.74, 0.50, 0.05, 0.03), OLIVE_D, None),
    ]


def icon_used():
    """Parachute à replier : tas de tissu olive et kaki froissé, suspentes emmêlées, sac vide."""
    sh = light_from_top_left(0.1, 0.3, 0.9, 0.95)
    return [
        (rrect(0.56, 0.52, 0.90, 0.92, 0.08), OLIVE_D, sh),                   # sac (vide) derrière
        (ellipse(0.40, 0.70, 0.32, 0.20), KHAKI, sh),                         # tissu
        (ellipse(0.30, 0.60, 0.20, 0.15), OLIVE, sh),
        (ellipse(0.54, 0.66, 0.18, 0.13), OLIVE_L, sh),
        (ellipse(0.36, 0.78, 0.22, 0.10), KHAKI_D, sh),
        (ellipse(0.22, 0.72, 0.10, 0.08), KHAKI, sh),
        (seg(0.14, 0.66, 0.62, 0.50, 0.009), LINE, None),                     # suspentes emmêlées
        (seg(0.62, 0.50, 0.82, 0.62, 0.009), LINE, None),
        (seg(0.22, 0.58, 0.70, 0.74, 0.009), LINE, None),
        (seg(0.30, 0.82, 0.66, 0.58, 0.009), LINE, None),
    ]


def canopy_img(frame_index=3, heading=30, K=12.0, figure=False):
    frames = C.frame_shapes()
    m = C.build_canopy(frames[frame_index][1], frames[frame_index][2], figure=figure)
    img, ax, ay = C.render(C.scene_tris(m, heading), K, ss=3, margin=2)
    return img, ax, ay


def save(path, img):
    C.save_img(path, img)


def upscale(img, k):
    return [[p for p in row for _ in range(k)] for row in img for _ in range(k)]


# ---------------------------------------------------------------- affiche (512 x 512)
FONT = {  # 5 x 7, une chaîne par ligne
    "K": ["X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"],
    "N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X", "X...X", "X...X"],
    "O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "X": ["X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"],
    "P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
    "A": [".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "R": ["XXXX.", "X...X", "X...X", "XXXX.", "X.X..", "X..X.", "X...X"],
    "C": [".XXX.", "X...X", "X....", "X....", "X....", "X...X", ".XXX."],
    "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "U": ["X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
    "E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
    " ": ["....."] * 7,
}


def text_into(canvas, text, x0, y0, scale, color, shadow=(20, 20, 16)):
    for dx, dy, col in ((max(1, scale // 3), max(1, scale // 3), shadow), (0, 0, color)):
        x = x0
        for ch in text:
            g = FONT[ch]
            for j, line in enumerate(g):
                for i, c in enumerate(line):
                    if c == "X":
                        for yy in range(scale):
                            for xx in range(scale):
                                px, py = x + i * scale + xx + dx, y0 + j * scale + yy + dy
                                if 0 <= px < len(canvas[0]) and 0 <= py < len(canvas):
                                    canvas[py][px] = col + (255,)
            x += 6 * scale


def text_width(text, scale):
    return len(text) * 6 * scale - scale


def paste(canvas, img, ox, oy):
    for y, row in enumerate(img):
        for x, p in enumerate(row):
            cx, cy = ox + x, oy + y
            if 0 <= cx < len(canvas[0]) and 0 <= cy < len(canvas) and p[3] > 0:
                a = p[3] / 255.0
                b = canvas[cy][cx]
                canvas[cy][cx] = (int(p[0] * a + b[0] * (1 - a)), int(p[1] * a + b[1] * (1 - a)),
                                  int(p[2] * a + b[2] * (1 - a)), 255)


def poster(N=512):
    rnd = random.Random(7)
    canvas = []
    for y in range(N):
        t = y / (N - 1)
        # ciel poussiéreux : gris-bleu en haut, jaune sale près de l'horizon
        top, bot = (128, 140, 146), (204, 190, 150)
        c = tuple(int(top[i] + (bot[i] - top[i]) * t ** 1.4) for i in range(3))
        canvas.append([c + (255,)] * N)
    # parking à étages (silhouette, à gauche) : 10 niveaux, dalles et piliers
    gx0, gx1, gtop = 0, int(N * 0.40), int(N * 0.30)
    for y in range(gtop, N):
        for x in range(gx0, gx1):
            lvl = (y - gtop) * 10 // max(1, N - gtop)
            band = (y - gtop) % ((N - gtop) // 10)
            col = (74, 76, 74) if band < 5 else (54, 56, 56)
            if band >= 5 and (x // 26) % 2 == 1 and band < (N - gtop) // 10 - 2:
                col = (30, 32, 34)                            # ouvertures entre les piliers
            canvas[y][x] = col + (255,)
    # arbres au loin (à droite)
    for k in range(14):
        cx = int(N * 0.45 + rnd.random() * N * 0.58)
        cy = int(N * 0.86 + rnd.random() * N * 0.06)
        r = int(14 + rnd.random() * 18)
        for y in range(cy - r, N):
            for x in range(cx - r, cx + r):
                if 0 <= x < N and 0 <= y < N and ((x - cx) ** 2 + (y - cy) ** 2 <= r * r or y > cy):
                    canvas[y][x] = (58, 70, 46, 255)
    # la voile et le parachutiste
    img, ax, ay = canopy_img(3, 30, K=46, figure=True)
    ox = int(N * 0.60 - ax)
    oy = int(N * 0.31)
    paste(canvas, img, ox, oy)
    # titre
    sc = 8
    for word, y in (("KNOX", 18), ("PARACHUTE", 18 + 8 * sc + 6)):
        text_into(canvas, word, (N - text_width(word, sc)) // 2 if word == "KNOX" else (N - text_width(word, sc)) // 2,
                  y, sc, (236, 226, 190))
    return canvas


# ---------------------------------------------------------------- sons
SR = 44100


def save_wav(name, samples, gain=0.85):
    os.makedirs(SND, exist_ok=True)
    peak = max(1e-9, max(abs(v) for v in samples))
    with wave.open(os.path.join(SND, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v / peak * gain)) * 32767)) for v in samples))


def noise(n, seed, smooth=0.85):
    """Souffle : bruit blanc adouci (filtre passe-bas simple), normalisé."""
    rnd = random.Random(seed)
    out, v = [], 0.0
    for _ in range(n):
        v = smooth * v + (1 - smooth) * rnd.uniform(-1, 1)
        out.append(v)
    peak = max(1e-9, max(abs(x) for x in out))
    return [x / peak for x in out]


def highpass(x, k=0.9):
    out, pi, po = [], 0.0, 0.0
    for v in x:
        o = k * (po + v - pi)
        out.append(o); pi, po = v, o
    return out


def flap(t0, dur, amp, seed, out):
    """Un claquement de tissu : bruit sec qui monte vite et retombe, avec un petit choc grave."""
    n = int(SR * dur)
    nz = highpass(noise(n, seed, 0.55), 0.8)
    s = int(SR * t0)
    for i in range(n):
        if s + i >= len(out):
            break
        e = min(1.0, i / (SR * 0.004)) * math.exp(-i / (SR * dur * 0.28))
        thump = math.sin(2 * math.pi * 85 * i / SR) * math.exp(-i / (SR * 0.03))
        out[s + i] += amp * (0.85 * nz[i] * e + 0.5 * thump)


def sound_open():
    dur = 1.1
    out = [0.0] * int(SR * dur)
    # le paquet s'arrache : souffle qui monte
    w = noise(len(out), 11, 0.92)
    for i in range(len(out)):
        t = i / SR
        out[i] += 0.35 * w[i] * min(1.0, t / 0.25) * math.exp(-max(0.0, t - 0.25) / 0.35)
    # la voile se déroule et claque, puis se tend d'un coup
    for k, (t0, d, a) in enumerate(((0.12, 0.08, 0.35), (0.24, 0.07, 0.45), (0.33, 0.07, 0.5),
                                    (0.41, 0.06, 0.55), (0.52, 0.16, 1.0))):
        flap(t0, d, a, 30 + k, out)
    return out


def sound_wind():
    """Vent sous la voile, 4 s, qui boucle sans raccord (fin fondue dans le début)."""
    dur, fade = 4.0, 0.5
    n, nf = int(SR * dur), int(SR * fade)
    raw = noise(n + nf, 21, 0.975)
    hiss = highpass(noise(n + nf, 22, 0.6), 0.95)
    sig = []
    for i in range(n + nf):
        t = i / SR
        swell = 0.75 + 0.25 * math.sin(2 * math.pi * t / 2.0) + 0.1 * math.sin(2 * math.pi * t / 0.7)
        sig.append(swell * (raw[i] + 0.08 * hiss[i]))
    out = sig[:n]
    for i in range(nf):                 # la fin se fond dans le début : la boucle ne s'entend pas
        k = i / nf
        out[i] = out[i] * k + sig[n + i] * (1 - k)
    return out


def sound_land():
    dur = 0.8
    out = [0.0] * int(SR * dur)
    for i in range(len(out)):
        t = i / SR
        out[i] += 0.9 * math.sin(2 * math.pi * (70 - 25 * t) * t) * math.exp(-t / 0.09)   # choc sourd
    rustle = highpass(noise(len(out), 41, 0.5), 0.85)
    for i in range(len(out)):
        t = i / SR
        out[i] += 0.35 * rustle[i] * math.exp(-max(0.0, t - 0.05) / 0.22) * min(1.0, t / 0.03)   # tissu qui retombe
    for k, t0 in enumerate((0.03, 0.11)):                                                   # deux pas
        flap(t0, 0.05, 0.3, 50 + k, out)
    return out


def main():
    os.makedirs(TEX, exist_ok=True)
    os.makedirs(IMG, exist_ok=True)
    # icônes des objets (32 x 32) et version agrandie pour le README
    packed = draw(32, icon_packed())
    used = draw(32, icon_used())
    can, _, _ = canopy_img(3, 30, K=8.0)
    deployed = C.fit(can, 32)
    for name, img in (("Parachute", packed), ("ParachuteDeployed", deployed), ("ParachuteUsed", used)):
        save(os.path.join(TEX, "Item_KP_%s.png" % name), img)
        save(os.path.join(IMG, "icone_%s.png" % name.lower()), upscale(img, 4))
    # icône et affiche du mod
    big, _, _ = canopy_img(3, 30, K=14.0)
    save(os.path.join(MOD, "icon.png"), C.fit(big, 64))
    pst = poster()
    save(os.path.join(MOD, "poster.png"), pst)
    save(os.path.join(IMG, "affiche.png"), pst)
    # sons
    save_wav("KP_Open.wav", sound_open())
    save_wav("KP_Wind.wav", sound_wind(), gain=0.7)
    save_wav("KP_Land.wav", sound_land())
    print("icônes, affiche et sons écrits dans %s (images du README : %s)" % (MOD, IMG))


if __name__ == "__main__":
    main()
