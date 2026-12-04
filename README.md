# Knox Parachute — mod Project Zomboid (Build 42)

<img src="docs/images/affiche.png" width="320" alt="Knox Parachute : un parachutiste sous sa voile, à côté d'un parking à étages">

Un parachute à porter sur le dos : tu sautes du toit d'un immeuble, la voile s'ouvre, tu te diriges avec
les touches de déplacement et tu te poses au sol sans une égratignure. On le trouve (rarement) dans le
matériel de l'armée, ou on le coud avec un sac à dos et des objets du jeu. Il fait partie de la
[série Knox Visitor](#la-série-knox-visitor), et marche seul.

Version **0.1.9** (plus de taches noires sur le sol en vol haut) · jeu 42.22 et plus (bancs d'essai hors jeu sur 42.22.2 ; tests en jeu, en solo, le 2026-11-29 :
0.1.1 saut, descente, pilotage et atterrissage ✅ ; 0.1.3 voile vert armée, deux bras levés, voile qui retombe
bien éclairée ✅ ; la 0.1.4 corrige le personnage invisible haut au-dessus de la rue, ⏳ à revoir en jeu ; la 0.1.5
change seulement des textes, ⏳ ; la 0.1.6 corrige des zombies qui lâchaient un parachute au lieu de leur sac ALICE,
⏳ ; la 0.1.7 corrige le numéro de version écrit dans le journal, ⏳ ; la 0.1.9 corrige des taches noires sur le sol
sous un parachutiste très haut, ⏳) · solo et multijoueur (serveur dédié et « Héberger » ;
multijoueur pas encore testé en jeu).
Identifiants : Mod ID `KnoxParachute` · Workshop ID : pas encore publié.
L'état des tests de chaque version est dans [CHANGELOG.md](CHANGELOG.md).

## Aperçu

| | Objet | Ce que c'est |
|---|---|---|
| <img src="docs/images/icone_parachute.png" width="64" alt="Icône du parachute plié"> | **Parachute** (`KnoxParachute.Parachute`) | plié, il se porte au dos (à la place d'un sac à dos) ; c'est lui qu'on trouve ou qu'on coud |
| <img src="docs/images/icone_parachutedeployed.png" width="64" alt="Icône de la voile ouverte"> | **Parachute (voile ouverte)** (`KnoxParachute.ParachuteDeployed`) | porté pendant la descente, voile ouverte au-dessus de la tête |
| <img src="docs/images/icone_parachuteused.png" width="64" alt="Icône du parachute à replier"> | **Parachute à replier** (`KnoxParachute.ParachuteUsed`) | après l'atterrissage : la voile en vrac, à replier avant de resauter |

<img src="docs/images/rendu_voile.png" width="360" alt="La voile en 3D, vue de trois quarts, avec un personnage suspendu">

*La voile telle que le jeu la dessine en 3D : 5 cases de large, toile de surplus de l'armée vert armée
passée au soleil et salie en bas (16 fuseaux de teintes à peine différentes, coutures fines, bande de renfort ;
choisie par le joueur parmi 5 versions en 0.1.3), 16 suspentes jusqu'aux épaules (le personnage gris n'est là que pour l'échelle : en jeu,
c'est ton personnage, les deux bras tendus au-dessus de la tête).*

<details><summary>Plus d'images</summary>

<img src="docs/images/voile_anim.png" width="300" alt="Animation : la voile respire et se balance doucement">

*La « respiration » de la voile (6 images de 0,42 s en boucle) ; à l'ouverture, 3 images la montrent se
gonfler.*
</details>

## La série Knox Visitor

Dans les années 50, les revues pulp et la télé pour enfants promettaient des pistolets à rayons, des sabres à rayons et l'énergie sans fin. Des bricoleurs en ont monté des copies qui marchent à moitié. Le 4 juillet 1993 au soir, quelque chose est tombé dans le comté de Knox avec les vrais. La série compte **cinq mods** ; chacun marche seul.

Les vrais objets, faits par les visiteurs, sont dans le mod **Knox Visitor** ([fb1cc8d3/KnoxVisitor](https://github.com/fb1cc8d3/KnoxVisitor)), au site du crash : ils ne s'usent pas et se rechargent seuls. Les copies humaines n'ont pas été faites d'après eux : des bricoleurs les ont montées d'après les mêmes promesses des années 50, bien avant le 4 juillet 1993. Elles demandent des cellules et s'usent.

| La promesse des années 50 | Le vrai objet, fait par les visiteurs (Knox Visitor) | La version humaine | Mod (dépôt) | Comment l'obtenir |
|---|---|---|---|---|
| le pistolet à rayons (revue pulp de 1954, télé pour enfants) | **Rayon du Visiteur** | **Pistolet à rayons rétro**, à l'émail rouge passé | **Knox Retro Ray Gun** ([fb1cc8d3/KnoxVisitor-RayGun](https://github.com/fb1cc8d3/KnoxVisitor-RayGun)) | à trouver ou à fabriquer ; marche avec des cellules d'énergie fabriquées avec une pile ou une batterie de voiture |
| le sabre à rayons (couvertures pulp) | **Lame du Visiteur** | **Sabre à rayons**, à lame blanc chaud | **Knox Ray Saber** ([fb1cc8d3/KnoxVisitor-RaySaber](https://github.com/fb1cc8d3/KnoxVisitor-RaySaber)) | à trouver ou à fabriquer ; marche avec une cellule rechargée sur le chargeur de batterie du jeu |
| l'énergie sans fin (revue de bricolage) | **Cœur du Visiteur**, un seul par monde | **Générateur à rayons**, rouge et chrome | **Knox Ray Generator** ([fb1cc8d3/KnoxVisitor-RayGenerator](https://github.com/fb1cc8d3/KnoxVisitor-RayGenerator)) | à fabriquer (recette apprise dans une revue rare, ou d'office à Électricité 8) ; marche avec des cellules à rayons |
| — | — | **Parachute** | **Knox Parachute** ([fb1cc8d3/KnoxParachute](https://github.com/fb1cc8d3/KnoxParachute)) | à coudre, ou à trouver dans les surplus de l'armée |

**Ce mod fait le parachute** : un parachute de l'armée, à coudre ou à trouver dans les surplus. Ce n'est pas une
copie d'un objet des visiteurs, et il n'a aucun texte de l'histoire dans le jeu.

**Chaque mod marche seul** : Knox Parachute n'a besoin d'aucun des quatre autres. Il n'a pas encore de lien en jeu
avec eux : les installer ensemble ne change rien au parachute.

## Installer

1. Copier le dossier `mod/` du dépôt dans `~/Zomboid/Workshop/KnoxParachute` (ou un lien symbolique, voir
   [Pour développer](#pour-développer)). Pas encore sur le Workshop.
2. Menu principal > Mods : cocher **Knox Parachute**. Pour une partie existante : Charger > choisir la partie >
   « Choisir les mods ».
3. Dépendances : aucune. Ordre de chargement : aucun.

## Où le trouver

Le plus simple est de le **coudre** (ci-dessous). On peut aussi le trouver, rarement, dans le matériel de
l'armée.

### Sur la carte

<img src="docs/images/ou_trouver.png" width="640" alt="Carte du comté : surplus de l'armée, prêteurs sur gages, dépôts et tentes de l'armée, vieux bunker">

*Exemples de lieux (6 au plus par type de pièce), dessinés avec `pz_map.py` à partir des fichiers de carte du jeu.*

| Où chercher | Villes (nombre de pièces) | Chance par meuble |
|---|---|---|
| Surplus de l'armée (« armysurplus »), étagères | Louisville, Muldraugh, Irvington, et hors des villes (9 pièces) | ≈ 0,3 % par étagère |
| Prêteurs sur gages (« pawnshop »), comptoir et étagères | Louisville, Rosewood, Brandenburg, Muldraugh (13 pièces) | ≈ 0,1 à 0,5 % par meuble |
| Bureau d'un prêteur sur gages (« pawnshopoffice »), casier | Louisville (1 pièce) | ≈ 1,2 % par casier |
| Dépôts de l'armée (« armystorage »), étagères et caisses | surtout près du camp militaire de Knox (Knox Boundary Camp), au nord-ouest de Valley Station (19 pièces) | ≈ 0,6 à 0,8 % par meuble |
| Tentes de l'armée (« armytent »), casiers | près de Valley Station, Brandenburg, Ekron, Echo Creek (40 pièces) | ≈ 0,7 % par casier |
| Vieux bunker de l'armée (« oldarmy »), sous March Ridge | March Ridge (1 bâtiment, au sous-sol) | ≈ 1,3 % par meuble |

La chance vient de `loot_chance.py` (préréglage Apocalypse ; le parachute est rangé par le jeu dans la
catégorie « vêtements », réglage de rareté 0,6) : chaque objet d'une liste de butin est tiré à part, quatre
fois par meuble. L'option de partie **Multiplicateur de butin du parachute** multiplie ces chances (0 = jamais).
Listes du jeu utilisées : `ArmySurplusBackpacks`, `ArmyStorageOutfit`, `LockerArmyBedroom`, `ArmyBunkerStorage`
(toutes tirées par des pièces de la carte, vérifié avec `pz_where.py`).

### Le fabriquer

| Recette | Compétence | Outils (gardés) | Ingrédients (où les trouver) |
|---|---|---|---|
| **Coudre un parachute** (`KP_SewParachute`), 60 s, sur une table ou un plan de travail | Couture 4 | une aiguille ; des ciseaux ou un couteau tranchant (ils s'usent un peu) | **un sac à dos vide, pas porté** : sac d'école (5 modèles), sac de randonnée (2), grand sac de randonnée (2), sac de survie, sac ALICE (3), sac à dos en cuir ou en bâche ; **4 draps** (chambres, salles de bain, placards, salons : partout) ; **4 cordes** — corde ou corde de draps (granges, stations-service, magasins de bricolage ; la corde de draps se fabrique avec des draps) ; **10 utilisations de fil** (une bobine en a 20 : merceries, ateliers de cuir, chambres) ; **2 utilisations de ruban adhésif** (un rouleau en a 4 : remises, garages, entrepôts) |
| **Replier le parachute** (`KP_RepackParachute`), 30 s, partout, avec le geste du jeu pour remballer une tente (la toile fourrée dans un sac) | Couture 2 | — | le **parachute à replier** (ou une voile ouverte que tu ne portes pas, par exemple ramassée sur un corps). Aucun matériau perdu |

Les deux recettes sont connues d'office (pas de livre à lire). La Couture monte en déchirant des vêtements,
en cousant des pièces sur les vêtements troués, etc.

## Dans le jeu

1. **Porter le parachute** : clic droit sur le parachute > Porter. Il prend la place du sac à dos (même
   emplacement « dos » : le sac à dos passe dans l'inventaire ou au sol). Porté, il pèse 1,8 (6 × 0,3).
2. **Monter haut** : au moins 3 étages pour que l'ouverture automatique ait le temps de freiner (elle
   attend 2 étages de vide sous les pieds). Le meilleur endroit de la carte :
   **le parking à étages de Louisville**, William St / N 1st St, toit à l'**étage 9** (x 12615 à 12651,
   y 1966 à 1986). Entrer au rez-de-chaussée, prendre l'**escalier dans le coin nord-est** (vers x 12648,
   y 1968 à 1970) et monter les 9 volées jusqu'au toit.

   <img src="docs/images/ou_sauter.png" width="480" alt="Plan : le parking à étages de Louisville, sur William St, à l'est de N 1st St">

   | # | Lieu | Ville | Rue | x, y, étage | Carte en ligne |
   |---|---|---|---|---|---|
   | 1 | Parking à étages (toit) | Louisville | William St | 12633, 1976, 9 | [carte ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=12633:1976:Parking%20%C3%A0%20%C3%A9tages%20%28toit%20z%3D9%29&v=12633,1976,1000) |

   Sur la carte du jeu (touche M), active « Noms de rues » et cherche William St. En mode debug ou pour un
   admin : `/teleportto 12633,1976,9`.
3. **Sauter** : le bord du toit a une rambarde. Approche-toi et **maintiens la touche Interagir (E) au
   moins une demi-seconde** : le personnage enjambe la rambarde et tombe (geste du jeu quand l'autre côté
   n'est pas sûr ; ⏳ à confirmer sur ce toit). **Avancer dans le vide ne marche pas partout** : là où il
   n'y a pas de rambarde, le jeu arrête souvent le pas au bord, comme un mur invisible. Il le fait quand,
   au-delà du bord, il n'a pas de case à cet étage, ou seulement une case sans sol sans case en dessous :
   c'est le cas à plus d'une case des murs du bâtiment et à la limite des morceaux de carte de 8 × 8 cases.
   Une fenêtre d'étage ne s'enjambe pas vers le vide (avec une corde de draps, on descend le long de la
   corde) ⏳. Un trou dans un plancher ne fait tomber que jusqu'au plancher du dessous.
4. **La voile s'ouvre** toute seule environ 0,3 s après le départ (2 étages de vide au moins), avec le
   message « Voile ouverte ! ». Option décochée : appuie sur **K** pendant la chute (la voile s'ouvre dès
   que la touche s'enfonce ; à partir de 1,5 étage de vide ; plus bas, le message « Trop bas pour ouvrir le
   parachute » s'affiche et tu tombes normalement). Au sol, K ne fait rien et n'affiche rien.
5. **Se diriger** : les touches de déplacement habituelles (avant = haut de l'écran ; la touche principale
   ou la touche de secours de Options > Touches) font glisser la voile, 2,5 cases par seconde au plus ; sans
   touche, elle avance lentement droit devant. Le personnage regarde dans le sens de la glissade. Les murs
   **à ta hauteur** t'arrêtent (pas de passe-muraille) ; tu passes au-dessus des clôtures, des maisons plus
   basses et du bord de l'eau. Pendant la descente, le personnage ne peut ni marcher, ni courir, ni attaquer.
6. **Se poser** : depuis le toit du parking, environ 7 secondes de descente. Les pieds se posent sans
   animation de chute et sans dégât ; la voile retombe, « Atterrissage réussi » s'affiche, et le parachute
   devient **Parachute à replier** dans l'inventaire.
7. **Replier** : clic droit sur le parachute à replier > Replier le parachute (Couture 2, 30 s). Il redevient
   un parachute plié, prêt à resservir.

### Touches (Options > Mods > Knox Parachute)

| Action | Touche par défaut |
|---|---|
| Parachute : ouvrir la voile | K (libre dans le jeu 42.22 : aucune action du jeu ne l'utilise) ; agit dès l'appui, seulement pendant une chute |
| Se diriger sous la voile | les touches de déplacement du jeu (celles de Options > Touches, principale et de secours) |

### Options de partie (page « Knox Parachute »)

| Option | Défaut | Plage | Effet |
|---|---|---|---|
| Ouverture automatique | oui | oui / non | la voile s'ouvre seule dès que le porteur tombe avec au moins 2 étages de vide sous lui ; non = touche K |
| Vitesse de descente | 1,0 | 0,5 à 1,25 | 1 = 1,3 étage par seconde (≈ 3,2 m/s) ; le mod la limite toujours pour que l'atterrissage reste sans dégâts |
| Multiplicateur de butin du parachute | 1,0 | 0 à 5 | chance de trouver un parachute plié ; 0 = jamais (il faut le coudre). Tirages futurs seulement |

### Options du joueur (Options > Mods > Knox Parachute)

| Option | Défaut | Effet |
|---|---|---|
| Parachute : ouvrir la voile | K | touche d'ouverture pendant une chute |

## Comment ça marche

En une phrase : sous la voile, le mod empêche le jeu de faire tomber le personnage plus vite qu'environ
1,3 étage par seconde, une vitesse que le jeu ne considère pas comme une « chute » ; le reste (trouver le
sol, les toits, les escaliers) est fait par le jeu lui-même.

- **La chute du jeu.** À chaque image, `IsoGameCharacter.updateFalling` ajoute la gravité (5,001 étages/s²)
  à la vitesse de chute, fait descendre le personnage et, au sol, appelle `DoLand(vitesse)`. Sous 1,871
  étage/s, `DoLand` ne fait rien (ni animation, ni dégâts) ; au-dessus de 2,236, il y a des dégâts ; 5,917
  (3,5 étages de chute libre) est mortel. (vérifié : `IsoGameCharacter.updateFalling`, `DoLand`,
  `FallingConstants`, `IsoPlayer.handleLandingImpact`, 42.22.2 ; recherche 01 § 1.)
- **Freiner au bon moment.** Dans une image, le jeu lance d'abord `OnPlayerUpdate` (le Lua des mods), puis
  `updateFalling`, puis `OnTick`. Le mod remet donc la vitesse de chute à « cap » dans `OnPlayerUpdate`,
  juste avant que le jeu y ajoute g × durée de l'image ; cap = 1,3 × l'option, mais jamais plus que
  1,75 − g × durée : la vitesse reste sous 1,75, même à 7 images par seconde (vérifié :
  `IsoPlayer.updateInternal2` déclenche `OnPlayerUpdate` avant `IsoLivingCharacter.update` ; la durée est
  `GameTime.getTimeDelta`, la même que celle de la chute ; banc : 7 à 60 images/s, à-coups de 0,9 s).
- **Toucher le sol.** Quand les pieds sont à moins d'une fois et demie la descente de la prochaine image, le
  mod les pose sur le sol (vitesse 0) : le jeu « atterrit » alors à vitesse nulle (`DoLand(0)`). Le sol est
  celui que le jeu trouve (`getHeightAboveFloor` : premier sol plein en dessous, toit plat, escalier).
- **Ouverture.** Elle démarre quand le jeu fait tomber le porteur (`isbFalling`, vitesse ≥ 1,871 : environ
  0,35 étage après le départ) ; l'écart entre la vitesse et celle de la voile fond avec une constante de
  0,15 s. Le cri de chute que le jeu lance au-dessus de 1,5 étage est coupé (`stopPlayerVoiceSound("DeathFall")`,
  comme le jeu à l'atterrissage ; vérifié : `PlayerFallingState.enter`, `IsoPlayer.handleLandingImpact`).
  La touche K est lue avec `OnKeyStartPressed`, l'événement de l'appui (vérifié : `GameKeyboard.update` ;
  `OnKeyPressed` part au relâchement). Ouverture trop basse : si le jeu va poser le personnage avec une
  vraie chute pendant l'ouverture, le mod lui rend la pose juste avant (animation de chute et mise à
  genoux du jeu ; vérifié : `actiongroups/player/falling/to_idle.xml`, `to_knockeddown.xml`).
- **Se diriger.** Le mod déplace lui-même le personnage (`setX`, `setY`) et teste les murs **à sa hauteur** :
  entre deux cases voisines de son étage, `IsoGridSquare.isBlockedTo` (mur, fenêtre ou porte fermée), ou le
  mur du bon bord (`getWall`) quand une seule des deux cases existe ; une rambarde arrête seulement juste
  au-dessus de son sol (`isHoppableTo`) ; près du bas d'un étage, les murs de l'étage du dessous comptent
  aussi. Pourquoi pas le déplacement du jeu (`moveUnmodded`) : en l'air, le jeu teste les murs de la case qui
  existe **sous** le personnage (le sol ou un toit plus bas), et refuse tout pas qui change cette case de plus
  d'un étage : des murs invisibles dans le ciel (vérifié : `IsoMovingObject.setCurrentSquareFromPosition`,
  `DoCollide`, `postupdate`, `IsoGridSquare.testCollideAdjacent`, `CalculateCollide`, `IsoCell.PlaceLot`).
  `setX` tient bon : le jeu note l'ancienne position après `OnPlayerUpdate`
  (`IsoGameCharacter.updateInternal`) et, si son propre test refuse le pas, il ramène le personnage à cette
  position-là. Les déplacements normaux sont coupés par `setBlockMovement(true)` (vérifié :
  `IsoPlayer.updateMovementFromInput` sort tout de suite ; méthode éprouvée en jeu par Dragon Bloodline 0.2.2).
  ✅ Vu en jeu (0.1.1, 2026-11-29 : 2,5 cases/s, 7 cases jusqu'au toit d'un immeuble plus bas) ; ⏳ pas encore
  contre une façade.
- **Rester visible.** Le jeu ne dessine un personnage que si **sa case** est à l'écran, et il place cette case
  à l'écran à l'étage de la case, pas à celui du personnage (vérifié : `FBORenderCell.renderPlayer`,
  `IsoObject.isOnScreen`, `IsoGridSquare.IsOnScreen`). Au-dessus de la rue, il n'y a pas de case à l'étage du
  parachutiste : sa case est celle du sol (`IsoMovingObject.setCurrentSquareFromPosition` descend jusqu'à la
  première case qui existe), placée plusieurs étages plus bas ; la caméra suit le personnage, donc la case du sol
  sort de l'écran et le personnage disparaît, seule la voile reste (❌ vu en jeu en 0.1.3, de z = 8,6 à 4 environ).
  Depuis la 0.1.4, le mod crée des cases vides (sans sol) autour de lui, à son étage et à celui du dessous
  (`getCell():createNewGridSquare`, comme le jeu quand on construit en hauteur) : une case sans sol ne l'arrête
  pas, le jeu cherche le sol plus bas (`IsoGameCharacter.getHeightAboveFloor`). Environ 100 cases par saut,
  qui restent dans la carte comme les cases d'air autour des immeubles. ⏳ à revoir en jeu.
  **Depuis la 0.1.9**, sous chacune de ces cases, la colonne est remplie de cases vides jusqu'à l'étage 1
  (`KP.fillBelow`). Sans elle, le jeu prenait une case d'étage sans case en dessous pour un plafond
  (`FBORenderCutaways$ChunkLevelData.calculateOccludingSquares`) et ne dessinait plus le sol qu'elle cachait
  (`FBORenderOcclusion.isOccluded`) : des carrés noirs sur le sol autour d'un parachutiste haut dans le ciel (vu
  avec Dragon Bloodline 0.6.0, qui crée les mêmes cases). Les bancs vérifient qu'aucune case d'air créée à l'étage
  2 ou plus n'est sans case en dessous.
- **La pose.** La variable d'animation `KP_Canopy` (vraie sous la voile) fait jouer les nœuds du mod
  (`media/AnimSets/player/idle`, `movement`, `falling`), priorité de condition 10 : une **image fixe** de
  l'animation du jeu `Bob_Idle_BarbellPress02` (développé à la barre), les deux bras tendus au-dessus de la tête.
  L'image est choisie par la variable `KP_CanopyGrip` = 0,55 (`m_TrackTimeToVariable` : le jeu prend la position
  dans l'animation = durée × variable, comme pour son geste de chargement d'un chargeur ; vérifié :
  `AnimationTrack.getTrackTimeToVariable`) ; de 0,50 à 0,60, mains et pieds ne bougent pas (calcul sur le fichier
  `.x` : `dev/pose_anim.py`). Pourquoi pas `Bob_EmoteSurrender` (0.1.0 et 0.1.1) : ses mains ne montent qu'au
  sommet de la tête, coudes écartés, et la caméra du jeu cache sous la tête la main de son côté dans 6 directions
  sur 8 : on ne voyait qu'un bras levé (premier test en jeu). Des nœuds du mod aussi dans les sous-états des mains
  (`maskingleft`, `maskingright`) : sans eux, une lampe, un sac ou un seau tenu en main rejouerait un bras
  par-dessus la pose (vérifié : `IsoGameCharacter.getSecondaryHandMask`, `getHandMaskForItem`,
  `actiongroups/player/idle/to_maskingleft.xml`, `AnimNode.compareSelectionConditions`). Dans l'état « falling »,
  le nœud pose `bLandAnimFinished = true` : l'état rend la main à « idle » dès que la chute du jeu s'arrête
  (vérifié : `actiongroups/player/falling/to_idle.xml`, `PlayerFallingState.enter` efface cette variable).
  ⏳ La nouvelle pose n'a pas encore été vue en jeu.
- **Les objets.** Parachute plié, voile ouverte et parachute à replier sont trois objets (le jeu n'envoie aux
  autres joueurs que le type d'un objet porté). Ils sont échangés comme le jeu change un vêtement de forme
  (`ISClothingExtraAction:complete` : retirer, ajouter, porter, `sendClothing`, `syncVisuals`) ; en multijoueur,
  seulement sur le serveur.
- **La voile.** 9 modèles 3D immobiles (`.glb` générés par `make_canopy.py`, un par image) portés par des
  objets cachés `KnoxParachute.KP_Canopy_*` ; `Render3DItem` les dessine à la position du joueur dans
  `RenderOpaqueObjectsInWorld`, avec la lumière et le brouillard du jeu (méthode vérifiée en jeu par
  Dragon Bloodline 0.2.1 : 1 unité du modèle = 1 case avec `undoCoreScale`, angle 0 = est). La voile prend la
  lumière de la case donnée à `Render3DItem`, telle que le jeu l'a calculée pour le joueur qui regarde
  (`ItemModelRenderer.init` → `IsoGridSquare.interpolateLight`). Le mod lui donne un vrai sol **du dehors**, le
  plus éclairé parmi : le sol sous la voile en partant de l'étage des pieds (de l'étage où il s'est posé pour une
  voile qui retombe), la case où se tient le parachutiste, le sol de l'étage 0, la case du joueur qui regarde
  (`TreatAsSolidFloor`, `isInARoom`, `getLightLevel`). Jamais une case d'air créée en multijoueur (pas de lumière
  calculée), ni une pièce, que le jeu laisse noire vue de dehors : en 0.1.1, la voile qui retombait sur un toit
  prenait la lumière de la pièce sous le toit et devenait noire (premier test en jeu). Option du jeu
  « Affichage des objets 3D » coupée : images 2D de la même voile.
- **Eau.** À moins de 4 étages du sol, si le sol dessous est de l'eau (`isWaterSquare`), la voile file vers la
  terre la plus proche (8 cases au plus) : se poser dans l'eau peut bloquer le personnage (recherche 01 § 4 ;
  le jeu refuse tout pas qui entre dans une case d'eau ou en sort, `CalculateCollide`, ce qui bloquait cette
  fuite en 0.1.0).
- **Parachute changé en l'air.** Retirer la voile ouverte du dos, ou enfiler un autre parachute plié à sa
  place, ferme la voile (chez le joueur et sur le serveur) : on tombe, et le parachute plié enfilé s'ouvre à
  son tour (il servira et sera à replier).
- **Partie rechargée en l'air.** Le jeu ne sauvegarde pas la vitesse de chute : au chargement, la voile ouverte
  portée est rouverte tout de suite (solo).

## Compatibilité

- **Multijoueur** : oui (serveur dédié et « Héberger »), voir [Multijoueur](#multijoueur). Serveur :
  `Mods=KnoxParachute` (et `WorkshopItems=` une fois publié).
- **Partie existante** : peut être ajouté en cours de partie (le butin ne change que dans les meubles pas encore
  ouverts).
- **Retirer le mod** : les objets du mod disparaissent. Faire une copie de la sauvegarde avant. Ne pas le retirer
  pendant une descente.
- **Ce que le mod change dans le jeu de base** : aucun fichier du jeu remplacé ; cinq nœuds d'animation ajoutés
  (attente, déplacement, chute, et les sous-états des deux mains ; ils ne jouent que si `KP_Canopy` est vraie) ;
  quatre listes de butin de l'armée complétées ; un vêtement ajouté (`KP_ParachutePack`, l'aspect du sac ALICE).
- **Avant la 0.1.6**, le parachute reprenait le vêtement du sac ALICE du jeu : les zombies qui portent ce sac
  (campeurs, soldats en tenue du désert) pouvaient lâcher un parachute prêt à servir au lieu du sac. Corrigé : ils
  lâchent de nouveau leur sac ALICE ⏳.
- **Mods en conflit connus** : aucun connu. Un mod qui change la chute du jeu ou l'emplacement « dos » pourrait
  gêner ⏳.

## Multijoueur

Pour les joueurs, rien ne change : chacun voit les parachutistes en l'air, leur voile et leur pose, et
entend l'ouverture, le vent et l'atterrissage.

| Quoi | Qui l'exécute | En multijoueur |
|---|---|---|
| Ouverture, descente, pilotage, pose des pieds au sol | le jeu du parachutiste | ✅ (banc) comme sa position, toujours décidée par son propre jeu |
| Objet porté changé (plié → ouvert → à replier) | le **serveur** | ✅ (banc) vu par le parachutiste et par tous les autres |
| Pas de dégâts de chute | le **serveur** | ✅ (banc) le serveur fait tomber sa propre copie du joueur, posée à l'étage entier ; il remet sa chute à zéro à chaque tic pendant la descente et 3 s après (sans cela : dégâts au sol, montré par le banc) |
| Parachutiste visible en l'air, à la bonne hauteur | chaque joueur | ✅ (banc) cases créées en l'air autour de lui, chez lui (sinon le jeu ne le dessine plus, 0.1.4) et chez les autres (le jeu retire du monde un joueur au-dessus d'une case inexistante), hauteur exacte tenue (le jeu n'envoie que l'étage entier) |
| Voile, pose bras tendus, sons | chaque joueur | ✅ (banc) chacun les fait lui-même d'après l'état relayé par le serveur (variables de la pose `KP_Canopy` et `KP_CanopyGrip` posées sur la copie du parachutiste ; voile qui retombe éclairée par le toit où il s'est posé) ; sons locaux (`playSoundImpl`), jamais en double |
| Reconnexion en l'air | le jeu du joueur + le serveur | ✅ (banc) reposé au sol à la verticale, sans dégâts ; la voile devient « à replier » |
| Messages forgés | le serveur | ✅ (banc) vérifiés (objet porté sur le serveur, distance, cadence, voile du bon joueur) |
| Ouverture après une longue chute libre | le serveur | ✅ (banc) sa copie du joueur est en retard et à l'étage entier : il refuse une voile annoncée au-dessus d'elle, mais accepte en dessous autant que la chute a pu parcourir pendant ce retard |
| Ouverture refusée par le serveur | le jeu du parachutiste | ✅ (banc) la voile se ferme une fois ; plus d'ouverture automatique avant le sol, touche K de nouveau après 3 s |
| Jeu du parachutiste figé (plus de nouvelles 10 s) | le serveur | ✅ (banc) la voile n'est plus montrée aux autres, mais la copie reste protégée jusqu'à la fin de la plus longue descente possible (160 s) et la voile reprend dès que le joueur redonne des nouvelles |

**Pour l'administrateur** : rien à régler. L'anti-triche de vitesse du jeu (20 cases/s à l'horizontale) n'est
pas touché (2,5 cases/s au plus). Conseil : ajouter `-KnoxParachute.pos` à `ClientCommandFilter` (5 messages
de position par seconde pendant une descente) pour ne pas remplir le journal des commandes.

**Tester à plusieurs** : « Héberger » depuis le menu, et un deuxième ordinateur qui rejoint la partie (le mod
copié dans son `~/Zomboid/mods/`). Sauter du toit du parking pendant que l'autre regarde depuis la rue.

**État** : banc hors jeu ✅ (0.1.2, 2026-11-29 : serveur + parachutiste + témoin + un 3e joueur à la tour,
graines 1 à 11, latence 0 à 300 ms + 300 ms ; 16 versions cassées du mod attrapées). En jeu : ⏳ pas
encore testé à plusieurs (le premier test en jeu, en solo, est dans le CHANGELOG, 0.1.2).

## Limites connues

- Un seul test en jeu pour l'instant (0.1.1, solo, de jour, atterrissage sur un toit : voir le CHANGELOG pour la
  liste à vérifier) ; les deux corrections de la 0.1.2 (lumière de la voile qui retombe, pose) restent à voir en
  jeu ⏳. Le pilotage n'a pas encore été vu sans le mode debug, contre une façade ⏳.
- **Manette** : ni pilotage ni touche d'ouverture (il reste l'ouverture automatique) ; la voile descend et
  glisse droit devant ⏳.
- **Écran partagé** : seul le premier joueur a le parachute ; les joueurs 2 à 4 tombent comme sans parachute.
- **Chute « ragdoll »** (personnage renversé près d'un bord par un véhicule ou un zombie, physique du B42) :
  la voile ne s'ouvre pas. Le jeu ne fait alors plus sa chute habituelle (`IsoGameCharacter.isbFalling` faux,
  `shouldBeFalling` faux), et c'est cette chute que le mod freine : rien de simple à faire.
- Un sac à dos et le parachute ne se portent pas en même temps (même emplacement « dos »).
- Toits en pente et grandes étendues d'eau sous le point d'atterrissage ne sont pas traités à part ⏳.
- Zombies au sol : rien de spécial, on se pose debout au milieu d'eux (se diriger avant).
- Retirer le parachute du dos en plein vol (menu de l'inventaire) ferme la voile : on tombe. Enfiler un
  autre parachute plié à la place ferme aussi la voile ; le nouveau s'ouvre ensuite s'il reste assez de
  hauteur (2 étages).
- Avancer dans le vide depuis un bord sans rambarde est souvent refusé par le jeu (mur invisible, voir
  [Dans le jeu](#dans-le-jeu)) : enjamber une rambarde.
- Si le jeu rame très fort (une image de près d'une seconde), on peut voir un instant l'animation de chute
  du jeu, sans dégâts.
- Chez les autres joueurs, le parachutiste est montré avec le retard du réseau (environ 0,1 à 0,3 étage plus
  haut que chez lui à une latence normale).

## Langues

| Langue | Code | Fichiers |
|---|---|---|
| Anglais | EN | `media/lua/shared/Translate/EN/` (`IG_UI`, `ItemName`, `Recipes`, `Sandbox`, `Tooltip`, `UI`) |
| Français | FR | `media/lua/shared/Translate/FR/` (mêmes fichiers) |
| Espagnol | ES, ES_MX, ES_CL | `media/lua/shared/Translate/ES/`, copié tel quel dans `ES_MX/` et `ES_CL/` ; plus `Mod.json` |
| Portugais du Brésil | PTBR | `media/lua/shared/Translate/PTBR/` ; plus `Mod.json` |
| Russe | RU | `media/lua/shared/Translate/RU/` ; plus `Mod.json` |
| Chinois simplifié | CN | `media/lua/shared/Translate/CN/` ; plus `Mod.json` |

Les traductions espagnole, portugaise, russe et chinoise sont **faites par IA, corrections bienvenues** (en
commentaire sur la page Workshop). Le jeu affiche le mod dans sa langue ; une phrase qui manque reste en anglais.
Vérifié dans le code du jeu 42.22.2 (détails dans « Sources et outils ») :
- l'espagnol du Mexique et du Chili (`ES_MX`, `ES_CL`) ne reprend pas `ES` tout seul : sans la copie, ces joueurs
  verraient l'anglais ;
- `Mod.json` traduit la description dans la liste des mods ; le nom reste « Knox Parachute » ;
- le jeu prend lui-même ses polices russe et chinoise ; sa police chinoise n'a pas tous les caractères simplifiés :
  certains ne s'affichent pas, dans le mod comme dans les textes du jeu (⏳ à voir en jeu) ;
- contrôle : `python3 -I -B ~/.claude/skills/pz-mod-docs/scripts/check_translations.py . --game "<dossier Java du jeu>"`.

## Questions fréquentes

- **La voile ne s'ouvre pas ?** Il faut porter le parachute **plié** (pas « à replier ») et tomber d'assez
  haut : 2 étages de vide pour l'ouverture automatique, 1,5 étage pour la touche K. Vérifie aussi l'option de
  partie « Ouverture automatique ».
- **Je ne trouve jamais de parachute ?** Il est rare (≈ 0,3 à 1,3 % par meuble de l'armée) : le plus sûr est de
  le coudre (voir [Le fabriquer](#le-fabriquer)).
- **Je ne peux pas coudre ?** Il faut Couture 4, une table ou un plan de travail, et un sac à dos **vide** que tu
  ne portes pas.
- **Où sauter ?** Le toit du parking à étages de Louisville (étage 9), voir [Dans le jeu](#dans-le-jeu).
- **Puis-je retirer le mod ?** Oui, les objets du mod disparaissent ; faire une copie de la sauvegarde avant.

## Signaler un bug

Donner : la version du jeu, la version du mod, la liste des mods actifs, et les lignes autour de l'erreur
dans `~/Zomboid/console.txt`. Essayer d'abord avec ce mod seul. Avec `-debug`, les lignes `[KnoxParachute]` du
journal décrivent chaque ouverture, la descente (une ligne par seconde) et l'atterrissage.

## Pour développer

| Dossier / fichier | Rôle |
|---|---|
| `mod/Contents/mods/KnoxParachute/42/` | le mod (`mod.info`, `media/`) |
| `media/lua/shared/KnoxParachute/KP_Core.lua` | constantes du jeu et du mod, objets portés (`KP.swapWorn`), sons |
| `media/lua/shared/KnoxParachute/KP_Net.lua` | messages joueur ↔ serveur (appel direct en solo) |
| `media/lua/shared/KnoxParachute/KP_CanopyData.lua` | images de la voile (généré par `make_canopy.py`) |
| `media/lua/client/KnoxParachute/KP_Client.lua` | ouverture, descente, pilotage, atterrissage, touche, reprise |
| `media/lua/client/KnoxParachute/KP_View.lua` | les voiles des autres joueurs (multijoueur) |
| `media/lua/client/KnoxParachute/KP_Render.lua` | dessin 3D et 2D des voiles |
| `media/lua/server/KnoxParachute/KP_Server.lua` | le serveur (vérifications, objet porté, chute de sa copie, relais) |
| `media/lua/server/KnoxParachute/KP_Loot.lua` | butin |
| `media/scripts/KnoxParachute/` | objets, recettes, sons, voile 3D (`KP_Canopy3D.txt`, généré) |
| `media/AnimSets/player/*/KP_Canopy*.xml` | pose sous la voile (attente, déplacement, chute, sous-états des mains) |
| `make_canopy.py`, `make_assets.py` | génèrent la voile 3D, ses images 2D, les icônes, l'affiche, les sons et les images du README |
| `tests/sim_kp.lua`, `tests/sim_mp.lua`, `tests/kp/` | bancs d'essai hors jeu (solo, multijoueur) |
| `dev/pose_anim.py` | pose d'une animation du jeu (fichier `.x`) : mains, coudes, vue par la caméra du jeu ; recherche des poses bras levés |
| `docs/plan.md`, `docs/recherche/` | plan technique et recherches |

Installation pour tester : `ln -s "$PWD/mod" ~/Zomboid/Workshop/KnoxParachute`.

Régénérer (Python 3 standard, sans dépendance) :

```sh
python3 -I make_canopy.py     # voile 3D (.glb), texture, images 2D, KP_CanopyData.lua, rendu_voile.png, voile_anim.png
python3 -I make_assets.py     # icônes, icon.png, poster.png (= docs/images/affiche.png), icônes du README, sons
```

Cartes du README : `pz_map.py --point "12633,1976,9,…"` (`ou_sauter.png`) et
`pz_where.py --loot …/KP_Loot.lua --json` puis `pz_map.py --from-where … --overview --by-label --max-points 60`
(`ou_trouver.png`), outils du skill `pz-mod-docs`.

Tests hors jeu (Lua 5.5, `/opt/homebrew/bin/lua`) :

```sh
lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua              # solo
lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua              # multijoueur (--seed, --latency, --jitter)
lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua --selftest   # + versions cassées du mod
```

Pose d'une animation du jeu (sans lancer le jeu) : `python3 -I -B dev/pose_anim.py pose <fichier .x> 0.55` (mains
et coudes, vue par la caméra du jeu dans les 8 directions), `track` (la pose au fil de l'animation), `scan
<dossier anims_X/Bob>` (les poses où les deux mains sont le plus haut).

## Sources et outils

Tout ce sur quoi le mod s'appuie. Quand les sources se contredisent, c'est le code du jeu qui a raison.

### Ressources de tiers incluses

Aucune : la voile 3D, les icônes, l'affiche et les sons sont générés par les scripts du dépôt
(`make_canopy.py`, `make_assets.py`). Le parachute porté utilise le modèle et la texture du sac ALICE **du jeu**
par leur chemin, dans un vêtement à lui (`KP_ParachutePack.xml`, depuis la 0.1.6), et le modèle au sol par son nom
(`WorldStaticModel = ALICE_Pack_Ground`) : aucun fichier du jeu n'est copié. La pose utilise une animation du jeu par son nom (`Bob_Idle_BarbellPress02`, une image fixe).

### Code du jeu (42.22.2)

| Comportement | Vérifié dans |
|---|---|
| Un `ClothingItem` n'est relié qu'à **un** objet, le dernier lu (une `HashMap`) : c'est lui qu'un zombie lâche à sa mort pour ce vêtement. D'où le vêtement à soi de la 0.1.6 | `ScriptManager.createClothingItemMap` (`projectzomboid.jar`, désassemblé) ; seul `Base.Bag_ALICEpack` utilise `Bag_ALICEpack` dans le jeu (`media/scripts/generated/items/container.txt` l. 193) ; tenues `Camper`, `ArmyCamoDesert`, `TutorialDad` (`media/clothing/clothing.xml`) |
| Un mod ajoute un vêtement par son `fileGuidTable.xml` (fusionné avec celui du jeu) | `ZomboidFileSystem.loadFileGuidTable` (dossier commun et dossier de version de chaque mod, `FileGuidTable.mergeFrom`) ; format : `media/fileGuidTable.xml` et `media/clothing/clothingItems/Bag_ALICEpack.xml` du jeu |
| Chute : gravité, descente, atterrissage, `DoLand` ; seuils 1,871 / 2,236 / 5,917 | `IsoGameCharacter.updateFalling`, `DoLand`, `FallingConstants` (recherche 01 § 1.1-1.3) |
| Ordre d'une image : `OnPlayerUpdate` avant la chute, `OnTick` après | `IsoPlayer.updateInternal1/2`, `IsoGameCharacter.updateInternal` (recherche 01 § 1.1) |
| Durée de l'image de la chute | `GameTime.getTimeDelta` |
| Un client ne calcule pas ses dégâts ; le serveur, si (impact de sortie de chute, copie à l'étage entier, dt × 0,16) | `IsoPlayer.handleLandingImpact`, `StatePacket.processServer`, `PlayerFallingState.processOnExit`, `IsoPlayer.updateRemotePlayer` (recherche 01 § 3.1) |
| Cri de chute lancé et coupé | `PlayerFallingState.enter` (`playerVoiceSound("DeathFall")`), `IsoPlayer.handleLandingImpact` (`stopPlayerVoiceSound`) |
| En l'air, les collisions du jeu se font sur la case qui existe sous le personnage ; le jeu refuse le pas si cette case change de plus d'un étage, ou s'il entre dans une case d'eau ou en sort ; une collision ramène à la position notée après `OnPlayerUpdate` (d'où le pilotage du mod avec `setX` / `setY`) | `IsoPlayer.moveUnmodded`, `IsoMovingObject.setCurrentSquareFromPosition`, `DoCollide`, `postupdate`, `setX`, `IsoGameCharacter.updateInternal` (`setLastX`), `IsoGridSquare.testCollideAdjacent`, `CalculateCollide` |
| Cases en hauteur : créées seulement là où la carte a des tuiles, et leurs 8 voisines du même morceau de 8 × 8 cases | `IsoCell.PlaceLot` |
| Murs entre deux cases voisines | `IsoGridSquare.isBlockedTo` (`isWallTo`, `isEdgeElementTo`), `getWall(bNorth)`, `isHoppableTo`, `TreatAsSolidFloor` |
| `setBlockMovement` coupe le déplacement normal | `IsoPlayer.updateMovementFromInput` |
| Touches : `OnKeyStartPressed` à l'appui, `OnKeyPressed` au relâchement ; touche de secours d'une action | `GameKeyboard.update`, `Core.getAltKey`, `GameKeyboard.isKeyDown(String)` |
| Enjamber une rambarde vers le vide en tenant Interagir 0,5 s | `IsoPlayer.doContextHopOverFence` (`isSafeToClimbOver`, `timePressedContext`) |
| Atterrissage dur : `bLandAnimFinished` effacée en entrant dans la chute ; sorties de l'état « falling » | `PlayerFallingState.enter` / `exit`, `media/actiongroups/player/falling/to_idle.xml`, `to_knockeddown.xml` |
| Chute « ragdoll » : plus de chute du jeu | `IsoGameCharacter.isbFalling`, `shouldBeFalling`, `isRagdollFall` |
| Position d'un joueur envoyée au serveur à l'étage entier (copie du serveur en retard) | `NetworkPlayerAI.setStatic` / `setMoving` (recherche Dragon Bloodline 06 § 1) |
| Lumière d'un modèle dessiné par `Render3DItem` : celle de la case donnée, calculée pour le joueur qui regarde (lumières de sommet) | `Render3DItem` → `WorldItemModelDrawer.renderMain` → `ItemModelRenderer.init` (`IsoGridSquare.interpolateLight`, `getVertLight`) |
| Lumière d'une case pour un joueur ; case d'une pièce | `IsoGridSquare.getLightLevel` (`lighting[i].lightInfo`), `isInARoom` (`getRoom`, pièces de joueur) |
| Geste du repliage : `PutInBag` (sac ouvert en main, bruit `CraftPackUnpack`) ; `MakeSheetSlingBag` et `Making` mettent une pièce de métal en main | `media/scripts/generated/timedactions.txt`, `recipes_sleepingbags_and_tents.txt` (`PackTent`, `PackSleepingBag`) |
| Joueur distant retiré du monde sans case ; position à l'étage entier | `PlayerPacket.processClient` (recherche 01 § 3.3, Dragon Bloodline) |
| Un personnage n'est dessiné que si sa case est à l'écran (calculé à l'étage de la case) et éclairée ; sa case : celle de son étage, sinon la première qui existe en dessous ; case créée en hauteur : rangée dans son morceau de carte (étages agrandis), lumière lue à chaque image ; hauteur au-dessus du sol cherchée en descendant | `FBORenderCell.renderPlayer`, `IsoObject.isOnScreen`, `IsoGridSquare.IsOnScreen`, `getLightInfo` / `cacheLightInfo`, `IsoMovingObject.setCurrentSquareFromPosition`, `IsoCell.createNewGridSquare` / `ConnectNewSquare`, `IsoChunk.setSquare` / `setMinMaxLevel`, `IsoGameCharacter.getHeightAboveFloor` |
| Une case d'étage sans case juste en dessous compte comme un plafond ; le sol qu'elle cache n'est plus dessiné (taches noires, 0.1.9) | `FBORenderCutaways$ChunkLevelData.calculateOccludingSquares` (`getVisionMatrix(0, 0, -1)`), `FBORenderOcclusion.isOccluded` |
| Objet porté : vêtement au dos, échange sur le serveur, `setWornItem` → `syncClothing` envoyé à tous | `ISClothingExtraAction:complete`, `IsoGameCharacter.setWornItem`, `IsoPlayer.syncClothing` (recherche 02 § 2) |
| Recette : clés, `flags[IsEmpty;IsNotWorn]`, 15 sacs à dos, durée affichée = time / 10 | `recipes_tailoring_leatherAndHide.txt`, `InputScript`, `ISCraftRecipeInfoBox.lua` (recherche 02 § 1) |
| Touche K libre | `media/lua/shared/keyBinding.lua` |
| `Hidden = true` ne change que les listes d'objets | `Item.DoParam`, `InventoryItem.isHidden` |
| Pose : `Bob_Idle_BarbellPress02`, bras tendus au-dessus de la tête de 0,50 à 0,60 de sa durée ; `Bob_EmoteSurrender` (0.1.1) : mains au niveau du crâne, coudes écartés | `media/anims_X/Bob/*.x` (calcul : `dev/pose_anim.py`) ; dossier chargé en entier : `media/scripts/generated/animations_meshes.txt` |
| Image fixe d'une animation : temps = durée × variable | `AnimationTrack.getTrackTimeToVariable`, `tickCurrentTimeInternal`, `AnimLayer.startTrackGeneric` ; nœud du jeu `AnimSets/player/actions/InsertBullets.xml` |
| Choix du nœud d'un état : priorité de condition d'abord ; sous-états des mains (objet tenu → un bras rejoué) | `AnimState.addNode` / `getAnimNodes`, `AnimNode.compareSelectionConditions` ; `IsoGameCharacter.getSecondaryHandMask` / `getPrimaryHandMask` / `getHandMaskForItem`, `HeldItemMaskKey`, `InventoryItem.canPerformHandToHandWithItem`, `actiongroups/player/idle/to_maskingleft.xml`, `AnimSets/player/maskingleft/holdingbagleft.xml` |
| Butin : listes tirées par des pièces, chance par meuble | `ProceduralDistributions.lua`, `Distributions.lua`, `ItemPickerJava` (outils `pz_where.py`, `loot_chance.py`) |
| Une phrase absente dans la langue du joueur reste en anglais ; `ES_MX` et `ES_CL` n'ont pas de langue de base (d'où la copie de `ES`) ; `Mod.json` traduit la description du `mod.info` dans la liste des mods ; un `language.json` dans un mod remplacerait la langue du jeu (le mod n'en a pas) | `Translator.forLanguageStack`, `Translator.tryFillMapFromFile`, `Translator.readModTranslation` (appelé par `ChooseGameInfo.readModInfoAux`), `LanguageFile` (clé `base`), `Languages.loadTranslateDirectory` ; `media/lua/shared/Translate/*/language.json` (aucun n'a de `base`) |
| Le jeu charge lui-même ses polices selon la langue ; la police chinoise (la même que pour le chinois traditionnel, « Noto Sans TC », 15 862 caractères) n'a pas une partie des caractères simplifiés, qui ne sont pas dessinés | `TextManager.Init`, `TextManager.getFontFilePath`, `AngelCodeFont.render` ; `media/fonts/CN/fonts.txt`, `media/fonts/CN/1x/zomboidSmallChinese.fnt`, `media/fonts/RU/fonts.txt` |
| Noms du jeu repris dans les traductions (objets, compétences, artisanat, options, « option de partie ») et registre de chaque langue (tutoiement, guillemets, point décimal) | `media/lua/shared/Translate/ES/`, `PTBR/`, `RU/`, `CN/` (`ItemName.json`, `IG_UI.json`, `Sandbox.json`, `UI.json`, `ContextMenu.json`) |

### Documentation et outils de la communauté

| Source | Rôle pour ce mod |
|---|---|
| Umbrella (déclarations Lua du jeu, version 42.22.2) | chaque méthode appelée par le mod y est vérifiée (banc solo) |
| pz-scripts-data (42.21.0) | clés des scripts d'objets et de recettes |
| `PZAPI/ModOptions.lua` du jeu | touche du mod (Options > Mods) |

### Mods étudiés

| Mod | Ce qui a servi |
|---|---|
| **Dragon Bloodline** (même auteur, dépôt privé) | toutes les méthodes du multijoueur (messages avec appel direct en solo, serveur, cases créées en l'air, hauteur tenue, pose par variable d'animation, chute remise à zéro sur le serveur, reconnexion en l'air), dessin `Render3DItem` avec préchargement, écriture des `.glb` et `.png` en Python, banc multijoueur (`tests/kp/strict.lua`, `util.lua`, `net.lua` en sont copiés) |
| Knox Retro Ray Gun, Knox Ray Saber (alors appelé Plasma Saber), même auteur | syntaxe des objets, recettes, traductions JSON, options de partie, butin, sons en boucle, testés en jeu |
| Workshop 3816856700 | étudié pour la recherche 01 : remise à zéro de la chute sur le serveur |
| Workshop 3610005735 (ALICE Gear), 3470422050 (KATTAJ1), 3521263771 | étudiés pour la recherche 02 : emplacements de corps à soi, noms de `ClothingItem` |

### Outils

| Outil | Rôle |
|---|---|
| `make_canopy.py`, `make_assets.py` (dépôt) | voile 3D, images, icônes, affiche, sons |
| `tests/sim_kp.lua`, `tests/sim_mp.lua` (dépôt) | bancs d'essai hors jeu ; depuis la 0.1.1, la carte simulée crée ses cases en hauteur comme `IsoCell.PlaceLot` et le déplacement suit les collisions du jeu (`DoCollide`, `testCollideAdjacent`) ; depuis la 0.1.2, ses cases ont une lumière (pièce vue de dehors : noire) |
| `dev/pose_anim.py` (dépôt) | pose d'une animation du jeu calculée dans son fichier `.x` (mains, coudes, vue par la caméra du jeu dans les 8 directions) et recherche des poses bras levés dans tout le dossier `Bob` |
| `pz_where.py`, `loot_chance.py`, `pz_map.py` (skill `pz-mod-docs`) | où trouver le parachute, chance par meuble, cartes (dessinées à partir des fichiers de carte du jeu : worldmap.xml, streets.xml, forest.pyramid.zip) |
| `check_readme.py` (skill `pz-mod-docs`) | contrôle de ce README |
| petit désassembleur de classes Java (dossier de travail, non versionné) | lecture du code du jeu sans l'exécuter |
| `check_translations.py` (skill `pz-mod-docs`) | contrôle des traductions : dans chaque langue, mêmes clés, paramètres (`%1`, `%%`) et balises que EN, JSON valide sans clé en double, textes restés en anglais, caractères absents des polices du jeu (`--game`) |

### Recherches

- [docs/recherche/01_chute_et_atterrissage.md](docs/recherche/01_chute_et_atterrissage.md) : la chute du jeu, les
  seuils de dégâts, comment ralentir la descente, qui calcule les dégâts en multijoueur, ce que voient les
  autres, le parking de 10 étages, les cas limites.
- [docs/recherche/02_objet_recette_voile.md](docs/recherche/02_objet_recette_voile.md) : l'objet porté, la recette,
  les trois états, la voile en 3D vue par tous, le butin, les sons.
- [docs/plan.md](docs/plan.md) : le plan technique de la 0.1 et ses écarts avec les recherches.
- **Histoire de la série** (01/12/2026) : la bible de l'histoire de la série Knox Visitor et sa relecture, faites
  par des agents et validées par le joueur (hors dépôt). Elles fixent la place de ce mod dans la série (le
  parachute de l'armée, sans texte d'histoire dans le jeu) et le vouvoiement des textes en français, comme le jeu.
  Les textes de la 0.1.5 en viennent.

### Tests en jeu

Premier test : 0.1.1, 2026-11-29, solo, `-debug` (lignes `[KnoxParachute]` de `~/Zomboid/console.txt`, vidéo de
l'écran ; la sauvegarde, en lecture seule, pour l'inventaire du personnage) ; résultats dans
[CHANGELOG.md](CHANGELOG.md) (0.1.2). Deuxième test : 0.1.3, le même jour (journal et vidéo, saut du parking
vers la rue) ; résultats dans la 0.1.4. Les fichiers à lire après un test : `~/Zomboid/console.txt` (lignes
`[KnoxParachute]` avec `-debug`).

### Droits

© 2026 fb1cc8d3. Tous droits réservés (dépôt privé). Project Zomboid est un jeu de The Indie Stone ; ce mod
n'est pas officiel.
