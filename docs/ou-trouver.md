# Knox Parachute : où le trouver, le coudre, où sauter

Le détail de « Où le trouver » et « Où sauter » du README : pièces, villes, chance par meuble, ingrédients, adresse du
toit. Jeu vérifié : 42.22.2 (fichiers de carte et de butin du jeu, outils `pz_where.py`, `loot_chance.py` et
`pz_map.py` du skill `pz-mod-docs`).

Le plus simple est de le **coudre**. On peut aussi le trouver, rarement, dans le matériel de l'armée. Seul le
parachute **plié** (`KnoxParachute.Parachute`) est dans le butin.

## Sur la carte

<img src="images/ou_trouver.png" width="640" alt="Carte du comté : surplus de l'armée, prêteurs sur gages, sites de l'armée (tentes et dépôts), vieux bunker">

*Tous les lieux, dessinés avec `pz_map.py` à partir des fichiers de carte du jeu : un point par bâtiment (surplus,
prêteurs sur gages : le bureau et la réserve sont dans les mêmes bâtiments que les boutiques) ; les tentes et les
dépôts de l'armée, presque toujours ensemble, sont regroupés en 8 sites (bâtiments à moins de 400 cases les uns des
autres). Quand deux types de lieux tombent au même endroit, le second est décalé de 200 cases sur le dessin pour
rester visible (Muldraugh, nord de Louisville, ouest d'Echo Creek). Version anglaise : `images/ou_trouver.en.png`.*

| Où chercher (pièce du jeu) | Villes (nombre de pièces) | Chance par meuble |
|---|---|---|
| Surplus de l'armée (« armysurplus »), étagères | Louisville, Muldraugh, Irvington, et hors des villes près d'Echo Creek, Fallas Lake et Irvington (9 pièces, 7 bâtiments) | ≈ 0,3 % par étagère |
| Prêteurs sur gages (« pawnshop »), comptoir et étagères | Louisville, Rosewood, Brandenburg, Muldraugh (13 pièces, 8 bâtiments) | ≈ 0,4 à 0,7 % par meuble (deux listes possibles, l'une ou l'autre) |
| Bureau d'un prêteur sur gages (« pawnshopoffice ») | Louisville (1 pièce) | ≈ 1,2 % par casier ; 0,2 à 0,5 % pour les autres meubles |
| Réserve d'un prêteur sur gages (« pawnshopstorage ») | Louisville (3 pièces, 2 bâtiments) | ≈ 0,1 % par meuble |
| Dépôts de l'armée (« armystorage »), étagères et caisses | surtout au nord de Valley Station : 6 au Knox Boundary Camp (nom de la carte du jeu, à 1 400 cases au nord-ouest de Valley Station) et 1 à 350 cases de lui, 6 sur d'autres sites de l'armée au nord et au nord-est de Valley Station ; aussi 3 au nord-ouest de Brandenburg, 1 à l'ouest d'Echo Creek et 1 dans un sous-sol profond au sud-est d'Echo Creek (19 pièces, 18 bâtiments) | ≈ 0,6 à 0,8 % par meuble |
| Tentes de l'armée (« armytent »), casiers | sur les mêmes sites : 24 au Knox Boundary Camp, 6 au nord et au nord-est de Valley Station ; aussi 6 au nord-ouest de Brandenburg, 3 loin au sud d'Ekron, 1 à l'ouest d'Echo Creek (40 pièces) | ≈ 0,7 % par casier |
| Vieux bunker de l'armée (« oldarmy »), sous March Ridge | March Ridge (1 bâtiment, 5 pièces, au sous-sol) | ≈ 1,3 % par meuble |

**Comment la chance est calculée** : `loot_chance.py` (préréglage Apocalypse ; le parachute est rangé par le jeu
dans la catégorie « vêtements », réglage de rareté 0,6). Chaque meuble choisit **une** liste de butin parmi celles de
sa pièce, puis chaque objet de la liste est tiré à part, quatre fois. La chance d'un meuble = chance qu'il choisisse
une liste avec le parachute × chance du parachute dans cette liste. L'option de partie **Multiplicateur de butin du
parachute** multiplie ces chances (0 = jamais) ; elle ne change que les meubles pas encore ouverts.

Listes du jeu utilisées (toutes tirées par des pièces de la carte, vérifié avec `pz_where.py`) :

| Liste | Poids du parachute (≈ % par tirage, rareté 1) | Pièces qui la tirent |
|---|---|---|
| `ArmySurplusBackpacks` | 1,0 | armysurplus, pawnshop |
| `ArmyStorageOutfit` | 1,0 | armystorage, pawnshop, pawnshopoffice, pawnshopstorage |
| `LockerArmyBedroom` | 0,3 | armytent |
| `ArmyBunkerStorage` | 2,0 | oldarmy |

`ArmyHangarOutfit`, qui aurait été logique, n'est tirée par aucune pièce du jeu : pas utilisée.

Correction du 2026-12-04 : l'ancien README donnait « 0,1 à 0,5 % » pour les prêteurs sur gages, chiffre d'une seule
des deux listes ; un meuble tire l'une ou l'autre, les deux chances s'additionnent (0,4 à 0,7 %). La réserve
(« pawnshopstorage », Louisville) n'y figurait pas. Le même jour, l'emplacement des dépôts de l'armée est corrigé :
l'ancien README les plaçait « surtout près du camp militaire de Knox » ; il n'y en a que 7 sur 18 bâtiments, les
autres sont au nord et au nord-est de Valley Station, près de Brandenburg et d'Echo Creek
(`pz_where.py --list ArmyStorageOutfit --examples 30`).

## Le coudre

| Recette | Compétence | Outils (gardés) | Ingrédients (où les trouver) |
|---|---|---|---|
| **Coudre un parachute** (`KP_SewParachute`), 60 s, sur une table ou un plan de travail | Couture 4 | une aiguille (de n'importe quel type) ; des ciseaux ou un couteau tranchant (ils s'usent un peu) | **un sac à dos vide, pas porté**, parmi 15 sacs du jeu : Petit sac à dos (5 modèles), Sac de randonnée (2), Grand sac de randonnée (2), Grand sac à dos (sac ALICE, sac de survie), Sac à dos militaire (2), Petit sac à dos en cuir, Petit sac en bâche ; **4 draps** (chambres, salles de bain, placards, salons : partout) ; **4 cordes** — Corde ou Corde de draps (granges, stations-service, magasins de bricolage ; la corde de draps se fabrique avec des draps) ; **10 utilisations de fil** (une Bobine de fil en a 20 : merceries, ateliers de cuir, chambres ; le fil dentaire, le fil de pêche, le fil d'aramide et le tendon conviennent aussi) ; **2 utilisations de Duct tape** (un rouleau en a 4 : remises, garages, entrepôts) |
| **Replier le parachute** (`KP_RepackParachute`), 30 s, partout, avec le geste du jeu pour remballer une tente (la toile fourrée dans un sac) | Couture 2 | — | le **Parachute à replier** (ou une voile ouverte qu'on ne porte pas, par exemple ramassée sur un corps). Aucun matériau perdu |

Les deux recettes sont connues d'office (pas de livre à lire). La Couture monte en déchirant des vêtements, en cousant
des pièces sur les vêtements troués, etc. ; coudre un parachute rapporte 40 points d'expérience de Couture.

## Où sauter

Il faut au moins 3 étages pour que l'ouverture automatique ait le temps de freiner (elle attend 2 étages de vide sous
les pieds). Le meilleur endroit de la carte : **le parking à étages de Louisville**, William St / N 1st St, toit à
l'**étage 9** (x 12615 à 12651, y 1966 à 1986). Entrer au rez-de-chaussée, prendre l'**escalier dans le coin
nord-est** (vers x 12648, y 1968 à 1970) et monter les 9 volées jusqu'au toit. Depuis ce toit, environ 7 secondes de
descente jusqu'à la rue.

<img src="images/ou_sauter.png" width="480" alt="Plan : le parking à étages de Louisville, sur William St, à l'est de N 1st St">

| # | Lieu | Ville | Rue | x, y, étage | Carte en ligne |
|---|---|---|---|---|---|
| 1 | Parking à étages (toit) | Louisville | William St | 12633, 1976, 9 | [carte ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=12633:1976:Parking%20%C3%A0%20%C3%A9tages%20%28toit%20z%3D9%29&v=12633,1976,1000) |

Sur la carte du jeu (touche M), activer « Noms de rues » et chercher William St. En mode debug ou pour un
administrateur : `/teleportto 12633,1976,9`. La recherche 01 décrit ce parking (§ 1.5).

### Sauter

- Le bord du toit a une rambarde. S'en approcher et **maintenir la touche Intéragir (E) au moins une demi-seconde** :
  le personnage enjambe la rambarde et tombe (geste du jeu quand l'autre côté n'est pas sûr :
  `IsoPlayer.doContextHopOverFence`, `isSafeToClimbOver`, `timePressedContext` ; ⏳ à confirmer sur ce toit).
- **Avancer dans le vide ne marche pas partout** : là où il n'y a pas de rambarde, le jeu arrête souvent le pas au
  bord, comme un mur invisible. Il le fait quand, au-delà du bord, il n'a pas de case à cet étage, ou seulement une
  case sans sol sans case en dessous : c'est le cas à plus d'une case des murs du bâtiment et à la limite des morceaux
  de carte de 8 × 8 cases (`IsoGridSquare.testCollideAdjacent`, `CalculateCollide`, `IsoCell.PlaceLot`).
- Une fenêtre d'étage ne s'enjambe pas vers le vide (avec une corde de draps, on descend le long de la corde) ⏳.
- Un trou dans un plancher ne fait tomber que jusqu'au plancher du dessous.
