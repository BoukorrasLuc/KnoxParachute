# Knox Parachute : sources et outils

Tout ce sur quoi le mod s'appuie. Quand les sources se contredisent, c'est le code du jeu qui a raison.

## Ressources de tiers incluses

Aucune : la voile 3D, les icônes, l'affiche et les sons sont générés par les scripts du dépôt (`make_canopy.py`,
`make_assets.py`). Le parachute porté utilise le modèle et la texture du sac ALICE **du jeu** par leur chemin, dans un
vêtement à lui (`KP_ParachutePack.xml`, depuis la 0.1.6), et le modèle au sol par son nom
(`WorldStaticModel = ALICE_Pack_Ground`) : aucun fichier du jeu n'est copié. La pose utilise une animation du jeu par
son nom (`Bob_Idle_BarbellPress02`, une image fixe).

## Code du jeu (42.22.2)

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
| Enjamber une rambarde vers le vide en tenant Intéragir 0,5 s | `IsoPlayer.doContextHopOverFence` (`isSafeToClimbOver`, `timePressedContext`) |
| Atterrissage dur : `bLandAnimFinished` effacée en entrant dans la chute ; sorties de l'état « falling » | `PlayerFallingState.enter` / `exit`, `media/actiongroups/player/falling/to_idle.xml`, `to_knockeddown.xml` |
| Chute « ragdoll » : plus de chute du jeu | `IsoGameCharacter.isbFalling`, `shouldBeFalling`, `isRagdollFall` |
| Position d'un joueur envoyée au serveur à l'étage entier (copie du serveur en retard) | `NetworkPlayerAI.setStatic` / `setMoving` (recherche Dragon Bloodline 06 § 1) |
| Lumière d'un modèle dessiné par `Render3DItem` : celle de la case donnée, calculée pour le joueur qui regarde (lumières de sommet) | `Render3DItem` → `WorldItemModelDrawer.renderMain` → `ItemModelRenderer.init` (`IsoGridSquare.interpolateLight`, `getVertLight`) |
| Lumière d'une case pour un joueur ; case d'une pièce | `IsoGridSquare.getLightLevel` (`lighting[i].lightInfo`), `isInARoom` (`getRoom`, pièces de joueur) |
| Geste du repliage : `PutInBag` (sac ouvert en main, bruit `CraftPackUnpack`) ; `MakeSheetSlingBag` et `Making` mettent une pièce de métal en main | `media/scripts/generated/timedactions.txt`, `recipes_sleepingbags_and_tents.txt` (`PackTent`, `PackSleepingBag`) |
| Joueur distant retiré du monde sans case ; position à l'étage entier | `PlayerPacket.processClient` (recherche 01 § 3.3, Dragon Bloodline) |
| Un personnage n'est dessiné que si sa case est à l'écran (calculé à l'étage de la case) et éclairée ; sa case : celle de son étage, sinon la première qui existe en dessous ; case créée en hauteur : rangée dans son morceau de carte (étages agrandis), lumière lue à chaque image ; hauteur au-dessus du sol cherchée en descendant ; vaut aussi pour la copie d'un autre joueur (suspentes vides à l'essai multijoueur local du 05/12/2026 : sa case restait celle du toit ; d'où la case recalculée en 0.1.10) | `FBORenderCell.renderPlayer`, `IsoObject.isOnScreen`, `IsoGridSquare.IsOnScreen`, `getLightInfo` / `cacheLightInfo`, `IsoMovingObject.setCurrentSquareFromPosition`, `IsoCell.createNewGridSquare` / `ConnectNewSquare`, `IsoChunk.setSquare` / `setMinMaxLevel`, `IsoGameCharacter.getHeightAboveFloor` |
| Une case d'étage sans case juste en dessous compte comme un plafond ; le sol qu'elle cache n'est plus dessiné (taches noires, 0.1.9) | `FBORenderCutaways$ChunkLevelData.calculateOccludingSquares` (`getVisionMatrix(0, 0, -1)`), `FBORenderOcclusion.isOccluded` |
| Objet porté : vêtement au dos, échange sur le serveur, `setWornItem` → `syncClothing` envoyé à tous | `ISClothingExtraAction:complete`, `IsoGameCharacter.setWornItem`, `IsoPlayer.syncClothing` (recherche 02 § 2) |
| Recette : clés, `flags[IsEmpty;IsNotWorn]`, 15 sacs à dos, durée affichée = time / 10 | `recipes_tailoring_leatherAndHide.txt`, `InputScript`, `ISCraftRecipeInfoBox.lua` (recherche 02 § 1) |
| Objets acceptés par la recette (tags) : `base:rope` = Corde, Corde de draps ; `base:sheet` = Drap ; `base:thread` = Bobine de fil, fil dentaire, fils de pêche, fil d'aramide, tendon ; `base:sewingneedle` = 4 aiguilles ; Bobine de fil = 20 utilisations, Duct tape = 4 | `media/scripts/generated/items/*.txt` (`Tags`, `UseDelta`), vérifié le 2026-12-04 |
| Touche K libre ; Intéragir (libellé du jeu, `UI_optionscreen_binding_Interact`) = E | `media/lua/shared/keyBinding.lua` |
| `Hidden = true` ne change que les listes d'objets | `Item.DoParam`, `InventoryItem.isHidden` |
| Pose : `Bob_Idle_BarbellPress02`, bras tendus au-dessus de la tête de 0,50 à 0,60 de sa durée ; `Bob_EmoteSurrender` (0.1.1) : mains au niveau du crâne, coudes écartés | `media/anims_X/Bob/*.x` (calcul : `dev/pose_anim.py`) ; dossier chargé en entier : `media/scripts/generated/animations_meshes.txt` |
| Image fixe d'une animation : temps = durée × variable | `AnimationTrack.getTrackTimeToVariable`, `tickCurrentTimeInternal`, `AnimLayer.startTrackGeneric` ; nœud du jeu `AnimSets/player/actions/InsertBullets.xml` |
| Choix du nœud d'un état : priorité de condition d'abord ; sous-états des mains (objet tenu → un bras rejoué) | `AnimState.addNode` / `getAnimNodes`, `AnimNode.compareSelectionConditions` ; `IsoGameCharacter.getSecondaryHandMask` / `getPrimaryHandMask` / `getHandMaskForItem`, `HeldItemMaskKey`, `InventoryItem.canPerformHandToHandWithItem`, `actiongroups/player/idle/to_maskingleft.xml`, `AnimSets/player/maskingleft/holdingbagleft.xml` |
| Butin : listes tirées par des pièces, chance par meuble (une liste choisie par meuble, puis chaque objet tiré à part) | `ProceduralDistributions.lua`, `Distributions.lua`, `ItemPickerJava` (outils `pz_where.py`, `loot_chance.py`) |
| Nom « Knox Boundary Camp » sur la carte du jeu | `media/maps/Muldraugh, KY/worldmap-annotations.lua` (étiquette à 12518, 4258) |
| Une phrase absente dans la langue du joueur reste en anglais ; `ES_MX` et `ES_CL` n'ont pas de langue de base (d'où la copie de `ES`) ; `Mod.json` traduit la description du `mod.info` dans la liste des mods ; un `language.json` dans un mod remplacerait la langue du jeu (le mod n'en a pas) | `Translator.forLanguageStack`, `Translator.tryFillMapFromFile`, `Translator.readModTranslation` (appelé par `ChooseGameInfo.readModInfoAux`), `LanguageFile` (clé `base`), `Languages.loadTranslateDirectory` ; `media/lua/shared/Translate/*/language.json` (aucun n'a de `base`) |
| Le jeu charge lui-même ses polices selon la langue ; la police chinoise (la même que pour le chinois traditionnel, « Noto Sans TC », 15 862 caractères) n'a pas une partie des caractères simplifiés, qui ne sont pas dessinés | `TextManager.Init`, `TextManager.getFontFilePath`, `AngelCodeFont.render` ; `media/fonts/CN/fonts.txt`, `media/fonts/CN/1x/zomboidSmallChinese.fnt`, `media/fonts/RU/fonts.txt` |
| Noms du jeu repris dans les traductions (objets, compétences, artisanat, options, « option de partie ») et registre de chaque langue (tutoiement, guillemets, point décimal) | `media/lua/shared/Translate/ES/`, `PTBR/`, `RU/`, `CN/` (`ItemName.json`, `IG_UI.json`, `Sandbox.json`, `UI.json`, `ContextMenu.json`) |

## Documentation et outils de la communauté

| Source | Rôle pour ce mod |
|---|---|
| Umbrella (déclarations Lua du jeu, version 42.22.2) | chaque méthode appelée par le mod y est vérifiée (banc solo) |
| pz-scripts-data (42.21.0) | clés des scripts d'objets et de recettes |
| `PZAPI/ModOptions.lua` du jeu | touche du mod (Options > Mods) |

## Mods étudiés

| Mod | Ce qui a servi |
|---|---|
| **Dragon Bloodline** (même auteur, dépôt privé) | toutes les méthodes du multijoueur (messages avec appel direct en solo, serveur, cases créées en l'air, position tenue (`pinRemote` : hauteur, et x, y avec la case depuis la 0.1.10), pose par variable d'animation, chute remise à zéro sur le serveur, reconnexion en l'air), dessin `Render3DItem` avec préchargement, écriture des `.glb` et `.png` en Python, banc multijoueur (`tests/kp/strict.lua`, `util.lua`, `net.lua` en sont copiés) ; la 0.6.0 a montré les taches noires corrigées en 0.1.9 |
| Knox Retro Ray Gun, Knox Ray Saber (alors appelé Plasma Saber), même auteur | syntaxe des objets, recettes, traductions JSON, options de partie, butin, sons en boucle, testés en jeu |
| Knox Visitor, même auteur | l'étude de son pilote (2026-12-02) a fait trouver le défaut du sac ALICE corrigé en 0.1.6 ; Knox Visitor donne un parachute à son pilote et pose une voile à replier près de la balise du copilote quand les deux mods sont actifs (voir le README, « Avec les autres mods Knox ») |
| Workshop 3816856700 | étudié pour la recherche 01 : remise à zéro de la chute sur le serveur |
| Workshop 3610005735 (ALICE Gear), 3470422050 (KATTAJ1), 3521263771 | étudiés pour la recherche 02 : emplacements de corps à soi, noms de `ClothingItem` |

## Outils

| Outil | Rôle |
|---|---|
| `make_canopy.py`, `make_assets.py` (dépôt) | voile 3D, images, icônes, affiche, sons |
| `tests/sim_kp.lua`, `tests/sim_mp.lua` (dépôt) | bancs d'essai hors jeu ; depuis la 0.1.1, la carte simulée crée ses cases en hauteur comme `IsoCell.PlaceLot` et le déplacement suit les collisions du jeu (`DoCollide`, `testCollideAdjacent`) ; depuis la 0.1.2, ses cases ont une lumière (pièce vue de dehors : noire) |
| `dev/pose_anim.py` (dépôt) | pose d'une animation du jeu calculée dans son fichier `.x` (mains, coudes, vue par la caméra du jeu dans les 8 directions) et recherche des poses bras levés dans tout le dossier `Bob` |
| `pz_where.py`, `loot_chance.py`, `pz_map.py` (skill `pz-mod-docs`) | où trouver le parachute, chance par meuble, cartes (dessinées à partir des fichiers de carte du jeu : worldmap.xml, streets.xml, forest.pyramid.zip) |
| `check_readme.py` (skill `pz-mod-docs`) | contrôle des README (et des liens de `docs/`) |
| `serie_sync.py` (skill `pz-mod-docs`) | bandeau commun de la série Knox dans les deux README, et ses vignettes (`docs/images/serie/`) |
| `check_translations.py` (skill `pz-mod-docs`) | contrôle des traductions : dans chaque langue, mêmes clés, paramètres (`%1`, `%%`) et balises que EN, JSON valide sans clé en double, textes restés en anglais, caractères absents des polices du jeu (`--game`) |
| `kahlua_limits.py` (skill `pz-mod-docs`) | aucune fonction au-dessus de 200 variables locales (limite de Kahlua) |
| petit désassembleur de classes Java (dossier de travail, non versionné) | lecture du code du jeu sans l'exécuter |

## Recherches

- [recherche/01_chute_et_atterrissage.md](recherche/01_chute_et_atterrissage.md) : la chute du jeu, les seuils de
  dégâts, comment ralentir la descente, qui calcule les dégâts en multijoueur, ce que voient les autres, le parking de
  10 étages, les cas limites.
- [recherche/02_objet_recette_voile.md](recherche/02_objet_recette_voile.md) : l'objet porté, la recette, les trois
  états, la voile en 3D vue par tous, le butin, les sons.
- [plan.md](plan.md) : le plan technique de la 0.1 et ses écarts avec les recherches.
- **Histoire de la série** (2026-12-01) : la bible de l'histoire de la série Knox et sa relecture, faites par des
  agents et validées par l'auteur (hors dépôt). Elles fixent la place de ce mod dans la série (le parachute de
  l'armée, sans texte d'histoire dans le jeu) et le vouvoiement des textes en français, comme le jeu. Les textes de la
  0.1.5 en viennent.
- **Place dans la série** : de la 0.1.5 à la 0.1.9, le README recopiait le bloc « La série Knox Visitor » (les
  promesses des années 50, les vrais objets des visiteurs dans Knox Visitor, les copies humaines, et la ligne du
  parachute : « — | — | Parachute | à coudre, ou à trouver dans les surplus de l'armée »), décrit au CHANGELOG
  (0.1.5). Depuis le 2026-12-04, il est remplacé par le bandeau commun de la série Knox (`serie_sync.py`), le même dans
  les cinq dépôts ; le parachute y est rangé dans le surplus de l'armée. La phrase « il n'a pas encore de lien en jeu
  avec les autres mods » était fausse depuis Knox Visitor 0.3.0 (le pilote) et 0.5.0 (la voile du copilote) :
  corrigée dans « Avec les autres mods Knox ».
