# Knox Parachute : pour développer

Organisation du dépôt, installation pour tester, commandes qui régénèrent la voile, les images et les sons, tests hors
jeu et contrôles.

## Organisation

| Dossier / fichier | Rôle |
|---|---|
| `mod/Contents/mods/KnoxParachute/42/` | le mod (`mod.info`, `media/`, `poster.png`, `icon.png`) |
| `mod/workshop.txt` | description de la page Workshop |
| `media/lua/shared/KnoxParachute/KP_Core.lua` | constantes du jeu et du mod, objets portés (`KP.swapWorn`), pose (`KP.setCanopyPose`), cases d'air (`KP.fillBelow`), sons |
| `media/lua/shared/KnoxParachute/KP_Net.lua` | messages joueur ↔ serveur (appel direct en solo) |
| `media/lua/shared/KnoxParachute/KP_CanopyData.lua` | images de la voile (généré par `make_canopy.py`) |
| `media/lua/client/KnoxParachute/KP_Client.lua` | ouverture, descente, pilotage, atterrissage, touche, reprise |
| `media/lua/client/KnoxParachute/KP_View.lua` | les voiles des autres joueurs (multijoueur) |
| `media/lua/client/KnoxParachute/KP_Render.lua` | dessin 3D et 2D des voiles |
| `media/lua/server/KnoxParachute/KP_Server.lua` | le serveur (vérifications, objet porté, chute de sa copie, relais) |
| `media/lua/server/KnoxParachute/KP_Loot.lua` | butin |
| `media/lua/shared/Translate/<LANGUE>/` | traductions (EN, FR, ES, ES_MX, ES_CL, PTBR, RU, CN) |
| `media/scripts/KnoxParachute/` | objets, recettes, sons, voile 3D (`KP_Canopy3D.txt`, généré) |
| `media/AnimSets/player/*/KP_Canopy*.xml` | pose sous la voile (attente, déplacement, chute, sous-états des mains) |
| `media/clothing/clothingItems/KP_ParachutePack.xml`, `media/fileGuidTable.xml` | le vêtement du parachute porté (aspect du sac ALICE du jeu) |
| `media/models_X/KnoxParachute/`, `media/textures/` | modèles de la voile (`.glb`), textures, icônes, images 2D de secours (générés) |
| `media/sound/` | sons synthétisés (générés) |
| `make_canopy.py`, `make_assets.py` | génèrent la voile 3D, ses images 2D, les icônes, l'affiche, les sons et des images de `docs/images/` |
| `tests/sim_kp.lua`, `tests/sim_mp.lua`, `tests/kp/` | bancs d'essai hors jeu (solo, multijoueur) |
| `dev/pose_anim.py` | pose d'une animation du jeu (fichier `.x`) : mains, coudes, vue par la caméra du jeu ; recherche des poses bras levés |
| `docs/` | documentation technique ([index](README.md)) |

## Installation pour tester

```sh
ln -s "$PWD/mod" ~/Zomboid/Workshop/KnoxParachute
```

Puis menu principal > Mods : cocher **Knox Parachute**. Lancer le jeu avec `-debug` pour les lignes `[KnoxParachute]`
de `~/Zomboid/console.txt` (voir [essais.md](essais.md#essais-en-jeu)).

## Régénérer

Python 3 standard, sans dépendance :

```sh
python3 -I make_canopy.py     # voile 3D (.glb), texture, images 2D, KP_CanopyData.lua, rendu_voile.png, voile_anim.png
python3 -I make_assets.py     # icônes, icon.png, poster.png (= docs/images/affiche.png), icônes de docs/images, sons
```

Cartes de `docs/images/` (outils du skill `pz-mod-docs`, à lancer depuis le dossier de ses scripts), en français
pour `README.fr.md` et docs/, en anglais (`.en.png`) pour `README.md` :

```sh
# où sauter : le toit du parking
python3 -I -B pz_map.py --point "12633,1976,9,Parking à étages (toit)" --lang fr --out …/docs/images/ou_sauter.png
python3 -I -B pz_map.py --point "12633,1976,9,Parking garage (roof)" --lang en --out …/docs/images/ou_sauter.en.png
# où trouver : tous les bâtiments des pièces de KP_Loot.lua
python3 -I -B pz_where.py --loot …/media/lua/server/KnoxParachute/KP_Loot.lua --json --examples 60 > where.json
```

Puis, à partir de `where.json` : un point par bâtiment pour les surplus de l'armée, les prêteurs sur gages (bureau et
réserve compris : mêmes bâtiments) et le vieux bunker ; les tentes et les dépôts de l'armée regroupés par site
(bâtiments à moins de 400 cases les uns des autres, point au centre) ; un point d'un autre type à moins de 200 cases
est décalé de 200 cases pour rester visible. Chaque point devient un `--point "x,y,0,<type>"` (types : « Surplus de
l'armée », « Prêteurs sur gages », « Sites de l'armée (tentes et dépôts) », « Vieux bunker de l'armée » ; en
anglais « Army surplus stores », « Pawn shops », « Army sites (tents and storage) », « Old army bunker » ; pas de
virgule dans un type, `pz_map.py` la recolle) :

```sh
python3 -I -B pz_map.py --overview --by-label --width 1000 --lang fr --point … --out …/docs/images/ou_trouver.png
python3 -I -B pz_map.py --overview --by-label --width 1000 --lang en --point … --out …/docs/images/ou_trouver.en.png
```

`--by-label` a 6 couleurs : garder 6 types au plus.

Vignettes de la série (`docs/images/serie/`) et bandeau des README : `serie_sync.py KnoxParachute` (skill
`pz-mod-docs`) ; ne pas écrire le bandeau à la main.

## Tests hors jeu

Lua 5.5 (`/opt/homebrew/bin/lua`) :

```sh
lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua              # solo
lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua              # multijoueur (--seed, --latency, --jitter)
lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua --selftest   # + versions cassées du mod
```

Ce que chaque banc vérifie : [essais.md](essais.md).

Pose d'une animation du jeu (sans lancer le jeu) : `python3 -I -B dev/pose_anim.py pose <fichier .x> 0.55` (mains et
coudes, vue par la caméra du jeu dans les 8 directions), `track` (la pose au fil de l'animation), `scan <dossier
anims_X/Bob>` (les poses où les deux mains sont le plus haut).

## Contrôles

Outils du skill `pz-mod-docs` (dans son dossier `scripts/`), lancés depuis la racine du dépôt :

```sh
python3 -I -B <scripts du skill>/check_readme.py .                                           # README.md, README.fr.md, liens de docs/
python3 -I -B <scripts du skill>/serie_sync.py --check KnoxParachute                         # bandeau de la série
python3 -I -B <scripts du skill>/check_translations.py . --game "<dossier Java du jeu>"      # traductions
python3 -I -B <scripts du skill>/kahlua_limits.py mod/Contents/mods/KnoxParachute/42/media/lua # limites de Kahlua
```

Avant une version : `KP.VERSION` (`KP_Core.lua`) = `modversion` de `mod.info` (le banc solo le vérifie), une entrée au
[CHANGELOG](../CHANGELOG.md), et la ligne « Version » des deux README.

## Image Workshop (`mod/preview.png`)

Carré 512 × 512 au style de la série Knox (gabarit B, réclame pulp de 1954), comme les bannières des README. Il est
fait par `make_bannieres.swift`, l'outil de bannières du skill `pz-mod-docs` de l'auteur (hors dépôt), à partir de
l'image du mod : `CARRES=1 <binaire> <sortie>`, lancé depuis le dossier du script (il charge ses polices), puis
`B/<clé>_512.png` copié en `mod/preview.png`. Les scripts d'images du dépôt ne l'écrivent pas.
