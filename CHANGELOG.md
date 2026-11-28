# Journal des versions

Légende des tests en jeu : ✅ vérifié · ❌ problème · ⏳ pas encore testé

## 0.1.1 — 2026-11-28

Corrections après une relecture neuve du code de la 0.1.0 (13 points, chacun revérifié dans le code du jeu
42.22 avant d'être corrigé). Rien n'a encore été testé en jeu : la 0.1.0 non plus.

**Corrigé**
- **Pilotage : plus de murs invisibles dans le ciel** (revue § 1). En l'air, le déplacement du jeu
  (`moveUnmodded`) teste les murs de la case qui existe *sous* le personnage (le sol, ou un toit plus bas :
  `IsoMovingObject.setCurrentSquareFromPosition` descend jusqu'à la première case qui existe) et refuse tout
  pas qui change cette case de plus d'un étage (`IsoGridSquare.testCollideAdjacent`). Résultat en 0.1.0 :
  une clôture du rez-de-chaussée arrêtait la voile à 6 étages, on ne pouvait ni survoler une maison plus
  basse ni s'éloigner d'une façade, et la fuite vers la rive au-dessus de l'eau butait sur le bord de l'eau
  (`CalculateCollide` refuse tout pas qui entre dans une case d'eau ou en sort). Maintenant le mod déplace
  lui-même le personnage (`setX` / `setY`, toujours 2,5 cases/s au plus : loin des 20 cases/s de
  l'anti-triche) et teste les murs **à sa hauteur** : à son étage (`isBlockedTo`, ou le mur du bon bord avec
  `getWall` quand une seule des deux cases existe), et aussi à l'étage du dessous quand il en est à moins de
  0,3 étage ; une rambarde n'arrête que juste au-dessus de son sol. Les vrais murs et les façades arrêtent
  toujours. ⏳ À voir en jeu sans le mode « traverser les murs ».
- **Multijoueur : ouverture à la touche après une longue chute libre** (revue § 3). Le serveur comparait la
  hauteur annoncée à celle de sa copie du joueur, à 3 étages près dans les deux sens ; or sa copie est en
  retard et à l'étage entier (la position part toutes les 200 ms, z arrondi en dessous) : à 10 étages/s, elle
  est 3 étages plus haut, et l'ouverture était refusée (le joueur s'écrasait). Maintenant : refus seulement
  au-dessus de la copie (1,5 étage de marge pour l'arrondi) ; en dessous, 3 étages plus ce que la chute
  annoncée (nouveau champ `f` du message `open`) a parcouru en 0,6 s.
- **Refus du serveur : plus de réouverture en boucle** (revue § 4). Après un refus, le parachute plié était
  toujours sur le dos : l'ouverture automatique repartait à l'image suivante (son, « Voile ouverte ! »,
  refus…) jusqu'au sol. Maintenant la voile se ferme une fois ; plus d'ouverture automatique avant d'être
  revenu au sol, et la touche K n'est de nouveau acceptée que 3 s plus tard.
- **Lumière des voiles des autres joueurs** (revue § 5). La voile était éclairée par la première case qui
  existe sous elle, souvent une case d'air créée par le mod en multijoueur (sans sol ni lumière du jeu) :
  voile trop sombre, voire noire. Maintenant : la lumière du sol sous la voile (première case pleine,
  `TreatAsSolidFloor`, comme Dragon Bloodline), sinon celle de l'étage 0 (`Render3DItem` prend la lumière de
  la case donnée : `ItemModelRenderer.init`, `IsoGridSquare.interpolateLight`).
- **Un 2e parachute plié enfilé en plein vol** (revue § 6). La descente continuait sous un parachute plié,
  qui restait plié à l'atterrissage : un saut sans repliage. Maintenant, dès que la voile ouverte n'est plus
  sur le dos (retirée, ou remplacée par un parachute plié), la voile se ferme, chez le joueur **et** sur le
  serveur (message `pos`) ; le parachute plié enfilé s'ouvre à son tour s'il reste 2 étages, et sert.
  En solo, l'anti-rafale du serveur (1,5 s entre deux ouvertures) ne s'applique plus.
- **La touche K agit à l'appui** (revue § 7) : `OnKeyStartPressed` au lieu de `OnKeyPressed`, qui part au
  *relâchement* (`GameKeyboard.update`, vérifié) ; garder K enfoncé n'ouvrait rien. Même événement que les
  actions du jeu (barre d'objets, menus radiaux).
- **Plus de message rouge sur K quand ça n'a pas de sens** (revue § 8) : au sol, ou sans tomber, K ne dit
  plus rien (K peut servir à un autre mod) ; « Il faut un parachute plié sur le dos » seulement pendant une
  chute.
- **Ouverture trop basse : la chute du jeu se voit** (revue § 9). Si le jeu va poser le personnage avec une
  vraie chute pendant l'ouverture, le mod lui rend la pose juste avant et efface `bLandAnimFinished` (comme
  `PlayerFallingState.enter`) : animation de chute et mise à genoux du jeu, au lieu d'un personnage debout et
  blessé ; plus de « Atterrissage réussi » dans ce cas. ⏳ À voir en jeu.
- **Repliage sans pièce de métal en main** (revue § 10) : action `PutInBag`, celle du jeu pour remballer une
  tente ou un sac de couchage (la toile fourrée dans un sac ouvert, bruit `CraftPackUnpack`).
  `MakeSheetSlingBag` (et `Making`, proposé par la revue) mettent `Base.CraftingMetalPart` dans la main.
- **Serveur : longues descentes et jeu figé** (revue § 11). La plus longue descente n'est plus fixée à 120 s
  (moins que 32 étages à 0,25 étage/s, la vitesse quand le jeu rame très fort) mais calculée : 32 étages à la
  vitesse la plus lente (option « Vitesse de descente » ou 0,25), + 25 % = 160 s. Une voile sans nouvelles
  depuis 10 s n'est plus montrée aux autres, mais la copie du joueur reste protégée jusqu'à la fin de cette
  plus longue descente, et la voile reprend dès qu'un message `pos` arrive (en 0.1.0 : protection arrêtée
  3 s plus tard).
- **Touches de secours** (revue § 12, en partie) : la touche de secours de chaque déplacement (Options >
  Touches, `Core.getAltKey`) pilote aussi.
- **README** (revue § 2) : « sur un bord sans rambarde, il suffit d'avancer dans le vide » était faux le plus
  souvent : le jeu arrête le pas au bord quand il n'a pas de case au-delà à cet étage, ou une case sans sol
  sans case en dessous (`testCollideAdjacent`, `CalculateCollide`). Le README dit maintenant d'enjamber la
  rambarde (tenir Interagir) et explique quand avancer dans le vide est refusé.

**Limites connues ajoutées** (pas de correction simple)
- Manette : ni pilotage ni touche d'ouverture (il reste l'ouverture automatique) ; écran partagé : seul le
  premier joueur a le parachute (revue § 12).
- Chute « ragdoll » (renversé près d'un bord) : la voile ne s'ouvre pas ; le jeu ne fait alors plus sa chute
  habituelle (`isbFalling` et `shouldBeFalling` faux), celle que le mod freine (revue § 13).

**Bancs d'essai**
- La carte simulée crée ses cases en hauteur comme le jeu (`IsoCell.PlaceLot` : là où il y a des tuiles, et
  leurs 8 voisines du même morceau de carte), avec les murs sur le bord ouest ou nord d'une case, une tour
  de 26 étages et un abri déplacé d'une case. Le déplacement suit les collisions du jeu sur les cases
  descendues (|dz| > 1, étage différent, murs, eau, voisine sans sol ni case dessous) et la position notée
  après `OnPlayerUpdate`, à une case par image au plus. Les touches suivent `GameKeyboard.update`
  (`OnKeyStartPressed` à l'appui, `OnKeyPressed` au relâchement), avec des touches de secours. Le code de
  la 0.1.0 échoue maintenant à 10 scénarios solo et au multijoueur.

**Tests hors jeu** (2026-11-28)
- ✅ `lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : 23 scénarios solo, dont 7 neufs —
  façade de la tour à la limite d'un morceau de carte (arrêt à 2 cm), survol d'une maison plus basse et
  atterrissage sur son toit (z = 2), flèches de secours (4,4 cases en 2,5 s), K gardée enfoncée (ouverture
  50 ms après l'appui), aucun message au sol, 2e parachute enfilé en l'air (les deux servent), chute dure
  pendant l'ouverture (pose rendue au jeu avant, à 4,4 étages/s) ; repliage `PutInBag` sans métal ; syntaxe
  Kahlua et 65 méthodes vérifiées dans Umbrella 42.22. Saut du toit du parking : ouverture 300 ms après le
  départ, 6,7 s de descente, impact 0.
- ✅ `lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : 12 étapes, dont 4 neuves avec un
  3e joueur à la tour — K à 12 étages/s acceptée par le serveur (et la règle vérifiée : 5 étages sous sa
  copie à 12 étages/s oui, 2,5 au-dessus non), refus une seule fois (1 demande, 1 son), 2e parachute enfilé
  (voile fermée chez le joueur et sur le serveur, plus aucun parachute plié ensuite), 11 s sans `pos`
  contre la façade (voile reprise, copie du serveur à 0,08 étage/s au plus, aucun dégât) ; voile des autres
  toujours éclairée par une case pleine ; graines 1 à 11, latence 0 à 300 ms + 300 ms.
- ✅ `lua tests/sim_mp.lua … --selftest` : 14 versions cassées du mod (dont 8 neuves : chaque correction
  retirée seule), toutes attrapées.

**Tests en jeu** (à faire, en plus de la liste de la 0.1.0)
- ⏳ Pilotage sans mode debug : glisser loin de la façade du parking, au-dessus d'une clôture et d'une maison
  plus basse ; la façade arrête toujours ; aucun recul ni saccade (le jeu ne doit pas annuler le `setX`).
- ⏳ Enjamber la rambarde du toit du parking (tenir Interagir) ; essayer d'avancer dans le vide ailleurs.
- ⏳ K gardée enfoncée en tombant (option « ouverture automatique » décochée) ; K au sol : aucun message.
- ⏳ Repliage : geste « remballer » avec un sac en main.
- ⏳ Multijoueur : voile d'un autre joueur bien éclairée, de jour et de nuit.

## 0.1.0 — 2026-11-28

Première version jouable : le parachute, sa voile en 3D, la recette, le butin, en solo et en multijoueur.
Plan : [docs/plan.md](docs/plan.md) ; recherches : [docs/recherche/](docs/recherche/README.md).

**Ajouté**
- Trois objets : **Parachute** (plié, porté au dos à la place d'un sac à dos, apparence du sac ALICE du jeu),
  **Parachute (voile ouverte)** (porté pendant la descente), **Parachute à replier** (après l'atterrissage).
- Ouverture automatique en tombant avec au moins 2 étages de vide sous les pieds (option de partie), ou à la
  touche **K** (Options > Mods > Knox Parachute) à partir de 1,5 étage.
- Descente à 1,3 étage par seconde (option « Vitesse de descente »), sans animation de chute ni dégâts :
  la vitesse de chute du jeu est plafonnée juste avant que le jeu la calcule, et les pieds sont posés au
  sol à vitesse nulle.
- Pilotage avec les touches de déplacement (2,5 cases par seconde au plus, les murs arrêtent), glissade lente
  sans touche, regard dans le sens de la glissade ; la voile évite de se poser dans l'eau près du sol.
- Pose sous la voile : bras levés (animation du jeu `Bob_EmoteSurrender`, nœuds du mod).
- Voile 3D dessinée par le jeu (9 images : ouverture, puis respiration), images 2D de secours, voile qui
  retombe à l'atterrissage ; sons synthétisés (ouverture, vent en boucle, atterrissage).
- Recettes « Coudre un parachute » (Couture 4 : un sac à dos vide parmi 15, 4 draps, 4 cordes, fil, ruban
  adhésif, aiguille et ciseaux gardés) et « Replier le parachute » (Couture 2, sans matériau).
- Butin de l'armée (surplus, prêteurs sur gages, dépôts et tentes de l'armée, vieux bunker) ; options de
  partie : ouverture automatique, vitesse de descente, multiplicateur de butin ; français et anglais.
- Multijoueur : le serveur change l'objet porté, protège sa copie du parachutiste contre les dégâts de
  chute et relaie la voile aux joueurs proches ; chaque joueur voit le parachutiste en l'air (cases créées,
  hauteur tenue, pose) et la voile ; reconnexion en l'air : reposé au sol sans dégâts. Solo : partie
  rechargée en l'air → voile rouverte.
- Journal `-debug` (lignes `[KnoxParachute]` dans `~/Zomboid/console.txt`) : ouverture, voile complètement
  ouverte, descente chaque seconde, atterrissage avec la vitesse maximale, dessin 3D ou 2D, et sur le serveur :
  open / land, compteurs de messages.

**Tests hors jeu** (2026-11-28)
- ✅ `lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : 16 scénarios solo — saut du toit du
  parking (ouverture 300 ms après le départ, 6,7 s de descente à 1,34 étage/s, impact 0), 7 cadences d'images
  (7 à 60), à-coups (images de 0,2 à 0,9 s), pilotage (2,50 cases/s au plus), mur, trop bas, touche K,
  mort en l'air, parachute retiré en plein vol, sauvegarde en l'air, eau, toit bas, option de vitesse (0,5 et
  1,25), dessin 2D, butin, scripts et traductions ; syntaxe Kahlua et 59 méthodes vérifiées dans Umbrella 42.22.
- ✅ `lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : serveur + parachutiste + témoin ;
  objet changé partout, témoin qui voit le parachutiste en l'air à 100 % des images (écart de hauteur
  médian 0,03 étage), aucun dégât sur le serveur (vitesse de chute de sa copie ≤ 0,08 étage/s), sons une fois chacun,
  messages forgés ignorés, mort et reconnexion en l'air ; graines 1 à 11, latence 0 à 300 ms + 300 ms.
- ✅ `lua tests/sim_mp.lua … --selftest` : 6 versions cassées du mod, toutes attrapées.

**Tests en jeu** (à faire)
- ⏳ Solo : objets et icônes, recette, saut du toit du parking de Louisville (enjamber la rambarde : maintenir
  Interagir), ouverture, pose bras levés, voile 3D (taille, sens, lumière), descente, pilotage, atterrissage,
  repliage, sons, option 3D coupée (2D), sauvegarde en l'air.
- ⏳ Multijoueur : « Héberger » + un deuxième ordinateur : le témoin voit le parachutiste et la voile, aucun
  dégât à l'atterrissage, objet changé chez tous.

## 0.0.1 — 2026-11-28

Création du dépôt : demande du joueur (un parachute pour sauter d'un bâtiment de 10 étages et bien atterrir,
fabriqué avec un sac à dos et des objets du jeu ; fonctionnel en solo et en multijoueur).
