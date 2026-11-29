-- Knox Parachute : données de la voile (fichier généré par make_canopy.py, ne pas modifier à la main).
--
-- open, breathe : noms des images 3D (objets cachés du module KnoxParachute, scripts/KP_Canopy3D.txt) ;
--   ouverture : open[1..3] à raison d'une image toutes les openMs millisecondes, puis breathe en boucle
--   (une image toutes les breatheMs). Origine des modèles = les pieds du personnage.
-- sprites[nom][cap] : image 2D de secours (option du jeu « Affichage des objets 3D » coupée), dessinée à
--   pxPerTile pixels par case au zoom 1 : w, h = taille en pixels, ax, ay = position des pieds dans l'image.
-- skirtLevels, topLevels : hauteur du bas et du sommet de la voile au-dessus des pieds, en étages.

KnoxParachute = KnoxParachute or {}
KnoxParachute.CANOPY = {
    open = { "KP_Canopy_o0", "KP_Canopy_o1", "KP_Canopy_o2" },
    breathe = { "KP_Canopy_b0", "KP_Canopy_b1", "KP_Canopy_b2", "KP_Canopy_b3", "KP_Canopy_b4", "KP_Canopy_b5" },
    openMs = 160, breatheMs = 420,
    width = 5, skirtLevels = 1.755, topLevels = 2.225,
    pxPerTile = 30,
    dirs = { 0, 45 },
    sprites = {
        KP_Canopy_o0 = { [0] = { w = 56, h = 128, ax = 27.945, ay = 153.654 }, [45] = { w = 52, h = 126, ax = 25.819, ay = 153.577 } },
        KP_Canopy_o1 = { [0] = { w = 105, h = 126, ax = 52.226, ay = 151.969 }, [45] = { w = 98, h = 124, ax = 48.638, ay = 151.479 } },
        KP_Canopy_o2 = { [0] = { w = 150, h = 132, ax = 74.911, ay = 158.157 }, [45] = { w = 140, h = 129, ax = 69.935, ay = 156.664 } },
        KP_Canopy_b0 = { [0] = { w = 171, h = 138, ax = 86.947, ay = 164.107 }, [45] = { w = 162, h = 135, ax = 80.834, ay = 162.492 } },
        KP_Canopy_b1 = { [0] = { w = 167, h = 139, ax = 86.494, ay = 164.945 }, [45] = { w = 158, h = 136, ax = 82.271, ay = 163.713 } },
        KP_Canopy_b2 = { [0] = { w = 167, h = 139, ax = 84.576, ay = 164.23 }, [45] = { w = 157, h = 136, ax = 81.599, ay = 163.057 } },
        KP_Canopy_b3 = { [0] = { w = 170, h = 137, ax = 83.038, ay = 163.238 }, [45] = { w = 160, h = 134, ax = 79.529, ay = 161.277 } },
        KP_Canopy_b4 = { [0] = { w = 173, h = 137, ax = 83.287, ay = 162.573 }, [45] = { w = 163, h = 133, ax = 78.095, ay = 160.833 } },
        KP_Canopy_b5 = { [0] = { w = 173, h = 137, ax = 85.068, ay = 162.732 }, [45] = { w = 164, h = 134, ax = 78.728, ay = 161.247 } },
    },
}
