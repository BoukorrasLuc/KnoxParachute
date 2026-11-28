# P1 : chute et atterrissage dans PZ 42.22, pour Knox Parachute (solo + multijoueur)

**Méthode.** Bytecode de `projectzomboid.jar` (42.22) lu avec `mp_move_tools/jdis.py` (tous les opcodes) ;
classes extraites dans `dossier de travail (non versionné)/chute/` ; mes outils dans `dossier de travail (non versionné)/chute_tools/` (`consts.py` constantes,
`loth.py`/`lotp.py` fichiers de carte). Lu aussi : Lua, actiongroups et AnimSets vanilla, stubs Umbrella 42.22,
Dragon Bloodline (DBL), mod Workshop 3816856700. Aucun Java exécuté. `Classe.méthode@n` = offset n du bytecode.
⏳ = déduit ou à confirmer en jeu. z en **niveaux** (1 niveau = 2,449 m, `FallingConstants.IsoWorldToPhysicsZScale`),
vitesses en niveaux/s.

## 1. La chute en solo

### 1.1 Gravité, mouvement de z, atterrissage : `IsoGameCharacter.updateFalling` ✅
- **Appel** : à chaque mise à jour, `IsoGameCharacter.updateInternal@531`, juste après `setLastX/Y/Z`
  (`@499-525`) ; si `current == null`, `updateInternal@1-7` sort : pas de chute.
- **Ordre dans une image, joueur local** (`IsoPlayer.updateInternal1`) : `updateInternal2` (déclenche
  **`OnPlayerUpdate`** `@1141`) → `IsoLivingCharacter.update` → `updateFalling` → `GameClient.sendPlayer2`
  (paquet réseau) ; puis `OnTick`, après `IsoWorld.update` (vérifié pour DBL, mémoire et 06 §3).
- **Début** (`@0-18`) : pour un `IsoPlayer` qui n'escalade pas, `IsoRoofFixer.FixRoofsAt(current)` (voir §4).
- **Pas de chute** si `shouldBeFalling()` est faux : `fallTime = 0`, `lastFallSpeed = 0`, `bFalling = false`,
  `isOnGround = true` (`@21-48`). Faux seulement en siège de véhicule, `isClimbing()` (champ `climbing`,
  `setbClimbing`), `isRagdollFall()`, `ClimbOverFenceState`/`ClimbThroughWindowState`, porté par une prise sans
  lancer, animal sur crochet. **Sinon la gravité s'applique à chaque image, même debout** (« atterrissage » à
  vitesse nulle).
- **Une image de chute** (`@49-235`), avec dt = `GameTime.getTimeDelta()` :
  - **Sur le serveur, dt × 0,16** (`@56-67`). dt = vitesse du jeu × `fpsMultiplier`/60, et
    `getRealworldSecondsSinceLastUpdate` = `fpsMultiplier/60` : **dt = temps réel de l'image** à ×1
    (`getTimeDeltaFromMultiplier`, `getMultiplier`). Le serveur pose `fpsMultiplier = 60/fps`
    (`GameServer.main@4806-4815`) : dt ≈ 0,1 s à 10 Hz, **0,016 s pour la chute**.
  - g = **5,001 niv/s²** (`FallingConstants.IsoFallAcceleration` ; 12,25 m/s²). `v' = lastFallSpeed + g·dt` ;
    `dz = lastFallSpeed·dt + ½·g·dt²` ; `h = getHeightAboveFloor()` ; `sol = z − h`.
  - **Si `z − dz < sol` : atterrissage** (`@121-190`) : `setZ(sol)` ; impact = `lastFallSpeed + g·dt·(h/dz)` ;
    `fallTime = impact/g` ; **`DoLand(impact)`** ; puis remise à zéro (`fallTime`, `lastFallSpeed`, `bFalling`,
    `isOnGround = true`).
  - **Sinon** (`@193-224`) : `setZ(z − dz)`, `fallTime = v'/g`, `lastFallSpeed = v'`,
    **`bFalling = isFall(v')`** (seuil 1,871), `isOnGround = false`.
- **Effets de bord** : `IsoMovingObject.setZ` borne z à [−32, 31] **et appelle `setLastZ`** ; tant que `falling`
  est vrai ou `fallTime > 0`, la vitesse du jeu est forcée à ×1 (`IsoPlayer.updateInternal2@44-81`).

### 1.2 Hauteur au-dessus du sol, et cases en l'air ✅
- `getHeightAboveFloor` : **1** si `current == null` ; sinon descend depuis `current.z` jusqu'au `minLevel` du
  chunk et rend `z − niveau` à la première case avec escaliers, pente (hauteur apparente) ou `TreatAsSolidFloor()`
  (= drapeau `solidfloor`, escaliers ou pente, `IsoGridSquare.TreatAsSolidFloor`).
- **Cases absentes** : `IsoMovingObject.setCurrentSquareFromPosition(FFF)` **descend** jusqu'à la première case
  existante (`@15-58`). En solo, un joueur qui traverse des niveaux sans case garde une `current` (souvent le
  sol) : la chute marche.

### 1.3 Seuils et dégâts ✅
- **Seuils** (`FallingConstants.<clinit>`), hauteurs converties par `getIsoImpactSpeedFromHeight(h) = √(2·g·h)` :

  | Nom | Hauteur | Vitesse | Effet |
  |---|---|---|---|
  | isFalling | 0,35 niv | **1,871** | sinon `DoLand` sort (ni animation ni impact) |
  | noDamage | 0,5 niv | **2,236** | en dessous, aucun dégât |
  | hard / severe | 1,5 / 2,5 niv | 3,873 / 5,001 | |
  | lethal | **3,5 niv (8,6 m)** | **5,917** | (zombies : 20 niv) |

  `FallSeverity` (None, Light, Hard, Severe, Lethal ; `getFallSeverity`) sert aussi de variable d'animation
  `fallSpeedSeverity`.
- **`IsoGameCharacter.DoLand(v)`** : rien si `isClimbing()` ou `isRagdollFall()` (remet `FallDamage` à zéro,
  `@0-21`), rien si `!isFall(v)` (`@22-31`) ; sinon `fallDamage.setLandingImpact(v)`, ligne de débogage
  `DoLand %s speed…`, **`handleLandingImpact`**.
- **`IsoPlayer.handleLandingImpact`** : arrête la voix `DeathFall`, puis **`if GameClient.client return`**
  (`@22-28`) : **un client MP ne calcule jamais ses dégâts de chute**. Sinon : ennui remis à zéro, puis
  `IsoGameCharacter.handleLandingImpact`.
- **`IsoGameCharacter.handleLandingImpact`** :
  - sort si la chute n'endommage pas ou si le personnage escalade ;
  - **chance** = `Rand.NextBool(80 − Agilité)`, soit 1 sur (80 − Agilité) (`RandInterface.NextBool(n)` =
    `Next(n) == 0`) ;
  - **dégât D** = `EaseOutQuad(v/3,873)` × 115 × `Rand(0,5..1)` × **min(1,8 ; poids porté / poids max)**
    (`@100-132`, `getCapacityWeight` = `getInventoryWeight`) × 0,8 sur sol naturel (`blends_natural…`, avec
    second tirage de chance à 65 − Agilité) × 1,4 (Obèse, Émacié) ou 1,2 (Surpoids, Très maigre) ×
    max(0,1 ; 1 − 0,05·Forme) × max(0,1 ; 1 − 0,05·Agilité) × `FallingWhileInjured.getDamageMultiplier` par partie ;
  - **chute mortelle sans la chance : D = 1000** ; avec la chance, D × 0,05 ; chute non mortelle avec la chance :
    D = 0 (`@331-383`) ;
  - plus que légère : `fallenOnKnees(true)` + `dropHandItems()`, sinon `helmetFall` ; puis `ReduceGeneralHealth(D)`,
    `setKilledByFall`, événement Lua **`OnPlayerGetDamage(perso, "FALLDOWN", D)`** (`@545-557`) ;
  - **blessure** si `Rand(100) < D`, avec c = EaseOutQuad × 55 + charge + traits − 1,5 × Forme − 1,5 × Agilité :
    **fracture** si `Rand(100) < c` (option BoneFracture), sinon **plaie profonde** si `< c + 10`, sinon
    **raideur** (100) ;
  - **parties** (`BodyPartType`) : chute dure (une fois sur 2), sévère ou mortelle → n'importe laquelle (`Hand_L`
    à `Foot_R`), sinon jambes et pieds (`UpperLeg_L` à `Foot_R`) ; sévère ou mortelle : **seconde** blessure ;
    mort : 4 × `splatBloodFloorBig`.
- **Ordres de grandeur** : 10 niveaux = 2,0 s, impact 10 niv/s ; toit du parking (z = 9, §1.5) = 1,9 s,
  9,5 niv/s ; terrasse z = 26 = 3,2 s, 16 niv/s. **Toute chute de 3,5 niveaux ou plus tue, sauf la chance
  (1 à 1,25 %).**

### 1.4 États et animations ✅
- **Actiongroup** (`media/actiongroups/player/`) : passage à `falling` dès que `bFalling` est vrai, depuis
  `idle`, `movement`, `run`, `sprint`, `strafe` (`*/to_falling.xml`), `climbFence` et `climbwindow` (à la fin de
  l'escalade), `climbLadder…`, `climbrope` ; **`sitonground` n'en a pas**. Sortie (`falling/to_idle.xml`) :
  `bFalling` faux **et** `bLandAnimFinished`, ou `NoAnimConditionsPass` ; `knockeddown` avec `bHardFall`,
  `onground` avec `bDead`.
- **Java** : `IsoPlayer.initializeStates` fait `registerAIState("falling", PlayerFallingState)` (et
  `"falldown"`). `PlayerFallingState` = `State(true, true, true, false)` : synchronisé à l'entrée, à la sortie et
  à la case. `enter` : `DeathFall` si `getHeightAboveFloor() > 1,5`. **`exit`** : `LANDING_IMPACT =
  getImpactIsoSpeed()` puis `clearFallDamage()`. **`isProcessedOnExit` = vrai** (MP, §3.1).
- **AnimSets** (`media/AnimSets/player/falling/`) : `fall_loop`/`fall_loop0` → `Bob_FallIdle` (None/Light),
  `fall_loop2` → `Bob_FallIdle02` (Hard), `3` → Severe, `4` → Lethal, variantes par arme (`_Bat`, `_Rifle`…) ;
  atterrissage `land_gentle` (`Bob_FallLanding_Heavy`, si `bLandLight`), `land_heavy` (`…HeavyFall`, si
  `bHardFall`), `land_heavy2`/`land_death` (`Bob_FallLanding_Death`). Variables posées par
  `FallDamage.registerVariableCallbacks`. **Enjamber une rambarde vers le vide a son animation** :
  `climbfence/falling.xml` → `Bob_VaultOverToFall` si `ClimbFenceOutcome == "falling"`.

### 1.5 Peut-on sauter d'un immeuble de 10 étages en 42.22 ? Oui ✅ (carte) / ⏳ (geste)
- **Bâtiments** : `minLevel`/`maxLevel` des `*.lotheader` de `media/maps/Muldraugh, KY/` (cellule = 256 cases,
  `IsoCell.getCellSizeInSquares`) : Louisville **49_5 → 29**, 49_6 → 28, 49_7 → 13, 60_10 → 11, 47_6 et
  59_10 → 10… Lotpack lu selon `IsoLot.load` (magic, version, table de décalages à 12 + i·8, boucle z/x/y avec
  `-1`/saut, salle, tuiles).
- **Candidat « 10 étages » : parking de Louisville** (49_7). Toit à **z = 9** : 756 cases extérieures
  `floors_exterior_street`, x 12615–12651, y 1966–1986. **Escaliers** `fixtures_stairs` en (12648, 1968–1970) à
  chaque niveau de 0 à 8. **Rambardes** `fixtures_railings` sur les bords (x = 12615 ; y = 1966, 1973…).
- **Plus haut** (49_5) : terrasse à **z = 26** (12756–12758, 1518–1519), carrelage extérieur + rambardes ;
  escaliers continus de 0 à 26 autour de (12777, 1528), (12767, 1521), (12775, 1526).
- **Gestes** :
  - **Rambarde** : `IsoPlayer.doContextHopOverFence@18-40` refuse si `isSafeToClimbOver` est faux (case nulle,
    eau ou sans sol) **et** `timePressedContext < 0,5`. **Tenir E (Interagir) au moins 0,5 s enjambe vers le
    vide** : `ClimbOverFenceState.setParams@121-176` calcule `SOLID_FLOOR` faux, `enter@260-281` pose
    `ClimbFenceOutcome = "falling"`. ⏳ il faut que la tuile ait `HoppableN`/`HoppableW`.
  - **Fenêtre d'étage** : `doContextWindow@297-333` refuse si ce n'est pas sûr, sauf avec une corde de draps ; pas
    de « Climb through » au clic droit dans le Lua (`fetch.canClimbThrough = false`,
    `ISWorldObjectContextMenu.lua:38`) : **sauter par une fenêtre n'est pas prévu** ⏳.
  - **Bord sans rambarde** : `IsoGridSquare.CalculateCollide@0-15` ne bloque une voisine nulle qu'en mode
    pathfinding (`iload_3`) : on peut **sortir du bord en marchant** ⏳ (drapeaux de la matrice non vérifiés).
    **Corrigé en 0.1.1 (revue de la 0.1.0, § 2) : le plus souvent, non.** La voisine nulle n'est pas testée :
    le jeu prend la case *descendue* (`setCurrentSquareFromPosition`), souvent le sol, et
    `testCollideAdjacent@33-66` refuse le pas si |dz| > 1. Si la voisine existe sans sol au même étage,
    `CalculateCollide@3033-3104` refuse le pas quand la case sous elle n'existe pas. En hauteur, les cases
    n'existent que sur les tuiles et leurs 8 voisines du même morceau de 8 × 8 cases (`IsoCell.PlaceLot`).
- Web : seulement des témoignages, par ex. un « skyscraper » de Louisville de plus de 20 étages
  ([commentaires Workshop](https://steamcommunity.com/sharedfiles/filedetails/comments/3386545793?l=english)).

## 2. Ralentir la descente : la méthode la plus propre

### 2.1 Les options
1. **Plafonner `lastFallSpeed` sans toucher à z (recommandé).** Dans `OnPlayerUpdate`, qui tourne **avant**
   `updateFalling` (§1.1) : `if p:getLastFallSpeed() > vc then p:setLastFallSpeed(vc) end`.
   - `updateFalling` descend alors d'environ vc·dt par image, trouve lui-même le sol (escaliers, pentes, toits
     corrigés) et appelle `DoLand(≈ vc + g·dt)`.
   - Avec **vc + g·dt < 1,871**, `bFalling` reste faux : pas d'animation de chute, et `DoLand` sort à `isFall`.
     g·dt = 0,083 à 60 FPS, 0,25 à 20 FPS, 0,5 à 10 FPS : **vc = 1,3 niv/s (3,2 m/s)** reste sous 1,871
     jusqu'à 10 FPS ; 9 niveaux en environ 7 s. Refaire le plafond dans `OnTick` par sécurité.
   - Lua (Umbrella `IsoGameCharacter.lua`) : `getLastFallSpeed` (1517), `setLastFallSpeed` (3440), `setFallTime`
     (3273), `setbFalling` (3842), `isbFalling` (2808), `getHeightAboveFloor` (1450).
2. **Tenir z soi-même**, comme `hold`/`pin` de DBL (`DBL_Ride.lua:102-108`, épinglage dans `OnTick` **et**
   `OnPlayerUpdate`) : marche, mais il faut trouver soi-même sol, escaliers, toits, eau et atterrissage (DBL a dû
   écrire `floorZ`, et un toit en pente l'a trompé, mémoire DBL v0.2.3). À garder pour la reprise en l'air (§4).
3. **`setbClimbing(true)` ou `setRagdollFall(true)`** : `shouldBeFalling` faux et `DoLand` inerte, z ne bouge
   plus (lévitation). Mais `climbing` sert aux cordes, échelles, `IsoPlayer.updateInternal2@3317`, et **ne part
   pas** dans les drapeaux de `PlayerPacket` (06 §6) : ne protège pas la copie serveur. À éviter.
4. **Rien de tout fait dans le jeu** : `ISFastTeleportMove` ne tient qu'un z entier (06 §5) ; 3816856700 tient z
   et fait `setLastFallSpeed(0)` à chaque tic (`PoolSwim.lua:16-17, 94`).

### 2.2 Ouverture
Dans `OnPlayerUpdate`, décroissance vers vc (`v = vc + (v − vc)·exp(−dt/0,15)`, environ 0,5 s). Si `bFalling`
était vrai, il devient faux et l'état `falling` sort par `NoAnimConditionsPass` (aucun nœud `fall_loop`/`land_*`
ne convient avec `bFalling` faux et sévérité None ⏳). `exit` envoie `LANDING_IMPACT = 0` : `FallDamage` a été
vidé au dernier `exit`, et seul `DoLand` le remplit.

### 2.3 Dérive et pilotage
- Avec `bFalling` faux, le personnage est en `idle`/`movement` : WASD le ferait « marcher en l'air » avec
  l'animation de marche (mouvement différé par défaut des nœuds ⏳). **Bloquer** avec
  `IsoPlayer:setBlockMovement(true)` (Umbrella `IsoPlayer.lua:857` ; DBL a montré que cela coupe
  `pressedMovement`, `DBL_Ride.lua:129-135`).
- **Piloter** : lire les touches, puis **`player:moveUnmodded(dx, dy)`** dans `OnPlayerUpdate`. Il ajoute à
  `nx/ny` (`IsoMovingObject.moveUnmoddedInternal`), `postupdate` applique `DoCollide`, et
  `IsoPlayer.moveUnmodded` refait `setCurrentSquareFromPosition` : **les murs bloquent, sans noclip**. 2 à
  3 cases/s, glisse avant d'environ 1 case/s (voile ram-air), `faceLocation` dans le sens du vol.
  **Corrigé en 0.1.1 (revue de la 0.1.0, § 1)** : en l'air, ces murs sont ceux de la case qui existe *sous*
  le personnage, et un pas qui change cette case de plus d'un étage est refusé (`testCollideAdjacent`) :
  murs invisibles dans le ciel. Le mod déplace lui-même le personnage (`setX`/`setY`) et teste les murs à sa
  hauteur (`KP_Client.lua`, `Client.slide`).

### 2.4 Pose « sous la voile »
- **Comme DBL** : nœuds AnimSet du mod dans `media/AnimSets/player/idle/` et `movement/`, `m_ConditionPriority`
  10, condition `KP_Canopy = true`, `m_DeferredBoneName` vide (pas de déplacement par l'animation ; modèle
  `DBL/…/AnimSets/player/sitonground-sitting/DBL_Ride.xml`). Ouverture : nœud non bouclé dans `falling/` qui pose
  `bLandAnimFinished = true` à la fin, pour sortir proprement vers `idle`.
- **Animations vanilla possibles** (`media/anims_X/Bob/`) : **`Bob_IdleDriving`** (assis, jambes devant = harnais ;
  validée par DBL), **`Bob_Ladder_Idle`** (bras levés tenus ; `climbLadder/climbLadderIdle.xml`),
  `Bob_ClimbRope` (bras au-dessus de la tête, mais cycle d'escalade), `Bob_EmoteSurrender` (mains en l'air),
  `Bob_FallIdle` (chute libre avant ouverture), `Bob_FallLanding_Small` (présente mais **inutilisée** par les
  AnimSets vanilla) ou `Bob_FallLanding_Heavy` (atterrissage). `Bob_FallIdle*_Umbrella` = sous-états masqués
  d'une main (`maskingright/fall_loop_umbrellaright.xml`).

## 3. Multijoueur

### 3.1 Qui calcule les dégâts de chute ✅
1. **Le client** fait la physique (`updateFalling` → `DoLand` → `FallDamage.setLandingImpact`), mais
   `IsoPlayer.handleLandingImpact` **sort sur un client** (`@22-28`) : ni dégât, ni `OnPlayerGetDamage` chez lui.
2. **Le serveur, sur l'impact déclaré par le client.** À la sortie de `PlayerFallingState`, le client met
   `LANDING_IMPACT` dans le `StatePacket`. **`StatePacket.processServer@0-44`** : si `state.isProcessedOnExit()`,
   `processOnExit(copie_serveur, params)` ; `PlayerFallingState.processOnExit` fait **`DoLand(landing_impact)`**
   puis `syncDamage()`. C'est le **serveur** qui blesse ou tue, et qui renvoie le `BodyDamage`.
3. **Le serveur, sur sa propre copie.** `updateRemotePlayer@159-202` remet la copie sur `realx`, `realy` et
   **`realz` entier** à chaque tic, **sans toucher `lastFallSpeed`** ; `updateInternal2@860-942` renvoie vrai,
   donc `IsoLivingCharacter.update` lance `updateFalling` (dt × 0,16) si `ensureOnTile` trouve une case à zi ou
   zi + 1 (06 §3).
   - `lastFallSpeed` monte d'environ 0,08 par tic (0,8 niv/s par seconde) : **une descente de 25 s finirait en
     `DoLand(≈ 20)` = mortel sur le serveur**.
   - 3816856700 le neutralise : journal « queda zerada no servidor… sem dano de queda falso »
     (`PoolPitServer.lua:240-246`). Il restaure aussi la santé de chaque partie sur
     `OnPlayerGetDamage("FALLDOWN")`, mais l'événement part **avant** fractures et plaies (`@545` contre `@849+`)
     et après `setKilledByFall` : pas une parade fiable.

### 3.2 Neutraliser la chute sur le serveur
- **Client** : jamais de chute dangereuse grâce au plafond vc (§2.1), donc aucun `exit` avec impact non nul.
- **Serveur** (`server/KP_Server.lua`, première ligne `if isClient() then return end`) : au message `open`, noter
  `canopy[onlineID]` ; dans **`OnTick`** (10 Hz, après `IsoWorld.update`), `setFallTime(0)`,
  `setLastFallSpeed(0)`, `setbFalling(false)` sur sa copie, exactement comme `DBL_Server.lua:231-243 holdFall` ;
  arrêt à `land`, ou par délai (60 s, ou 2 s au sol). `OnPlayerUpdate` ne tourne pas sur le serveur (05 §1.4).

### 3.3 Ce que voient les autres
- **Chute libre** : l'état `falling` est répliqué (`StatePacket` → `sendToRelativeClients`), animation vanilla.
- **z** : `PlayerPacket` envoie un **z entier** (`NetworkPlayerAI.setStatic`/`setMoving`, 06 §1), au plus toutes
  les 200 ms. La copie distante **tombe chez l'observateur** (`updateFalling`, 06 §2), plus vite que le
  parachutiste, puis `processClient` la téléporte quand z remonte : saccades.
- **Disparition** : `PlayerPacket.processClient` **retire du monde** un joueur distant dont la case `(x, y, floor z)`
  n'existe pas (06 §2, vérifié pour DBL). Le long d'une façade, il disparaît dès que son niveau n'a pas de case
  chez l'observateur.
- **Parade** (code DBL existant ; DBL MP pas encore testé en jeu ⏳) : chaque client crée les cases manquantes à
  `floor(z)` et `floor(z) − 1` sur 3 × 3 (`getCell():createNewGridSquare(x, y, z, true)`,
  `DBL_Ride.lua:815-829`) et **épingle z** dans `OnTick` (setZ + setLastZ + remise à zéro de la chute, `pinRemote`
  `:870-881`) d'après les messages du mod (`z0`, `t0`, `vc`, correction à 2–4 Hz) ; x et y viennent de la synchro
  vanilla.
- **Variable de pose** : `setVariable` n'est pas envoyé sur le réseau (sauf `addVariableToSyncList`) et
  `clearVariable` jamais : chaque client pose `KP_Canopy` vrai ou faux sur la copie distante, comme `DBL_Riding`
  (06 §6, `DBL_Ride.lua:881, 908`).

### 3.4 Anti-triche ✅ (06 §4)
Speed : seule la vitesse **horizontale** est contrôlée (20 cases/s, moyenne sur 1 s) ; 3 cases/s est sans risque ;
z non contrôlé. NoClip désactivé par défaut ; `moveUnmodded` respecte les murs. **Jamais** `setGodMod(…, true)`,
`sendPlayerExtraInfo`, `teleportTo` ni `TeleportPacket`.

## 4. Cas limites

| Cas | Ce que fait le jeu (preuve) | Pour le mod |
|---|---|---|
| Ouverture trop basse | Ouverture en 0,5 s : chute libre de 2,5·0,5² = 0,6 niv + environ 0,6 niv de freinage. Sous environ 2 niveaux : chute normale, au pire « Hard » (1,5–2,5), jamais mortelle (§1.3) | ouvrir seulement si `getHeightAboveFloor() > 2`, sinon chute vanilla |
| Toit, balcon | Premier sol solide sous le joueur (`getHeightAboveFloor`). `IsoRoofFixer.FixRoofsAt(current)`, au début de chaque `updateFalling`, pose des sols (`addFloor`) sur un toit au-dessus d'une salle (`FixRoofsPerRoomAt`, `RoomDef.setRoofFixed`) : on se pose probablement sur le toit ⏳ (toits en pente ?) | atterrissage normal |
| Eau | Atterrir dans l'eau = sur un sol (×0,8 « blends_natural » ⏳). `CalculateCollide@16-57` **bloque tout déplacement** depuis ou vers une case d'eau sans sol : **risque d'être coincé** ⏳ | détecter l'eau sous le point d'atterrissage (`isWaterSquare`) et dériver vers la rive |
| Arbre | Objet de la case du sol : n'arrête pas la chute | rien |
| Zombies | Ni `updateFalling` ni `handleLandingImpact` ne les regardent | un renversement au sol doit suivre 07 (autorité zombies) |
| Sac + parachute | Emplacement `BACK` (`NPCs/BodyLocations.lua:113`) ; emplacements de mod dans `registries.lua` (`ItemBodyLocation.register`, Umbrella `ItemBodyLocation.lua:362` ; exemple Workshop 3521263771) | emplacement du mod, exclusif avec `BACK` ou non (choix de jeu) |
| Après l'atterrissage | rien dans le jeu | voir les recommandations |
| Mort en l'air | ⏳ (cadavre en l'air ?) | arrêter le mod ; délai côté serveur |
| Sauvegarder et quitter en l'air | `fallTime` et `lastFallSpeed` absents de `IsoPlayer.save`/`load` : reprise **au repos** à la hauteur sauvée, mortel à 3,5 niv ou plus (`OnCreatePlayer` : Umbrella `events.lua:550`) | solo : rouvrir la voile ; MP : reposer au sol comme `DBL Ride.rejoinStep` (`DBL_Ride.lua:947-970`, pendant 10 s) |
| Voix | `PlayerFallingState.enter` lance `DeathFall` si hauteur > 1,5 | `stopPlayerVoiceSound("DeathFall")` à l'ouverture (Umbrella `IsoPlayer.lua:1105`) |

## Recommandations pour Knox Parachute

1. **Objets** : `KnoxParachute.Parachute` (plié), porté dans un emplacement du mod. À l'atterrissage, **remplacé**
   par `KnoxParachute.ParachuteUsed` (voile en vrac, lourde, inutilisable), ou voile posée au sol. **Repliage** :
   action chronométrée d'environ 60 s de jeu, au sol, sans zombie à moins de 10 cases (option : Couture 1). En MP,
   le remplacement se fait **sur le serveur** (inventaire = serveur, `multijoueur.md` §3) : action avec
   `complete()` côté serveur ⏳ (recherche P2).
2. **Ouverture** : une **touche** (`PZAPI.ModOptions`, comme DBL), acceptée si voile portée et pliée,
   `getLastFallSpeed() > 1,871` ou `isbFalling()`, et `getHeightAboveFloor() > 2`. Option bac à sable
   **AutoOpen** (déclencheur de secours) : ouverture seule après 0,8 s de chute libre. Ouverture en 0,5 s (§2.2),
   arrêt de `DeathFall`, puis `KP_Canopy = true` et `setBlockMovement(true)`.
3. **Descente** : plafond **vc = 1,3 niv/s** (option 0,8–1,6) dans `OnPlayerUpdate` **et** `OnTick`. **Ne jamais
   toucher z** : `updateFalling` gère sol et atterrissage. Garde-fou : vc = 1,2 si FPS < 10.
4. **Pilotage** : WASD ou manette → `moveUnmodded`, 2,5 cases/s au plus, glisse avant d'environ 0,8 case/s,
   `faceLocation` ; jamais plus de 15 cases/s.
5. **Atterrissage** : détecté dans `OnTick` quand `lastFallSpeed == 0` après une descente (branche d'atterrissage
   de `updateFalling`) ou `getHeightAboveFloor() < 0,02`. Puis `KP_Canopy = false`, courte animation `KP_Landing`
   (`Bob_FallLanding_Small`, environ 0,7 s), `setBlockMovement(false)`, objet « utilisé », message `land`.
6. **Architecture** : `shared/KP_Net.lua` (`toServer`/`toClients`, appel direct en solo), `client/KP_Client.lua`
   (touche, physique, pose, observateurs), `server/KP_Server.lua` (`if isClient() then return end`).
   - **Client → serveur** : `open {z, vc, q}` ; `pos {x, y, z, q}` à 2 Hz pendant la descente ;
     `land {x, y, z, q}`.
   - **Serveur** : vérifie (voile pliée et portée sur sa copie, pas déjà ouverte, 5 messages/s au plus) ; **tient
     la copie** dans `OnTick` (§3.2) ; **remplace l'objet** à `land` ; **relaie** `canopy {id, on, z, vc, q}` aux
     joueurs à moins de 120 cases (`getOnlinePlayers`). Ajouter `-KnoxParachute.pos` à `ClientCommandFilter`
     (05 §2.3).
   - **Chaque observateur**, pour chaque parachutiste distant, dans `OnTick` : créer les cases (§3.3), épingler z,
     poser `KP_Canopy`, remettre la chute à zéro ; tout retirer à `on = false` ou après 3 s sans message.
   - **Solo** : même code, sans réseau (DBL `DBL_Net`).
7. **Reprise après sauvegarde** : `md.KP_open` dans le ModData du joueur ; solo : `OnCreatePlayer` → en l'air,
   rouvrir tout de suite ; MP : comme `rejoinStep` de DBL.
8. **Tests** : toit du parking (12630, 1975, z = 9), rambarde (tenir E au moins 0,5 s), puis terrasse z = 26 de
   49_5. Journal `-debug` : la ligne `DoLand … speed` (DebugType.FallDamage) **ne doit pas** apparaître sous la
   voile, ni `OnPlayerGetDamage FALLDOWN` sur le serveur. Banc hors jeu sur le modèle de `DBL tests/sim_mp.lua`.

## Pièges

1. Plafonner **avant** `updateFalling` (`OnPlayerUpdate`) : `OnTick` seul laisse une image de gravité libre.
2. `vc + g·dt` doit rester sous **1,871** (ni animation ni impact) même à bas FPS, ou au moins sous 2,236 (impact
   sans dégât).
3. **En MP, les dégâts se font sur le serveur** (`exit` de `PlayerFallingState` + copie serveur) : un mod qui ne
   protège que le client tue quand même son joueur après une longue descente (§3.1).
4. Le serveur multiplie dt par 0,16 et tient z en entier : ses chutes ne ressemblent pas à celles du client.
5. z entier dans `PlayerPacket`, et joueur distant retiré du monde si sa case n'existe pas : les observateurs ont
   besoin de leur propre z et de cases créées.
6. `setVariable` n'est pas synchronisé et `clearVariable` jamais : passer à `false`, sur chaque client.
7. `setGodMod`, `sendPlayerExtraInfo`, `teleportTo` → expulsion ou arrondi à la case (06 §5).
8. L'eau peut coincer le joueur ; toits en pente et `RoofFixer` = atterrissage incertain ⏳.
9. `OnPlayerGetDamage` ne peut pas annuler une chute : fractures et mort viennent après ou en même temps.
10. `setbClimbing`/`setRagdollFall` pour léviter : effets de bord, et rien côté serveur.
11. Le jeu force la vitesse ×1 tant que `fallTime > 0` : normal pendant la descente.
12. `PZLicense.txt` interdit la décompilation sans accord de TIS (déjà signalé pour DBL) : les preuves ci-dessus
    viennent de la lecture du bytecode.
