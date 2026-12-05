# Knox Parachute : essais

Les bancs d'essai hors jeu, les versions cassées qu'ils doivent attraper, et les essais en jeu. Les **résultats**
version par version (✅, ❌, ⏳ avec leurs chiffres) restent dans le [CHANGELOG](../CHANGELOG.md) ; ici, ce que
chaque essai vérifie et ce qui reste à voir. Commandes : [developper.md](developper.md#tests-hors-jeu).

## Bancs hors jeu

Lua 5.5 (`/opt/homebrew/bin/lua`), jeu imité d'après le code du jeu 42.22.2.

- **Solo** (`tests/sim_kp.lua`, scénarios dans `tests/kp/scen_sp.lua`) : 25 scénarios — saut du toit du parking
  (ouverture environ 300 ms après le départ, 6,7 s de descente, impact 0), 7 cadences d'images (7 à 60), à-coups
  (images de 0,2 à 0,9 s), pilotage (2,5 cases/s au plus), murs et façade à la limite d'un morceau de carte, survol
  d'une maison plus basse, touches de secours, K gardée enfoncée, aucun message au sol, trop bas, mort en l'air,
  parachute retiré ou 2e parachute enfilé en plein vol, chute dure pendant l'ouverture, sauvegarde en l'air, eau,
  toit bas, option de vitesse (0,5 et 1,25), dessin 2D, lumière de la voile (cas j3 : toit avec une pièce dessous),
  pose (image fixe entre 0,50 et 0,60), butin et son option, scripts (objets, 2 recettes et 15 sacs, 3 sons, 9
  modèles de voile, objets du jeu vérifiés dans ses scripts), traductions (8 dossiers de langue, mêmes clés que EN,
  vouvoiement en français, `KP.VERSION` = `modversion` de `mod.info`), 5 nœuds d'animation ; syntaxe Kahlua et
  méthodes du jeu vérifiées dans Umbrella 42.22.
- **Multijoueur** (`tests/sim_mp.lua`, scénarios dans `tests/kp/scen_mp.lua`) : 13 étapes — serveur + parachutiste
  + témoin + un 3e joueur à la tour, dans des environnements Lua séparés ; graines 1 à 11, latence 0 + 0, 150 + 100
  et 300 + 300 ms. Objet changé partout, témoin qui voit le parachutiste en l'air (hauteur et place, corps dessiné,
  pose, voile éclairée par un vrai sol du dehors), aucun dégât sur le serveur (vitesse de chute de sa copie ≤ 0,08
  étage/s), sons une fois chacun, messages forgés ignorés, mort et reconnexion en l'air, K à 12 étages/s acceptée,
  refus une seule fois, 11 s sans `pos` contre une façade. Depuis la 0.1.10, le jeu imité fige chez le témoin la
  copie d'un joueur à un étage ou plus au-dessus du premier sol plein sous elle (x, y et case, comme à l'essai local
  du 05/12/2026) : le mod doit la tenir lui-même.
- **Contrôles communs** : depuis la 0.1.4, « personnage dessiné » (sa case à son étage à chaque image sous la voile ;
  depuis la 0.1.10, aussi chez le témoin pour la copie du parachutiste, sur au moins 95 % des images) ;
  depuis la 0.1.9, à la fin de chaque descente, aucune case d'air créée à l'étage 2 ou plus sans case en dessous
  (solo ; en multijoueur, chez les deux joueurs).
- La carte simulée crée ses cases en hauteur comme `IsoCell.PlaceLot` (là où il y a des tuiles, et leurs 8 voisines
  du même morceau de 8 × 8 cases), avec une tour de 26 étages ; le déplacement suit les collisions du jeu
  (`DoCollide`, `testCollideAdjacent`) ; depuis la 0.1.2, ses cases ont une lumière (dehors 0,8 ; pièce vue de dehors
  et case créée vide : 0).
- Fichiers repris du banc de Dragon Bloodline : `tests/kp/strict.lua`, `util.lua`, `net.lua`.

## Versions cassées (`--selftest`)

`lua tests/sim_mp.lua … --selftest` rejoue le banc multijoueur avec des versions cassées du mod (chaque correction
retirée seule) : chacune doit être attrapée. 6 en 0.1.0, 14 en 0.1.1, 16 en 0.1.2, 18 en 0.1.5 (selon le
CHANGELOG), 20 en 0.1.10. La 0.1.9 a été vérifiée par une mutation faite à la main (`KP.fillBelow` qui ne fait rien :
attrapée par les deux bancs).

**Relancé le 2026-12-04 sur la 0.1.9** (Lua 5.5.1) : bancs solo (25 scénarios) et multijoueur (13 étapes) OK ;
`--selftest` : **18 versions cassées sur 18 attrapées**, « OK ». Deux changements dans `tests/sim_mp.lua` ce jour-là :

- la version cassée « les autres joueurs ne créent pas de cases en l'air » retirait un texte qui n'existe plus dans
  `KP_View.lua` depuis la 0.1.9 (`squaresAround` réécrit avec `KP.fillBelow`) : elle était « attrapée pour une autre
  raison » (erreur Lua au chargement) et le selftest finissait en « ÉCHEC ». Elle remplace maintenant la case créée
  par `nil` (`sq = cell:createNewGridSquare(…)` → `sq = nil`) : attrapée (chez B, A retiré du monde sur 151 images /
  159) ;
- une version cassée de plus, pour la correction de la 0.1.9 : « cases d'air créées sans case en dessous (taches
  noires au sol) » (`KP.fillBelow` qui ne fait rien) : attrapée (chez A, 18 cases d'air sans case en dessous sur 96
  à l'étage 2 ou plus).

**Relancé le 2026-12-05 sur la 0.1.10** (Lua 5.5.1) : banc solo OK ; banc multijoueur OK (159 images : bien placé
100 %, voile 100 %, corps 100 %) ; l'ancien `KP_View.lua` de la 0.1.9 y échoue (bien placé sur 33 images / 159) ;
`--selftest` : **20 versions cassées sur 20 attrapées**, « OK ». Changements dans `tests/` :

- le jeu imité fige la copie distante en l'air (`tests/kp/game.lua`, `Process:updateRemote`) et imite
  `setCurrentSquareFromPosition` ; nouveau contrôle à l'étape (b) : « chez B, A dessiné (sa case à son étage) »
  (`tests/kp/scen_mp.lua`) ;
- deux versions cassées de plus : « copie distante : x, y laissés au jeu (comme jusqu'à la 0.1.9) » (bien placé sur
  33 images / 159) et « copie distante : case pas recalculée (suspentes vides) » (corps dessiné sur 46 images / 159) ;
- la version cassée « les autres joueurs ne tiennent pas la hauteur du parachutiste » retire `setZ` et `setLastZ`
  séparément (dans `KP_View.lua`, `setLastX` et `setLastY` les séparent maintenant) : attrapée (106 images / 159).

## Essais en jeu

Lancer le jeu avec `-debug` : les lignes `[KnoxParachute]` de `~/Zomboid/console.txt` décrivent chaque ouverture, la
voile complètement ouverte, la descente (une ligne par seconde), l'atterrissage avec la vitesse maximale, le dessin 3D
ou 2D, et sur le serveur : open / land, compteurs de messages. La ligne `player created … (mode sp, mod 0.1.10)` donne
la version chargée. À lire après un essai : `~/Zomboid/console.txt` ; une vidéo de l'écran aide beaucoup.

| Essai | Version | Ce qui a été fait | Résultats |
|---|---|---|---|
| 1er | 0.1.1, 2026-11-29, solo, `-debug` | journal, vidéo de l'écran, sauvegarde lue (en lecture seule) pour l'inventaire du personnage ; saut du parking, posé sur le toit d'un immeuble plus bas | CHANGELOG 0.1.2 |
| 2e | 0.1.3, 2026-11-29, solo, `-debug` | journal et vidéo ; saut du parking vers la rue | CHANGELOG 0.1.4 |
| 3e | 0.1.8, 2026-12-04 (soir), solo, `-debug`, deux séances avec Knox Visitor | journal | CHANGELOG 0.1.8 |
| 4e | 0.1.9, 2026-12-05, multijoueur local : serveur dédié et deux jeux sur un Mac | un joueur saute, l'autre regarde | ❌ chez l'observateur : suspentes vides, pas de glissade, puis glissade d'environ 4,5 cases au sol ; corrigé en 0.1.10 (CHANGELOG 0.1.10) |
| 5e | 0.1.10, 2026-12-05 (après-midi), multijoueur local, même installation | J1 saute de z = 8, J2 regarde à 9 cases ; relevé de la copie de J1 chez J2 toutes les 250 ms | ✅ la copie glisse (environ 0,8 case/s), sa case suit son étage en l'air, posée au point du sauteur, plus de glissade au sol, aucune erreur Lua ; corps : ✅ par le journal, ⏳ sur une image (CHANGELOG 0.1.10) |
| 6e | 0.1.10, 2026-12-05 (soir), multijoueur local, même installation, puis J1 sans `-debug` | sauts de z = 7 au camp, en regardant vers le bas de l'écran puis en tenant la touche « haut » ; debout sur un toit de Louisville à z = 9, sans parachute ; relevé des cases (vues, lumière) | ✅ plus de carrés noirs (0.1.9), parachutiste dessiné du début à la fin (0.1.4), pilotage à la touche « haut » sans le mode debug, corps sous la voile vu chez l'autre joueur sur une image (ses jambes, pendant la descente) ; le noir derrière le parachutiste est le champ de vision du jeu ([technique.md](technique.md#rester-visible)) |

### Reste à voir en jeu

- Le personnage visible du début à la fin d'un saut vers la rue (0.1.4 ; vu au-dessus de la forêt le 05/12/2026).
- Pilotage contre une façade, au-dessus d'une clôture et d'une maison plus basse ; aucun recul ni
  saccade (le jeu ne doit pas annuler le `setX`).
- Enjamber la rambarde du toit du parking (tenir Intéragir) ; essayer d'avancer dans le vide ailleurs ; fenêtre d'étage.
- K gardée enfoncée en tombant (option « Ouverture automatique » décochée) ; K au sol : aucun message.
- Repliage (geste « remballer ») ; pose avec une lampe ou un sac en main ; saut de nuit ; option 3D coupée (2D) ;
  sauvegarde en l'air.
- Textes vouvoyés (infobulles, message d'atterrissage, touche dans Options > Mods) ; langues ES, PTBR, RU, CN ; chinois
  (caractères absents de la police du jeu).
- Le parachute porté a toujours l'aspect du sac ALICE (personnage et au sol), sans erreur de vêtement au chargement ; un
  zombie campeur ou soldat en tenue du désert lâche un **sac ALICE** (0.1.6).
- Manette ; toits en pente.
- Multijoueur : voir [multijoueur.md](multijoueur.md#tester-à-plusieurs).
