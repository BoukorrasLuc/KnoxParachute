# Knox Parachute : comment ça marche

Le fonctionnement complet du mod, avec, pour chaque point, le code du jeu où il a été vérifié (jeu 42.22.2 ; les
classes Java sont lues dans `projectzomboid.jar`, sans rien recopier). Le README en garde un résumé pour les
joueurs. Les recherches faites avant d'écrire le mod sont dans [recherche/](recherche/README.md) ; le plan de la 0.1
dans [plan.md](plan.md). Légende : ✅ vu en jeu · ❌ problème vu en jeu · ⏳ pas encore vu en jeu.

## En une phrase

Sous la voile, le mod empêche le jeu de faire tomber le personnage plus vite qu'environ 1,3 étage par seconde, une
vitesse que le jeu ne considère pas comme une « chute » ; le reste (trouver le sol, les toits, les escaliers) est fait
par le jeu lui-même.

## Les trois objets

| | Objet (nom en jeu) | Identifiant | Ce que c'est |
|---|---|---|---|
| <img src="images/icone_parachute.png" width="64" alt="Icône du parachute plié"> | **Parachute** | `KnoxParachute.Parachute` | plié, il se porte au dos (à la place d'un sac à dos) ; c'est lui qu'on trouve ou qu'on coud |
| <img src="images/icone_parachutedeployed.png" width="64" alt="Icône de la voile ouverte"> | **Parachute (voile ouverte)** | `KnoxParachute.ParachuteDeployed` | porté pendant la descente, voile ouverte au-dessus de la tête ; jamais dans le butin |
| <img src="images/icone_parachuteused.png" width="64" alt="Icône du parachute à replier"> | **Parachute à replier** | `KnoxParachute.ParachuteUsed` | après l'atterrissage : la voile en vrac, à replier avant de resauter (objet normal, il ne se porte pas) |

- Ce sont trois objets parce que le jeu n'envoie aux autres joueurs que le **type** d'un objet porté, pas ses données
  de mod. Ils sont échangés comme le jeu change un vêtement de forme (`ISClothingExtraAction:complete` : retirer,
  ajouter, porter, `sendClothing`, `syncVisuals`) ; en multijoueur, seulement sur le serveur (`KP.swapWorn`,
  `KP_Core.lua`).
- Le parachute plié et la voile ouverte sont des **vêtements** (`base:clothing`, emplacement `base:back`), pas des
  sacs : rien à vider quand ils changent d'état. Poids 6 (porté : × 0,3 = 1,8, `EquippedOrWornEncumbranceMultiplier`) ;
  à replier : 7.
- **Un vêtement à soi depuis la 0.1.6** (`media/clothing/clothingItems/KP_ParachutePack.xml`, GUID déclaré dans
  `media/fileGuidTable.xml`) : maillage et texture du sac ALICE du jeu, par leur chemin, rien de copié. Avant, le
  parachute reprenait le vêtement `Bag_ALICEpack` du jeu ; or le jeu ne relie un vêtement qu'à **un** objet, le
  dernier lu (`ScriptManager.createClothingItemMap`, une `HashMap`) : les zombies dont la tenue porte le sac ALICE
  (campeurs, soldats en tenue du désert : `Camper`, `ArmyCamoDesert`, `TutorialDad` dans `media/clothing/clothing.xml`)
  pouvaient lâcher un parachute prêt à servir au lieu du sac. Corrigé : ils lâchent de nouveau leur sac ALICE ⏳.
- Modèle au sol : `WorldStaticModel = ALICE_Pack_Ground` (le modèle du jeu, par son nom).

## La chute du jeu

À chaque image, `IsoGameCharacter.updateFalling` ajoute la gravité (5,001 étages/s²) à la vitesse de chute, fait
descendre le personnage et, au sol, appelle `DoLand(vitesse)`. Sous 1,871 étage/s, `DoLand` ne fait rien (ni
animation, ni dégâts) ; au-dessus de 2,236, il y a des dégâts ; 5,917 (3,5 étages de chute libre) est mortel.
(vérifié : `IsoGameCharacter.updateFalling`, `DoLand`, `FallingConstants`, `IsoPlayer.handleLandingImpact` ;
recherche 01 § 1.)

## Freiner au bon moment

Dans une image, le jeu lance d'abord `OnPlayerUpdate` (le Lua des mods), puis `updateFalling`, puis `OnTick`. Le mod
remet donc la vitesse de chute à « cap » dans `OnPlayerUpdate`, juste avant que le jeu y ajoute g × durée de
l'image ; cap = 1,3 × l'option, mais jamais plus que 1,75 − g × durée : la vitesse reste sous 1,75, même à 7 images
par seconde (`KP.capFor`, jamais moins de 0,25 étage/s). Vérifié : `IsoPlayer.updateInternal2` déclenche
`OnPlayerUpdate` avant `IsoLivingCharacter.update` ; la durée est `GameTime.getTimeDelta`, la même que celle de la
chute ; banc : 7 à 60 images/s, à-coups de 0,9 s.

## Toucher le sol

Quand les pieds sont à moins d'une fois et demie la descente de la prochaine image, le mod les pose sur le sol
(vitesse 0) : le jeu « atterrit » alors à vitesse nulle (`DoLand(0)`). Le sol est celui que le jeu trouve
(`getHeightAboveFloor` : premier sol plein en dessous, toit plat, escalier).

## Ouverture

- Elle démarre quand le jeu fait tomber le porteur (`isbFalling`, vitesse ≥ 1,871 : environ 0,35 étage après le
  départ), avec au moins 2 étages de vide sous les pieds (ouverture automatique) ou 1,5 étage (touche) ; l'écart entre
  la vitesse et celle de la voile fond avec une constante de 0,15 s.
- Le cri de chute que le jeu lance au-dessus de 1,5 étage est coupé (`stopPlayerVoiceSound("DeathFall")`, comme le jeu
  à l'atterrissage ; vérifié : `PlayerFallingState.enter`, `IsoPlayer.handleLandingImpact`).
- La touche K est lue avec `OnKeyStartPressed`, l'événement de l'appui (vérifié : `GameKeyboard.update` ;
  `OnKeyPressed` part au relâchement). K est libre dans le jeu 42.22 (`media/lua/shared/keyBinding.lua`). Au sol, ou
  sans tomber, K ne dit rien (K peut servir à un autre mod) ; « Il faut un parachute plié sur le dos » seulement
  pendant une chute.
- Ouverture trop basse : si le jeu va poser le personnage avec une vraie chute pendant l'ouverture, le mod lui rend la
  pose juste avant (animation de chute et mise à genoux du jeu ; vérifié :
  `actiongroups/player/falling/to_idle.xml`, `to_knockeddown.xml`) ; pas de « Atterrissage réussi » dans ce cas.

## Se diriger

- Le mod déplace lui-même le personnage (`setX`, `setY`), 2,5 cases/s au plus (accélération 2,5 cases/s² ; sans
  touche, la voile avance droit devant à 0,8 case/s), et teste les murs **à sa hauteur** : entre deux cases voisines de
  son étage, `IsoGridSquare.isBlockedTo` (mur, fenêtre ou porte fermée), ou le mur du bon bord (`getWall`) quand une
  seule des deux cases existe ; une rambarde arrête seulement juste au-dessus de son sol (`isHoppableTo`, moins de
  0,45 étage) ; à moins de 0,3 étage au-dessus d'un étage, les murs de cet étage comptent aussi. Arrêté par un mur, il
  s'arrête à 2 cm.
- Touches : les touches de déplacement du jeu, principale et de secours (`Core.getAltKey`,
  `GameKeyboard.isKeyDown(String)`). Le personnage regarde dans le sens de la glissade.
- Pourquoi pas le déplacement du jeu (`moveUnmodded`) : en l'air, le jeu teste les murs de la case qui existe
  **sous** le personnage (le sol ou un toit plus bas), et refuse tout pas qui change cette case de plus d'un étage :
  des murs invisibles dans le ciel (une clôture du rez-de-chaussée arrêtait la voile à 6 étages en 0.1.0 ; vérifié :
  `IsoMovingObject.setCurrentSquareFromPosition`, `DoCollide`, `postupdate`, `IsoGridSquare.testCollideAdjacent`,
  `CalculateCollide`, `IsoCell.PlaceLot`).
- `setX` tient bon : le jeu note l'ancienne position après `OnPlayerUpdate` (`IsoGameCharacter.updateInternal`) et,
  si son propre test refuse le pas, il ramène le personnage à cette position-là.
- Les déplacements normaux sont coupés par `setBlockMovement(true)` (vérifié : `IsoPlayer.updateMovementFromInput`
  sort tout de suite ; méthode éprouvée en jeu par Dragon Bloodline 0.2.2). Pendant la descente, le personnage ne
  peut ni marcher, ni courir, ni attaquer.
- ✅ Vu en jeu (0.1.1, 2026-11-29 : 2,5 cases/s, 7 cases jusqu'au toit d'un immeuble plus bas ; 0.1.3 : glissade
  vers la rue) ; ⏳ pas encore contre une façade, ni sans le mode debug.

## Rester visible

- Le jeu ne dessine un personnage que si **sa case** est à l'écran, et il place cette case à l'écran à l'étage de la
  case, pas à celui du personnage (vérifié : `FBORenderCell.renderPlayer`, `IsoObject.isOnScreen`,
  `IsoGridSquare.IsOnScreen`). Au-dessus de la rue, il n'y a pas de case à l'étage du parachutiste : sa case est
  celle du sol (`IsoMovingObject.setCurrentSquareFromPosition` descend jusqu'à la première case qui existe), placée
  plusieurs étages plus bas ; la caméra suit le personnage, donc la case du sol sort de l'écran et le personnage
  disparaît, seule la voile reste (❌ vu en jeu en 0.1.3, de z = 8,6 à 4 environ).
- **Depuis la 0.1.4**, le mod crée des cases vides (sans sol) autour de lui, en 3 × 3, à son étage et à celui du
  dessous, prêtes avant qu'il y descende (`getCell():createNewGridSquare`, comme le jeu quand on construit en
  hauteur ; `KP_Client.keepVisible`) : une case sans sol ne l'arrête pas, le jeu cherche le sol plus bas
  (`IsoGameCharacter.getHeightAboveFloor`). Environ 100 cases par saut, qui restent dans la carte comme les cases
  d'air autour des immeubles. ⏳ à revoir en jeu.
- **Depuis la 0.1.9 : plus de taches noires sur le sol.** Sous chacune de ces cases, la colonne est remplie de cases
  vides jusqu'à l'étage 1 (`KP.fillBelow`, dans `KP_Client.keepVisible` et, pour les autres parachutistes, dans
  `KP_View`). Sans elle, le jeu prenait une case d'étage sans case juste en dessous pour un plafond
  (`FBORenderCutaways$ChunkLevelData.calculateOccludingSquares`, `getVisionMatrix(0, 0, -1)`) et ne dessinait plus
  le sol qu'elle cachait (`FBORenderOcclusion.isOccluded`) : des carrés noirs sur le sol autour d'un parachutiste
  haut dans le ciel, au-dessus du 2e étage (vu en jeu avec Dragon Bloodline 0.6.0, qui crée les mêmes cases). Ces
  cases ne bloquent rien. Les bancs vérifient à la fin de chaque descente qu'aucune case d'air créée à l'étage 2 ou
  plus n'est sans case en dessous. ✅ vu en jeu le 05/12/2026 (essai multijoueur local, avec et sans `-debug`) : plus
  de carrés noirs dans ce que voit le parachutiste.
- **Le noir derrière le parachutiste n'est pas un défaut du mod** (essai du 05/12/2026). De haut, la caméra montre
  surtout le sol loin vers le haut de l'écran (environ 3 cases par étage). Si le parachutiste regarde vers le bas de
  l'écran, ce sol est derrière lui, et le jeu le laisse noir tant qu'il ne l'a jamais vu : c'est son champ de vision
  (relevé sur ces cases : `isSeen`, `isCouldSee` et `isCanSee` faux, lumière 0). Même chose sans parachute, debout sur
  le toit d'un grand immeuble de Louisville à z = 9. Personnage retourné vers le haut de l'écran : les cases de son
  étage deviennent vues et éclairées (0,96) ; saut en tenant la touche « haut » : tout le sol est dessiné dès z ≈ 6.
  Les arbres de ces cases restent dessinés. Le mode debug n'y est pour rien (même chose sans `-debug`), la
  téléportation non plus (même chose après 10 s sur place). Dans les captures de Dragon Bloodline, le dragon volait
  vers le haut de l'écran : d'où le sol visible.
- **Chez les autres joueurs** (multijoueur), même règle pour la copie du parachutiste. Chaque joueur crée les cases
  d'air autour des parachutistes qu'il voit (`KP_View`) et tient leur copie, à chaque image, à la position prédite
  (dernier message du serveur prolongé avec sa vitesse) : la hauteur depuis la 0.1.0 ; **depuis la 0.1.10**, x et y
  aussi, et sa case recalculée (`setCurrentSquareFromPosition`) une fois la case d'air de son étage créée. En l'air,
  le jeu de l'observateur figeait cette copie (x et y au point du saut, case restée celle du toit ; pourquoi : pas
  trouvé) : ❌ vu en jeu avec la 0.1.9 (essai multijoueur local du 05/12/2026) : voile avec des suspentes vides et
  sans glissade, puis le parachutiste glissait d'environ 4,5 cases au sol après l'atterrissage. La voile des autres
  est dessinée à la place de la copie : elle glisse de nouveau avec elle. ✅ vu en jeu avec la 0.1.10 (même jour,
  l'après-midi) : la copie glisse pendant toute la descente, sa case suit son étage en l'air, elle se pose au point du
  sauteur ; le corps dessiné est déduit de la case courante (journal), ⏳ pas encore vu sur une image.
- Cases créées en hauteur : rangées dans leur morceau de carte (étages agrandis), lumière lue à chaque image
  (`IsoCell.createNewGridSquare` / `ConnectNewSquare`, `IsoChunk.setSquare` / `setMinMaxLevel`,
  `IsoGridSquare.getLightInfo` / `cacheLightInfo`).
- Journal : la ligne `under canopy` dit à quel étage est la case qui sert à dessiner le personnage
  (`drawn from square z=…`) et combien de cases ont été créées.

## La pose

- La variable d'animation `KP_Canopy` (vraie sous la voile) fait jouer les nœuds du mod (`media/AnimSets/player/idle`,
  `movement`, `falling`), priorité de condition 10 : une **image fixe** de l'animation du jeu
  `Bob_Idle_BarbellPress02` (développé à la barre), les deux bras tendus au-dessus de la tête, mains comme sur les
  élévateurs.
- L'image est choisie par la variable `KP_CanopyGrip` = 0,55 (`m_TrackTimeToVariable` : le jeu prend la position dans
  l'animation = durée × variable, comme pour son geste de chargement d'un chargeur, nœud
  `AnimSets/player/actions/InsertBullets.xml` ; vérifié : `AnimationTrack.getTrackTimeToVariable`,
  `tickCurrentTimeInternal`, `AnimLayer.startTrackGeneric`) ; de 0,50 à 0,60, mains et pieds ne bougent pas (calcul
  sur le fichier `.x` : `dev/pose_anim.py`). Sans cette variable, le jeu jouerait le développé en boucle : elle est
  posée partout où l'est `KP_Canopy` (`KP.setCanopyPose`), pour le parachutiste et, chez chaque joueur, pour les
  parachutistes qu'il voit.
- Pourquoi pas `Bob_EmoteSurrender` (0.1.0 et 0.1.1) : ses mains ne montent qu'au sommet de la tête, coudes écartés,
  et la caméra du jeu cache sous la tête la main de son côté dans 6 directions sur 8 : on ne voyait qu'un bras levé
  (❌ premier test en jeu). Les candidates étudiées et leurs chiffres sont au CHANGELOG (0.1.2).
- Des nœuds du mod aussi dans les sous-états des mains (`maskingleft`, `maskingright` : `KP_CanopyMaskL.xml`,
  `KP_CanopyMaskR.xml`) : sans eux, une lampe, un sac ou un seau tenu en main rejouerait un bras par-dessus la pose
  (vérifié : `IsoGameCharacter.getSecondaryHandMask`, `getHandMaskForItem`,
  `actiongroups/player/idle/to_maskingleft.xml`, `AnimNode.compareSelectionConditions`).
- Dans l'état « falling », le nœud pose `bLandAnimFinished = true` : l'état rend la main à « idle » dès que la chute
  du jeu s'arrête (vérifié : `actiongroups/player/falling/to_idle.xml` ; `PlayerFallingState.enter` efface cette
  variable).
- ✅ Les deux bras levés en V, vus en jeu au test de la 0.1.3 (2026-11-29). ⏳ Pas encore vu avec un objet en main.

## La voile

<img src="images/rendu_voile.png" width="360" alt="La voile en 3D, vue de trois quarts, avec un personnage suspendu">

*La voile telle que le jeu la dessine en 3D : 5 cases de large, toile de surplus de l'armée vert armée passée au
soleil et salie en bas (16 fuseaux de teintes à peine différentes, coutures fines, bande de renfort), 16 suspentes
jusqu'aux épaules. Le personnage gris n'est là que pour l'échelle : en jeu, c'est le personnage du joueur, les deux
bras tendus au-dessus de la tête. Le choix de cette voile parmi 5 versions est raconté au CHANGELOG (0.1.3).*

<img src="images/voile_anim.png" width="300" alt="Animation : la voile respire et se balance doucement">

*La « respiration » de la voile (6 images de 0,42 s en boucle) ; à l'ouverture, 3 images (0,16 s chacune) la montrent
se gonfler ; à l'atterrissage, elle retombe (les images d'ouverture à l'envers, 0,48 s).*

- 9 modèles 3D immobiles (`.glb` générés par `make_canopy.py`, un par image) portés par des objets cachés
  `KnoxParachute.KP_Canopy_*` (`media/scripts/KnoxParachute/KP_Canopy3D.txt`, généré ; `Hidden = true` ne change que
  les listes d'objets : `Item.DoParam`, `InventoryItem.isHidden`). `Render3DItem` les dessine à la position du joueur
  dans `RenderOpaqueObjectsInWorld`, avec la lumière et le brouillard du jeu (méthode vérifiée en jeu par Dragon
  Bloodline 0.2.1 : 1 unité du modèle = 1 case avec `undoCoreScale`, angle 0 = est).
- **Lumière.** La voile prend la lumière de la case donnée à `Render3DItem`, telle que le jeu l'a calculée pour le
  joueur qui regarde (`ItemModelRenderer.init` → `IsoGridSquare.interpolateLight`, `getVertLight`). Le mod lui donne
  un vrai sol **du dehors** (`Render.lightSquare`), le plus éclairé parmi : le sol sous la voile en partant de l'étage
  des pieds (de l'étage où il s'est posé pour une voile qui retombe), la case où se tient le parachutiste, le sol de
  l'étage 0, la case du joueur qui regarde (`TreatAsSolidFloor`, `isInARoom`, `getLightLevel`). Jamais une case d'air
  créée en multijoueur (pas de lumière calculée), ni une pièce, que le jeu laisse noire vue de dehors : en 0.1.1, la
  voile qui retombait sur un toit prenait la lumière de la pièce sous le toit et devenait noire (❌ premier test en
  jeu ; ✅ corrigé, vu au test de la 0.1.3). Journal : `3D: collapsing canopy lit by square x,y,z (outdoor floor,
  light …)`.
- Option du jeu « Affichage des objets 3D » coupée : images 2D de la même voile (deux angles, 0° et 45°), dans
  `KP_Render.lua`.

## Eau

À moins de 4 étages du sol, si le sol dessous est de l'eau (`isWaterSquare`), la voile file vers la terre la plus
proche (8 cases au plus) : se poser dans l'eau peut bloquer le personnage (recherche 01 § 4 ; le jeu refuse tout pas
qui entre dans une case d'eau ou en sort, `CalculateCollide`, ce qui bloquait cette fuite en 0.1.0). Les grandes
étendues d'eau (pas de terre à 8 cases) ne sont pas traitées à part.

## Parachute changé en l'air

Retirer la voile ouverte du dos, ou enfiler un autre parachute plié à sa place, ferme la voile (chez le joueur et sur
le serveur) : on tombe, et le parachute plié enfilé s'ouvre à son tour s'il reste 2 étages (il servira et sera à
replier).

## Partie rechargée en l'air

Le jeu ne sauvegarde pas la vitesse de chute : au chargement, la voile ouverte portée est rouverte tout de suite
(solo). En multijoueur, une reconnexion en l'air repose le personnage au sol à la verticale, sans dégâts (voir
[multijoueur.md](multijoueur.md)).

## Les recettes

- **Coudre un parachute** (`KP_SewParachute`) : `timedAction = SewingCloth`, `time = 600` (60 s affichées :
  `ISCraftRecipeInfoBox.lua` divise par 10), `Tags = AnySurfaceCraft` (table ou plan de travail), Couture 4, 40 points
  d'expérience de Couture. Un sac à dos parmi les 15 sacs à bretelles du jeu (aucun tag ne les regroupe : liste écrite
  en entier), `flags[IsEmpty;IsNotWorn]` comme le jeu pour un sac consommé ; 4 objets `base:sheet`, 4 `base:rope`,
  10 `base:thread`, 2 `Base.DuctTape` ; ciseaux ou couteau tranchant (`base:scissors;base:sharpknife`, pas émoussé)
  et aiguille (`base:sewingneedle`), gardés (`mode:keep`), qui s'usent un peu (`MayDegradeLight`). Syntaxe vérifiée
  sur `SewCrudeLeatherBackpack` (`recipes_tailoring_leatherAndHide.txt`) et `InputScript` (recherche 02 § 1).
- **Replier le parachute** (`KP_RepackParachute`) : `timedAction = PutInBag`, 30 s, `Tags = InHandCraft` (partout),
  Couture 2 ; entrée : le parachute à replier, ou une voile ouverte qu'on ne porte pas (`flags[IsNotWorn]`, par
  exemple ramassée sur un corps). Aucun matériau perdu. `PutInBag` est le geste du jeu pour remballer une tente ou un
  sac de couchage (la toile fourrée dans un sac ouvert, bruit `CraftPackUnpack` ; `PackTent`, `PackSleepingBag`,
  `recipes_sleepingbags_and_tents.txt`, `timedactions.txt`). En 0.1.0, `MakeSheetSlingBag` mettait une pièce de métal
  en main (`Base.CraftingMetalPart`, « Making » aussi).
- Les deux recettes sont connues d'office (pas de livre à lire).

## Ce que le mod change dans le jeu de base

Aucun fichier du jeu remplacé. Ajoutés : cinq nœuds d'animation (attente, déplacement, chute, et les sous-états des
deux mains ; ils ne jouent que si `KP_Canopy` est vraie) ; un vêtement (`KP_ParachutePack`, l'aspect du sac ALICE) ;
quatre listes de butin de l'armée complétées (voir [ou-trouver.md](ou-trouver.md)) ; trois sons synthétisés
(`KP_Open`, `KP_Wind` en boucle, `KP_Land`), joués localement chez chaque joueur (`playSoundImpl`).

## Limites connues (détail)

- **Manette** : ni pilotage ni touche d'ouverture (il reste l'ouverture automatique) ; la voile descend et glisse
  droit devant ⏳.
- **Écran partagé** : seul le premier joueur a le parachute (`getSpecificPlayer(0)`) ; les joueurs 2 à 4 tombent
  comme sans parachute.
- **Chute « ragdoll »** (personnage renversé près d'un bord par un véhicule ou un zombie, physique du B42) : la voile
  ne s'ouvre pas. Le jeu ne fait alors plus sa chute habituelle (`IsoGameCharacter.isbFalling` faux,
  `shouldBeFalling` faux, `isRagdollFall`), et c'est cette chute que le mod freine : rien de simple à faire.
- Un sac à dos et le parachute ne se portent pas en même temps (même emplacement « dos »).
- Toits en pente et grandes étendues d'eau sous le point d'atterrissage ne sont pas traités à part ⏳.
- Zombies au sol : rien de spécial, on se pose debout au milieu d'eux (se diriger avant).
- Retirer le parachute du dos en plein vol (menu de l'inventaire) ferme la voile : on tombe. Enfiler un autre
  parachute plié à la place ferme aussi la voile ; le nouveau s'ouvre ensuite s'il reste assez de hauteur (2 étages).
- Avancer dans le vide depuis un bord sans rambarde est souvent refusé par le jeu (mur invisible, voir
  [ou-trouver.md](ou-trouver.md#sauter)) : enjamber une rambarde.
- Si le jeu rame très fort (une image de près d'une seconde), on peut voir un instant l'animation de chute du jeu,
  sans dégâts.
- Chez les autres joueurs, le parachutiste est montré avec le retard du réseau (environ 0,1 à 0,3 étage plus haut
  que chez lui à une latence normale).

## Langues (détail)

| Langue | Code | Fichiers |
|---|---|---|
| Anglais | EN | `media/lua/shared/Translate/EN/` (`IG_UI`, `ItemName`, `Recipes`, `Sandbox`, `Tooltip`, `UI`) |
| Français | FR | `media/lua/shared/Translate/FR/` (mêmes fichiers) ; plus `Mod.json` |
| Espagnol | ES, ES_MX, ES_CL | `media/lua/shared/Translate/ES/`, copié tel quel dans `ES_MX/` et `ES_CL/` ; plus `Mod.json` |
| Portugais du Brésil | PTBR | `media/lua/shared/Translate/PTBR/` ; plus `Mod.json` |
| Russe | RU | `media/lua/shared/Translate/RU/` ; plus `Mod.json` |
| Chinois simplifié | CN | `media/lua/shared/Translate/CN/` ; plus `Mod.json` |

Vérifié dans le code du jeu 42.22.2 (détails dans [sources.md](sources.md)) :
- une phrase absente dans la langue du joueur reste en anglais (`Translator.forLanguageStack`) ;
- l'espagnol du Mexique et du Chili (`ES_MX`, `ES_CL`) ne reprend pas `ES` tout seul (leur `language.json` n'a pas de
  clé `base`) : sans la copie, ces joueurs verraient l'anglais. Le russe n'est pas copié en ukrainien, ni le chinois
  simplifié en chinois traditionnel ;
- `Mod.json` traduit la description dans la liste des mods (`Translator.readModTranslation`) ; sans clé `name`, le nom
  reste « Knox Parachute » ; le mod n'a pas de `language.json` (il remplacerait la langue du jeu) ;
- le jeu prend lui-même ses polices russe et chinoise (`TextManager.Init`) ; sa police chinoise (la même que pour le
  chinois traditionnel) n'a pas tous les caractères simplifiés : ceux qui manquent ne s'affichent pas, dans le mod
  comme dans les textes du jeu (aucun caractère du mod ne manque en plus) ⏳ à voir en jeu ;
- registre : vouvoiement en français et en russe, tutoiement en espagnol, « você » en portugais, comme le jeu ; le banc
  solo (scénario « n ») vérifie le vouvoiement des textes français et les clés des 8 dossiers de langue.

Contrôle des traductions : [developper.md](developper.md#contrôles).
