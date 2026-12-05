# Knox Parachute : multijoueur

Qui exécute quoi, ce que le serveur vérifie, ce que l'administrateur règle, comment tester à plusieurs. Règles du
multijoueur B42 suivies : celles du skill `pz-mod-docs` (recherches de Dragon Bloodline sur le réseau, le vol et
l'anti-triche, les effets), vérifiées dans le jeu 42.22.2. Plan d'origine : [plan.md](plan.md) ; recherches :
[recherche/01_chute_et_atterrissage.md](recherche/01_chute_et_atterrissage.md) (§ 3).

Pour les joueurs, rien ne change : chacun voit les parachutistes en l'air, leur voile et leur pose, et entend
l'ouverture, le vent et l'atterrissage. Solo et multijoueur (serveur dédié et « Héberger »).

## Qui exécute quoi

✅ (banc) = vérifié par le banc multijoueur hors jeu (`tests/sim_mp.lua`, voir [essais.md](essais.md)). En jeu à
plusieurs : deux essais locaux le 05/12/2026, le matin en 0.1.9 (défaut vu, ligne « Parachutiste visible en
l'air ») et l'après-midi en 0.1.10 (correction vérifiée) ; voir [État](#état).

| Quoi | Qui l'exécute | En multijoueur |
|---|---|---|
| Ouverture, descente, pilotage, pose des pieds au sol | le jeu du parachutiste | ✅ (banc) comme sa position, toujours décidée par son propre jeu |
| Objet porté changé (plié → ouvert → à replier) | le **serveur** | ✅ (banc) vu par le parachutiste et par tous les autres |
| Pas de dégâts de chute | le **serveur** | ✅ (banc) le serveur fait tomber sa propre copie du joueur, posée à l'étage entier ; il remet sa chute à zéro à chaque tic pendant la descente et 3 s après (sans cela : dégâts au sol, montré par le banc) |
| Parachutiste visible en l'air, à la bonne place | chaque joueur | ✅ (banc) cases créées en l'air autour de lui, chez lui (sinon le jeu ne le dessine plus, 0.1.4) et chez les autres (le jeu retire du monde un joueur au-dessus d'une case inexistante), avec la colonne en dessous jusqu'à l'étage 1 (0.1.9, sinon taches noires sur le sol) ; chez les autres, sa copie est tenue à la position prédite (le jeu n'envoie que l'étage entier) : la hauteur depuis la 0.1.0, x et y aussi depuis la 0.1.10, avec sa case recalculée à son étage (sinon le jeu ne dessine pas le corps). ❌ en jeu avec la 0.1.9 (essai local du 05/12/2026) : suspentes vides et pas de glissade chez l'observateur (copie figée au point du saut, case restée celle du toit), puis glissade d'environ 4,5 cases au sol ; corrigé en 0.1.10, ✅ en jeu l'après-midi (la copie glisse, sa case suit son étage, posée au point du sauteur ; corps vu par le journal, ⏳ sur une image) |
| Voile, pose bras tendus, sons | chaque joueur | ✅ (banc) chacun les fait lui-même d'après l'état relayé par le serveur (variables de la pose `KP_Canopy` et `KP_CanopyGrip` posées sur la copie du parachutiste ; voile qui retombe éclairée par le toit où il s'est posé) ; sons locaux (`playSoundImpl`), jamais en double |
| Reconnexion en l'air | le jeu du joueur + le serveur | ✅ (banc) reposé au sol à la verticale, sans dégâts (« Reposé au sol en douceur ») ; la voile devient « à replier » |
| Messages forgés | le serveur | ✅ (banc) vérifiés (objet porté sur le serveur, distance, cadence, voile du bon joueur) |
| Ouverture après une longue chute libre | le serveur | ✅ (banc) sa copie du joueur est en retard et à l'étage entier : il refuse une voile annoncée au-dessus d'elle (1,5 étage de marge), mais accepte en dessous autant que la chute a pu parcourir pendant ce retard (3 étages + 0,6 s de chute) |
| Ouverture refusée par le serveur | le jeu du parachutiste | ✅ (banc) la voile se ferme une fois (« Le parachute ne s'est pas ouvert ») ; plus d'ouverture automatique avant le sol, touche K de nouveau après 3 s |
| Jeu du parachutiste figé (plus de nouvelles 10 s) | le serveur | ✅ (banc) la voile n'est plus montrée aux autres, mais la copie reste protégée jusqu'à la fin de la plus longue descente possible (32 étages à la vitesse la plus lente, + 25 % = 160 s) et la voile reprend dès que le joueur redonne des nouvelles |
| Butin (parachute dans les meubles) | le **serveur** | `KP_Loot.lua` est dans `server/` ; l'option « Multiplicateur de butin du parachute » est relue après le chargement des options de la sauvegarde |

## Messages

Le jeu du parachutiste prévient le serveur (`KP.toServer`, `KP_Net.lua`) : `open` à l'ouverture, `pos` toutes les
200 ms (5 par seconde) pendant la descente, `land` à l'atterrissage (renvoyé au plus toutes les 3 s si l'objet ne
change pas), `abort` quand la voile se ferme en l'air. Le serveur relaie l'état des voiles (`canopy`) aux joueurs à
moins de 120 cases. En solo, ces « messages » sont des appels directs (le jeu ne déclenche jamais `OnServerCommand`
en solo). `KP_Server.lua` commence par `if isClient() then return end` : il ne tourne que sur le serveur (et en solo).

## Pour l'administrateur

- Serveur : `Mods=KnoxParachute` (et `WorkshopItems=` une fois le mod publié sur le Workshop).
- Rien à régler. L'anti-triche de vitesse du jeu (20 cases/s à l'horizontale) n'est pas touché (2,5 cases/s au plus).
- Conseil : ajouter `-KnoxParachute.pos` à `ClientCommandFilter` (5 messages de position par seconde pendant une
  descente) pour ne pas remplir le journal des commandes.

## Tester à plusieurs

« Héberger » depuis le menu, et un deuxième ordinateur qui rejoint la partie (le mod copié dans son
`~/Zomboid/mods/` ou abonné sur le Workshop). Seul, on peut aussi lancer un serveur dédié local et deux jeux sur le
même ordinateur (ainsi s'est fait l'essai du 05/12/2026). Sauter du toit du parking pendant que l'autre regarde
depuis la rue (adresse : [ou-trouver.md](ou-trouver.md#où-sauter)). À regarder : le témoin voit le parachutiste (son
corps sous la voile, pas des suspentes vides) et la voile tout au long de la descente, la voile qui glisse avec lui,
pas de glissade au sol après l'atterrissage (0.1.10), aucun dégât à l'atterrissage, objet changé chez tous, voile
bien éclairée de jour et de nuit, sons entendus une fois.

## État

- Banc hors jeu ✅ : depuis la 0.1.2 (2026-11-29), serveur + parachutiste + témoin + un 3e joueur à la tour, graines 1
  à 11, latence 0 à 300 ms + 300 ms. Chiffres et versions cassées attrapées : [essais.md](essais.md).
  Depuis la 0.1.10, le banc reproduit aussi la copie figée vue en jeu, et vérifie que le témoin dessine le corps.
- En jeu : premier essai à plusieurs le 05/12/2026 au matin, en local (serveur dédié et deux jeux sur un Mac, mod
  en 0.1.9) : ❌ chez l'observateur, suspentes vides (pas de corps sous la voile) et pas de glissade pendant la
  descente, puis glissade d'environ 4,5 cases au sol. Corrigé en 0.1.10 et revu l'après-midi, même installation :
  ✅ chez l'observateur, la copie glisse pendant toute la descente (environ 0,8 case/s), sa case suit son étage en
  l'air, elle se pose au point du sauteur puis ne bouge plus ; pose et voile vues ; aucune erreur Lua. Corps sous la
  voile : ✅ par le journal (déduit de la case courante), puis ✅ sur une image le soir (ses jambes sous la voile,
  pendant la descente, vues par l'autre joueur). Détail : CHANGELOG 0.1.10 et [essais.md](essais.md). Les autres essais en jeu sont en solo (CHANGELOG, 0.1.2, 0.1.4 et 0.1.8).
