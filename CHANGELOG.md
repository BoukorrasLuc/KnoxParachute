# Journal des versions

Légende des tests en jeu : ✅ vérifié · ❌ problème · ⏳ pas encore testé

## 0.1.10 — 05/12/2026

**Les autres joueurs voient de nouveau le parachutiste sous sa voile, et sa glissade.** Vu au premier essai
multijoueur réel, le 05/12/2026 au matin (serveur dédié local et deux jeux sur un Mac, mod en 0.1.9) : chez
l'observateur, la voile descendait avec des suspentes vides, sans le corps du parachutiste, et sans glisser (x figé
pendant toute la descente) ; une fois au sol, le parachutiste glissait d'environ 4,5 cases jusqu'à sa vraie place.
- Cause : le jeu ne dessine un personnage que si sa case courante est à l'écran (`FBORenderCell.renderPlayer`, voir
  « Rester visible » dans `docs/technique.md`). En l'air, chez l'observateur, la copie de l'autre joueur gardait une
  case figée (celle du toit), et le jeu ne la déplaçait plus (x et y restés au point du saut ; pourquoi le jeu la
  fige : pas trouvé). Jusqu'à la 0.1.9, `KP_View` ne tenait que sa hauteur, et reprenait x et y de cette copie
  figée.
- Correction (`KP_View.lua`, `View.update`, à chaque image) : chez l'observateur, la copie du parachutiste est placée
  à la position prédite (dernier message du serveur prolongé avec sa vitesse, comme la hauteur jusqu'ici) : x, y, z
  et les « last » x, y, z ; puis sa case est recalculée (`setCurrentSquareFromPosition`), une fois créées au besoin
  les cases d'air à son étage. La voile, dessinée à la place de cette copie, glisse avec elle. Dragon Bloodline
  tient de la même façon les joueurs montés des autres (`pinRemote`).
- `KP.VERSION` (`KP_Core.lua`) passe à 0.1.10, comme `mod.info` ; page Workshop (`mod/workshop.txt`) : version, et
  ligne « Multiplayer » avec l'essai local réel.

Tests :
- ✅ banc multijoueur (`tests/sim_mp.lua`) : il reproduit maintenant le bug (chez l'observateur, une copie à un
  étage ou plus au-dessus du premier sol plein sous elle est figée : x, y et case) et vérifie que le corps est dessiné
  (sa case à son étage) sur au moins 95 % des images. L'ancien `KP_View.lua` échoue (bien placé sur 33 images / 159) ;
  le nouveau passe (159 images : bien placé 100 %, voile 100 %, corps 100 %).
- ✅ `--selftest` : **20 versions cassées sur 20 attrapées**, dont 2 nouvelles : « x, y laissés au jeu » (bien placé
  sur 33 images / 159) et « case pas recalculée » (corps dessiné sur 46 images / 159) ; l'ancienne « les autres
  joueurs ne tiennent pas la hauteur » retire maintenant `setZ` et `setLastZ` séparément (attrapée : 106 images /
  159).
- ✅ banc solo (`tests/sim_kp.lua`) : OK (scénario « n » : `KP.VERSION` = `modversion` = 0.1.10).
- En jeu, le 05/12/2026 après-midi (serveur dédié local et deux jeux sur un Mac) : J1 porte le Parachute et part de
  z = 8 ; la voile s'ouvre seule à z = 7,65 ; il se pose 5,7 s plus tard en 6436,6 / 7550,6. Chez J2, l'observateur
  à 9 cases (un relevé toutes les 250 ms) :
  - ✅ la copie de J1 glisse pendant toute la descente : x de 6440,5 à 6436,5, y de 7552,5 à 7550,6, environ
    0,8 case/s ;
  - ✅ sa case courante suit son étage en l'air à chaque relevé (étage de la case = étage entier de z : la condition
    pour que le jeu dessine le personnage) ; pose sous la voile vraie, voile vue ;
  - ✅ elle se pose en 6436,54 / 7550,57, au même point que chez le sauteur, puis ne bouge plus : plus de glissade
    après l'atterrissage (le matin, en 0.1.9 : x figé, puis glissade d'environ 4,5 cases) ;
  - ✅ aucune erreur Lua ;
  - corps dessiné sous la voile : ✅ par le journal (déduit de la case courante), ⏳ sur une image (les captures,
    prises de nuit, ne montrent rien d'utile).

### Aussi dans cette version : documentation et bancs

- **README refait pour la sortie** : `README.md` en anglais et `README.fr.md` en français, courts ; le technique
  (fonctionnement et preuves, où le trouver en détail, multijoueur, essais, sources, développer) passe dans `docs/`,
  en français (index : `docs/README.md`). Historique des versions : ici seulement. Cartes « où trouver » et « où
  sauter » refaites en deux langues (`ou_trouver.en.png`, `ou_sauter.en.png` pour le README anglais).
- **Chances corrigées chez les prêteurs sur gages** : 0,4 à 0,7 % par meuble, et non 0,1 à 0,5 % (un meuble tire
  l'une ou l'autre des deux listes : les chances s'additionnent ; la réserve « pawnshopstorage » manquait).
- **Emplacement des dépôts de l'armée corrigé** : surtout au nord de Valley Station (le Knox Boundary Camp et
  d'autres sites de l'armée), aussi près de Brandenburg et d'Echo Creek ; pas « surtout près du camp de Knox » (7
  bâtiments sur 18 seulement y sont).
- **Le lien avec Knox Visitor est maintenant écrit** (l'ancien README disait « aucun lien en jeu ») : si le site du
  crash existe, le cadavre du zombie pilote porte un Parachute plié, et la voile du copilote, au point où mène sa
  balise, est un Parachute à replier.
- **Banc multijoueur** (`tests/sim_mp.lua --selftest`) : la version cassée « les autres joueurs ne créent pas de
  cases en l'air » mise à jour pour le code de la 0.1.9 (elle finissait en « ÉCHEC »), et une de plus pour la
  correction de la 0.1.9 (cases d'air sans case en dessous) : 18 versions cassées sur 18 attrapées.

## 0.1.9 — 04/12/2026

**Plus de taches noires sur le sol en vol haut.** Vu en jeu avec Dragon Bloodline 0.6.0, qui crée les mêmes cases
d'air : au-dessus du 2e étage, des carrés noirs apparaissaient sur le sol.
- Pour garder le parachutiste visible, le mod crée des cases vides autour de lui, à son étage et à celui du dessous
  (depuis la 0.1.4).
- Cause prouvée dans le code du jeu 42.22.2 : une case d'étage sans case juste en dessous compte comme un plafond
  (`FBORenderCutaways$ChunkLevelData.calculateOccludingSquares`), et le sol caché n'est plus dessiné
  (`FBORenderOcclusion.isOccluded`).
- Correction : sous chaque case créée à l'étage 2 ou plus, la colonne est remplie de cases vides jusqu'à l'étage 1
  (`KP.fillBelow`, dans `KP_Client.keepVisible` et pour les autres parachutistes dans `KP_View`). Ces cases ne
  bloquent rien.

Tests :
- ✅ banc solo et banc multijoueur : OK. Nouveau contrôle à la fin de chaque descente : aucune case d'air créée à
  l'étage 2 ou plus sans case en dessous (solo ; en multijoueur, chez les deux joueurs).
- ✅ mutation à la main (`KP.fillBelow` qui ne fait rien) : attrapée par les deux bancs (solo : 3 à 15 cases
  orphelines selon le scénario ; multijoueur : 18 chez le parachutiste).
- ⏳ en jeu : sauter du toit du parking et regarder le sol pendant la descente.

## 0.1.8 — 04/12/2026

**Essai du 04/12/2026 (soir)**, solo, `-debug`, deux séances avec Knox Visitor : la ligne `player created … (mode sp,
mod 0.1.8)` ✅ (le contrôle de la 0.1.7 tient) ; voiles préchargées, aucune erreur du mod. ⏳ Pas encore vu : les
langues.

- `Translate/FR/Mod.json` : la description de la liste des mods en français aussi.

**Quatre langues de plus : espagnol, portugais du Brésil, russe et chinois simplifié.** Traductions faites par IA,
annoncées comme telles sur la page Workshop (« corrections welcome »).

- `Translate/ES`, `PTBR`, `RU`, `CN` : les 25 textes des fichiers EN, mêmes paramètres (`%1`, `%%`) et
  balises (`<br>`) ; les noms du jeu sont repris tels que le jeu les écrit dans chaque langue, par exemple
  « Sastrería », « Costura », « Шитьё », « 缝纫 » (la compétence Couture du jeu), « tiendas de excedentes del ejército », « магазины армейских излишков », « 军需用品店 ». Registre du jeu : tutoiement en espagnol, « você » en portugais, vouvoiement en russe, point décimal
  partout (le jeu écrit « 2.5 »), ponctuation demi-chasse en chinois comme le jeu. Le nom du mod reste en anglais.
- `Translate/ES_MX`, `ES_CL` : copies de `ES`. Vérifié dans le jeu 42.22.2 : la langue de secours d'une langue est la
  clé `base` de son `language.json` (`LanguageFile`, `Translator.forLanguageStack`) ; ES_MX et ES_CL n'en ont pas,
  donc sans copie ces joueurs verraient l'anglais. Le russe n'est pas copié en ukrainien ni le chinois simplifié en
  chinois traditionnel.
- `Mod.json` (ES, PTBR, RU, CN et copies) : la description de la liste des mods est traduite
  (`Translator.readModTranslation`, appelé à la lecture de chaque `mod.info`) ; sans clé `name`, le nom reste
  « Knox Parachute ».
- Polices : rien à livrer, le jeu prend ses polices russe et chinoise selon la langue (`TextManager.Init`). Sa police
  chinoise (la même que pour le chinois traditionnel) n'a pas tous les caractères simplifiés : ceux qui manquent ne
  s'affichent pas, exactement comme dans les textes chinois du jeu (aucun caractère du mod ne manque en plus).
- Banc : `tests/kp/scen_sp.lua` (scénario « n ») vérifie maintenant 8 dossiers de langue : mêmes clés que EN fichier par fichier, noms, recettes, options, messages, et un `Mod.json` avec la description hors FR et EN.
- README : section « Langues » et « Sources et outils » ; `mod/workshop.txt` : ligne « Languages: … ».

Contrôles hors jeu : `check_translations.py . --game …` 0 erreur ; `lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua` OK ; `lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua` OK ; `check_readme.py` 0 erreur.

### ⏳ À essayer en jeu

1. Options > Langue > Español (España), puis Español (México) : noms, infobulles, menus et options de partie en
   espagnol ; description traduite dans la liste des mods.
2. Même chose en Português (Brasil), Russian et Chinese (Simplified) ; en chinois, des caractères peuvent manquer
   (police du jeu), comme dans les menus du jeu.

## 0.1.7 — 2026-12-02

**Le bon numéro de version dans le journal.** La ligne `[KnoxParachute] player created … (mode sp, mod 0.1.4)` de
`console.txt` disait encore « 0.1.4 » en 0.1.5 et 0.1.6 : `KP.VERSION` (`KP_Core.lua`) n'avait pas suivi `mod.info`.
Vu dans le journal de l'essai de Knox Visitor du 02/12/2026. Rien d'autre ne change.

Banc : `tests/sim_kp.lua`, scénario « n », vérifie maintenant que `KP.VERSION` est égal au `modversion` de `mod.info`
(il échouait avant la correction : « KP.VERSION (0.1.4) = modversion de mod.info (0.1.6) »).

En jeu :
- ⏳ `console.txt` : la ligne `player created` dit « mod 0.1.7 ».

## 0.1.6 — 2026-12-02

**Les zombies au sac ALICE lâchent de nouveau leur sac, pas un parachute.** Trouvé par l'étude du pilote de Knox
Visitor (02/12/2026), vérifié dans le code du jeu. Le jeu relie chaque vêtement (`ClothingItem`) à **un seul**
objet, le dernier lu (`ScriptManager.createClothingItemMap` : `HashMap.put`, le dernier gagne). C'est cet objet
qu'un zombie lâche à sa mort quand sa tenue porte ce vêtement. Or le parachute plié et le parachute ouvert
reprenaient le vêtement du sac ALICE du jeu (`ClothingItem = Bag_ALICEpack`) : avec le mod, les zombies dont la
tenue porte le sac ALICE (`Camper`, `ArmyCamoDesert`, `TutorialDad` dans `media/clothing/clothing.xml`) pouvaient
lâcher un parachute prêt à servir au lieu du sac.

- **Un vêtement à soi** : `media/clothing/clothingItems/KP_ParachutePack.xml`, avec le maillage et la texture du sac
  ALICE du jeu (par leur chemin, rien de copié) et un GUID neuf, déclaré dans `media/fileGuidTable.xml` (le jeu
  fusionne celui de chaque mod : `ZomboidFileSystem.loadFileGuidTable`).
- `Parachute` et `ParachuteDeployed` : `ClothingItem = KP_ParachutePack`. L'aspect ne change pas.
- Rien d'autre ne change : noms, recettes, butin, Lua, options.
- Une sauvegarde en cours garde ses parachutes ; un parachute déjà porté garde le même aspect.
- Banc `tests/sim_kp.lua`, scénario « scripts » : les deux objets portés ont `KP_ParachutePack`, le fichier existe,
  son GUID est dans `fileGuidTable.xml`, il n'est pas celui du sac ALICE ni pris par le jeu, il garde le maillage
  et la texture du sac ALICE. Une version cassée (retour à `Bag_ALICEpack`) fait bien échouer le banc.

Tests hors jeu : `sim_kp.lua` OK, `sim_mp.lua` OK, `check_readme.py` 0 erreur.

Tests en jeu :
- ⏳ le parachute porté a toujours l'aspect du sac ALICE (personnage, et au sol) ;
- ⏳ pas d'erreur de vêtement ou de GUID dans `console.txt` au chargement ;
- ⏳ avec le mod actif, un zombie campeur ou soldat en tenue du désert qui portait un sac ALICE lâche un **sac ALICE**.

## 0.1.5 — 2026-12-01

**Le parachute entre dans la série Knox Visitor, et le jeu vouvoie.** Le 01/12/2026, le joueur a validé l'histoire de
la série Knox Visitor (relecture de la bible, décisions 1A 2A 3A 4C 5A). Knox Parachute en est le cinquième mod : le
parachute de l'armée, sans texte d'histoire dans le jeu, qui marche seul. Seuls des textes changent ; le code, les
objets, leurs noms, les clés de traduction et le butin ne changent pas.

- **Vouvoiement**, comme le jeu (il dit « vous » partout, jamais « tu ») :
  - `Tooltip_KP_Parachute` : « Sautez d'un toit : la voile s'ouvre toute seule quand vous tombez avec au moins
    2 étages de vide sous vous… touches de déplacement pour vous diriger. » ;
  - `Tooltip_KP_ParachuteDeployed` : « …retirez-la et repliez-la (Couture 2). » ;
  - `Tooltip_KP_ParachuteUsed` : « Repliez-la pour pouvoir vous en resservir… » ;
  - `IGUI_KP_Landed` : « Atterrissage réussi. Repliez le parachute (Couture 2). » ;
  - `UI_KP_KeyOpen_tooltip` : « …(au moins 1,5 étage de vide sous vous)… ».
  L'anglais ne change pas.
- **Nouvelle section « La série Knox Visitor »** dans le README (avant « Installer ») et dans `workshop.txt` (avant
  « Compatibility »), la même mot pour mot que dans Knox Retro Ray Gun, Knox Ray Saber et Knox Ray Generator : la
  phrase de la série (« Dans les années 50, les revues pulp et la télé pour enfants promettaient… », **cinq mods**),
  un paragraphe sur les vrais objets, et un tableau promesse / vrai objet / version humaine / mod / comment l'obtenir,
  où la ligne de Knox Parachute dit : « à coudre, ou à trouver dans les surplus de l'armée ». Ensuite, un paragraphe
  propre à ce mod : ce n'est pas une copie d'un objet des visiteurs, et il n'a pas encore de lien en jeu avec les
  autres mods.
- README : la phrase d'introduction renvoie à la série ; ligne de version ; source « Histoire de la série » ; noms
  longs dans « Mods étudiés ».
- Banc : `tests/kp/scen_sp.lua` (étape n) vérifie aussi le vouvoiement (aucun « tu, te, toi, ton, ta, tes, t' » dans
  les textes français) ; essayé : il attrape l'ancienne infobulle.

Tests :
- ✅ bancs hors jeu : solo `tests/sim_kp.lua` (25 scénarios), multijoueur `tests/sim_mp.lua` (13 étapes) et
  `--selftest` (18 versions cassées, toutes attrapées) : OK ; `kahlua_limits.py` 0 fonction au-dessus de 200
  locales ; `check_readme` 0 erreur ; JSON lus, mêmes clés en FR et en EN.
- ⏳ en jeu : les textes vouvoyés (infobulles du parachute, message d'atterrissage, touche dans Options > Mods), et
  tout ce qui attendait déjà la 0.1.4 (personnage visible pendant toute la descente, pliage, saut de nuit,
  multijoueur).

## 0.1.4 — 2026-11-29

**Le personnage reste visible pendant toute la descente.** Au deuxième test en jeu, au-dessus de la rue, on ne
voyait que la voile : le parachutiste n'apparaissait qu'à 4 étages environ du sol.

- Cause (code du jeu 42.22.2) : le jeu ne dessine un personnage que si **sa case** est à l'écran, et il place
  cette case à l'écran à l'étage de la case (`FBORenderCell.renderPlayer` → `IsoObject.isOnScreen` →
  `IsoGridSquare.IsOnScreen`). En l'air au-dessus de la rue, il n'y a pas de case à son étage : sa case est celle
  du sol (`IsoMovingObject.setCurrentSquareFromPosition` descend jusqu'à la première case qui existe), 8 étages
  plus bas à l'écran, hors de l'image puisque la caméra suit le personnage. Au premier test (0.1.1), la descente
  restait au-dessus des immeubles, où des cases d'air existent à ces étages : on le voyait.
- Correction : sous la voile, le mod crée des cases vides (sans sol) autour du parachutiste, en 3 × 3, à son
  étage et à celui du dessous (prêtes avant qu'il y descende, le temps que le jeu calcule leur lumière), avec
  `getCell():createNewGridSquare`, comme le jeu quand on construit en hauteur et comme le mod le faisait déjà
  pour les autres joueurs en multijoueur. Une case sans sol ne l'arrête pas (le jeu cherche le sol plus bas,
  `IsoGameCharacter.getHeightAboveFloor`) ; les murs à sa hauteur restent vus. Environ 100 cases par saut.
- Journal : la ligne `under canopy` dit maintenant à quel étage est la case qui sert à dessiner le personnage
  (`drawn from square z=…`) et combien de cases ont été créées.
- Bancs : nouvelle vérification « personnage dessiné » (sa case à son étage à chaque image sous la voile) en
  solo et chez le parachutiste en multijoueur ; sans la correction, le banc solo trouve la case 8,5 étages sous
  lui. Autotest : nouvelle version cassée (pas de cases autour du parachutiste) attrapée ; l'ancienne
  « pilotage par `moveUnmodded` » retire aussi ces cases, comme en 0.1.0 (avec elles, le jeu trouverait des cases
  à son étage et ne bloquerait plus ses pas).

**Test en jeu de la 0.1.3** (2026-11-29, solo, `-debug`, jeu 42.22.2 ; lignes `[KnoxParachute]` de
`~/Zomboid/console.txt` et vidéo du test : saut du toit du parking vers la rue)
- ✅ Ouverture automatique à z = 8,65 (vitesse de chute 1,88), voile complètement ouverte en 294 ms.
- ✅ Descente à 1,34 étage/s, glissade à 2,5 cases/s, posé dans la rue (z = 0) 6,4 s après l'ouverture, sans
  dégâts ; texte « Atterrissage réussi. Replie le parachute (Couture 2). » ; aucune erreur du mod.
- ✅ Voile vert armée : couleurs ternes, sommet et coutures dans le bon sens (texture lue à l'endroit).
- ✅ Les deux bras levés en V, mains sur les élévateurs (pose de la 0.1.2).
- ✅ Voile qui retombe éclairée normalement (case de la rue, lumière 1,00), plus de voile noire.
- ❌ Personnage invisible au-dessus de la rue de z = 8,6 à 4 environ (seule la voile visible) : corrigé ici.

Tests :
- ✅ bancs hors jeu solo (24 scénarios), multijoueur (13 étapes) et `--selftest` (toutes les versions cassées
  attrapées) : OK
- ⏳ en jeu : le personnage visible du début à la fin d'un saut vers la rue (et la ligne
  `drawn from square z=…` égale à son étage) ; pliage ; saut de nuit ; multijoueur

## 0.1.3 — 2026-11-29

**Nouvelle voile, choisie par le joueur.** La voile vert pomme et jaune de la vidéo du test (0.1.1) faisait
« jouet ». Cinq versions ont été rendues sur une image du saut, de jour et de nuit, et présentées côte à côte
(page de choix privée) : actuelle, surplus de l'armée, sauge et kaki, club de parachutisme, rapiécée maison.
Choix du joueur : **surplus de l'armée**.

- Toile vert armée unie (#6C6846), chaque fuseau d'un lot de teinture un peu différent, sommet passé au soleil,
  bas sali, coutures fines et discrètes : cohérent avec le butin militaire et le sac ALICE du jeu. Texture peinte
  de 512 × 256 (58 Ko) au lieu de bandes de couleur unie ; normales lissées à l'intérieur d'un fuseau.
- Constat en chemin : le vert pomme de la vidéo venait surtout du téléphone (l'ancienne texture était déjà
  olive et kaki ternes) ; ce qui faisait « jouet » : l'alternance très régulière, les coutures épaisses
  presque noires et les grands aplats.
- **Correctif de forme** : près du bas de la voile, le dessous du tissu passait à travers le dessus (80 sommets
  sur 720, de 0,02 à 0,03 case), d'où une bande sombre bleutée autour de l'ourlet ; la normale qui place le
  dessous est maintenant orientée vers l'extérieur du dôme.
- Modèles, texture, images 2D de secours, icône de la voile ouverte, icône et affiche du mod, images du README
  régénérés (`make_canopy.py`, `make_assets.py`).

Tests :
- ✅ bancs hors jeu solo, multijoueur et `--selftest` : OK
- ⏳ en jeu : la nouvelle voile (couleurs, sens de la texture : si les suspentes prennent la couleur du tissu ou
  si le sommet et le bas sont inversés, la texture est lue à l'envers), de jour et de nuit ; et tout ce qui
  reste de la 0.1.2 (voile éclairée en retombant sur un toit, les deux bras levés, pliage, atterrissage dans la
  rue, nuit, multijoueur)

## 0.1.2 — 2026-11-29

Corrections des deux défauts vus au premier test en jeu (celui de la 0.1.1). Les couleurs de la voile ne
changent pas.

**Test en jeu de la 0.1.1** (2026-11-29, solo, `-debug`, jeu 42.22.2 ; lignes `[KnoxParachute]` de
`~/Zomboid/console.txt` et vidéo du test)
- ✅ Ouverture automatique en sautant du toit du parking : à z = 8,59, 4,59 étages au-dessus du toit d'un
  immeuble plus bas, vitesse de chute 2,03 ; voile complètement ouverte en 336 ms.
- ✅ Descente à 1,30 étage/s (1,33 à 1,41 mesurés chaque seconde ; 2,25 au tout début de l'ouverture, avant
  le freinage).
- ✅ Pilotage : 2,50 cases/s, 7 cases vers le sud.
- ✅ Atterrissage en douceur sur le toit de l'immeuble plus bas (z = 4) après 3,7 s ; aucune erreur, aucun
  dégât ; le parachute est devenu « à replier ».
- ❌ **Voile noire en retombant** après l'atterrissage sur le toit (vidéo, 7,8 et 8,1 s) ; pendant la descente,
  elle était bien éclairée.
- ❌ **Un seul bras levé** sous la voile (comme un salut), l'autre bras bas, près du sac.
- ⏳ Repliage, atterrissage dans la rue, de nuit, multijoueur.

**Corrigé**
- **Voile noire en retombant.** Cause, prouvée : `Render3DItem` prend la lumière de la case qu'on lui donne
  (`ItemModelRenderer.init` → `IsoGridSquare.interpolateLight` → `getVertLight(i, joueur)` : les lumières que le
  jeu a calculées pour le joueur qui regarde). La voile qui retombe est dessinée de z = 4 à 3,6
  (z − 0,4 × avancement) ; la 0.1.1 cherchait sa case à partir de l'étage `math.floor(z)` = 3 et prenait le
  premier sol plein en descendant : le plancher de la pièce sous le toit, que le jeu laisse noire vue de dehors.
  Pendant la descente, z ≥ 4 trouvait le toit, bien éclairé : d'où une voile noire seulement après l'atterrissage.
  Le banc reproduit le défaut avec le code de la 0.1.1 (nouveau cas j3 : « voile éclairée par une case « room » de
  l'étage 1 sur 28 images (dont 28 en retombant sur le toit) »). Maintenant (`Render.lightSquare`) : la recherche
  part de l'étage des pieds (pour une voile qui retombe, l'étage où il s'est posé), et la case doit être un vrai
  sol **du dehors** (`TreatAsSolidFloor`, pas `isInARoom`) ; cases essayées : le sol sous la voile, la case où se
  tient le parachutiste (le sien), le sol de l'étage 0, la case du joueur qui regarde ; la plus éclairée pour ce
  joueur gagne (`getLightLevel(joueur)`, la même source que `getVertLight`), le sol sous la voile à égalité.
  Pareil pour les voiles des autres joueurs et quand elles retombent. Nouvelle ligne de journal :
  `3D: collapsing canopy lit by square x,y,z (outdoor floor, light …)`.
- **Un seul bras levé.** Ce que j'ai trouvé :
  1. L'animation `Bob_EmoteSurrender` lève bien **les deux** mains : calcul de la pose dans le fichier
     `media/anims_X/Bob/Bob_EmoteSurrender.x` (nouveau `dev/pose_anim.py`, contrôlé sur `Bob_Idle`, le salut
     militaire et le « coucou ») : mains à 27 et 35 cm au-dessus de l'os de la tête (au niveau du crâne), à 40 cm
     de chaque côté, coudes écartés à l'horizontale à hauteur des oreilles.
  2. Aucune autre couche n'a baissé un bras pendant ce test. Les seules couches qui rejouent UN bras par-dessus
     sont les sous-états des mains `maskingleft` / `maskingright` (variables `LeftHandMask` / `RightHandMask`,
     posées d'après l'objet tenu : `IsoGameCharacter.getSecondaryHandMask` → `getHandMaskForItem`,
     `InventoryItem.canPerformHandToHandWithItem` ; main vide ou arme : pas de masque) et le masque `RaiseHand`
     en visant (`IsoPlayer.updateAimingStance`). Le personnage du test ne tenait rien qui ait un masque (sa
     sauvegarde : vêtements, carte d'identité, porte-clés, parachute). Les autres sous-états de l'attente (`ext`,
     `emote`, `actions`, `turning`) rejouent les deux bras ou les jambes. Les drapeaux `hideEquippedHand…` ne
     cachent que les objets tenus.
  3. C'est la caméra : vue par la caméra du jeu, pour la direction du saut (le sud), la main gauche, du côté de la
     caméra, passe 5 px (au zoom 1) **sous** le sommet de la tête, et son coude, écarté vers la caméra, descend à
     côté du sac ; la main droite est 5 px au-dessus. Sur les 8 directions, une main est sous le sommet de la tête
     dans 6. On voit donc un bras levé et un bras bas : ce que montre la vidéo.

  Choisi : une animation du jeu où les deux bras sont tendus au-dessus de la tête. Recherche dans les 1 638
  animations du dossier `Bob` (debout, bassin à sa place, les deux mains le plus haut) : `Bob_Burpees` (haut du
  saut : +52 cm, mains à 38 cm l'une de l'autre), `Bob_Idle_BarbellPress02` (+49 cm, 59 cm, immobile de 0,50 à
  0,60 de l'animation), `Bob_ClimbRope` (une main après l'autre), `Bob_ClimbWindowGrab` (+48 cm, mais le corps
  pend 1,3 m sous sa place : inutilisable), `Bob_EmoteSurrender` (+27 à +35, 79 cm). Retenu :
  **`Bob_Idle_BarbellPress02` arrêtée à 0,55 de sa durée** : bras tendus en V au-dessus de la tête, mains sur la
  barre (comme sur les élévateurs, 40 à 50 cm l'un de l'autre sur la voile), bassin et pieds comme au repos ; vue par la
  caméra du jeu, les deux mains au-dessus du sommet de la tête dans les 8 directions (4 à 17 px). L'arrêt sur
  image : `m_TrackTimeToVariable = KP_CanopyGrip` dans les nœuds (le jeu prend la position dans l'animation =
  durée × variable : `AnimationTrack.getTrackTimeToVariable`, comme le nœud du jeu `InsertBullets.xml`), et le
  Lua pose `KP_CanopyGrip = 0,55` avec `KP_Canopy` (`KP.setCanopyPose`), pour le parachutiste et, chez chaque
  joueur, pour les parachutistes qu'il voit. Pourquoi pas l'image du burpee, un peu plus près des élévateurs :
  sans la variable, le jeu jouerait l'animation en entier, et le développé (bras qui montent et descendent)
  reste acceptable, pas le burpee (à plat ventre). La pose étant fixe, le passage de « falling » à « idle » à
  l'ouverture ne la fait plus recommencer ; les évènements « Start » des nœuds (dont `bLandAnimFinished = true`)
  partent toujours : au premier tic, le temps passe de 0 à 0,55 × durée (`AnimationTrack.tickCurrentTimeInternal`
  → `invokeOnAnimStartedEvent` → `LiveAnimNode.invokeAnimStartTimeEvent`).

  En plus : des nœuds du mod dans `maskingleft` et `maskingright` (`KP_CanopyMaskL.xml`, `KP_CanopyMaskR.xml`) :
  une lampe, un sac, un seau ou un objet lourd tenu en main ne rabaisse plus un bras pendant la descente
  (priorité de condition 10, au-dessus des nœuds du jeu : `AnimNode.compareSelectionConditions` ; mêmes os que
  les nœuds du jeu `holdingbagleft.xml` / `holdingbagright.xml`). Choix de pose à revoir si l'utilisateur en
  préfère une autre : les candidates et leurs chiffres sont ci-dessus (`dev/pose_anim.py scan`).

**Bancs d'essai**
- Solo : nouveau cas **j3** (toit de la maison, pièce dessous : la voile, et celle qui retombe, éclairées par le
  toit ; échoue avec le code de la 0.1.1) ; à chaque image sous la voile, l'image fixe de la pose
  (`KP_CanopyGrip` entre 0,50 et 0,60) ; les 5 nœuds d'animation (animation, variable, priorité, os des bras,
  pas de « -- » dans les commentaires XML) et l'animation présente dans le jeu.
- Multijoueur : nouvelle étape **c2** (le témoin voit la voile d'un autre retomber sur le toit de la maison :
  éclairée par le toit) ; voile des autres éclairée seulement par un vrai sol du dehors ; pose du parachutiste
  chez le témoin avec l'image fixe. `--selftest` : 16 versions cassées, dont 2 neuves (le choix de case de la
  0.1.1 ; les observateurs sans `KP_CanopyGrip`) ; celle de la 0.1.0 remet maintenant tout son choix de case
  (le nouveau a plusieurs protections).
- Cases simulées : `isInARoom`, `getLightLevel` (dehors 0,8 ; pièce vue de dehors et case créée vide : 0).

**Tests hors jeu** (2026-11-29)
- ✅ `lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : 24 scénarios ; j3 : 95 images en
  descente et 28 en retombant, toutes éclairées par le toit ; syntaxe Kahlua et 67 méthodes vérifiées dans
  Umbrella 42.22.
- ✅ `lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua` : 13 étapes ; graines 1 à 11,
  latence 0 + 0, 150 + 100 et 300 + 300 ms.
- ✅ `lua tests/sim_mp.lua … --selftest` : 16 versions cassées du mod, toutes attrapées.

**Tests en jeu** (à faire)
- ⏳ Se poser sur un toit : la voile qui retombe garde sa couleur (journal : `collapsing canopy lit by square …
  (outdoor floor, …)`).
- ⏳ Pose : les deux bras tendus au-dessus de la tête, quelle que soit la direction de la glissade ; aussi avec une
  lampe ou un sac en main ; pas de retour au développé en boucle.
- ⏳ Toujours à voir : repliage, atterrissage dans la rue, de nuit, multijoueur, et la liste de la 0.1.1.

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
