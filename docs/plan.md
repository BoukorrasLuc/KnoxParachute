# Knox Parachute 0.1 : plan technique

Demande du joueur (2026-11-28) : « Un parachute. Il permet à la personne qui l'a de sauter d'un bâtiment haut
de 10 étages et bien atterrir sur le sol. On pourrait le crafter avec un (sac à) dos et d'autres items déjà
présents dans le jeu. » Règle de l'utilisateur : tous ses mods marchent en **solo et en multijoueur** (serveur
dédié et partie « Héberger »).

Ce plan s'appuie sur deux recherches faites dans le code du jeu 42.22.2 :
[01 chute et atterrissage](recherche/01_chute_et_atterrissage.md) (« R01 § … ») et
[02 objet, recette, voile](recherche/02_objet_recette_voile.md) (« R02 § … »), et sur les règles du multijoueur
du skill `pz-mod-docs` (`references/multijoueur.md`), établies pour Dragon Bloodline (même auteur), dont ce
mod reprend les méthodes (réseau, cases créées, pose d'animation, voile 3D, bancs d'essai).

## 1. Ce que le jeu impose (résumé)

- **La chute** (R01 § 1.1) : à chaque image, `IsoGameCharacter.updateFalling` ajoute la gravité
  (5,001 étages/s²) à la vitesse de chute `lastFallSpeed`, fait descendre le personnage, et appelle
  `DoLand(vitesse)` au sol. Ordre : `OnPlayerUpdate` (Lua) → `updateFalling` → `OnTick` (Lua).
- **Les seuils** (R01 § 1.3) : sous 1,871 étage/s ce n'est pas une « chute » (ni animation ni dégâts) ; sous
  2,236 aucun dégât ; 5,917 = mortel (3,5 étages de chute libre). Le toit du parking de Louisville (z = 9)
  donne 9,5 étages/s à l'arrivée : mortel sans parachute.
- **En multijoueur, le serveur blesse** (R01 § 3.1) : un client ne calcule jamais ses dégâts ; le serveur les
  calcule (1) avec l'impact que le client envoie en sortant de l'état « falling », (2) sur sa propre copie du
  joueur, posée à l'étage **entier** du joueur, à qui il applique la gravité (dt × 0,16) : pendant une
  descente lente de 7 s, sa vitesse monterait à un niveau mortel.
- **Ce que voient les autres** (R01 § 3.3) : la position d'un joueur part au plus toutes les 200 ms avec z
  arrondi à l'étage ; un joueur distant dont la case n'existe pas est **retiré du monde** ; la copie tombe
  chez l'observateur entre deux paquets ; les variables d'animation ne sont pas transmises.
- **L'objet** (R02 § 2) : porté au dos comme vêtement (`ItemType = base:clothing`, `BodyLocation = base:back`) ;
  les autres joueurs reçoivent le **type** de l'objet porté, pas ses données de mod → trois objets ; le
  changement se fait sur le serveur (`ISClothingExtraAction:complete`).

## 2. Objets, recettes, butin

| Objet | Rôle |
|---|---|
| `KnoxParachute.Parachute` « Parachute » | plié, porté au dos (à la place d'un sac à dos), dans le butin et fabriqué |
| `KnoxParachute.ParachuteDeployed` « Parachute (voile ouverte) » | porté pendant la descente ; jamais dans le butin |
| `KnoxParachute.ParachuteUsed` « Parachute à replier » | après l'atterrissage, dans l'inventaire (objet normal, 7 kg) |
| `KnoxParachute.KP_Canopy_o0` à `o2`, `b0` à `b5` | objets cachés (`Hidden = true`) qui portent les 9 images 3D de la voile |

- **Coudre un parachute** (`KP_SewParachute`) : Couture 4, sur une surface (`AnySurfaceCraft`), 60 s ; un des
  15 sacs à dos à bretelles du jeu, **vide et pas porté** ; 4 draps, 4 cordes (corde ou corde de draps),
  10 utilisations de fil, 2 de ruban adhésif ; aiguille et ciseaux (ou couteau tranchant) gardés.
- **Replier le parachute** (`KP_RepackParachute`) : Couture 2, partout, 30 s, aucun matériau ; accepte aussi
  une voile ouverte qu'on ne porte pas (ramassée sur un corps).
- **Butin** (`server/KP_Loot.lua`) : `ArmySurplusBackpacks` 1, `ArmyStorageOutfit` 1, `LockerArmyBedroom` 0,3,
  `ArmyBunkerStorage` 2, × l'option `LootMultiplier`.

## 3. La descente (jeu du parachutiste)

| Moment | Ce que fait le mod (client/KnoxParachute/KP_Client.lua) |
|---|---|
| Ouverture automatique | dans `OnPlayerUpdate` : parachute plié porté, le jeu fait tomber (`isbFalling` ou vitesse ≥ 1,871), au moins **2 étages** sous les pieds (+ marge si la chute est déjà rapide) ; option `AutoOpen` |
| Ouverture à la touche | touche **K** (libre dans le jeu 42.22 : `keyBinding.lua`), lue à l'appui (`OnKeyStartPressed`, 0.1.1), vitesse ≥ 0,5, au moins **1,5 étage** ; sinon message « trop bas » ; rien au sol |
| Ouverture | pose `KP_Canopy` vraie, `setBlockMovement(true)`, cri de chute du jeu coupé (`stopPlayerVoiceSound("DeathFall")`), son, message `open` au serveur ; la vitesse rejoint celle de la voile (l'écart fond avec une constante de 0,15 s) |
| Descente | dans `OnPlayerUpdate`, **avant** la chute du jeu : `lastFallSpeed` remise à `cap = min(1,3 × DescentSpeed ; 1,75 − g·dt)` ; le jeu y ajoute g·dt, donc reste ≤ 1,75 < 1,871 à toute cadence d'images |
| Pilotage | touches de déplacement du jeu (principale et de secours) → vitesse horizontale visée 2,5 cases/s (0,8 droit devant sans touche), accélération 2,5 cases/s², regard dans le sens de la glissade. Depuis la 0.1.1, le mod déplace lui-même le personnage (`setX` / `setY`) et teste les murs à sa hauteur (`isBlockedTo`, `getWall`, et l'étage du dessous à moins de 0,3 étage) : `moveUnmodded` testait les murs de la case existante sous lui et refusait tout pas qui la changeait de plus d'un étage (murs invisibles dans le ciel, revue de la 0.1.0 § 1) |
| Eau | à moins de 4 étages du sol, si le sol dessous est de l'eau : la voile file vers la terre la plus proche (8 cases) |
| Toucher le sol | quand les pieds sont à moins de 1,5 × la descente de la prochaine image : posés sur le sol, vitesse 0 ; le jeu « atterrit » à vitesse nulle (`DoLand(0)`) |
| Après | pose retirée, déplacements rendus, son, message `land` ; le serveur change la voile en « à replier » |

Rendu (`KP_Render.lua`) : `Render3DItem` dans `RenderOpaqueObjectsInWorld` (9 modèles immobiles : 3
d'ouverture de 160 ms, 6 de respiration de 420 ms en boucle), préchargés 3 s hors de l'écran ; images 2D
(`OnPreUIDraw`) si l'option « Affichage des objets 3D » est coupée ou pendant le préchargement. Après
l'atterrissage, la voile retombe (images d'ouverture à l'envers, 0,48 s).

## 4. Messages (module `KnoxParachute`)

| Sens | Commande | Contenu | Règles du serveur |
|---|---|---|---|
| C→S | `open` | `{q, x, y, z, v, f, r}` (`f` = vitesse de chute, `r` = reprise après chargement) | joueur vivant, pas en véhicule ; parachute **plié porté sur la copie du serveur** (ou voile ouverte si `r`) ; pas déjà ouverte ; 1,5 s entre deux (multijoueur) ; position à 6 cases de la copie du serveur, pas plus de 1,5 étage au-dessus d'elle, pas plus de 3 + f × 0,6 étages en dessous (sa copie est en retard et à l'étage entier, 0.1.1). Sinon `res` (refus) : le joueur ferme sa voile une fois, plus d'ouverture automatique avant le sol |
| C→S | `pos` | `{q, s, x, y, z, u, w, a, b, g, v}` toutes les 200 ms | voile ouverte de ce joueur, même `q`, `s` croissant, 1 message / 120 ms en moyenne (3 d'avance), saut ≤ 1,5 + 3,5 cases/s, ne remonte pas ; voile ouverte plus portée sur la copie → voile fermée ; voile cachée faute de nouvelles → reprise (0.1.1) |
| C→S | `land` | `{q, x, y, z, r}` | voile ouverte (ou voile ouverte portée) : changée en « à replier » ; chute de la copie remise à zéro 3 s de plus (10 s si `r` = reconnexion) |
| C→S | `abort` | `{q, why}` | mort en l'air : voile fermée, rien à changer dans l'inventaire |
| S→C | `res` | `{c, k = false, w = clé du texte, q}` | au demandeur seulement |
| S→C | `canopy` | `{i, n, on, o, rs, l, x, y, z, u, w, a, b, g, v, s}` | aux joueurs à moins de 120 cases, sauf le parachutiste ; `n` = numéro de voile donné par le serveur, `o` = vient de s'ouvrir, `l` = vient d'atterrir, `on = false` = fermée |

Débit : 5 `pos` par seconde par parachutiste (environ 150 octets), relayés à chaque voisin : très loin des 300
paquets/s du jeu. Conseil aux administrateurs : `-KnoxParachute.pos` dans `ClientCommandFilter`.

## 5. Qui fait quoi

| Quoi | Solo | Multijoueur |
|---|---|---|
| Ouverture, descente, pilotage, atterrissage | le jeu du joueur | **le jeu du parachutiste** (comme sa position) |
| Objet porté changé (plié → ouvert → à replier) | le jeu du joueur (appel direct) | **le serveur** (`KP.swapWorn`, puis le jeu l'envoie à tous) |
| Dégâts de chute | jamais (vitesse toujours sous 1,871) | **le serveur** remet à zéro la chute de sa copie à chaque tic (`KP_Server.lua`) |
| Voile dessinée, pose sous la voile, sons | le jeu du joueur | **chaque joueur**, pour chaque voile qu'il connaît |
| Cases en l'air autour d'un parachutiste distant, hauteur exacte (0.1.10 : position exacte et case) | — | **chaque observateur** (`KP_View.lua`) |
| Butin | le jeu du joueur | le serveur |

## 6. Les autres joueurs (KP_View.lua)

À chaque `OnTick`, pour chaque voile distante connue : hauteur = dernière hauteur reçue − vitesse de descente ×
(temps depuis le message, 0,4 s au plus, + 0,1 s de trajet), jamais sous le sol annoncé ; cases 3 × 3 créées
autour de la copie, de la position du serveur et du point 0,35 s plus loin, aux étages z − 1, z et z + 1 ;
copie tenue à cette hauteur (setZ, setLastZ, chute remise à zéro ; 0.1.10 : à la position prédite de la même
façon, x et y compris, et sa case recalculée par `setCurrentSquareFromPosition`), pose `KP_Canopy` vraie (avec
`KP_CanopyGrip`, l'image fixe de la pose, 0.1.2), regard, cri de chute coupé ; vent qui suit la voile. Voile oubliée après 3 s sans message. À la fermeture : pose remise à
**faux** (le jeu ne transmet pas `clearVariable`), son d'atterrissage si `l`.

## 7. Reprise et cas limites

| Cas | Comportement |
|---|---|
| Partie sauvegardée sous la voile (solo) | au chargement, voile ouverte portée → rouverte tout de suite (le jeu ne sauvegarde pas la vitesse de chute) ; au sol → changée en « à replier » |
| Reconnexion en l'air (multijoueur) | comme Dragon Bloodline (`rejoinStep`) : 10 s pendant lesquelles la chute est remise à zéro ; dès que la carte est chargée, le personnage est reposé au sol à la verticale ; `land {r}` au serveur, qui protège sa copie 10 s |
| Trop bas | pas d'ouverture sous 2 étages (automatique) ou 1,5 étage (touche) : chute normale du jeu |
| Toit | le jeu trouve le premier sol plein (toit plat, balcon) : atterrissage dessus ; toits en pente ⏳ |
| Eau | évitée près du sol (terre à moins de 8 cases) ; sinon on se pose dans l'eau ⏳ |
| Zombies au sol | rien de spécial : atterrissage debout au milieu d'eux (se diriger avant) |
| Mort en l'air | voile fermée chez tous (`abort`, et le serveur voit la mort) ; la voile ouverte reste sur le corps (repliable) |
| Le jeu rame | vraie durée de l'image (`getTimeDelta`) : plafond et pose au sol restent justes ; une image très longue peut faire voir un instant l'animation de chute, sans dégâts |
| Sac à dos | même emplacement : porter le parachute retire le sac à dos (choix 0.1 : pas d'emplacement à soi) |
| Parachute retiré en l'air | plus rien sur le dos pendant 1 s (deux contrôles) : voile fermée (`abort`), chute normale |
| Autre parachute plié enfilé en l'air (0.1.1) | la voile ouverte n'est plus sur le dos : voile fermée chez le joueur (deux contrôles) et sur le serveur (`pos`) ; le parachute plié s'ouvre à son tour s'il reste 2 étages |
| Refus du serveur (0.1.1) | voile fermée une fois ; plus d'ouverture automatique avant le sol ; K de nouveau après 3 s |
| Jeu du parachutiste figé (0.1.1) | 10 s sans `pos` : voile cachée aux autres, copie du serveur protégée jusqu'à la fin de la plus longue descente (32 étages à la vitesse la plus lente, + 25 % = 160 s), voile reprise au `pos` suivant |
| Ouverture trop basse (0.1.1) | si le jeu va poser le personnage avec une vraie chute pendant l'ouverture : pose rendue au jeu juste avant (`bLandAnimFinished` effacée), sa chute et sa mise à genoux se jouent |
| Manette, écran partagé, chute « ragdoll » | limites connues (README) : pas de pilotage ni de touche à la manette ; seul le joueur 1 ; pas d'ouverture en ragdoll (le jeu ne fait plus sa chute) |

## 8. Tests

- **Hors jeu, solo** (`tests/sim_kp.lua`) : jeu simulé dont la chute suit le code du jeu (R01 § 1) ; saut du
  toit, 7 cadences d'images (7 à 60), à-coups (images de 0,2 à 0,9 s), pilotage, mur, trop bas, touche K
  (option coupée), mort en l'air, parachute retiré en plein vol, sauvegarde en l'air, eau, toit bas, option de vitesse, dessin 2D, butin,
  scripts et traductions ; contrôle de syntaxe Kahlua et des méthodes (Umbrella 42.22). Depuis la 0.1.1 : cases en
  hauteur créées comme le jeu (`IsoCell.PlaceLot`), collisions du jeu sur les cases descendues, touches à l'appui et
  au relâchement ; façade à la limite d'un morceau de carte, survol d'une maison, touches de secours, K gardée
  enfoncée, messages, 2e parachute enfilé, chute dure pendant l'ouverture.
- **Hors jeu, multijoueur** (`tests/sim_mp.lua`) : serveur + parachutiste A + témoin B, faux réseau de Dragon
  Bloodline ; ouverture et objet changé partout, descente vue par B (dans le monde, à la bonne hauteur, voile
  dessinée, pose), aucun dégât sur le serveur, sons une fois chacun, messages forgés, mort en l'air,
  reconnexion en l'air ; depuis la 0.1.1, un 3e joueur à la tour : K après une longue chute libre, refus une
  seule fois, 2e parachute enfilé, 11 s sans `pos` ; depuis la 0.1.2, la voile d'un autre qui retombe sur un toit
  au-dessus d'une pièce (éclairée par le toit) et l'image fixe de la pose chez le témoin ; `--selftest` : 16 versions
  cassées du mod, chacune attrapée.
- **Depuis la 0.1.2, solo** : toit au-dessus d'une pièce (la voile qui retombe n'est jamais éclairée par la pièce
  sous le toit, cas du premier test en jeu), image fixe de la pose à chaque image sous la voile, nœuds d'animation.
- **En jeu** : voir le README (« Multijoueur » et CHANGELOG).

## 9. Écarts avec les recherches

- Pose sous la voile : en 0.1.0 et 0.1.1, `Bob_EmoteSurrender` (mains en l'air) plutôt que `Bob_IdleDriving` (assis)
  ou `Bob_Ladder_Idle` (une jambe pliée). Au premier test en jeu (0.1.1), on ne voyait qu'un bras levé : ses mains
  ne montent qu'au sommet de la tête, coudes écartés, et la caméra du jeu cache sous la tête la main de son côté
  (calcul sur le fichier `.x`, `dev/pose_anim.py`). Depuis la 0.1.2 : une image fixe de `Bob_Idle_BarbellPress02`
  (développé à la barre, bras tendus au-dessus de la tête, à 0,55 de sa durée par `m_TrackTimeToVariable` =
  `KP_CanopyGrip`), choisie parmi toutes les animations du dossier `Bob`, et des nœuds dans `maskingleft` /
  `maskingright` pour qu'un objet tenu ne rabaisse pas un bras. Nœud aussi dans `falling/` avec
  `bLandAnimFinished = true` au début (le jeu efface cette variable en entrant dans la chute,
  `PlayerFallingState.enter`) : l'état « falling » rend la main à « idle » dès que la chute du jeu s'arrête.
- Lumière de la voile (0.1.2) : un vrai sol du dehors, le plus éclairé pour le joueur qui regarde, en partant de
  l'étage des pieds (de l'étage où il s'est posé pour une voile qui retombe) ; jamais une pièce, que le jeu laisse
  noire vue de dehors (voile noire au premier test en jeu, sur un toit).
- Ouverture : la décroissance exponentielle de R01 § 2.2 ne rattrapait jamais la gravité ajoutée par le jeu à
  chaque image (écart stable de 0,7 étage/s à 60 images/s, trouvé par le banc) : elle porte maintenant sur la
  vitesse que le jeu atteindra après son calcul.
- Atterrissage : au lieu de laisser le jeu « atterrir » à environ 1,3 étage/s (R01 § 2.1), les pieds sont
  posés au sol juste avant (vitesse 0) : sans dégâts quelle que soit la durée de l'image (banc : images de
  0,9 s).
- Pas d'emplacement de corps à soi (R02 § 2.1, choix 0.1) ; `ClothingItem = Bag_ALICEpack` du jeu, sans XML à soi.
- Observateurs : 0,1 s d'avance ajoutée à la hauteur prédite (trajet réseau moyen) ; un message de position
  d'une voile neuve arrivé avant le message d'ouverture déclenche aussi le son d'ouverture. Depuis la 0.1.10, la
  copie est tenue aussi en x et y, avec sa case recalculée (R01 § 3.3 n'épinglait que z) : à l'essai multijoueur
  local du 05/12/2026, le jeu de l'observateur la figeait en l'air (suspentes vides, pas de glissade).
