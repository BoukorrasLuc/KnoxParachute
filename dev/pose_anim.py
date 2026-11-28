"""Pose d'une animation du jeu (fichier .x texte de media/anims_X/Bob) : où sont les mains, et comment la caméra
du jeu les voit. Sert à choisir la pose sous la voile (Knox Parachute 0.1.2) sans lancer le jeu.

Cinématique directe : hiérarchie des os et matrices de repos (blocs Frame / FrameTransformMatrix), clés
d'animation (AnimationKey 0 = rotation w,x,y,z, 1 = échelle, 2 = position), convention DirectX (vecteurs
lignes, locale = échelle × rotation × translation, monde = locale × monde du parent). Le sens des quaternions
(directs ou conjugués) est choisi pour que la première clé de Bip01 redonne sa matrice de repos ; contrôlé sur
des animations connues : Bob_Idle (mains aux hanches), Bob_EmoteSalute_Formal (main droite au front),
Bob_EmoteWaveHi (main gauche levée). Échelle : os de la tête à 1,55 m au-dessus des pieds.

Commandes (python3 -I -B dev/pose_anim.py …) :
  pose  FICHIER.x [FRACTION]   mains, coudes, épaules dans le repère du corps (cm : latéral vers la droite,
                               avant, haut, par rapport à l'os de la tête) à FRACTION de la durée (défaut 0,5) ;
                               puis, pour les 8 directions du personnage, la hauteur À L'ÉCRAN de chaque main
                               par rapport au sommet de la tête (px au zoom 1 ; négatif = sous le sommet).
  track FICHIER.x [N]          bassin, tête, mains et pieds (cm, repère de l'origine) en N+1 instants :
                               pour trouver un passage où la pose ne bouge pas.
  scan  DOSSIER                toutes les animations du dossier : l'instant où les DEUX mains sont le plus haut,
                               debout, bassin à sa place de repos (moins de 15 cm de Bob_Idle).

Caméra du jeu (2:1, 1 case = 1 m, 1 étage = 96 px = 2,45 m au zoom 1) : x écran = (dx - dy) × 32,
y écran = (dx + dy) × 16 - dz × 39 ; le personnage regarde vers (cos a, sin a) dans le monde (x est, y sud),
sa droite est (-sin a, cos a)."""
import math
import os
import re
import sys

HEAD_TO_FEET_M = 1.55
HEAD_TOP_M = 0.22          # sommet de la tête au-dessus de l'os Bip01_Head, environ
IDLE_PELVIS_CM = (1, 103, 3)


def parse(path):
    txt = open(path, encoding="latin-1").read().replace("\r\n", "\n")
    m = re.search(r"^AnimationSet\s+\w+", txt, re.M)
    anim_start = m.start() if m else len(txt)
    body = txt[:anim_start]
    body = body[body.find("\nFrame "):]
    parent, bind, stack = {}, {}, []
    frame_re = re.compile(r"Frame\s+(\w+)\s*\{")
    ftm_re = re.compile(r"FrameTransformMatrix\s*\{([^}]*)\}")
    i = 0
    while i < len(body):
        fm = frame_re.match(body, i)
        if fm:
            name = fm.group(1)
            open_frames = [x for x in stack if x is not None]
            parent[name] = open_frames[-1] if open_frames else None
            stack.append(name)
            i = fm.end()
            vals = [float(v) for v in re.findall(r"-?\d+\.\d+(?:e-?\d+)?", ftm_re.search(body, i).group(1))][:16]
            bind[name] = [vals[0:4], vals[4:8], vals[8:12], vals[12:16]]
            continue
        if body[i] == "{":
            stack.append(None)
        elif body[i] == "}" and stack:
            stack.pop()
        i += 1
    anims = {}
    for am in re.finditer(r"Animation\s*\{\s*\{\s*(\w+)\s*\}(.*?)\n \}", txt[anim_start:], re.S):
        keys = {}
        for km in re.finditer(r"AnimationKey\s*\w*\s*\{\s*(\d+);\s*(\d+);(.*?)\}", am.group(2), re.S):
            keys[int(km.group(1))] = [(int(r.group(1)), [float(v) for v in r.group(3).split(",")])
                                      for r in re.finditer(r"(\d+);(\d+);([-\d.,e ]+);;", km.group(3))]
        anims[am.group(1)] = keys
    end = max((rows[-1][0] for k in anims.values() for rows in k.values() if rows), default=0)
    tps = re.search(r"AnimTicksPerSecond\s*\{\s*(\d+)", txt)
    return parent, bind, anims, end, int(tps.group(1)) if tps else 4800


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def qmat(w, x, y, z, conj):
    if conj:
        x, y, z = -x, -y, -z
    n = math.sqrt(w * w + x * x + y * y + z * z) or 1
    w, x, y, z = w / n, x / n, y / n, z / n
    m = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[m[0][0], m[1][0], m[2][0], 0], [m[0][1], m[1][1], m[2][1], 0], [m[0][2], m[1][2], m[2][2], 0], [0, 0, 0, 1]]


def sample(rows, t):
    if not rows:
        return None
    if t <= rows[0][0]:
        return rows[0][1]
    for (t0, v0), (t1, v1) in zip(rows, rows[1:]):
        if t0 <= t <= t1:
            f = (t - t0) / (t1 - t0) if t1 > t0 else 0
            if len(v0) == 4 and sum(a * b for a, b in zip(v0, v1)) < 0:
                v1 = [-v for v in v1]
            return [a + (b - a) * f for a, b in zip(v0, v1)]
    return rows[-1][1]


class Anim:
    def __init__(self, path):
        self.path = path
        self.parent, self.bind, self.anims, self.end, self.tps = parse(path)
        r = self.anims["Bip01"][0][0][1]
        errs = []
        for conj in (False, True):
            R = qmat(*r, conj=conj)
            errs.append((sum(abs(R[i][j] - self.bind["Bip01"][i][j]) for i in range(3) for j in range(3)), conj))
        self.conj = min(errs)[1]

    def local(self, bone, t):
        k = self.anims.get(bone)
        if not k or 0 not in k:
            return self.bind[bone]
        s = sample(k.get(1), t) or [1, 1, 1]
        tr = sample(k.get(2), t) or self.bind[bone][3][:3]
        S = [[s[0], 0, 0, 0], [0, s[1], 0, 0], [0, 0, s[2], 0], [0, 0, 0, 1]]
        T = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [tr[0], tr[1], tr[2], 1]]
        return mul(mul(S, qmat(*sample(k.get(0), t), conj=self.conj)), T)

    def world(self, fraction):
        t = self.end * fraction
        out = {}

        def w(b):
            if b not in out:
                p = self.parent.get(b)
                out[b] = mul(self.local(b, t), w(p)) if p else self.local(b, t)
            return out[b]
        for b in self.bind:
            w(b)
        return {b: m[3][:3] for b, m in out.items()}


def sub(a, b): return [x - y for x, y in zip(a, b)]
def dot(a, b): return sum(x * y for x, y in zip(a, b))


def unit(a):
    n = math.sqrt(dot(a, a)) or 1
    return [x / n for x in a]


def body_frame(P):
    """Repère du corps : haut (pieds → tête), droite (épaule gauche → droite), avant (vers les orteils)."""
    feet = [(a + b) / 2 for a, b in zip(P["Bip01_L_Foot"], P["Bip01_R_Foot"])]
    head = P["Bip01_Head"]
    up = unit(sub(head, feet))
    scale = HEAD_TO_FEET_M / dot(sub(head, feet), up)
    right = sub(P["Bip01_R_UpperArm"], P["Bip01_L_UpperArm"])
    right = unit(sub(right, [u * dot(right, up) for u in up]))
    toe = sub([(a + b) / 2 for a, b in zip(P["Bip01_L_Toe0"], P["Bip01_R_Toe0"])], feet)
    fwd = unit(sub(toe, [u * dot(toe, up) for u in up]))
    fwd = unit(sub(fwd, [r * dot(fwd, right) for r in right]))
    return head, up, right, fwd, scale


def cmd_pose(path, fraction=0.5):
    a = Anim(path)
    P = a.world(fraction)
    head, up, right, fwd, scale = body_frame(P)

    def local(b):
        d = sub(P[b], head)
        return [dot(d, right) * scale, dot(d, fwd) * scale, dot(d, up) * scale]
    print(f"== {os.path.basename(path)} à {fraction:.2f} de {a.end / a.tps:.2f} s")
    for b in ("Bip01_L_Hand", "Bip01_R_Hand", "Bip01_L_Forearm", "Bip01_R_Forearm", "Bip01_L_UpperArm", "Bip01_R_UpperArm"):
        x, y, z = local(b)
        print(f"   {b[6:]:12s} latéral {x * 100:+5.0f} cm  avant {y * 100:+5.0f} cm  haut {z * 100:+5.0f} cm")
    names = ["E", "SE", "S", "SO", "O", "NO", "N", "NE"]
    cells, worst = [], 999
    for k in range(8):
        ang = math.radians(45 * k)
        fx, fy = math.cos(ang), math.sin(ang)
        rx, ry = -fy, fx

        def screen(bx, by, bz):
            wx, wy = bx * rx + by * fx, bx * ry + by * fy
            return (wx - wy) * 32, (wx + wy) * 16 - bz * 39
        top = screen(0, 0, HEAD_TOP_M)[1]
        hl = top - screen(*local("Bip01_L_Hand"))[1]
        hr = top - screen(*local("Bip01_R_Hand"))[1]
        worst = min(worst, hl, hr)
        cells.append(f"{names[k]}: G {hl:+4.0f} D {hr:+4.0f}")
    print("   mains au-dessus du sommet de la tête, à l'écran (px, zoom 1) : " + " | ".join(cells))
    print(f"   la main la plus basse à l'écran, toutes directions : {worst:+.0f} px")


def cmd_track(path, n=12):
    a = Anim(path)
    k = HEAD_TO_FEET_M / 0.76 * 100
    for i in range(n + 1):
        fr = i / n
        P = a.world(fr)
        c = lambda b: "[" + ", ".join(f"{v * k:4.0f}" for v in P[b]) + "]"
        print(f"t={fr:.2f}: bassin {c('Bip01')} tête {c('Bip01_Head')} mainG {c('Bip01_L_Hand')} mainD {c('Bip01_R_Hand')} "
              f"piedG {c('Bip01_L_Foot')} piedD {c('Bip01_R_Foot')}")


def cmd_scan(folder):
    k = HEAD_TO_FEET_M / 0.76 * 100
    out = []
    for f in sorted(os.listdir(folder)):
        if not f.endswith(".x"):
            continue
        try:
            a = Anim(os.path.join(folder, f))
        except Exception:
            continue
        if "Bip01_L_Hand" not in a.bind:
            continue
        best = None
        for i in range(13):
            P = {b: [v * k for v in p] for b, p in a.world(i / 12).items()}
            if math.dist(P["Bip01"], IDLE_PELVIS_CM) > 15 or P["Bip01_Head"][1] < 150:
                continue
            hl, hr, head = P["Bip01_L_Hand"], P["Bip01_R_Hand"], P["Bip01_Head"]
            m = min(hl[1], hr[1]) - head[1]
            sep = math.dist((hl[0], hl[2]), (hr[0], hr[2]))
            if best is None or m > best[0]:
                best = (m, i / 12, sep)
        if best and best[0] > 5:
            out.append((best, f, a.end / a.tps))
    out.sort(reverse=True)
    for (m, fr, sep), f, dur in out:
        print(f"{f:42s} t={fr:.2f} de {dur:5.2f} s : les deux mains à +{m:.0f} cm au moins au-dessus de l'os de la tête, écart {sep:.0f} cm")


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("pose", "track", "scan"):
        print(__doc__)
        sys.exit(2)
    if sys.argv[1] == "pose":
        cmd_pose(sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 0.5)
    elif sys.argv[1] == "track":
        cmd_track(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 12)
    else:
        cmd_scan(sys.argv[2])
