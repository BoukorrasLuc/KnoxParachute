"""Construit la voile du parachute de Knox Parachute (Python standard, sans dépendance).

Usage :
    python3 -I make_canopy.py [dossier du mod .../Contents/mods/KnoxParachute/42] [dossier d'images du README]

Par défaut : mod/Contents/mods/KnoxParachute/42 et docs/images (dans ce dépôt).

Le jeu sait dessiner un objet en 3D n'importe où dans le monde (Render3DItem), mais seulement un modèle
SANS squelette (immobile). La voile est donc une suite de modèles immobiles (.glb), un par image, que le
Lua enchaîne comme un dessin animé : 3 images d'ouverture (la voile se gonfle) puis 6 images de
« respiration » (le tissu se gonfle et se détend un peu, la voile se balance doucement), en boucle.
C'est la méthode de Dragon Bloodline (même auteur), qui marche en jeu (son CHANGELOG 0.2.1).

La voile : un dôme un peu carré (vue de dessus : un carré aux coins arrondis, 5 cases de large), fait de
16 fuseaux de nylon vert armée (« olive drab ») tous de la même couleur, comme une voile de surplus de
l'armée : chaque fuseau d'un lot de teinture un peu différent, le sommet passé au soleil, le bas sali par
les atterrissages, des coutures discrètes, une bande de renfort à mi-hauteur, un ourlet en bas et une
cheminée fermée au sommet (texture peinte, un fuseau par colonne). 16 suspentes descendent des coutures
jusqu'à deux élévateurs (sangles) accrochés aux épaules du personnage. Le dessous du tissu est un deuxième
maillage tourné vers l'intérieur : la voile se voit des deux côtés même si le jeu ne dessine qu'une face.

Sorties (dans le dossier 42/ du mod) :
  media/models_X/KnoxParachute/KP_Canopy_<o0..o2|b0..b5>.glb   une image = un modèle 3D immobile
  media/textures/KnoxParachute/KP_Canopy.png                    texture peinte (un fuseau par colonne)
  media/textures/KnoxParachute/KP_Canopy2D_<image>_<d>.png      images 2D de secours (option 3D coupée)
  media/textures/Item_KP_Canopy.png                             icône des objets cachés (diagnostic)
  media/scripts/KnoxParachute/KP_Canopy3D.txt                    un « model » et un objet caché par image
  media/lua/shared/KnoxParachute/KP_CanopyData.lua               noms des images, ancrage des images 2D
Et dans le dossier d'images du README : rendu_voile.png (vue de trois quarts, fond transparent) et
voile_anim.png (animation APNG de la respiration).

Repères (ceux de Dragon Bloodline, docs/modele3d.md de ce dépôt-là, établis dans le code du jeu) :
  - fichier .glb : +Y = haut, +X = avant (cap du personnage), -Z = gauche ; 1 unité = 1 case
    (script de modèle : scale = 1.0, undoCoreScale = true : le jeu multiplie par 1,5 puis par 2/3) ;
  - 1 étage = 2,449 unités (Core.DoPushIsoStuff : z * 2.4494900703430176) ;
  - origine du modèle = les pieds du personnage : le Lua dessine la voile à la position du joueur ;
  - Render3DItem(objet, case, x, y, z, rot) : rot en degrés, 0 = vers l'est, 90 = vers le sud.
"""
import json, math, os, struct, sys, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(HERE, "mod", "Contents", "mods", "KnoxParachute", "42")
IMG = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(HERE, "docs", "images")
MODULE = "KnoxParachute"
LEVEL = 2.44949          # hauteur d'un étage, en cases

# ---------------------------------------------------------------- forme de la voile
HALF = 2.5               # demi-largeur de la voile (cases) : 5 cases de large
SQUARE = 2.6             # exposant du « carré arrondi » (2 = cercle, plus grand = plus carré)
GORES = 16               # fuseaux de tissu (et suspentes)
SKIRT_Y = 4.30           # hauteur du bas de la voile au-dessus des pieds (cases) : 1,75 étage
DOME_H = 1.15            # hauteur du dôme au-dessus du bas
VENT = 0.12              # rayon relatif de la cheminée (sommet)
RISER_TOP = (0.0, 2.05)  # (avant, haut) du haut des élévateurs
RISER_BOTTOM = (0.0, 1.22)  # ... et de leur bas, aux épaules (le personnage mesure 1,47 case)
RISER_SIDE = 0.20        # écart gauche / droite des élévateurs (cases)
LINE_W = 0.022           # épaisseur d'une suspente
RISER_W = 0.045          # épaisseur d'un élévateur

# Positions le long d'un fuseau (0 et 1 = coutures) : les bandes 0-0,07 et 0,93-1 sont la couture.
GORE_S = [0.0, 0.07, 0.5, 0.93, 1.0]
# Anneaux du sommet (VENT) jusqu'au bas (1.0) : 0,53-0,57 = bande de renfort, 0,96-1 = ourlet.
RINGS = [VENT, 0.24, 0.38, 0.53, 0.57, 0.71, 0.85, 0.96, 1.0]

# ---------------------------------------------------------------- couleurs : texture peinte (un fuseau par colonne)
# Chaque fuseau a sa colonne de GORE_PX pixels dans la texture : u va d'une couture à l'autre, v du sommet
# (en haut) à l'ourlet (en bas) ; coutures, bande de renfort et ourlet y sont peints. Sous le tissu, une
# rangée de cases de couleur unie (suspentes, sangles, cheminée, personnage des aperçus).
# Sens des UV : (0, 0) = coin haut gauche de l'image, comme glTF (vérifié en jeu par Dragon Bloodline 0.3.1).
TEX_W, TEX_H = 512, 256
GORE_PX = TEX_W // GORES         # 32 pixels par fuseau
FAB_H = 224                      # hauteur peinte du tissu
PAD = 2                          # marge de chaque colonne (filtrage, mipmaps)
CELL = 16                        # cases de couleur unie
FLAT_Y = 232                     # rangée des cases unies
SLOTS = ["fabric", "line", "webbing", "vent", "u_seam", "body", "skin"]
SLOT = {n: i for i, n in enumerate(SLOTS)}


def _h(*k):
    """Hasard fixe (0..1) tiré d'entiers : la même texture à chaque génération."""
    return (zlib.crc32(struct.pack("<%di" % len(k), *k)) & 0xFFFFFF) / float(0xFFFFFF)


def _noise(x, y, seed):
    """Bruit de valeur lissé (0..1), une cellule par unité."""
    xi, yi = int(math.floor(x)), int(math.floor(y))
    tx, ty = x - xi, y - yi
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b, c, d = _h(xi, yi, seed), _h(xi + 1, yi, seed), _h(xi, yi + 1, seed), _h(xi + 1, yi + 1, seed)
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def _fbm(x, y, seed, octaves=3):
    """Somme de bruits (0..1 environ) : marbrures, taches."""
    t, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        t += amp * _noise(x * 2 ** o, y * 2 ** o, seed + 17 * o)
        tot += amp
        amp *= 0.5
    return t / tot


def _mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def _mul(c, k):
    return tuple(c[i] * k for i in range(3))


def _plane(g, s, rho):
    """Position du point du tissu vue de dessus, en cases (bruit continu d'un fuseau à l'autre)."""
    th = 2 * math.pi * (g + s) / GORES
    return rho * HALF * math.cos(th), rho * HALF * math.sin(th)


def _seams(c, s, rho, tape, line, band, hem):
    """Coutures peintes : bande de couture des fuseaux (s < 0,07 ou > 0,93) avec le pli au bord, bande de
    renfort (rho 0,53 à 0,57) piquée sur ses deux bords, ourlet (0,96 à 1)."""
    e = min(s, 1.0 - s)
    if e < 0.07:
        c = _mul(c, line if e < 0.036 else tape)
    if 0.53 <= rho <= 0.57:
        c = _mul(c, band * (0.86 if min(rho - 0.53, 0.57 - rho) < 0.006 else 1.0))
    if rho >= 0.96:
        c = _mul(c, hem)
    return c


# Variante « surplus de l'armée » : vert armée passé, uni (la couleur du sac ALICE du jeu, #65633A).
COLORS = {
    "line": (64, 64, 54),        # suspentes
    "webbing": (72, 72, 50),     # élévateurs (sangles)
    "vent": (58, 58, 40),        # cheminée du sommet
    "u_seam": (48, 48, 34),      # dessous de la cheminée
    "body": (78, 84, 70),        # (aperçu seulement) personnage
    "skin": (196, 160, 128),
}
OD = (108, 104, 70)              # vert armée
OD_FADED = (142, 138, 110)       # le même, passé au soleil
DIRT = (84, 74, 54)              # terre, boue


def fabric(g, s, rho):
    """Couleur du tissu du fuseau g au point (s, rho)."""
    c = _mul(OD, 0.93 + 0.14 * _h(g, 1))                       # lot de teinture du fuseau
    c = _mix(c, (112, 100, 66), 0.5 * _h(g, 2))                # un peu plus brun pour certains
    x, y = _plane(g, s, rho)
    fade = max(0.0, 1.0 - rho / 0.8) ** 1.1 * (0.55 + 0.45 * _fbm(x * 0.6, y * 0.6, 3))
    c = _mix(c, OD_FADED, 0.75 * fade)                         # sommet décoloré
    dirt = max(0.0, (rho - 0.72) / 0.28) * _fbm(x * 1.4, y * 1.4, 5)
    c = _mix(c, DIRT, 0.45 * dirt)                             # bas sali
    c = _mul(c, 0.93 + 0.12 * _fbm(x * 3.0, y * 3.0, 7))        # marbrure du tissu
    if _fbm(x * 0.9, y * 0.9, 11) > 0.68:                      # quelques taches
        c = _mul(c, 0.9)
    return _seams(c, s, rho, tape=0.90, line=0.74, band=0.86, hem=0.78)


# Images : nom, demi-largeur relative, hauteur du dôme relative, hauteur du bas, phase de respiration (ou None)
OPEN_FRAMES = [("o0", 0.30, 1.90, 3.55), ("o1", 0.60, 1.35, 3.95), ("o2", 0.88, 1.06, 4.20)]
BREATH_N = 6
OPEN_MS = 160            # durée d'une image d'ouverture
BREATH_MS = 420          # durée d'une image de respiration (cycle de 2,5 s)
K2D = 30                 # images 2D : pixels par case
DIRS_2D = [0, 45]        # caps des images 2D (la voile est presque symétrique d'un quart de tour)


# ---------------------------------------------------------------- petits calculs
def vadd(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def vsub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def vmul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    l = math.sqrt(dot(a, a))
    return (a[0] / l, a[1] / l, a[2] / l) if l > 1e-12 else (0.0, 1.0, 0.0)


def f32(x):
    return struct.unpack("<f", struct.pack("<f", x))[0]


def superellipse(theta):
    """Rayon (relatif) du carré arrondi dans la direction theta."""
    c, s = abs(math.cos(theta)), abs(math.sin(theta))
    return 1.0 / (c ** SQUARE + s ** SQUARE) ** (1.0 / SQUARE)


def rot_x(p, a):
    c, s = math.cos(a), math.sin(a)
    return (p[0], p[1] * c - p[2] * s, p[1] * s + p[2] * c)


def rot_z(p, a):
    c, s = math.cos(a), math.sin(a)
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2])


class Mesh:
    """Sommets (position, normale, couleur) et triangles. Les normales sont la moyenne des faces voisines
    d'un même morceau (fuseau, suspente) : lisse dans un fuseau, arête franche aux coutures."""

    def __init__(self):
        self.pos, self.slot, self.uv, self.faces = [], [], [], []
        self.nacc = []

    def vert(self, p, slot, uv=None):
        self.pos.append(p)
        self.slot.append(slot)
        self.uv.append(uv if uv is not None else slot_uv(slot))
        self.nacc.append((0.0, 0.0, 0.0))
        return len(self.pos) - 1

    def tri(self, a, b, c):
        self.faces.append((a, b, c))
        n = cross(vsub(self.pos[b], self.pos[a]), vsub(self.pos[c], self.pos[a]))
        for i in (a, b, c):
            self.nacc[i] = vadd(self.nacc[i], n)

    def quad(self, a, b, c, d):
        self.tri(a, b, c)
        self.tri(a, c, d)

    def normals(self):
        return [norm(n) for n in self.nacc]


# ---------------------------------------------------------------- la voile d'une image
def canopy_surface(theta, rho, shape):
    """Point du dessus de la voile (repère .glb) pour un angle theta et un rayon relatif rho."""
    half, dome, skirt, phase, s = shape["half"], shape["dome"], shape["skirt"], shape["phase"], shape["s"]
    b = shape["bulge"]
    r = half * superellipse(theta) * rho
    # le tissu se gonfle entre deux coutures (s = position dans le fuseau, 0 et 1 = coutures)
    puff = math.sin(math.pi * s)
    r *= 1.0 + b * puff * (0.35 + 0.65 * rho)
    y = skirt + dome * max(0.0, 1.0 - rho * rho) ** 0.62
    y += 0.05 * b / 0.035 * puff * (1.0 - rho * rho)
    # festons du bord : entre deux suspentes, l'ourlet remonte un peu
    y += shape["scallop"] * puff * max(0.0, (rho - 0.8) / 0.2) ** 2
    return (r * math.cos(theta), y, -r * math.sin(theta))


def build_canopy(shape, sway=(0.0, 0.0), figure=False):
    m = Mesh()
    inner = 0.03                                      # épaisseur du tissu (dessous décalé vers l'intérieur)
    skirt_pts = []
    for g in range(GORES):
        top_ids, bot_ids = [], []
        for ri, rho in enumerate(RINGS):
            rt, rb = [], []
            for si, s in enumerate(GORE_S):
                theta = 2 * math.pi * (g + s) / GORES
                sh = dict(shape, s=s)
                p = canopy_surface(theta, rho, sh)
                # normale approchée (vers l'extérieur du dôme) pour décaler le dessous
                q = canopy_surface(theta, min(1.0, rho + 0.01), sh)
                tdir = norm(vsub(q, p))
                side = norm((-math.sin(theta), 0.0, -math.cos(theta)))
                n = norm(cross(side, tdir))
                # vers l'extérieur du dôme (le centre du bas de la voile est à l'intérieur) : avec l'ancien test
                # (n[1] < 0 et rho < 0,9), le dessous passait devant le dessus entre rho 0,9 et l'ourlet
                if dot(n, vsub(p, (0.0, shape["skirt"], 0.0))) < 0:
                    n = vmul(n, -1)
                rt.append(p)
                rb.append(vsub(p, vmul(n, inner)))
            top_ids.append(rt)
            bot_ids.append(rb)
        # bandes : dessus (tournées vers l'extérieur) et dessous (vers l'intérieur), peintes dans la colonne du
        # fuseau (coutures, renfort et ourlet compris). Les sommets sont partagés dans tout le fuseau : l'éclairage
        # y est lisse, avec une arête nette entre deux fuseaux (la couture).
        shared = {}

        def v(side, ri, si):
            k = (side, ri, si)
            if k not in shared:
                p = (top_ids if side == "t" else bot_ids)[ri][si]
                shared[k] = m.vert(p, "fabric", fabric_uv(g, GORE_S[si], RINGS[ri]))
            return shared[k]
        for ri in range(len(RINGS) - 1):
            for si in range(len(GORE_S) - 1):
                ia, ib = v("t", ri, si), v("t", ri, si + 1)
                ic, id_ = v("t", ri + 1, si + 1), v("t", ri + 1, si)
                m.quad(ia, id_, ic, ib)                 # dessus : normale vers le haut / l'extérieur
                ia, ib = v("b", ri, si), v("b", ri, si + 1)
                ic, id_ = v("b", ri + 1, si + 1), v("b", ri + 1, si)
                m.quad(ia, ib, ic, id_)                 # dessous : sens inverse
        skirt_pts.append(top_ids[-1][0])
        # cheminée fermée (sommet) : un éventail jusqu'au centre, plus sombre
        top = (0.0, shape["skirt"] + shape["dome"] * 1.0 - 0.02, 0.0)
        ring = top_ids[0]
        ic = m.vert(top, "vent")
        ids = [m.vert(p, "vent") for p in ring]
        for i in range(len(ids) - 1):
            m.tri(ic, ids[i], ids[i + 1])               # dessus : normale vers le haut
        ic = m.vert(vsub(top, (0, inner, 0)), "u_seam")
        ids = [m.vert(p, "u_seam") for p in bot_ids[0]]
        for i in range(len(ids) - 1):
            m.tri(ic, ids[i + 1], ids[i])               # dessous : vers le bas
    # élévateurs (aux épaules) et suspentes (des élévateurs aux coutures du bas)
    risers = []
    for side in (-1, 1):
        top = (RISER_TOP[0], RISER_TOP[1], side * RISER_SIDE)
        bot = (RISER_BOTTOM[0], RISER_BOTTOM[1], side * (RISER_SIDE - 0.04))
        strut(m, bot, top, RISER_W, "webbing")
        risers.append(top)
    for p in skirt_pts:
        attach = risers[0] if p[2] < 0 else risers[1]
        strut(m, attach, p, LINE_W, "line")
    if figure:
        add_figure(m)
    # léger balancement : rotation autour des épaules (le personnage reste fixe)
    pivot = (0.0, RISER_BOTTOM[1], 0.0)
    ax, az = sway
    if ax or az:
        out = []
        for i, p in enumerate(m.pos):
            if m.slot[i] in ("body", "skin"):
                out.append(p)
                continue
            q = vsub(p, pivot)
            q = rot_x(q, ax)
            q = rot_z(q, az)
            out.append(vadd(q, pivot))
        m.pos = out
        m.nacc = [(0.0, 0.0, 0.0)] * len(m.pos)
        for a, b, c in m.faces:
            n = cross(vsub(m.pos[b], m.pos[a]), vsub(m.pos[c], m.pos[a]))
            for i in (a, b, c):
                m.nacc[i] = vadd(m.nacc[i], n)
    return m


def strut(m, a, b, w, slot):
    """Tige fine de section triangulaire de a à b (suspente, sangle)."""
    d = norm(vsub(b, a))
    up = (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)
    u = norm(cross(d, up))
    v = norm(cross(d, u))
    corners = []
    for k in range(3):
        ang = 2 * math.pi * k / 3
        corners.append(vadd(vmul(u, math.cos(ang) * w), vmul(v, math.sin(ang) * w)))
    for k in range(3):
        c0, c1 = corners[k], corners[(k + 1) % 3]
        i0 = m.vert(vadd(a, c0), slot)
        i1 = m.vert(vadd(a, c1), slot)
        i2 = m.vert(vadd(b, c1), slot)
        i3 = m.vert(vadd(b, c0), slot)
        m.quad(i0, i1, i2, i3)


def add_figure(m):
    """Silhouette du personnage (APERÇUS SEULEMENT, jamais dans le jeu) : jambes, corps, bras levés, tête."""
    def box(c, size, slot):
        x, y, z = c
        sx, sy, sz = size
        pts = [(x + dx * sx, y + dy * sy, z + dz * sz) for dx in (-0.5, 0.5) for dy in (-0.5, 0.5) for dz in (-0.5, 0.5)]
        idx = [m.vert(p, slot) for p in pts]
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            m.quad(*(idx[i] for i in f))
    box((0.0, 0.40, -0.09), (0.16, 0.80, 0.14), "body")
    box((0.0, 0.40, 0.09), (0.16, 0.80, 0.14), "body")
    box((0.0, 1.02, 0.0), (0.24, 0.50, 0.40), "body")
    box((0.0, 1.38, 0.0), (0.20, 0.22, 0.20), "skin")
    box((0.0, 1.55, -0.21), (0.10, 0.55, 0.10), "body")
    box((0.0, 1.55, 0.21), (0.10, 0.55, 0.10), "body")


def frame_shapes():
    """Les 9 images : 3 d'ouverture, 6 de respiration (avec un léger balancement)."""
    frames = []
    for name, kh, kd, sk in OPEN_FRAMES:
        frames.append((name, {"half": HALF * kh, "dome": DOME_H * kd, "skirt": sk, "phase": 0.0,
                              "bulge": 0.02, "scallop": 0.05}, (0.0, 0.0)))
    for k in range(BREATH_N):
        ph = 2 * math.pi * k / BREATH_N
        frames.append(("b%d" % k, {"half": HALF * (1 - 0.022 * math.sin(ph)), "dome": DOME_H * (1 + 0.05 * math.sin(ph)),
                                   "skirt": SKIRT_Y + 0.04 * math.sin(ph), "phase": ph,
                                   "bulge": 0.035 * (1 + 0.25 * math.cos(ph)), "scallop": 0.16 * (1 + 0.2 * math.cos(ph))},
                       (math.radians(2.2) * math.sin(ph), math.radians(1.4) * math.cos(ph))))
    return frames


# ---------------------------------------------------------------- .glb (glTF 2.0 binaire)
COMP_SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
TYPE_N = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def slot_uv(name):
    """Centre de la case de couleur unie d'un emplacement (rangée FLAT_Y de la texture)."""
    return ((SLOT[name] * CELL + CELL / 2) / TEX_W, (FLAT_Y + CELL / 2) / TEX_H)


def fabric_uv(g, s, rho):
    """Point du tissu -> texture : colonne du fuseau g (s = 0 et 1 : coutures), du sommet (VENT) à l'ourlet (1)."""
    u = (g * GORE_PX + PAD + s * (GORE_PX - 2 * PAD)) / TEX_W
    v = (PAD + (rho - VENT) / (1.0 - VENT) * (FAB_H - 2 * PAD)) / TEX_H
    return (u, v)


def glb_bytes(name, pos, nrm, uv, faces):
    nv = len(pos)
    itype, ifmt = (5123, "H") if nv < 65536 else (5125, "I")
    pb = b"".join(struct.pack("<3f", *p) for p in pos)
    nb = b"".join(struct.pack("<3f", *n) for n in nrm)
    ub = b"".join(struct.pack("<2f", *t) for t in uv)
    ib = b"".join(struct.pack("<3" + ifmt, *f) for f in faces)
    views, blob = [], b""
    for data, target in ((pb, 34962), (nb, 34962), (ub, 34962), (ib, 34963)):
        while len(blob) % 4:
            blob += b"\x00"
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        blob += data
    while len(blob) % 4:
        blob += b"\x00"
    p32 = [tuple(f32(c) for c in p) for p in pos]
    mn = [min(p[k] for p in p32) for k in range(3)]
    mx = [max(p[k] for p in p32) for k in range(3)]
    js = {
        "asset": {"version": "2.0", "generator": "make_canopy.py (Knox Parachute)"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [0]}],
        "nodes": [{"name": name, "mesh": 0}],
        "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2},
                                                   "indices": 3, "material": 0, "mode": 4}]}],
        "materials": [{"name": "KP_Canopy", "doubleSided": True,
                       "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0,
                                                "roughnessFactor": 1.0}}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": nv, "type": "VEC3", "min": mn, "max": mx},
            {"bufferView": 1, "componentType": 5126, "count": nv, "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": nv, "type": "VEC2"},
            {"bufferView": 3, "componentType": itype, "count": len(faces) * 3, "type": "SCALAR"},
        ],
        "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}],
    }
    jb = json.dumps(js, separators=(",", ":")).encode("utf-8")
    while len(jb) % 4:
        jb += b" "
    total = 12 + 8 + len(jb) + 8 + len(blob)
    return (b"glTF" + struct.pack("<II", 2, total) + struct.pack("<II", len(jb), 0x4E4F534A) + jb
            + struct.pack("<II", len(blob), 0x004E4942) + blob)


def read_glb(path):
    data = open(path, "rb").read()
    jl = struct.unpack_from("<I", data, 12)[0]
    js = json.loads(data[20:20 + jl])
    bl = struct.unpack_from("<I", data, 20 + jl)[0]
    return js, data[28 + jl:28 + jl + bl]


def read_accessor(js, binc, i):
    a = js["accessors"][i]
    v = js["bufferViews"][a["bufferView"]]
    fmt = {5126: "f", 5123: "H", 5125: "I"}[a["componentType"]]
    n = TYPE_N[a["type"]]
    off = v["byteOffset"] + a.get("byteOffset", 0)
    size = COMP_SIZE[a["componentType"]] * n
    return [struct.unpack_from("<%d%s" % (n, fmt), binc, off + k * size) for k in range(a["count"])]


def check_glb(path, pos, faces):
    """Relit le fichier et le confronte à la spécification glTF 2.0 (format binaire)."""
    data = open(path, "rb").read()
    err = []
    if data[:4] != b"glTF" or struct.unpack_from("<I", data, 4)[0] != 2:
        err.append("en-tête")
    if struct.unpack_from("<I", data, 8)[0] != len(data):
        err.append("longueur totale")
    jl, jt = struct.unpack_from("<II", data, 12)
    if jt != 0x4E4F534A or jl % 4:
        err.append("morceau JSON")
    bl, bt = struct.unpack_from("<II", data, 20 + jl)
    if bt != 0x004E4942 or bl % 4 or 28 + jl + bl != len(data):
        err.append("morceau BIN")
    js, binc = read_glb(path)
    prim = js["meshes"][0]["primitives"][0]
    P = read_accessor(js, binc, prim["attributes"]["POSITION"])
    N = read_accessor(js, binc, prim["attributes"]["NORMAL"])
    T = read_accessor(js, binc, prim["attributes"]["TEXCOORD_0"])
    I = [i[0] for i in read_accessor(js, binc, prim["indices"])]
    pa = js["accessors"][prim["attributes"]["POSITION"]]
    if pa["min"] != [min(p[k] for p in P) for k in range(3)] or pa["max"] != [max(p[k] for p in P) for k in range(3)]:
        err.append("POSITION min/max")
    if not (len(P) == len(N) == len(T)) or len(I) % 3 or max(I) >= len(P):
        err.append("attributs ou indices")
    if any(abs(math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) - 1) > 2e-3 for n in N):
        err.append("normales non unitaires")
    if any(not (0 <= t[0] <= 1 and 0 <= t[1] <= 1) for t in T):
        err.append("UV hors de [0, 1]")
    if [tuple(I[k:k + 3]) for k in range(0, len(I), 3)] != [tuple(f) for f in faces]:
        err.append("faces relues différentes")
    if err:
        raise RuntimeError("%s : %s" % (path, ", ".join(err)))
    return len(data)


# ---------------------------------------------------------------- PNG
def write_png(path, w, h, rgba):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += rgba[y * w * 4:(y + 1) * w * 4]

    def chunk(t, c):
        return struct.pack(">I", len(c)) + t + c + struct.pack(">I", zlib.crc32(t + c) & 0xFFFFFFFF)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


def save_img(path, img):
    write_png(path, len(img[0]), len(img), bytearray(c for row in img for p in row for c in p))


def texel(x, y):
    """Couleur d'un pixel de la texture : tissu (colonnes des fuseaux) ou case unie."""
    if y < FLAT_Y:
        g = x // GORE_PX
        s = min(1.0, max(0.0, ((x % GORE_PX) + 0.5 - PAD) / (GORE_PX - 2 * PAD)))
        rho = VENT + min(1.0, max(0.0, (y + 0.5 - PAD) / (FAB_H - 2 * PAD))) * (1.0 - VENT)
        return fabric(g, s, rho)
    k = x // CELL
    return COLORS.get(SLOTS[k], COLORS["vent"]) if k < len(SLOTS) else COLORS["vent"]


def texture_rgba():
    px = bytearray()
    for y in range(TEX_H):
        for x in range(TEX_W):
            c = texel(x, y)
            px += bytes((max(0, min(255, int(c[0] + 0.5))), max(0, min(255, int(c[1] + 0.5))),
                         max(0, min(255, int(c[2] + 0.5))), 255))
    return px


_TEXPIX = []


def tex_sample(u, v):
    """Texture lue en (u, v), filtrage bilinéaire (images 2D et aperçus)."""
    if not _TEXPIX:
        raw = texture_rgba()
        _TEXPIX.append([tuple(raw[i:i + 3]) for i in range(0, len(raw), 4)])
    t = _TEXPIX[0]
    fx, fy = u * TEX_W - 0.5, v * TEX_H - 0.5
    x0, y0 = int(math.floor(fx)), int(math.floor(fy))
    tx, ty = fx - x0, fy - y0
    xa, xb = min(TEX_W - 1, max(0, x0)), min(TEX_W - 1, max(0, x0 + 1))
    ya, yb = min(TEX_H - 1, max(0, y0)), min(TEX_H - 1, max(0, y0 + 1))
    a, b, c, d = t[ya * TEX_W + xa], t[ya * TEX_W + xb], t[yb * TEX_W + xa], t[yb * TEX_W + xb]
    return tuple((a[k] * (1 - tx) + b[k] * tx) * (1 - ty) + (c[k] * (1 - tx) + d[k] * tx) * ty for k in range(3))


# ---------------------------------------------------------------- dessin 2D (caméra du jeu)
SQ2 = math.sqrt(0.5)
SIN30, COS30 = 0.5, math.sqrt(3) / 2
CAM = (SQ2 * COS30, SQ2 * COS30, SIN30)        # vers la caméra (monde : x est, y sud, z haut ; en cases)
LIGHT = norm((0.15, -0.35, 1.0))
OUTLINE = (34, 34, 26)


def to_world(p, heading_deg):
    """Repère .glb (x avant, y haut, -z gauche) -> monde du jeu (x est, y sud, z haut), pour un cap donné."""
    a = math.radians(heading_deg)
    hx, hy = math.cos(a), math.sin(a)
    fwd, up, left = p[0], p[1], -p[2]
    # gauche du personnage qui regarde vers (hx, hy) : (hy, -hx) (y vers le sud)
    return (fwd * hx + left * hy, fwd * hy - left * hx, up)


def project(w):
    s = (w[0] + w[1]) * SQ2
    return ((w[0] - w[1]) * SQ2, s * SIN30 - w[2] * COS30, s * COS30 + w[2] * SIN30)


def shade(n):
    """Facteur de lumière des images 2D (la couleur vient de la texture, lue pixel par pixel)."""
    n = norm(n)
    if dot(n, CAM) < 0:                        # face vue de dos
        n = vmul(n, -1)
    dif = max(0.0, dot(n, LIGHT))
    return 0.48 + 0.10 * n[2] + 0.62 * dif


def scene_tris(m, heading, origin=(0.0, 0.0, 0.0)):
    nrm = m.normals()
    tris = []
    for a, b, c in m.faces:
        pts = [vadd(to_world(m.pos[i], heading), origin) for i in (a, b, c)]
        ks = [(m.uv[i][0], m.uv[i][1], shade(to_world(nrm[i], heading))) for i in (a, b, c)]
        tris.append((pts[0], pts[1], pts[2], ks))
    return tris


def rasterize(tris, W, H, ox, oy, sc):
    zbuf = [-1e9] * (W * H)
    cbuf = [None] * (W * H)
    for A, B, C, ks in tris:
        pts = []
        for p in (A, B, C):
            u, v, dep = project(p)
            pts.append((ox + u * sc, oy + v * sc, dep))
        (x0, y0, d0), (x1, y1, d1), (x2, y2, d2) = pts
        k0, k1, k2 = ks
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-9:
            continue
        inv = 1.0 / area
        xmin, xmax = max(0, int(math.floor(min(x0, x1, x2)))), min(W - 1, int(math.ceil(max(x0, x1, x2))))
        ymin, ymax = max(0, int(math.floor(min(y0, y1, y2)))), min(H - 1, int(math.ceil(max(y0, y1, y2))))
        for y in range(ymin, ymax + 1):
            py = y + 0.5
            for x in range(xmin, xmax + 1):
                px = x + 0.5
                w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) * inv
                if w0 < 0:
                    continue
                w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) * inv
                if w1 < 0:
                    continue
                w2 = 1.0 - w0 - w1
                if w2 < 0:
                    continue
                dep = w0 * d0 + w1 * d1 + w2 * d2
                i = y * W + x
                if dep > zbuf[i]:
                    zbuf[i] = dep
                    f = w0 * k0[2] + w1 * k1[2] + w2 * k2[2]
                    t = tex_sample(w0 * k0[0] + w1 * k1[0] + w2 * k2[0], w0 * k0[1] + w1 * k1[1] + w2 * k2[1])
                    cbuf[i] = (min(255.0, t[0] * f), min(255.0, t[1] * f), min(255.0, t[2] * f))
    return cbuf


def bounds(tris):
    us, vs = [], []
    for t in tris:
        for p in t[:3]:
            u, v, _ = project(p)
            us.append(u)
            vs.append(v)
    return min(us), max(us), min(vs), max(vs)


def render(tris, K, ss=2, margin=3, outline=True, box=None):
    """Image RVBA (lignes de tuples) et position (ax, ay) en pixels de l'origine (les pieds)."""
    umin, umax, vmin, vmax = box or bounds(tris)
    w = int(math.ceil((umax - umin) * K)) + 2 * margin
    h = int(math.ceil((vmax - vmin) * K)) + 2 * margin
    ax, ay = margin - umin * K, margin - vmin * K
    W, H = w * ss, h * ss
    cbuf = rasterize(tris, W, H, ax * ss, ay * ss, K * ss)
    img = []
    for y in range(h):
        row = []
        for x in range(w):
            r = g = b = 0.0
            n = 0
            for j in range(ss):
                base = (y * ss + j) * W + x * ss
                for i in range(ss):
                    c = cbuf[base + i]
                    if c is not None:
                        r += c[0]; g += c[1]; b += c[2]; n += 1
            row.append((r / n, g / n, b / n, n / (ss * ss)) if n else (0.0, 0.0, 0.0, 0.0))
        img.append(row)
    if outline:
        img = add_outline(img)
    out = [[(int(r + 0.5), int(g + 0.5), int(b + 0.5), int(a * 255 + 0.5)) for r, g, b, a in row] for row in img]
    return out, ax, ay


def add_outline(img):
    """Contour sombre d'un pixel (lisible sur l'herbe comme sur la route)."""
    h, w = len(img), len(img[0])
    out = [row[:] for row in img]
    for y in range(h):
        for x in range(w):
            a = img[y][x][3]
            if a >= 0.999:
                continue
            m = 0.0
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < w and 0 <= yy < h:
                    m = max(m, img[yy][xx][3])
            oa = m * 0.8
            if oa > a:
                r, g, b, _ = img[y][x]
                k = a / oa if oa > 0 else 0
                out[y][x] = (r * k + OUTLINE[0] * (1 - k), g * k + OUTLINE[1] * (1 - k), b * k + OUTLINE[2] * (1 - k), oa)
    return out


# ---------------------------------------------------------------- fichiers du jeu
def write_text(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        f.write(text)


def scripts_text(names):
    L = ["/*",
         "    Knox Parachute : la voile ouverte en 3D (fichier généré par make_canopy.py, ne pas modifier à la main).",
         "    Une image = un modèle immobile (.glb) + un objet caché qui le porte (WorldStaticModel) : le Lua",
         "    (client/KnoxParachute/KP_Render.lua) crée ces objets avec instanceItem et les dessine avec",
         "    Render3DItem au-dessus de chaque parachutiste. Aucune table de butin ne les cite : ils",
         "    n'apparaissent jamais dans le monde ; Hidden = true les retire aussi de la liste d'objets du",
         "    mode debug (Item.DoParam lit « Hidden », jeu 42.22.2).",
         "    1 unité du .glb = 1 case : le jeu agrandit les modèles d'objets de 1,5 et undoCoreScale",
         "    multiplie scale par 2/3 (méthode vérifiée en jeu par Dragon Bloodline 0.2.1).",
         "*/",
         "module %s" % MODULE, "{"]
    for n in names:
        L += ["    model %s" % n, "    {",
              "        mesh = %s/%s," % (MODULE, n),
              "        texture = %s/KP_Canopy," % MODULE,
              "        static = true,", "        scale = 1.0,", "        undoCoreScale = true,", "    }", ""]
    for n in names:
        L += ["    item %s" % n, "    {",
              "        ItemType = base:normal,", "        Weight = 0,", "        Icon = KP_Canopy,", "        Hidden = true,",
              "        WorldStaticModel = %s.%s," % (MODULE, n), "    }", ""]
    L[-1:] = ["}", ""]
    return "\n".join(L)


def lua_num(x):
    s = "%.3f" % x
    s = s.rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def data_lua(open_names, breath_names, sprites, info):
    L = ["-- Knox Parachute : données de la voile (fichier généré par make_canopy.py, ne pas modifier à la main).",
         "--",
         "-- open, breathe : noms des images 3D (objets cachés du module KnoxParachute, scripts/KP_Canopy3D.txt) ;",
         "--   ouverture : open[1..3] à raison d'une image toutes les openMs millisecondes, puis breathe en boucle",
         "--   (une image toutes les breatheMs). Origine des modèles = les pieds du personnage.",
         "-- sprites[nom][cap] : image 2D de secours (option du jeu « Affichage des objets 3D » coupée), dessinée à",
         "--   pxPerTile pixels par case au zoom 1 : w, h = taille en pixels, ax, ay = position des pieds dans l'image.",
         "-- skirtLevels, topLevels : hauteur du bas et du sommet de la voile au-dessus des pieds, en étages.",
         "",
         "KnoxParachute = KnoxParachute or {}",
         "KnoxParachute.CANOPY = {"]
    L.append("    open = { %s }," % ", ".join('"%s"' % n for n in open_names))
    L.append("    breathe = { %s }," % ", ".join('"%s"' % n for n in breath_names))
    L.append("    openMs = %d, breatheMs = %d," % (OPEN_MS, BREATH_MS))
    L.append("    width = %s, skirtLevels = %s, topLevels = %s," % (lua_num(2 * HALF), lua_num(info["skirt"]), lua_num(info["top"])))
    L.append("    pxPerTile = %d," % K2D)
    L.append("    dirs = { %s }," % ", ".join(str(d) for d in DIRS_2D))
    L.append("    sprites = {")
    for n in open_names + breath_names:
        parts = []
        for d in DIRS_2D:
            s = sprites[(n, d)]
            parts.append("[%d] = { w = %d, h = %d, ax = %s, ay = %s }" % (d, s["w"], s["h"], lua_num(s["ax"]), lua_num(s["ay"])))
        L.append("        %s = { %s }," % (n, ", ".join(parts)))
    L.append("    },")
    L.append("}")
    L.append("")
    return "\n".join(L)


# ---------------------------------------------------------------- tout construire
def build():
    frames = frame_shapes()
    names_open = ["KP_Canopy_" + f[0] for f in frames if f[0].startswith("o")]
    names_breath = ["KP_Canopy_" + f[0] for f in frames if f[0].startswith("b")]
    models = os.path.join(MOD, "media", "models_X", MODULE)
    tex = os.path.join(MOD, "media", "textures", MODULE)
    os.makedirs(models, exist_ok=True)
    total = 0
    sprites = {}
    meshes = {}
    for key, shape, sway in frames:
        name = "KP_Canopy_" + key
        m = build_canopy(shape, sway)
        meshes[name] = (shape, sway)
        nrm = m.normals()
        uv = m.uv
        path = os.path.join(models, name + ".glb")
        with open(path, "wb") as f:
            f.write(glb_bytes(name, m.pos, nrm, uv, m.faces))
        total += check_glb(path, m.pos, m.faces)
        for d in DIRS_2D:
            img, ax, ay = render(scene_tris(m, d), K2D, ss=2)
            save_img(os.path.join(tex, "KP_Canopy2D_%s_%d.png" % (key, d)), img)
            sprites[(name, d)] = {"w": len(img[0]), "h": len(img), "ax": ax, "ay": ay}
        print("  %s : %d sommets, %d triangles" % (name, len(m.pos), len(m.faces)))
    print("%d modèles .glb, %d Ko en tout" % (len(frames), total // 1024))
    write_png(os.path.join(tex, "KP_Canopy.png"), TEX_W, TEX_H, texture_rgba())
    write_text(os.path.join(MOD, "media", "scripts", MODULE, "KP_Canopy3D.txt"), scripts_text(names_open + names_breath))
    info = {"skirt": SKIRT_Y / LEVEL, "top": (SKIRT_Y + DOME_H) / LEVEL}
    write_text(os.path.join(MOD, "media", "lua", "shared", MODULE, "KP_CanopyData.lua"),
               data_lua(names_open, names_breath, sprites, info))
    # icône des objets cachés (diagnostic) : la voile vue de trois quarts, en petit
    m = build_canopy(frames[3][1], (0.0, 0.0))
    img, _, _ = render(scene_tris(m, 30), 8.0, ss=3, margin=1)
    save_img(os.path.join(MOD, "media", "textures", "Item_KP_Canopy.png"), fit(img, 32))
    # images du README
    os.makedirs(IMG, exist_ok=True)
    m = build_canopy(frames[3][1], (0.0, 0.0), figure=True)
    img, _, _ = render(scene_tris(m, 30), 70, ss=2)
    save_img(os.path.join(IMG, "rendu_voile.png"), img)
    anim = []
    box = None
    tris_list = []
    for key, shape, sway in frames[3:]:
        mm = build_canopy(shape, sway, figure=True)
        tris_list.append(scene_tris(mm, 30))
    for t in tris_list:
        b = bounds(t)
        box = b if box is None else (min(box[0], b[0]), max(box[1], b[1]), min(box[2], b[2]), max(box[3], b[3]))
    for t in tris_list:
        img, _, _ = render(t, 44, ss=2, box=box)
        anim.append(img)
    write_apng(os.path.join(IMG, "voile_anim.png"), anim, BREATH_MS)
    print("images du README : %s" % IMG)


def fit(img, size):
    """Réduit (moyenne de pixels) et centre une image dans un carré size x size."""
    h, w = len(img), len(img[0])
    k = max(w, h) / float(size - 2)
    out = [[(0, 0, 0, 0)] * size for _ in range(size)]
    ow, oh = int(w / k), int(h / k)
    x0, y0 = (size - ow) // 2, (size - oh) // 2
    for y in range(oh):
        for x in range(ow):
            acc = [0.0, 0.0, 0.0, 0.0]
            n = 0
            for yy in range(int(y * k), min(h, int((y + 1) * k) + 1)):
                for xx in range(int(x * k), min(w, int((x + 1) * k) + 1)):
                    p = img[yy][xx]
                    a = p[3] / 255.0
                    acc[0] += p[0] * a; acc[1] += p[1] * a; acc[2] += p[2] * a; acc[3] += a
                    n += 1
            if n and acc[3] > 0:
                out[y0 + y][x0 + x] = (int(acc[0] / acc[3]), int(acc[1] / acc[3]), int(acc[2] / acc[3]), int(255 * acc[3] / n))
    return out


def write_apng(path, frames, delay_ms):
    """PNG animé (APNG) en vraies couleurs, toutes les images de la même taille."""
    h, w = len(frames[0]), len(frames[0][0])

    def chunk(t, c):
        return struct.pack(">I", len(c)) + t + c + struct.pack(">I", zlib.crc32(t + c) & 0xFFFFFFFF)

    def raw(img):
        b = bytearray()
        for row in img:
            b.append(0)
            for p in row:
                b += bytes(p)
        return zlib.compress(bytes(b), 9)
    out = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    out += chunk(b"acTL", struct.pack(">II", len(frames), 0))
    seq = 0
    for i, img in enumerate(frames):
        fc = struct.pack(">IIIIIHHBB", seq, w, h, 0, 0, delay_ms, 1000, 0, 0)
        out += chunk(b"fcTL", fc)
        seq += 1
        data = raw(img)
        if i == 0:
            out += chunk(b"IDAT", data)
        else:
            out += chunk(b"fdAT", struct.pack(">I", seq) + data)
            seq += 1
    out += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(out)


if __name__ == "__main__":
    build()
