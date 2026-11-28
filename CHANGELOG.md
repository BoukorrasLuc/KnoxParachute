# Journal des versions

Légende des tests en jeu : ✅ vérifié · ❌ problème · ⏳ pas encore testé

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
